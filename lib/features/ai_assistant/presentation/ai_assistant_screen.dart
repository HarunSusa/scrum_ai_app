import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:scrum_ai_app/features/auth/data/user_model.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

class AiAssistantScreen extends StatefulWidget {
  final UserModel user;
  final String projectId;

  const AiAssistantScreen({super.key, required this.user, required this.projectId});

  @override
  State<AiAssistantScreen> createState() => _AiAssistantScreenState();
}

class _AiAssistantScreenState extends State<AiAssistantScreen> {
  final _supabase = Supabase.instance.client;
  final _promptController = TextEditingController();
  
  List<dynamic> _userStories = [];
  Map<String, dynamic>? _selectedStory;
  bool _isStoriesLoading = false;

  bool _isLoading = false;
  Map<String, dynamic>? _aiJsonResponse;
  List<bool> _selectedTasksChecklist = [];

  @override
  void initState() {
    super.initState();
    if (widget.user.role == UserRole.developer) {
      _ucitajUserStoriesZaSprintBoard();
    }
  }

  @override
  void dispose() {
    _promptController.dispose();
    super.dispose();
  }

  Future<void> _ucitajUserStoriesZaSprintBoard() async {
    setState(() => _isStoriesLoading = true);
    try {
      final sprintRes = await _supabase
          .from('sprints')
          .select()
          .eq('project_id', widget.projectId)
          .eq('status', 'active');

      if ((sprintRes as List).isEmpty) {
        _prikaziSnackBar('Nema aktivnog sprinta na Sprint Boardu!', Colors.orange);
        setState(() => _userStories = []);
        return;
      }

      final aktivniSprintId = sprintRes.first['id'];

      final response = await _supabase
          .from('tasks')
          .select()
          .eq('project_id', widget.projectId)
          .eq('sprint_id', aktivniSprintId)
          .filter('parent_id', 'is', null); 

      setState(() {
        _userStories = response as List<dynamic>;
      });
    } catch (e) {
      _prikaziSnackBar('Greška pri učitavanju priča sa boarda: $e', Colors.red);
    } finally {
      if (mounted) setState(() => _isStoriesLoading = false);
    }
  }

  String _izgradiSistemskiPrompt() {
    if (widget.user.role == UserRole.developer) {
      return '''
      Ti si stručni Lead Software Architect i Scrum asistent. Tvoj posao je da pomogneš Developeru.
      Dobit ćeš tekst korisničke priče (User Story). Razbij je na konkretne, pojedinačne tehničke zadatke (Sub-tasks) koje developer može implementirati u kodu.
      Odgovori isključivo u validnom JSON formatu prateći ovu šemu:
      {
        "naslov": "Tehnička dekompozicija za: [Naziv priče]",
        "tasks": ["Kreirati tabelu u bazi podataka", "Implementirati API endpoint u backendu", "Kreirati UI ekran", "Napisati testove"],
        "savjet": "Ovdje unesi kratak arhitektonski savjet ili upozorenje vezano za tehnologiju i čisti kod."
      }
      ''';
    } else {
      return '''
      Ti si iskusni Product Owner i Agile Coach. Tvoj posao je da pomogneš Product Owneru da napiše sjajnu korisničku priču.
      Korisnik će ti dati prostu ideju, a ti je pretvori u strukturiran funkcionalni zahtjev.
      Odgovori isključivo u validnom JSON formatu prateći ovu šemu:
      {
        "naslov": "Predloženi User Story",
        "tasks": ["Kao [uloga], želim da [akcija] kako bih [benefit]", "Kriterij prihvatanja 1: Given... When... Then...", "Kriterij prihvatanja 2..."],
        "story_points": 5,
        "savjet": "INVEST analiza: Priča je nezavisna i procjenjiva."
      }
      Napomena: Za 'story_points' koristi isključivo cijele brojeve iz Fibonachijevog niza (1, 2, 3, 5, 8, 13) u zavisnosti od procijenjene kompleksnosti zahtjeva.
      ''';
    }
  }

  Future<void> _generisiAiSadrzaj() async {
    String inputTekst = "";

    if (widget.user.role == UserRole.developer) {
      if (_selectedStory == null) {
        _prikaziSnackBar('Molimo izaberite korisničku priču!', Colors.orange.shade700);
        return;
      }
      inputTekst = "Korisnička priča: ${_selectedStory!['title']}\nOpis: ${_selectedStory!['description']}";
    } else {
      if (_promptController.text.trim().isEmpty) {
        _prikaziSnackBar('Unesite vašu ideju ili zahtjev!', Colors.orange.shade700);
        return;
      }
      inputTekst = _promptController.text.trim();
    }

    setState(() {
      _isLoading = true;
      _aiJsonResponse = null;
    });

    try {
  final String geminiApiKey = dotenv.env['GEMINI_API_KEY'] ?? '';

  if (geminiApiKey.isEmpty) {
    throw Exception('Gemini API ključ nije pronađen u config.env fajlu!');
  }

  final model = GenerativeModel(
    model: 'gemini-2.5-flash',
    apiKey: geminiApiKey, // <--- Sada je bezbjedno!
    systemInstruction: Content.system(_izgradiSistemskiPrompt()),
    generationConfig: GenerationConfig(responseMimeType: 'application/json'),
  );

      final response = await model.generateContent([Content.text(inputTekst)]);
      
      if (response.text != null) {
        String cistiTekst = response.text!.trim();
        if (cistiTekst.startsWith('```json')) {
          cistiTekst = cistiTekst.substring(7, cistiTekst.length - 3).trim();
        } else if (cistiTekst.startsWith('```')) {
          cistiTekst = cistiTekst.substring(3, cistiTekst.length - 3).trim();
        }

        final Map<String, dynamic> cistiJson = jsonDecode(cistiTekst);
        setState(() {
          _aiJsonResponse = cistiJson;
          _selectedTasksChecklist = List<bool>.filled(cistiJson['tasks'].length, true);
        });
      }
    } catch (e) {
      _prikaziSnackBar('Greška pri komunikaciji sa AI: $e', Colors.redAccent);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _spasiOznaceneZadatkeUBazu() async {
    if (_aiJsonResponse == null) return;

    setState(() => _isLoading = true);
    final isDeveloper = widget.user.role == UserRole.developer;
    List<dynamic> sviZadaci = _aiJsonResponse!['tasks'];

    try {
      if (isDeveloper) {
        final trenutniSprintId = _selectedStory!['sprint_id'];

        List<Map<String, dynamic>> finalniUpis = [];
        for (int i = 0; i < sviZadaci.length; i++) {
          if (_selectedTasksChecklist[i]) {
            finalniUpis.add({
              'project_id': widget.projectId,
              'sprint_id': trenutniSprintId,
              'parent_id': _selectedStory!['id'],
              'title': sviZadaci[i].toString(),
              'description': 'Tehnički pod-zadatak generisan za priču: ${_selectedStory!['title']}.\nSavjet: ${_aiJsonResponse!['savjet']}',
              'status': 'todo',
              'assigned_to': null,
              'story_points': null,
            });
          }
        }

        if (finalniUpis.isEmpty) {
          _prikaziSnackBar('Nijedan zadatak nije označen za spasavanje.', Colors.orange.shade700);
          setState(() => _isLoading = false);
          return;
        }

        await _supabase.from('tasks').insert(finalniUpis);
        _prikaziSnackBar('Uspješno dodano na tvoj Sprint Board! 🏃‍♂️🎉', const Color(0xFF10B981));

      } else {
        StringBuffer opisBuilder = StringBuffer();
        opisBuilder.writeln("### KORISNIČKA PRIČA I KRITERIJI PRIHVATANJA");
        for (int i = 0; i < sviZadaci.length; i++) {
          if (_selectedTasksChecklist[i]) {
            opisBuilder.writeln("- ${sviZadaci[i]}");
          }
        }
        
        if (_aiJsonResponse!['savjet'] != null) {
          opisBuilder.writeln("\n### AI SAVJET I ANALIZA");
          opisBuilder.writeln(_aiJsonResponse!['savjet']);
        }

        if (!_selectedTasksChecklist.contains(true)) {
          _prikaziSnackBar('Morate označiti barem jedan kriterij da kreirate priču.', Colors.orange.shade700);
          setState(() => _isLoading = false);
          return;
        }

        final userStoryZapis = {
          'project_id': widget.projectId,
          'sprint_id': null, 
          'parent_id': null,
          'title': _aiJsonResponse!['naslov'] ?? 'Nova korisnička priča',
          'description': opisBuilder.toString(),
          'status': 'todo',
          'priority': 'Medium',
          'assigned_to': null,
          'story_points': _aiJsonResponse!['story_points'],
        };

        await _supabase.from('tasks').insert(userStoryZapis);
        _prikaziSnackBar('Uspješno dodano u Product Backlog! 📋🎉', const Color(0xFF10B981));
      }

      if (!mounted) return;
      Navigator.of(context).pop(true);

    } catch (e) {
      _prikaziSnackBar('Greška pri čuvanju u bazu: $e', Colors.redAccent);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _prikaziSnackBar(String poruka, Color boja) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(poruka, style: const TextStyle(fontWeight: FontWeight.w500)),
        backgroundColor: boja,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  Widget _buildAiResponseSection(bool isDeveloper, Color primaryColor) {
    if (_aiJsonResponse == null) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          isDeveloper ? 'PREDLOŽENI PODZADACI' : 'GENERISANI ZAHTJEV',
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF94A3B8), letterSpacing: 1.2),
        ),
        const SizedBox(height: 8),
        Card(
          elevation: 0,
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0xFFE2E8F0), width: 1),
          ),
          child: Padding(
            padding: const EdgeInsets.all(18.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        _aiJsonResponse!['naslov'] ?? 'Rezultat', 
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: Color(0xFF1E293B))
                      ),
                    ),
                    if (!isDeveloper && _aiJsonResponse!['story_points'] != null)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF59E0B).withOpacity(0.1),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '${_aiJsonResponse!['story_points']} SP', 
                          style: const TextStyle(color: Color(0xFFD97706), fontWeight: FontWeight.bold, fontSize: 13)
                        ),
                      ),
                  ],
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12.0),
                  child: Divider(color: Color(0xFFF1F5F9), thickness: 1.5),
                ),
                
                ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _aiJsonResponse!['tasks'].length,
                  itemBuilder: (context, index) {
                    return Container(
                      margin: const EdgeInsets.only(bottom: 4),
                      decoration: BoxDecoration(
                        color: _selectedTasksChecklist[index] ? primaryColor.withOpacity(0.02) : Colors.transparent,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: CheckboxListTile(
                        title: Text(
                          _aiJsonResponse!['tasks'][index],
                          style: TextStyle(
                            fontSize: 14,
                            color: const Color(0xFF334155),
                            decoration: _selectedTasksChecklist[index] ? TextDecoration.none : TextDecoration.lineThrough,
                          ),
                        ),
                        value: _selectedTasksChecklist[index],
                        activeColor: primaryColor,
                        checkboxShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                        controlAffinity: ListTileControlAffinity.leading,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                        onChanged: (bool? val) {
                          setState(() {
                            _selectedTasksChecklist[index] = val ?? false;
                          });
                        },
                      ),
                    );
                  },
                ),

                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 14.0),
                  child: Divider(color: Color(0xFFF1F5F9), thickness: 1.5),
                ),
                
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF3C7), 
                    borderRadius: BorderRadius.circular(12), 
                    border: Border.all(color: const Color(0xFFFDE68A))
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.lightbulb_rounded, color: Color(0xFFD97706), size: 22),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Arhitektonski savjet:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFF92400E))),
                            const SizedBox(height: 2),
                            Text(
                              _aiJsonResponse!['savjet'] ?? '',
                              style: const TextStyle(color: Color(0xFF92400E), fontSize: 13, height: 1.45),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        
        const SizedBox(height: 20),

        Container(
          width: double.infinity,
          height: 52,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: const LinearGradient(
              colors: [Color(0xFF10B981), Color(0xFF059669)],
            ),
            boxShadow: [
              BoxShadow(color: const Color(0xFF10B981).withOpacity(0.2), blurRadius: 10, offset: const Offset(0, 4))
            ]
          ),
          child: ElevatedButton.icon(
            onPressed: _isLoading ? null : _spasiOznaceneZadatkeUBazu,
            icon: const Icon(Icons.playlist_add_check_rounded, color: Colors.white),
            label: Text(
              isDeveloper ? 'Dodaj zadatke na moj Sprint Board' : 'Spasi priču u Backlog',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Colors.white)
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.transparent,
              shadowColor: Colors.transparent,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDeveloper = widget.user.role == UserRole.developer;
    final Color primaryColor = isDeveloper ? const Color(0xFF4F46E5) : const Color(0xFFF59E0B);

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Row(
          children: [
            const Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 20),
            const SizedBox(width: 8),
            Text(
              isDeveloper ? 'AI Tech Assistant' : 'AI Backlog Builder',
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
            ),
          ],
        ),
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: _isLoading && _userStories.isEmpty && _aiJsonResponse == null
          ? Center(
              child: CircularProgressIndicator(valueColor: AlwaysStoppedAnimation<Color>(primaryColor)),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (isDeveloper) ...[
                    const Text(
                      'Izaberi User Story sa Sprint Boarda:', 
                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: Color(0xFF475569))
                    ),
                    const SizedBox(height: 8),
                    _isStoriesLoading
                        ? Center(child: CircularProgressIndicator(valueColor: AlwaysStoppedAnimation<Color>(primaryColor)))
                        : Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              border: Border.all(color: const Color(0xFFE2E8F0), width: 1.5),
                              borderRadius: BorderRadius.circular(14),
                              boxShadow: [
                                BoxShadow(color: Colors.black.withOpacity(0.01), blurRadius: 8, offset: const Offset(0, 4))
                              ]
                            ),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<Map<String, dynamic>>(
                                value: _selectedStory,
                                isExpanded: true,
                                icon: const Icon(Icons.keyboard_arrow_down_rounded, color: Color(0xFF64748B)),
                                hint: const Text('Izaberi priču aktivnog sprinta', style: TextStyle(color: Color(0xFF94A3B8), fontSize: 14)),
                                items: _userStories.map((story) {
                                  return DropdownMenuItem<Map<String, dynamic>>(
                                    value: story as Map<String, dynamic>,
                                    child: Text(
                                      story['title'] ?? 'Bez naslova',
                                      style: const TextStyle(fontSize: 15, color: Color(0xFF1E293B), fontWeight: FontWeight.w500),
                                    ),
                                  );
                                }).toList(),
                                onChanged: (value) => setState(() => _selectedStory = value),
                              ),
                            ),
                          ),
                  ] else ...[
                    const Text(
                      'Opišite vašu ideju/zahtjev za novu funkciju:', 
                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: Color(0xFF475569))
                    ),
                    const SizedBox(height: 8),
                    Container(
                      decoration: BoxDecoration(
                        boxShadow: [
                          BoxShadow(color: Colors.black.withOpacity(0.01), blurRadius: 8, offset: const Offset(0, 4))
                        ]
                      ),
                      child: TextField(
                        controller: _promptController,
                        maxLines: 4,
                        style: const TextStyle(fontSize: 15, color: Color(0xFF1E293B)),
                        decoration: InputDecoration(
                          hintText: 'Npr. Omogući kupcima plaćanje karticom preko Stripe-a i slanje računa na email.',
                          hintStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 14),
                          filled: true,
                          fillColor: Colors.white,
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: const BorderSide(color: Color(0xFFE2E8F0), width: 1.5),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide(color: primaryColor, width: 1.5),
                          ),
                        ),
                      ),
                    ),
                  ],

                  const SizedBox(height: 20),

                  Container(
                    width: double.infinity,
                    height: 52,
                    decoration: BoxDecoration(
                      color: primaryColor,
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [
                        BoxShadow(color: primaryColor.withOpacity(0.25), blurRadius: 12, offset: const Offset(0, 6)),
                      ],
                    ),
                    child: ElevatedButton.icon(
                      onPressed: _isLoading ? null : _generisiAiSadrzaj,
                      icon: _isLoading 
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                          : const Icon(Icons.bolt_rounded, color: Colors.white, size: 20),
                      label: Text(
                        _isLoading ? 'Generišem strukturu...' : 'Generiši uz pomoć AI', 
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Colors.white)
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        shadowColor: Colors.transparent,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),
                  _buildAiResponseSection(isDeveloper, primaryColor),
                ],
              ),
            ),
    );
  }
}
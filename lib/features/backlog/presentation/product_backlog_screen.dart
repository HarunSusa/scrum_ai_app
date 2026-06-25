import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:scrum_ai_app/features/auth/data/user_model.dart';
import 'package:scrum_ai_app/features/sprint_board/data/sprint_model.dart';

class ProductBacklogScreen extends StatefulWidget {
  final UserModel user;
  final String projectId;

  const ProductBacklogScreen({
    super.key,
    required this.user,
    required this.projectId,
  });

  @override
  State<ProductBacklogScreen> createState() => _ProductBacklogScreenState();
}

class _ProductBacklogScreenState extends State<ProductBacklogScreen> {
  final _supabase = Supabase.instance.client;
  bool _isLoading = true;
  List<Map<String, dynamic>> _backlogTasks = [];
  List<SprintModel> _sprints = [];

  @override
  void initState() {
    super.initState();
    _ucitajPodatke();
  }

  Future<void> _ucitajPodatke() async {
    if (!mounted) return;
    setState(() => _isLoading = true);

    await Future.wait([
      _ucitajBacklog(),
      _ucitajSprinteve(),
    ]);

    if (mounted) setState(() => _isLoading = false);
  }

  // 1. DOVLAČENJE ZADATAKA IZ BACKLOGA
  Future<void> _ucitajBacklog() async {
    try {
      final response = await _supabase
          .from('tasks')
          .select()
          .eq('project_id', widget.projectId)
          .filter('sprint_id', 'is', null)
          .order('created_at', ascending: false);

      if (mounted) {
        setState(() {
          _backlogTasks = List<Map<String, dynamic>>.from(response);
        });
      }
    } catch (e) {
      _prikaziPoruku('Greška pri učitavanju backloga: $e', Colors.red);
    }
  }

  // 2. DOVLAČENJE SPRINT-EVA (Uključeni i 'planned' i 'active' ako zatreba)
  Future<void> _ucitajSprinteve() async {
    try {
      final response = await _supabase
          .from('sprints')
          .select()
          .eq('project_id', widget.projectId)
          .eq('status', 'planned');

      if (mounted) {
        setState(() {
          _sprints = (response as List<dynamic>)
              .map((sprintMap) => SprintModel.fromMap(sprintMap as Map<String, dynamic>))
              .toList();
        });
      }
    } catch (e) {
      _prikaziPoruku('Greška pri učitavanju sprinteva: $e', Colors.red);
    }
  }

  // 3. PREBACIVANJE TASK-A U SPRINT
  Future<void> _dodijeliSprintTasku(String taskId, String sprintId) async {
    try {
      await _supabase
          .from('tasks')
          .update({'sprint_id': sprintId})
          .eq('id', taskId);

      _prikaziPoruku('Zadatak uspješno planiran za naredni sprint! 📅', Colors.green);
      _ucitajBacklog();
    } catch (e) {
      _prikaziPoruku('Greška pri prebacivanju u sprint: $e', Colors.red);
    }
  }

  // 4. KREIRANJE NOVOG TASK-A U BACKLOGU (Isključivo User Stories)
  Future<void> _dodajUBacklog(String naslov, String opis, String prioritet) async {
    try {
      await _supabase.from('tasks').insert({
        'title': naslov,
        'description': opis,
        'priority': prioritet,
        'project_id': widget.projectId,
        'status': 'todo',
        'sprint_id': null,
        'parent_id': null,
      });

      _prikaziPoruku('Korisnička priča uspješno dodana u Backlog! 📋', Colors.green);
      _ucitajBacklog();
    } catch (e) {
      _prikaziPoruku('Greška pri dodavanju: $e', Colors.red);
    }
  }

  // 5. KREIRANJE NOVOG SPRINTA U BAZI (Sada prihvata i datume)
  Future<void> _kreirajNoviSprint(String nazivSprinta, DateTimeRange? datumi) async {
    try {
      await _supabase.from('sprints').insert({
        'name': nazivSprinta,
        'project_id': widget.projectId,
        'status': 'planned',
        'start_date': datumi?.start.toIso8601String(),
        'end_date': datumi?.end.toIso8601String(),
      });

      _prikaziPoruku('Sprint "$nazivSprinta" uspješno kreiran! ⏳', Colors.green);
      _ucitajSprinteve();
    } catch (e) {
      _prikaziPoruku('Greška pri kreiranju sprinta: $e', Colors.red);
    }
  }

  // 6. BRISANJE TASK-A IZ BACKLOGA
  Future<void> _obrisiIzBackloga(String taskId) async {
    try {
      await _supabase.from('tasks').delete().eq('id', taskId);
      _prikaziPoruku('Zadatak uklonjen iz backloga. 🗑️', Colors.orange);
      _ucitajBacklog();
    } catch (e) {
      _prikaziPoruku('Greška pri brisanju: $e', Colors.red);
    }
  }

  void _prikaziPoruku(String poruka, Color boja) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(poruka), backgroundColor: boja),
    );
  }

  // POBOLJŠANA FORMA ZA KREIRANJE SPRINTA SA DATE RANGE PICKER-OM
  void _prikaziFormuZaSprint() {
    final sprintController = TextEditingController();
    DateTimeRange? privremeniDatumi;

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Novi Sprint ⏳'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: sprintController,
                      decoration: InputDecoration(
                        labelText: 'Naziv sprinta',
                        hintText: 'npr. Sprint 2, Iteracija Plaćanja...',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Card(
                      elevation: 0,
                      color: Colors.indigo.shade50,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(color: Colors.indigo.shade100),
                      ),
                      child: ListTile(
                        leading: const Icon(Icons.date_range, color: Colors.indigo),
                        title: const Text(
                          'Trajanje sprinta',
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.indigo),
                        ),
                        subtitle: Text(
                          privremeniDatumi == null
                              ? 'Klikni za odabir datuma'
                              : '${privremeniDatumi!.start.day}.${privremeniDatumi!.start.month} - ${privremeniDatumi!.end.day}.${privremeniDatumi!.end.month}.${privremeniDatumi!.end.year}.',
                          style: const TextStyle(fontSize: 13),
                        ),
                        onTap: () async {
                          final DateTimeRange? picked = await showDateRangePicker(
                            context: context,
                            firstDate: DateTime.now().subtract(const Duration(days: 30)),
                            lastDate: DateTime.now().add(const Duration(days: 100)),
                            initialDateRange: privremeniDatumi ?? DateTimeRange(
                              start: DateTime.now(),
                              end: DateTime.now().add(const Duration(days: 14)),
                            ),
                          );
                          if (picked != null) {
                            setDialogState(() {
                              privremeniDatumi = picked;
                            });
                          }
                        },
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    sprintController.dispose();
                    Navigator.pop(context);
                  },
                  child: const Text('Otkaži'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.indigo),
                  onPressed: () {
                    final naziv = sprintController.text.trim();
                    if (naziv.isEmpty) {
                      _prikaziPoruku('Naziv sprinta ne može biti prazan!', Colors.red);
                      return;
                    }
                    if (privremeniDatumi == null) {
                      _prikaziPoruku('Morate odabrati trajanje sprinta!', Colors.red);
                      return;
                    }
                    sprintController.dispose();
                    Navigator.pop(context);
                    _kreirajNoviSprint(naziv, privremeniDatumi);
                  },
                  child: const Text('Kreiraj plan', style: TextStyle(color: Colors.white)),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _prikaziFormuZadatka() {
    final naslovController = TextEditingController();
    final opisController = TextEditingController();
    String odabraniPrioritet = 'Medium';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.only(topLeft: Radius.circular(20), topRight: Radius.circular(20)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom + 20,
                top: 20,
                left: 16,
                right: 16,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Nova Korisnička Priča (User Story) 📑',
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.indigo),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: naslovController,
                      decoration: InputDecoration(
                        labelText: 'Kao [korisnik], želim [funkcionalnost]...',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: opisController,
                      maxLines: 4,
                      decoration: InputDecoration(
                        labelText: 'Kriterijumi prihvatanja (Acceptance Criteria)',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      value: odabraniPrioritet,
                      decoration: InputDecoration(
                        labelText: 'Poslovni prioritet',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      items: ['Low', 'Medium', 'High', 'Critical'].map((String value) {
                        return DropdownMenuItem<String>(
                          value: value,
                          child: Text(value),
                        );
                      }).toList(),
                      onChanged: (novo) {
                        if (novo != null) {
                          setModalState(() => odabraniPrioritet = novo);
                        }
                      },
                    ),
                    const SizedBox(height: 24),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size.fromHeight(50),
                        backgroundColor: Colors.indigo,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () {
                        final naslov = naslovController.text.trim();
                        final opis = opisController.text.trim();

                        if (naslov.isEmpty) {
                          _prikaziPoruku('Naslov ne može biti prazan!', Colors.red);
                          return;
                        }

                        naslovController.dispose();
                        opisController.dispose();
                        Navigator.pop(context);
                        _dodajUBacklog(naslov, opis, odabraniPrioritet);
                      },
                      child: const Text(
                        'Dodaj u Product Backlog',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    ).then((_) {
      naslovController.dispose();
      opisController.dispose();
    });
  }

  void _prikaziDijalogZaPotvrduBrisanja(String taskId, String naslov) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Ukloni iz Backloga? 🗑️'),
        content: Text('Da li ste sigurni da želite trajno obrisati priču "$naslov"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Otkaži'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _obrisiIzBackloga(taskId);
            },
            child: const Text('Obriši', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  // POMOĆNA METODA: Vraća boje i stilove na osnovu prioriteta
  Map<String, dynamic> _getPriorityStyles(String? priority) {
    switch (priority) {
      case 'Critical':
        return {
          'bg': const Color(0xFFFEF2F2), // Blaga crvena
          'text': const Color(0xFF991B1B),
          'border': const Color(0xFFFCA5A5),
          'indicator': Colors.red.shade700,
        };
      case 'High':
        return {
          'bg': const Color(0xFFFFF7ED), // Blaga narandžasta
          'text': const Color(0xFF9A3412),
          'border': const Color(0xFFFED7AA),
          'indicator': Colors.orange.shade700,
        };
      case 'Low':
        return {
          'bg': const Color(0xFFF0FDF4), // Blaga zelena
          'text': const Color(0xFF166534),
          'border': const Color(0xFFBBF7D0),
          'indicator': Colors.green.shade600,
        };
      case 'Medium':
      default:
        return {
          'bg': const Color(0xFFF0F9FF), // Blaga plava
          'text': const Color(0xFF075985),
          'border': const Color(0xFFBAE6FD),
          'indicator': Colors.blue.shade600,
        };
    }
  }

  // POTPUNO MODERNIZOVANA KARTICA USER STORY-JA
  Widget _buildTaskCard(Map<String, dynamic> task, bool jelProductOwner) {
    final String taskId = task['id'].toString();
    final naslovZadatka = task['title'] ?? 'Bez naslova';
    final pStyles = _getPriorityStyles(task['priority']);

    return Container(
      key: ValueKey(taskId),
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
        border: Border.all(color: const Color(0xFFE2E8F0)), // Fini Slate border
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. LIJEVA INDIKATOR TRAKA (Daje premium Agile izgled na osnovu prioriteta)
              Container(
                width: 6,
                color: pStyles['indicator'],
              ),
              
              // 2. GLAVNI SADRŽAJ KARTICE
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // GORNJI RED: Tag prioriteta i akcija brisanja
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          // Prioritet Tag
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: pStyles['bg'],
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: pStyles['border']),
                            ),
                            child: Text(
                              (task['priority'] ?? 'Medium').toUpperCase(),
                              style: TextStyle(
                                color: pStyles['text'],
                                fontWeight: FontWeight.bold,
                                fontSize: 10,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                          // Dugme za brisanje (Samo za Product Ownera)
                          if (jelProductOwner)
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                              icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 20),
                              onPressed: () => _prikaziDijalogZaPotvrduBrisanja(taskId, naslovZadatka),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      
                      // NASLOV USER STORY-JA
                      Text(
                        naslovZadatka,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1E293B), // Slate-800
                          height: 1.3,
                        ),
                      ),
                      const SizedBox(height: 6),
                      
                      // OPIS / KRITERIJUMI PRIHVATANJA
                      Text(
                        task['description'] ?? 'Nema definisanih kriterijuma prihvatanja.',
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.grey.shade600,
                          fontSize: 13,
                          height: 1.4,
                        ),
                      ),
                      
                      const SizedBox(height: 14),
                      const Divider(height: 1, color: Color(0xFFF1F5F9)),
                      const SizedBox(height: 10),
                      
                      // DONJI RED: Planiranje sprinta ili status
                      if (jelProductOwner && _sprints.isNotEmpty)
                        Row(
                          children: [
                            const Icon(Icons.calendar_today_rounded, size: 14, color: Colors.indigo),
                            const SizedBox(width: 8),
                            const Text(
                              'Planiraj za:',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF64748B)),
                            ),
                            const SizedBox(width: 10),
                            // Modernizovani, čišći Dropdown unutar laganog kontejnera
                            Expanded(
                              child: Container(
                                height: 32,
                                padding: const EdgeInsets.symmetric(horizontal: 10),
                                decoration: BoxDecoration(
                                  color: Colors.grey.shade50,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: Colors.grey.shade200),
                                ),
                                child: // Pronađi ovaj dio unutar _buildTaskCard metode i zamijeni ga:
DropdownButtonHideUnderline(
  child: DropdownButton<String>(
    value: null,
    isExpanded: true,
    icon: const Icon(Icons.arrow_drop_down_rounded, color: Colors.indigo),
    // 1. OSIGURAVAMO BIJELU POZADINU MENIJA KADA SE OTRE
    dropdownColor: Colors.white, 
    hint: const Text(
      'Izaberi sprint',
      style: TextStyle(
        fontSize: 12, 
        color: Colors.indigo, 
        fontWeight: FontWeight.bold
      ),
    ),
    // 2. OSIGURAVAMO DA TEKST UNUTAR MENIJA BUDE TAMNO SIVI/CRNI NA BIJELOJ POZADINI
    style: const TextStyle(
      fontSize: 13, 
      color: Color(0xFF1E293B), // Slate-800 boja teksta za maksimalnu čitljivost
      fontWeight: FontWeight.w500,
    ),
    items: _sprints.map((SprintModel sprint) {
      return DropdownMenuItem<String>(
        value: sprint.id,
        // Dodatno osiguravamo stil za svaku pojedinačnu stavku radi konzistentnosti
        child: Text(
          sprint.name,
          style: const TextStyle(color: Color(0xFF1E293B)), 
        ),
      );
    }).toList(),
    onChanged: (izabraniSprintId) {
      if (izabraniSprintId != null) {
        _dodijeliSprintTasku(taskId, izabraniSprintId);
      }
    },
  ),
),
                            ),
                            ),
                          ],
                        )
                      else if (jelProductOwner && _sprints.isEmpty)
                        Row(
                          children: [
                            Icon(Icons.lightbulb_outline_rounded, size: 14, color: Colors.amber.shade700),
                            const SizedBox(width: 6),
                            const Expanded(
                              child: Text(
                                'Kreirajte naredni sprint da planirate ovu priču.',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.orange,
                                  fontStyle: FontStyle.italic,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        )
                      else
                        Row(
                          children: const [
                            Icon(Icons.lock_clock_rounded, size: 14, color: Colors.blueGrey),
                            const SizedBox(width: 6),
                            Text(
                              'Čeka na Sprint Planning od strane PO.',
                              style: TextStyle(fontSize: 11, color: Colors.blueGrey, fontStyle: FontStyle.italic),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final jelProductOwner = widget.user.role == UserRole.productOwner;

    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        title: const Text('Product Backlog 🎯'),
        actions: [
          if (jelProductOwner)
            IconButton(
              icon: const Icon(Icons.playlist_add, color: Colors.indigo, size: 28),
              onPressed: _prikaziFormuZaSprint,
              tooltip: 'Kreiraj novi planirani sprint',
            ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _ucitajPodatke,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _backlogTasks.isEmpty
              ? _buildEmptyState()
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: _backlogTasks.length,
                  itemBuilder: (context, index) {
                    final task = _backlogTasks[index];
                    return _buildTaskCard(task, jelProductOwner);
                  },
                ),
      floatingActionButton: jelProductOwner
          ? FloatingActionButton(
              backgroundColor: Colors.indigo,
              foregroundColor: Colors.white,
              onPressed: _prikaziFormuZadatka,
              tooltip: 'Dodaj novu korisničku priču',
              child: const Icon(Icons.add, size: 28),
            )
          : null,
    );
  }

  Widget _buildEmptyState() {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(20.0),
        child: Text(
          'Product Backlog je prazan. Dodajte prve korisničke priče (User Stories).',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.grey, fontSize: 16),
        ),
      ),
    );
  }
}
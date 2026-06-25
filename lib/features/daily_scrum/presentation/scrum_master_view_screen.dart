import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ScrumMasterViewScreen extends StatefulWidget {
  final String projectId;

  const ScrumMasterViewScreen({super.key, required this.projectId});

  @override
  State<ScrumMasterViewScreen> createState() => _ScrumMasterViewScreenState();
}

class _ScrumMasterViewScreenState extends State<ScrumMasterViewScreen> {
  final _supabase = Supabase.instance.client;
  late Future<List<Map<String, dynamic>>> _notesFuture;

  @override
  void initState() {
    super.initState();
    _ucitajBiljeske();
  }

  void _ucitajBiljeske() {
    final cleanProjectId = widget.projectId.trim();
    setState(() {
      _notesFuture = _supabase
          .from('daily_scrum_notes')
          .select('*')
          .eq('project_id', cleanProjectId)
          .order('created_at', ascending: false)
          .then((value) => List<Map<String, dynamic>>.from(value));
    });
  }

  // Funkcija za brisanje bilješke
  Future<void> _obrisiBiljesku(String noteId) async {
    // Prikazujemo dijalog za potvrdu brisanja
    bool potvrda = await showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Brisanje bilješke'),
            content: const Text('Da li ste sigurni da želite obrisati ovu Daily Scrum bilješku?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Otkaži', style: TextStyle(color: Color(0xFF64748B))),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Obriši', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ) ??
        false;

    if (!potvrda) return;

    try {
      await _supabase.from('daily_scrum_notes').delete().eq('id', noteId);
      
      // Ako je uspješno obrisano, prikaži poruku i osvježi ekran
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Bilješka uspješno obrisana.'), backgroundColor: Colors.green),
        );
        _ucitajBiljeske(); // Ponovo učitava listu
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Greška pri brisanju: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cleanProjectId = widget.projectId.trim();

    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9), // Malo tamnija siva pozadina za bolji kontrast sa bijelim karticama
      appBar: AppBar(
        title: const Text('Pregled Daily Scrum Bilješki', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF0F172A),
        elevation: 1, // Blaga sjenka za ljepši izgled
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _ucitajBiljeske,
          ),
        ],
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _notesFuture,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Text(
                  'Greška pri učitavanju:\n${snapshot.error}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.red, fontSize: 13),
                ),
              ),
            );
          }
          
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: Color(0xFF6366F1)));
          }

          final notes = snapshot.data ?? [];

          if (notes.isEmpty) {
            return RefreshIndicator(
              onRefresh: () async => _ucitajBiljeske(),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  SizedBox(height: MediaQuery.of(context).size.height * 0.25),
                  Center(
                    child: Column(
                      children: [
                        const Icon(Icons.inbox_rounded, size: 48, color: Color(0xFF94A3B8)),
                        const SizedBox(height: 12),
                        const Text(
                          'Nema predanih bilješki za ovaj projekat.',
                          style: TextStyle(color: Color(0xFF64748B), fontWeight: FontWeight.w500),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Project ID: $cleanProjectId',
                          style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 11, fontStyle: FontStyle.italic),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: () async => _ucitajBiljeske(),
            color: const Color(0xFF6366F1),
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: notes.length,
              physics: const AlwaysScrollableScrollPhysics(),
              itemBuilder: (context, index) {
                final note = notes[index];
                
                final String noteId = note['id']?.toString() ?? '';
                final String developerName = note['developer_name'] ?? 'Developer';
                final String yesterdayComment = note['yesterday_comment'] ?? '';
                final String todayComment = note['today_comment'] ?? '';
                final String impediments = note['impediments'] ?? '';

                // POPRAVLJENO FORMATIRANJE VREMENA (Pretvaranje UTC iz baze u lokalno vrijeme)
                // SIGURNA VARIJANTA: Izvlačenje tačnog vremena direktno iz tekstualnog zapisa
String vrijemePredaje = '---';
try {
  if (note['created_at'] != null) {
    String dateStr = note['created_at'].toString(); // npr. "2026-06-19T18:03:25..."
    
    if (dateStr.contains('T')) {
      // Razdvajamo datum i vrijeme na slovu 'T'
      String vrijemeDio = dateStr.split('T')[1]; // Dobijamo "18:03:25..."
      // Uzimamo prva 5 karaktera (sati i minuti)
      vrijemePredaje = vrijemeDio.substring(0, 5); // Dobijamo tačno "18:03"
    } else {
      // Ako nema slova 'T', probajmo standardno parsiranje kao fallback
      final parsedDate = DateTime.parse(dateStr);
      vrijemePredaje = '${parsedDate.hour.toString().padLeft(2, '0')}:${parsedDate.minute.toString().padLeft(2, '0')}';
    }
  }
} catch (e) {
  print("Greška pri čitanju vremena: $e");
  if (note['created_at'] != null && note['created_at'].toString().length >= 16) {
    vrijemePredaje = note['created_at'].toString().substring(11, 16);
  }
}

                return Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.04),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Zaglavlje: Korisnik + Ikona za brisanje
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                const CircleAvatar(
                                  backgroundColor: Color(0xFFEEF2FF),
                                  child: Icon(Icons.person, color: Color(0xFF6366F1)),
                                ),
                                const SizedBox(width: 12),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      developerName, 
                                      style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF0F172A), fontSize: 15),
                                    ),
                                    Text(
                                      'Predano u: $vrijemePredaje h',
                                      style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            // DUGME ZA BRISANJE
                            if (noteId.isNotEmpty)
                              IconButton(
                                icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFEF4444)),
                                tooltip: 'Obriši bilješku',
                                onPressed: () => _obrisiBiljesku(noteId),
                              ),
                          ],
                        ),
                        const Divider(height: 24, thickness: 1, color: Color(0xFFE2E8F0)),

                        // 1. JUČE
                        _buildSectionTitle('Urađeno juče:', Icons.check_circle_rounded, const Color(0xFF10B981)),
                        _buildCommentBubble(yesterdayComment, const Color(0xFF10B981)),
                        
                        const SizedBox(height: 14),

                        // 2. DANAS
                        _buildSectionTitle('Plan za danas:', Icons.bolt_rounded, const Color(0xFF3B82F6)),
                        _buildCommentBubble(todayComment, const Color(0xFF3B82F6)),
                        
                        // 3. BLOKADE (Prikazuju se samo ako ih ima)
                        if (impediments.trim().isNotEmpty) ...[
                          const SizedBox(height: 14),
                          _buildSectionTitle('Blokade / Problemi:', Icons.error_outline_rounded, const Color(0xFFEF4444)),
                          Container(
                            width: double.infinity,
                            margin: const EdgeInsets.only(top: 6),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEE2E2), 
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: const Color(0xFFFCA5A5).withOpacity(0.5)),
                            ),
                            child: Text(
                              impediments, 
                              style: const TextStyle(color: Color(0xFF991B1B), fontSize: 13, fontWeight: FontWeight.w600, height: 1.4),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }

  Widget _buildSectionTitle(String title, IconData icon, Color color) {
    return Row(
      children: [
        Icon(icon, color: color, size: 18),
        const SizedBox(width: 6),
        Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5, color: Color(0xFF1E293B))),
      ],
    );
  }

  Widget _buildCommentBubble(String comment, Color baseColor) {
    final poljePrazno = comment.trim().isEmpty;
    
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: poljePrazno ? const Color(0xFFF8FAFC) : baseColor.withOpacity(0.06), 
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: poljePrazno ? const Color(0xFFE2E8F0) : baseColor.withOpacity(0.15)),
      ),
      child: Text(
        poljePrazno ? 'Nema unosa.' : comment, 
        style: TextStyle(
          fontSize: 13.5, 
          color: poljePrazno ? const Color(0xFF94A3B8) : const Color(0xFF334155), 
          fontStyle: poljePrazno ? FontStyle.italic : FontStyle.normal,
          fontWeight: FontWeight.w500,
          height: 1.4,
        ),
      ),
    );
  }
}
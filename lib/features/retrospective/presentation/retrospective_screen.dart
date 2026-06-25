import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class RetrospectiveScreen extends StatefulWidget {
  final String projectId;
  final String currentUserName; // Ime trenutnog korisnika koji unosi biljesku

  const RetrospectiveScreen({
    super.key, 
    required this.projectId, 
    required this.currentUserName,
  });

  @override
  State<RetrospectiveScreen> createState() => _RetrospectiveScreenState();
}

class _RetrospectiveScreenState extends State<RetrospectiveScreen> with SingleTickerProviderStateMixin {
  final _supabase = Supabase.instance.client;
  final _commentController = TextEditingController();
  late TabController _tabController;
  
  List<Map<String, dynamic>> _allNotes = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _ucitajRetrospektivu();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _commentController.dispose();
    super.dispose();
  }

  // Ucitavanje svih stavki za retrospektivu
  Future<void> _ucitajRetrospektivu() async {
    try {
      setState(() => _isLoading = true);
      final cleanProjectId = widget.projectId.trim();
      
      final data = await _supabase
          .from('retrospective_notes')
          .select('*')
          .eq('project_id', cleanProjectId)
          .order('votes', ascending: false); // Prvo prikazujemo one sa najvise glasova

      setState(() {
        _allNotes = List<Map<String, dynamic>>.from(data);
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      _prikaziSnackBar('Greška pri učitavanju: $e', Colors.red);
    }
  }

  // Dodavanje nove stavke u retro
  Future<void> _dodajStavku(String category) async {
    if (_commentController.text.trim().isEmpty) return;

    try {
      await _supabase.from('retrospective_notes').insert({
        'project_id': widget.projectId.trim(),
        'category': category,
        'comment': _commentController.text.trim(),
        'author_name': widget.currentUserName,
        'votes': 0,
      });

      _commentController.clear();
      if (mounted) Navigator.pop(context); // Zatvori dijaloski prozor
      _ucitajRetrospektivu(); // Osvjezi podatke
      _prikaziSnackBar('Stavka uspješno dodana!', Colors.green);
    } catch (e) {
      _prikaziSnackBar('Greška pri dodavanju: $e', Colors.red);
    }
  }

  // Glasanje za odredjenu stavku (Upvote)
  Future<void> _glasanjeZaStavku(String noteId, int trenutniGlasovi) async {
    try {
      await _supabase
          .from('retrospective_notes')
          .update({'votes': trenutniGlasovi + 1})
          .eq('id', noteId);
      
      _ucitajRetrospektivu(); // Osvjezi listu da se azuriraju brojacii
    } catch (e) {
      _prikaziSnackBar('Greška pri glasanju: $e', Colors.red);
    }
  }

  // Brisanje stavke iz retrospektive
  Future<void> _obrisiStavku(String noteId) async {
    // Dijalog za potvrdu brisanja
    final potvrdjeno = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Brisanje stavke'),
        content: const Text('Da li ste sigurni da želite obrisati ovu stavku iz retrospektive?'),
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
    );

    if (potvrdjeno != true) return;

    try {
      await _supabase
          .from('retrospective_notes')
          .delete()
          .eq('id', noteId);

      _ucitajRetrospektivu();
      _prikaziSnackBar('Stavka uspješno obrisana.', Colors.blueGrey);
    } catch (e) {
      _prikaziSnackBar('Greška pri brisanju: $e', Colors.red);
    }
  }

  // Prikaz dijaloga za unos nove stavke
  void _prikaziUnosDijalog(String kategorija) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom + 20,
          top: 20,
          left: 20,
          right: 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Dodaj u sekciju: ${kategorija.toUpperCase()}',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF0F172A)),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _commentController,
              maxLines: 3,
              decoration: InputDecoration(
                hintText: 'Unesite vaše mišljenje, prijedlog ili problem...',
                hintStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 14),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFF6366F1), width: 2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: () => _dodajStavku(kategorija),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF6366F1),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text('Spasi stavku', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _prikaziSnackBar(String poruka, Color boja) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(poruka), backgroundColor: boja, duration: const Duration(seconds: 2)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text('Sprint Retrospective', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF0F172A),
        elevation: 1,
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _ucitajRetrospektivu,
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: const Color(0xFF6366F1),
          unselectedLabelColor: const Color(0xFF64748B),
          indicatorColor: const Color(0xFF6366F1),
          indicatorWeight: 3,
          tabs: const [
            Tab(text: 'START', icon: Icon(Icons.play_arrow_rounded, size: 20)),
            Tab(text: 'STOP', icon: Icon(Icons.stop_rounded, size: 20)),
            Tab(text: 'CONTINUE', icon: Icon(Icons.loop_rounded, size: 20)),
          ],
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF6366F1)))
          : TabBarView(
              controller: _tabController,
              children: [
                _buildTabContent('start', const Color(0xFF10B981)),   // Zelena za stvari koje pocinjemo
                _buildTabContent('stop', const Color(0xFFEF4444)),    // Crvena za stvari koje prekidamo
                _buildTabContent('continue', const Color(0xFF3B82F6)),// Plava za stvari koje nastavljamo
              ],
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          String trenutnaKategorija = 'start';
          if (_tabController.index == 1) trenutnaKategorija = 'stop';
          if (_tabController.index == 2) trenutnaKategorija = 'continue';
          _prikaziUnosDijalog(trenutnaKategorija);
        },
        backgroundColor: const Color(0xFF6366F1),
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text('Dodaj stavku', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      ),
    );
  }

  Widget _buildTabContent(String kategorija, Color bojaKategorije) {
    final filtriraneNotes = _allNotes.where((n) => n['category'] == kategorija).toList();

    if (filtriraneNotes.isEmpty) {
      return RefreshIndicator(
        onRefresh: _ucitajRetrospektivu,
        child: ListView(
          children: [
            SizedBox(height: MediaQuery.of(context).size.height * 0.2),
            Center(
              child: Column(
                children: [
                  Icon(Icons.sticky_note_2_outlined, size: 54, color: bojaKategorije.withOpacity(0.4)),
                  const SizedBox(height: 12),
                  const Text(
                    'Nema unosa u ovoj koloni.',
                    style: TextStyle(color: Color(0xFF64748B), fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(height: 4),
                  const Text('Budi prvi i dodaj svoje mišljenje!', style: TextStyle(color: Color(0xFF94A3B8), fontSize: 13)),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _ucitajRetrospektivu,
      color: const Color(0xFF6366F1),
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: filtriraneNotes.length,
        itemBuilder: (context, index) {
          final note = filtriraneNotes[index];
          final String id = note['id']?.toString() ?? '';
          final String autor = note['author_name'] ?? 'Anonimno';
          final String komentar = note['comment'] ?? '';
          final int glasovi = note['votes'] ?? 0;

          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border(left: BorderSide(color: bojaKategorije, width: 5)),
              boxShadow: [
                BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 8, offset: const Offset(0, 2)),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Brojač glasova (Upvote sekcija sa lijeve strane radi bolje preglednosti)
                  InkWell(
                    onTap: () => _glasanjeZaStavku(id, glasovi),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: glasovi > 0 ? bojaKategorije.withOpacity(0.1) : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.keyboard_arrow_up_rounded, 
                            color: glasovi > 0 ? bojaKategorije : const Color(0xFF64748B),
                            size: 22,
                          ),
                          Text(
                            '$glasovi',
                            style: TextStyle(
                              fontSize: 12, 
                              fontWeight: FontWeight.bold, 
                              color: glasovi > 0 ? bojaKategorije : const Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  
                  // Tekst i autor komentara
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          komentar,
                          style: const TextStyle(fontSize: 14.5, color: Color(0xFF334155), height: 1.4, fontWeight: FontWeight.w500),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            const Icon(Icons.person_outline_rounded, size: 13, color: Color(0xFF94A3B8)),
                            const SizedBox(width: 4),
                            Text(
                              autor,
                              style: const TextStyle(fontSize: 11.5, color: Color(0xFF94A3B8), fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  
                  // Akcije (Brisanje skriveno iza tri tackice)
                  PopupMenuButton<String>(
                    onSelected: (vrijednost) {
                      if (vrijednost == 'obrisi') {
                        _obrisiStavku(id);
                      }
                    },
                    icon: const Icon(Icons.more_vert_rounded, color: Color(0xFF94A3B8)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    itemBuilder: (context) => [
                      const PopupMenuItem(
                        value: 'obrisi',
                        child: Row(
                          children: [
                            Icon(Icons.delete_outline_rounded, color: Colors.red, size: 20),
                            SizedBox(width: 8),
                            Text('Obriši', style: TextStyle(color: Colors.red)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
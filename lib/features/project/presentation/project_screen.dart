import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:scrum_ai_app/features/auth/data/user_model.dart';
import 'package:scrum_ai_app/features/dashboard/presentation/dashboard_screen.dart'; // Uvezen DashboardScreen

class ProjectScreen extends StatefulWidget {
  final UserModel user;

  const ProjectScreen({super.key, required this.user});

  @override
  State<ProjectScreen> createState() => _ProjectScreenState();
}

class _ProjectScreenState extends State<ProjectScreen> {
  final _supabase = Supabase.instance.client;
  bool _isLoading = true;
  List<dynamic> _projects = [];

  @override
  void initState() {
    super.initState();
    _ucitajProjekte();
  }

  // 1. UČITAVANJE PROJEKATA IZ BAZE
  Future<void> _ucitajProjekte() async {
    setState(() => _isLoading = true);
    try {
      final response = await _supabase
          .from('projects')
          .select()
          .order('created_at', ascending: false);

      setState(() {
        _projects = response as List<dynamic>;
      });
    } catch (e) {
      _prikaziPoruku('Greška pri učitavanju projekata: $e', Colors.red);
    } finally {
      setState(() => _isLoading = false);
    }
  }

  // 2. KREIRANJE NOVOG PROJEKTA (Samo za PO)
  Future<void> _kreirajProjekat(String naziv, String opis) async {
    try {
      final currentUser = _supabase.auth.currentUser;
      if (currentUser == null) return;

      await _supabase.from('projects').insert({
        'name': naziv,
        'description': opis,
        'user_id': currentUser.id,
      });

      _prikaziPoruku('Projekat uspješno kreiran! 🚀', Colors.green);
      _ucitajProjekte();
    } catch (e) {
      _prikaziPoruku('Greška pri kreiranju projekta: $e', Colors.red);
    }
  }

  // 3. UREĐIVANJE POSTOJEĆEG PROJEKTA (Samo za PO)
  Future<void> _azurirajProjekat(String id, String noviNaziv, String noviOpis) async {
    try {
      await _supabase.from('projects').update({
        'name': noviNaziv,
        'description': noviOpis,
      }).eq('id', id);

      _prikaziPoruku('Projekat uspješno izmijenjen! ✏️', Colors.green);
      _ucitajProjekte();
    } catch (e) {
      _prikaziPoruku('Greška pri izmjeni projekta: $e', Colors.red);
    }
  }

  // 4. BRISANJE PROJEKTA (Samo za PO)
  Future<void> _obrisiProjekat(String id) async {
    try {
      await _supabase.from('projects').delete().eq('id', id);
      _prikaziPoruku('Projekat je uspješno obrisan! 🗑️', Colors.orange);
      _ucitajProjekte();
    } catch (e) {
      _prikaziPoruku('Greška pri brisanju: $e', Colors.red);
    }
  }

  void _prikaziPoruku(String poruka, Color boja) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(poruka), backgroundColor: boja),
      );
    }
  }

  // DIJALOG ZA KREIRANJE ILI UREĐIVANJE PROJEKTA
  void _prikaziFormuProjekta([Map<dynamic, dynamic>? projekat]) {
    final isEdit = projekat != null;
    final nazivController = TextEditingController(text: isEdit ? projekat['name'] : '');
    final opisController = TextEditingController(text: isEdit ? projekat['description'] : '');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.only(topLeft: Radius.circular(20), topRight: Radius.circular(20)),
      ),
      builder: (context) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
            top: 20,
            left: 16,
            right: 16,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isEdit ? 'Uredi projekat ✏️' : 'Novi projekat 📁',
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.indigo),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: nazivController,
                  decoration: InputDecoration(
                    labelText: 'Naziv projekta',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: opisController,
                  maxLines: 4,
                  decoration: InputDecoration(
                    labelText: 'Opis projekta / Ciljevi',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 24),
                ButtonTheme(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size.fromHeight(50),
                      backgroundColor: Colors.indigo.shade700,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () {
                      final naziv = nazivController.text.trim();
                      final opis = opisController.text.trim();

                      if (naziv.isEmpty) {
                        _prikaziPoruku('Naziv projekta ne može biti prazan!', Colors.red);
                        return;
                      }

                      Navigator.pop(context);

                      if (isEdit) {
                        _azurirajProjekat(projekat['id'].toString(), naziv, opis);
                      } else {
                        _kreirajProjekat(naziv, opis);
                      }
                    },
                    child: Text(
                      isEdit ? 'Spasi izmjene' : 'Kreiraj projekat',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        );
      },
    );
  }

  void _prikaziPotvrduBrisanja(String id, String naziv) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Brisanje projekta'),
        content: Text('Da li ste sigurni da želite obrisati projekat "$naziv"? Svi zadaci unutar njega će biti obrisani.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Otkaži')),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _obrisiProjekat(id);
            },
            child: const Text('Obriši', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // PROVJERA ULOGE: Samo Product Owner može upravljati (dodavati/uređivati)
    final jelProductOwner = widget.user.role == UserRole.productOwner;

    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        title: const Text('Moji Projekti 🗂️'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _ucitajProjekte),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _projects.isEmpty
              ? const Center(child: Text('Nema kreiranih projekata.'))
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: _projects.length,
                  itemBuilder: (context, index) {
                    final projekat = _projects[index];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      elevation: 2,
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        title: Text(
                          projekat['name'] ?? 'Bez naziva',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 6.0),
                          child: Text(
                            projekat['description'] ?? 'Nema opisa.',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        trailing: jelProductOwner
                            ? Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.edit, color: Colors.indigo),
                                    onPressed: () => _prikaziFormuProjekta(projekat),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                                    onPressed: () => _prikaziPotvrduBrisanja(projekat['id'].toString(), projekat['name']),
                                  ),
                                ],
                              )
                            : const Icon(Icons.arrow_forward_ios, size: 16, color: Colors.grey),
                        onTap: () {
                          // POPRAVLJENO: Sada ispravno prosljeđujemo i projectId koji DashboardScreen zahtijeva
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => DashboardScreen(
                                user: widget.user,
                                projectId: projekat['id'].toString(),
                              ),
                            ),
                          );
                        },
                      ),
                    );
                  },
                ),
      // Plutajuće dugme (+) se prikazuje SAMO ako je korisnik Product Owner
      floatingActionButton: jelProductOwner
          ? FloatingActionButton(
              backgroundColor: Colors.indigo,
              foregroundColor: Colors.white,
              onPressed: () => _prikaziFormuProjekta(),
              child: const Icon(Icons.add),
            )
          : null,
    );
  }
}
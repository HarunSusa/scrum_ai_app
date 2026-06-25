import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:scrum_ai_app/features/auth/data/user_model.dart';
import '../../notifications/data/notification_repository.dart';
import 'package:scrum_ai_app/features/notifications/presentation/notifications_screen.dart';

class SprintBoardScreen extends StatefulWidget {
  final UserModel user;
  final String projectId; 

  const SprintBoardScreen({
    super.key, 
    required this.user, 
    required this.projectId,
  });

  @override
  State<SprintBoardScreen> createState() => _SprintBoardScreenState();
}

class _SprintBoardScreenState extends State<SprintBoardScreen> {
  final _supabase = Supabase.instance.client;
  final _notificationRepo = NotificationRepository();
  bool _isLoading = true;
  String? _aktivniSprintId;
  String _nazivSprinta = "Učitavanje sprinta...";
  String? _trenutniStatusSprinta; // 'active' ili 'planned'
  List<dynamic> _tasks = [];

  @override
  void initState() {
    super.initState();
    _ucitajAktivniSprintIBoard();
  }

  Future<void> _ucitajAktivniSprintIBoard() async {
    if (mounted) setState(() => _isLoading = true);
    try {
      var sprintResponse = await _supabase
          .from('sprints')
          .select()
          .eq('project_id', widget.projectId)
          .eq('status', 'active');

      Map<String, dynamic>? ciljaniSprint;

      if ((sprintResponse as List).isNotEmpty) {
        ciljaniSprint = sprintResponse.first as Map<String, dynamic>;
      } else {
        final plannedResponse = await _supabase
            .from('sprints')
            .select()
            .eq('project_id', widget.projectId)
            .eq('status', 'planned')
            .order('created_at', ascending: true);

        if ((plannedResponse as List).isNotEmpty) {
          ciljaniSprint = plannedResponse.first as Map<String, dynamic>;
        }
      }

      if (ciljaniSprint != null) {
        _aktivniSprintId = ciljaniSprint['id'].toString();
        _trenutniStatusSprinta = ciljaniSprint['status']?.toString();
        
        final sufiks = _trenutniStatusSprinta == 'planned' ? ' ⏳ (Planiran)' : ' 🏃‍♂️';
        _nazivSprinta = '${ciljaniSprint['name'] ?? "Sprint"}$sufiks';
        
        await _pogledajZadatke();
      } else {
        if (mounted) {
          setState(() {
            _aktivniSprintId = null;
            _trenutniStatusSprinta = null;
            _nazivSprinta = "Nema aktivnog sprinta 🏁";
            _tasks = [];
          });
        }
      }
    } catch (e) {
      _prikaziPoruku('Greška pri pretrazi sprinta: $e', Colors.red);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _pogledajZadatke() async {
    if (_aktivniSprintId == null) return;

    try {
      final response = await _supabase
          .from('tasks')
          .select()
          .eq('project_id', widget.projectId)
          .eq('sprint_id', _aktivniSprintId!)
          .order('created_at', ascending: false);
      
      if (mounted) {
        setState(() {
          _tasks = response as List<dynamic>;
        });
      }
    } catch (e) {
      _prikaziPoruku('Greška pri učitavanju boarda: $e', Colors.red);
    }
  }

  Future<void> _preuzmiZadatak(String taskId) async {
    try {
      await _supabase.from('tasks').update({
        'assigned_to': widget.user.id, 
        'status': 'in_progress',       
      }).eq('id', taskId);

      _prikaziPoruku('Uspješno ste preuzeli zadatak! Sretan rad 💻', Colors.green);
      _pogledajZadatke(); 

      // --- OKIDANJE NOTIFIKACIJE (Stabilna verzija) ---
      // Izbjegavamo problematični orElse: () => null koji ruši web kompajler
      Map<String, dynamic>? pronadjeniTask;
      for (var t in _tasks) {
        if (t != null && t['id'].toString() == taskId) {
          pronadjeniTask = Map<String, dynamic>.from(t as Map);
          break;
        }
      }

      if (pronadjeniTask != null && pronadjeniTask['created_by'] != null) {
        final kreatorId = pronadjeniTask['created_by'].toString();
        final naslovZadatka = pronadjeniTask['title'] ?? 'Bez naslova';

        await _notificationRepo.posaljiNotifikaciju(
          primaocId: kreatorId, 
          naslov: 'Zadatak preuzet 💻',
          poruka: '${widget.user.fullName} je preuzeo/la pod-zadatak: "$naslovZadatka".',
          tip: 'task_assigned',
        );
      }
    } catch (e) {
      _prikaziPoruku('Greška pri preuzimanju zadatka: $e', Colors.red);
    }
  }

  Future<void> _aktivirajSprint() async {
    if (_aktivniSprintId == null) return;
    if (mounted) setState(() => _isLoading = true);

    try {
      await _supabase
          .from('sprints')
          .update({'status': 'completed'})
          .eq('project_id', widget.projectId)
          .eq('status', 'active');

      await _supabase
          .from('sprints')
          .update({
            'status': 'active',
            'started_at': DateTime.now().toIso8601String(),
          })
          .eq('id', _aktivniSprintId!);

      _prikaziPoruku('Sprint uspješno pokrenut! Sretan rad! 🚀', Colors.green);
      await _ucitajAktivniSprintIBoard();
    } catch (e) {
      _prikaziPoruku('Greška pri pokretanju sprinta: $e', Colors.red);
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _zavrsiSprint() async {
    if (_aktivniSprintId == null) return;
    if (mounted) setState(() => _isLoading = true);

    try {
      await _supabase
          .from('sprints')
          .update({
            'status': 'completed',
            'ended_at': DateTime.now().toIso8601String(),
          })
          .eq('id', _aktivniSprintId!);

      await _supabase
          .from('tasks')
          .update({'sprint_id': null})
          .eq('sprint_id', _aktivniSprintId!)
          .neq('status', 'done');

      _prikaziPoruku('Sprint je uspješno završen! Nedovršeni zadaci su vraćeni u Backlog. 🏁', Colors.indigo);
      await _ucitajAktivniSprintIBoard();
    } catch (e) {
      _prikaziPoruku('Greška pri završavanju sprinta: $e', Colors.red);
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _prikaziDijalogAktivacije() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Pokreni Sprint? 🚀'),
        content: const Text('Ova akcija će aktivirati sprint i otvoriti tablu za cijeli tim.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Otkaži')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
            onPressed: () {
              Navigator.pop(context);
              _aktivirajSprint();
            },
            child: const Text('Pokreni', style: TextStyle(color: Colors.white)),
          )
        ],
      ),
    );
  }

  void _prikaziDijalogZavrsetka() {
    final nedovrseniZadaci = _tasks.where((t) {
      final s = t['status']?.toString().toLowerCase() ?? '';
      return s != 'done';
    }).length;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Završi Sprint? 🏁'),
        content: Text(nedovrseniZadaci > 0 
          ? 'Upozorenje: Imate još $nedovrseniZadaci nedovršenih zadataka. Ako završite sprint, ovi zadaci će automatski biti vraćeni nazad u Product Backlog.'
          : 'Svi zadaci su završeni! Odličan posao. Želite li zvanično zatvoriti ovaj sprint?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Otkaži')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.indigo),
            onPressed: () {
              Navigator.pop(context);
              _zavrsiSprint();
            },
            child: const Text('Završi sprint', style: TextStyle(color: Colors.white)),
          )
        ],
      ),
    );
  }

  Future<void> _promijeniStatusZadatka(String taskId, String noviStatus) async {
    try {
      await _supabase.from('tasks').update({'status': noviStatus}).eq('id', taskId);
      _pogledajZadatke(); 

      // --- OKIDANJE NOTIFIKACIJE (Stabilna verzija) ---
      Map<String, dynamic>? pronadjeniTask;
      for (var t in _tasks) {
        if (t != null && t['id'].toString() == taskId) {
          pronadjeniTask = Map<String, dynamic>.from(t as Map);
          break;
        }
      }

      if (pronadjeniTask != null && pronadjeniTask['created_by'] != null) {
        final kreatorId = pronadjeniTask['created_by'].toString();
        final naslovZadatka = pronadjeniTask['title'] ?? 'Bez naslova';
        String lijepStatus = noviStatus.replaceAll('_', ' ').toUpperCase();

        await _notificationRepo.posaljiNotifikaciju(
          primaocId: kreatorId, 
          naslov: 'Promjena statusa zadatka 🚀',
          poruka: 'Zadatak "$naslovZadatka" je pomjeren u kolonu: $lijepStatus.',
          tip: 'status_changed',
        );
      }
    } catch (e) {
      _prikaziPoruku('Greška pri pomjeranju zadatka: $e', Colors.red);
    }
  }

  Future<void> _obrisiZadatak(String taskId) async {
    try {
      await _supabase.from('tasks').delete().eq('id', taskId);
      _prikaziPoruku('Zadatak je uspješno obrisan! 🗑️', Colors.orange);
      _pogledajZadatke();
    } catch (e) {
      _prikaziPoruku('Greška pri brisanju zadatka: $e', Colors.red);
    }
  }

  Future<void> _azurirajZadatak(String taskId, String noviNaslov, String noviOpis, int? noviBodovi) async {
    try {
      await _supabase.from('tasks').update({
        'title': noviNaslov,
        'description': noviOpis,
        'story_points': noviBodovi,
      }).eq('id', taskId);

      _prikaziPoruku('Uspješno izmijenjeno! ✏️', Colors.green);
      _pogledajZadatke(); 
    } catch (e) {
      _prikaziPoruku('Greška pri uređivanju: $e', Colors.red);
    }
  }

  void _prikaziPoruku(String poruka, Color boja) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(poruka), backgroundColor: boja),
      );
    }
  }

  void _prikaziDijalogZaPotvrduBrisanja(String taskId, String naslovZadatka) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Potvrda brisanja'),
          content: Text('Da li ste sigurni da želite obrisati stavku "$naslovZadatka"?'),
          actions: [
            TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Otkaži', style: TextStyle(color: Colors.grey))),
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                _obrisiZadatak(taskId);
              },
              child: const Text('Obriši', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    );
  }

  void _prikaziProzorZaUredivanje(Map<dynamic, dynamic> task) {
    final naslovController = TextEditingController(text: task['title']);
    final opisController = TextEditingController(text: task['description']);
    final isSubtask = task['parent_id'] != null;
    int trenutniBodovi = task['story_points'] ?? 1;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true, 
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.only(topLeft: Radius.circular(20), topRight: Radius.circular(20))),
      builder: (context) {
        return StatefulBuilder( 
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom + 20, 
                top: 20, left: 16, right: 16,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(isSubtask ? 'Uredi Pod-zadatak 🛠️' : 'Uredi Korisničku Priču 📋', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.indigo)),
                    const SizedBox(height: 16),
                    TextField(
                      controller: naslovController,
                      decoration: InputDecoration(labelText: 'Naslov', border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: opisController,
                      maxLines: 6,
                      decoration: InputDecoration(labelText: 'Opis / Detalji', border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
                    ),
                    if (!isSubtask) ...[
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Story Points:', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                          DropdownButton<int>(
                            value: trenutniBodovi,
                            items: [1, 2, 3, 5, 8, 13].map((int value) {
                              return DropdownMenuItem<int>(
                                value: value,
                                child: Text('$value SP', style: const TextStyle(fontWeight: FontWeight.bold)),
                              );
                            }).toList(),
                            onChanged: (novo) {
                              if (novo != null) {
                                setModalState(() => trenutniBodovi = novo);
                              }
                            },
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 24),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size.fromHeight(50),
                        backgroundColor: Colors.indigo.shade700,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () {
                        Navigator.pop(context); 
                        _azurirajZadatak(
                          task['id'].toString(), 
                          naslovController.text.trim(), 
                          opisController.text.trim(), 
                          isSubtask ? null : trenutniBodovi
                        );
                      },
                      child: const Text('Spasi izmjene', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildStatCard({required String title, required String value, required Color color, required IconData icon}) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: color.withOpacity(0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withOpacity(0.2), width: 1),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 4),
            Text(value, style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: color)),
            const SizedBox(height: 2),
            Text(title, style: TextStyle(fontSize: 11, color: Colors.grey.shade600, fontWeight: FontWeight.w500), textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }

  bool _provjeriStatus(String dbStatusRaw, String trazeniStatus) {
    final status = dbStatusRaw.trim().toLowerCase();
    final cilj = trazeniStatus.trim().toLowerCase();

    if (cilj == 'to do') {
      return status == 'todo' || status == 'to do' || status == 'to_do' || status.isEmpty;
    } else if (cilj == 'in progress') {
      return status == 'in_progress' || status == 'in progress';
    } else if (cilj == 'done') {
      return status == 'done';
    }
    return status == cilj;
  }

  @override
  Widget build(BuildContext context) {
    final ukupnoZadataka = _tasks.length;
    final uRaduZadataka = _tasks.where((t) => _provjeriStatus(t['status']?.toString() ?? '', 'in progress')).length;
    final zavrseniBodovi = _tasks
        .where((t) => t['parent_id'] == null && _provjeriStatus(t['status']?.toString() ?? '', 'done'))
        .fold<int>(0, (sum, item) => sum + (item['story_points'] as int? ?? 0));

   return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        title: Text(_nazivSprinta, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)), 
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        actions: [
          // Akcije za Scrum Mastera (Pokreni / Završi sprint)
          if (widget.user.role == UserRole.scrumMaster && _trenutniStatusSprinta != null) ...[
            if (_trenutniStatusSprinta == 'planned')
              IconButton(
                icon: const Icon(Icons.play_circle_fill, color: Colors.green, size: 28),
                tooltip: 'Pokreni sprint',
                onPressed: _prikaziDijalogAktivacije,
              )
            else if (_trenutniStatusSprinta == 'active')
              IconButton(
                icon: const Icon(Icons.check_circle, color: Colors.indigo, size: 28),
                tooltip: 'Završi sprint',
                onPressed: _prikaziDijalogZavrsetka,
              ),
          ],
          
          // Ovdje dodajemo zvonce za Notifikacije (Dostupno svima)
          IconButton(
            icon: const Icon(Icons.notifications_outlined, color: Colors.black87),
            tooltip: 'Obavještenja',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => NotificationsScreen(currentUserId: widget.user.id),
                ),
              );
            },
          ),

          // Postojeće dugme za osvježavanje ekrana
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.grey),
            onPressed: _ucitajAktivniSprintIBoard,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Container(
                  color: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12.0, horizontal: 16.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _buildStatCard(title: 'Ukupno', value: '$ukupnoZadataka', color: Colors.blueGrey, icon: Icons.assignment),
                      const SizedBox(width: 8),
                      _buildStatCard(title: 'U Radu', value: '$uRaduZadataka', color: Colors.orange.shade800, icon: Icons.run_circle_outlined),
                      const SizedBox(width: 8),
                      _buildStatCard(title: 'Završeno', value: '$zavrseniBodovi SP', color: Colors.green.shade700, icon: Icons.check_circle_outline),
                    ],
                  ),
                ),
                const Divider(height: 1, thickness: 1),
                Expanded(
                  child: DefaultTabController(
                    length: 3,
                    child: Column(
                      children: [
                        Container(
                          color: Colors.white,
                          child: const TabBar(
                            labelColor: Colors.indigo,
                            unselectedLabelColor: Colors.grey,
                            indicatorColor: Colors.indigo,
                            indicatorWeight: 3,
                            tabs: [
                              Tab(text: 'TO DO', icon: Icon(Icons.list_alt, size: 20)),
                              Tab(text: 'IN PROGRESS', icon: Icon(Icons.bolt, size: 20)),
                              Tab(text: 'DONE', icon: Icon(Icons.task_alt, size: 20)),
                            ],
                          ),
                        ),
                        Expanded(
                          child: TabBarView(
                            children: [
                              _izgradiSwimlaneKolonu('To Do'),
                              _izgradiSwimlaneKolonu('In Progress'),
                              _izgradiSwimlaneKolonu('Done'),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _izgradiSwimlaneKolonu(String status) {
    final krovnePrice = _tasks.where((t) => t['parent_id'] == null).toList();
    final sviPodzadaci = _tasks.where((t) => t['parent_id'] != null).toList();

    final aktivnePriceZaStatus = krovnePrice.where((story) {
      final imaPodzadatkeUStatusu = sviPodzadaci.any((sub) => 
        sub['parent_id'].toString() == story['id'].toString() && 
        _provjeriStatus(sub['status']?.toString() ?? '', status)
      );
      final pricaSamaImaOvajStatus = _provjeriStatus(story['status']?.toString() ?? '', status);
      return imaPodzadatkeUStatusu || pricaSamaImaOvajStatus;
    }).toList();

    if (aktivnePriceZaStatus.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.inbox_outlined, size: 48, color: Colors.grey.shade400),
            const SizedBox(height: 8),
            Text('Nema aktivnosti u ovoj koloni', style: TextStyle(color: Colors.grey.shade500, fontSize: 14)),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
      itemCount: aktivnePriceZaStatus.length,
      itemBuilder: (context, index) {
        final story = aktivnePriceZaStatus[index];
        final storyId = story['id'].toString();
        
        final pripadajuciSubtasks = sviPodzadaci.where((sub) => 
          sub['parent_id'].toString() == storyId && 
          _provjeriStatus(sub['status']?.toString() ?? '', status)
        ).toList();

        return Container(
          margin: const EdgeInsets.only(bottom: 20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.04),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // --- KORISNIČKA PRIČA (Swimlane Header) ---
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.indigo.shade50.withOpacity(0.5),
                  borderRadius: const BorderRadius.only(topLeft: Radius.circular(12), topRight: Radius.circular(12)),
                  border: Border(bottom: BorderSide(color: Colors.indigo.shade100.withOpacity(0.5))),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(color: Colors.indigo.shade100, borderRadius: BorderRadius.circular(6)),
                      child: const Icon(Icons.bookmark, color: Colors.indigo, size: 16),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // IZMIJENJENO: Uklonjen story['id'] iz ispisa
                          Text(
                            'KORISNIČKA PRIČA',
                            style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.indigo.shade700, letterSpacing: 1.1),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            story['title'] ?? 'Bez naslova',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.black87),
                          ),
                        ],
                      ),
                    ),
                    if (story['story_points'] != null) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.indigo.shade200)),
                        child: Text('${story['story_points']} SP', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.indigo)),
                      ),
                      const SizedBox(width: 4),
                    ],
                    if (widget.user.role != UserRole.productOwner)
                      IconButton(
                        icon: const Icon(Icons.edit_outlined, size: 18, color: Colors.grey),
                        visualDensity: VisualDensity.compact,
                        onPressed: () => _prikaziProzorZaUredivanje(story),
                      )
                  ],
                ),
              ),
              
              // --- LISTA PODZADATAKA ---
              if (pripadajuciSubtasks.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Row(
                    children: [
                      Icon(Icons.info_outline, size: 16, color: Colors.grey.shade400),
                      const SizedBox(width: 8),
                      Text(
                        'Nema aktivnih podzadataka u ovoj koloni.',
                        style: TextStyle(fontSize: 13, color: Colors.grey.shade500, fontStyle: FontStyle.italic),
                      ),
                    ],
                  ),
                )
              else
                Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: Column(
                    children: pripadajuciSubtasks.map((subtask) => _buildModernTaskCard(subtask, status)).toList(),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildModernTaskCard(Map<dynamic, dynamic> task, String trenutnaKolona) {
    final taskId = task['id'].toString();
    final taskTitle = task['title'] ?? 'Bez naslova';
    final dbStatusRaw = (task['status'] ?? '').toString();
    final dodijeljenKorisnikId = task['assigned_to'];

    final jelMojZadatak = dodijeljenKorisnikId == widget.user.id;
    final jelDeveloper = widget.user.role == UserRole.developer;
    final jelScrumMaster = widget.user.role == UserRole.scrumMaster;

    Color statusBoja = Colors.grey;
    if (_provjeriStatus(dbStatusRaw, 'in progress')) statusBoja = Colors.orange.shade700;
    if (_provjeriStatus(dbStatusRaw, 'done')) statusBoja = Colors.green.shade700;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 4, decoration: BoxDecoration(color: statusBoja, borderRadius: const BorderRadius.only(topLeft: Radius.circular(8), bottomLeft: Radius.circular(8)))),
            
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            taskTitle,
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: Colors.black87),
                          ),
                        ),
                        if (jelScrumMaster || (jelDeveloper && jelMojZadatak))
                          IconButton(
                            icon: const Icon(Icons.edit_note, color: Colors.grey, size: 20),
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            onPressed: () => _prikaziProzorZaUredivanje(task),
                          ),
                        if (jelScrumMaster) ...[
                          const SizedBox(width: 8),
                          IconButton(
                            icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 18),
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            onPressed: () => _prikaziDijalogZaPotvrduBrisanja(taskId, taskTitle),
                          ),
                        ]
                      ],
                    ),
                    const SizedBox(height: 6),
                    if (task['description'] != null && task['description'].toString().isNotEmpty) ...[
                      Text(
                        task['description'],
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                      ),
                      const SizedBox(height: 8),
                    ],
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                          decoration: BoxDecoration(
                            color: dodijeljenKorisnikId != null ? Colors.blue.shade50 : Colors.green.shade50,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            dodijeljenKorisnikId != null ? (jelMojZadatak ? '👤 Vi' : '👥 Dodijeljeno') : '🔓 Slobodno',
                            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: dodijeljenKorisnikId != null ? Colors.blue.shade800 : Colors.green.shade800),
                          ),
                        ),
                        
                        if (dodijeljenKorisnikId == null && jelDeveloper)
                          TextButton.icon(
                            onPressed: () => _preuzmiZadatak(taskId),
                            icon: const Icon(Icons.add, size: 14),
                            label: const Text('Preuzmi', style: TextStyle(fontSize: 11)),
                            style: TextButton.styleFrom(backgroundColor: Colors.green.shade600, foregroundColor: Colors.white, visualDensity: VisualDensity.compact, padding: const EdgeInsets.symmetric(horizontal: 8)),
                          )
                        else if (jelDeveloper && jelMojZadatak)
                          Row(
                            children: [
                              if (trenutnaKolona != 'To Do')
                                _buildQuickStatusButton(label: 'To Do', color: Colors.grey, onPressed: () => _promijeniStatusZadatka(taskId, 'to_do')),
                              if (trenutnaKolona != 'In Progress') ...[
                                const SizedBox(width: 4),
                                _buildQuickStatusButton(label: 'In Progress', color: Colors.orange.shade700, onPressed: () => _promijeniStatusZadatka(taskId, 'in_progress')),
                              ],
                              if (trenutnaKolona != 'Done') ...[
                                const SizedBox(width: 4),
                                _buildQuickStatusButton(label: 'Done', color: Colors.green.shade700, onPressed: () => _promijeniStatusZadatka(taskId, 'done')),
                              ],
                            ],
                          )
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickStatusButton({required String label, required Color color, required VoidCallback onPressed}) {
    return SizedBox(
      height: 24,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
        ),
        child: Text(label, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
      ),
    );
  }
}
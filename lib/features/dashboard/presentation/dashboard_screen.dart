import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:scrum_ai_app/features/auth/presentation/auth_cubit.dart';
import 'package:scrum_ai_app/features/auth/presentation/login_screen.dart';
import 'package:scrum_ai_app/features/auth/data/user_model.dart';
import 'package:scrum_ai_app/features/ai_assistant/presentation/ai_assistant_screen.dart'; 
import 'package:scrum_ai_app/features/sprint_board/presentation/sprint_board_screen.dart';
import 'package:scrum_ai_app/features/profile/presentation/profile_screen.dart'; 
import 'package:scrum_ai_app/features/backlog/presentation/product_backlog_screen.dart';
import 'package:scrum_ai_app/features/daily_scrum/presentation/daily_scrum_screen.dart';
import 'package:scrum_ai_app/features/daily_scrum/presentation/scrum_master_view_screen.dart';
import 'package:scrum_ai_app/features/retrospective/presentation/retrospective_screen.dart';
// NOVI IMPORT ZA BURNDOWN CHART (Prilagodi putanju ako je datoteka u drugom folderu)
import 'package:scrum_ai_app/features/burndown/presentation/burndown_chart_screen.dart';

class DashboardScreen extends StatefulWidget {
  final UserModel user;
  final String projectId;

  const DashboardScreen({super.key, required this.user, required this.projectId});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final _supabase = Supabase.instance.client;
  String _sprintZadaciTekst = 'Ucitavanje...';
  bool _isStatsLoading = true;
  
  // Pomocne varijable za cuvanje podataka o aktivnom sprintu za potrebe grafikona
  String? _aktivniSprintId;
  String _aktivniSprintName = 'Aktivni Sprint';

  @override
  void initState() {
    super.initState();
    _izracunajZadatkeAktivnogSprinta();
  }

  Future<void> _izracunajZadatkeAktivnogSprinta() async {
    if (!mounted) return;
    setState(() => _isStatsLoading = true);

    try {
      final sprintResponse = await _supabase
          .from('sprints')
          .select()
          .eq('project_id', widget.projectId)
          .eq('status', 'active');

      if ((sprintResponse as List).isNotEmpty) {
        final aktivniSprintId = sprintResponse.first['id'].toString();
        
        // Spremamo podatke o sprintu kako bismo ih proslijedili u BurndownChartScreen
        _aktivniSprintId = aktivniSprintId;
        _aktivniSprintName = sprintResponse.first['name'] ?? 'Aktivni Sprint';

        dynamic query = _supabase
            .from('tasks')
            .select()
            .eq('project_id', widget.projectId)
            .eq('sprint_id', aktivniSprintId);

        if (widget.user.role == UserRole.developer) {
          query = query.eq('assigned_to', widget.user.id);
        }

        final tasksResponse = await query;
        final brojZadataka = (tasksResponse as List).length;

        if (mounted) {
          setState(() {
            _sprintZadaciTekst = widget.user.role == UserRole.developer
                ? '$brojZadataka dodijeljen(a) vama'
                : '$brojZadataka aktivnih zadataka';
          });
        }
      } else {
        if (mounted) {
          setState(() {
            _sprintZadaciTekst = 'Trenutno nema aktivnog sprinta';
            _aktivniSprintId = null;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _sprintZadaciTekst = 'Greska pri ucitavanju podataka';
        });
      }
    } finally {
      if (mounted) setState(() => _isStatsLoading = false);
    }
  }

  String _getRoleTitle(UserRole role) {
    switch (role) {
      case UserRole.scrumMaster: return '🎯 Scrum Master';
      case UserRole.productOwner: return '👑 Product Owner';
      case UserRole.developer: return '💻 Developer';
    }
  }

  // Pomocna metoda koja otvara grafikon i rjesava slucaj kada sprint ne postoji
  void _otvoriBurndownChart(BuildContext context) {
    if (_aktivniSprintId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nije moguce otvoriti grafikon jer nema aktivnog sprinta.'),
          backgroundColor: Colors.amber,
        ),
      );
      return;
    }
    
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => BurndownChartScreen(
          sprintId: _aktivniSprintId!,
          sprintName: _aktivniSprintName,
        ),
      ),
    );
  }

  List<Widget> _buildWorkspaceCards(BuildContext context) {
    List<Widget> cards = [];

    // 1. Product Backlog (Zajednicko za sve)
    cards.add(
      _buildGridMenuCard(
        context,
        title: 'Product Backlog',
        subtitle: 'Upravljaj pricama i zahtjevima',
        icon: Icons.assignment_rounded,
        startColor: const Color(0xFF6366F1), 
        endColor: const Color(0xFF4F46E5),
        onTap: () async {
          await Navigator.of(context).push(
            MaterialPageRoute(
              builder: (context) => ProductBacklogScreen(user: widget.user, projectId: widget.projectId),
            ),
          );
          _izracunajZadatkeAktivnogSprinta();
        },
      ),
    );

    // 2. Sprint Board (Zajednicko za sve)
    cards.add(
      _buildGridMenuCard(
        context,
        title: 'Sprint Board',
        subtitle: 'Prati i azuriraj aktivne zadatke',
        icon: Icons.view_kanban_rounded,
        startColor: const Color(0xFF0EA5E9), 
        endColor: const Color(0xFF0284C7),
        onTap: () async {
          await Navigator.of(context).push(
            MaterialPageRoute(
              builder: (context) => SprintBoardScreen(user: widget.user, projectId: widget.projectId), 
            ),
          );
          _izracunajZadatkeAktivnogSprinta(); 
        },
      ),
    );

    // 3. PRODUCT OWNER ALATI
    if (widget.user.role == UserRole.productOwner) {
      cards.add(
        _buildGridMenuCard(
          context,
          title: 'AI Backlog Builder',
          subtitle: 'Generisi User Story i INVEST',
          icon: Icons.psychology_rounded,
          startColor: const Color(0xFFF59E0B), 
          endColor: const Color(0xFFD97706),
          onTap: () async {
            await Navigator.of(context).push(
              MaterialPageRoute(
                builder: (context) => AiAssistantScreen(user: widget.user, projectId: widget.projectId),
              ),
            );
            _izracunajZadatkeAktivnogSprinta();
          },
        ),
      );
      
      // Polje "Prioritizacija" je uspješno uklonjeno odavde
      
      // DODANO ZA PRODUCT OWNERA: Burndown Analitika
      cards.add(
        _buildGridMenuCard(
          context,
          title: 'Burndown Analitika',
          subtitle: 'Prati brzinu i zdravlje sprinta',
          icon: Icons.analytics_rounded,
          startColor: const Color(0xFF10B981), 
          endColor: const Color(0xFF059669),
          onTap: () => _otvoriBurndownChart(context),
        ),
      );
    }

    // 4. SCRUM MASTER ALATI
    if (widget.user.role == UserRole.scrumMaster) {
      cards.add(
        _buildGridMenuCard(
          context,
          title: 'AI Asistent',
          subtitle: 'Pametni kopilot za Scrum procese',
          icon: Icons.psychology_rounded,
          startColor: const Color(0xFFA855F7), 
          endColor: const Color(0xFF9333EA),
          onTap: () async {
            await Navigator.of(context).push(
              MaterialPageRoute(
                builder: (context) => AiAssistantScreen(user: widget.user, projectId: widget.projectId),
              ),
            );
            _izracunajZadatkeAktivnogSprinta();
          },
        ),
      );
      cards.add(
        _buildGridMenuCard(
          context,
          title: 'Burndown Analitika',
          subtitle: 'Prati brzinu i zdravlje sprinta',
          icon: Icons.analytics_rounded,
          startColor: const Color(0xFF10B981), 
          endColor: const Color(0xFF059669),
          onTap: () => _otvoriBurndownChart(context),
        ),
      );
    }

    // 5. DEVELOPER ALATI
    if (widget.user.role == UserRole.developer) {
      cards.add(
        _buildGridMenuCard(
          context,
          title: 'AI Tech Asistent',
          subtitle: 'Razbij pricu na tehnicke zadatke',
          icon: Icons.code_rounded,
          startColor: const Color(0xFF475569), 
          endColor: const Color(0xFF334155),
          onTap: () async {
            await Navigator.of(context).push(
              MaterialPageRoute(
                builder: (context) => AiAssistantScreen(user: widget.user, projectId: widget.projectId),
              ),
            );
            _izracunajZadatkeAktivnogSprinta();
          },
        ),
      );
      cards.add(
        _buildGridMenuCard(
          context,
          title: 'Burndown Analitika',
          subtitle: 'Prati brzinu i zdravlje sprinta',
          icon: Icons.analytics_rounded,
          startColor: const Color(0xFF10B981), 
          endColor: const Color(0xFF059669),
          onTap: () => _otvoriBurndownChart(context),
        ),
      );
    }

    return cards;
  }

  List<Widget> _buildCeremonyCards(BuildContext context) {
    return [
      _buildGridMenuCard(
        context,
        title: 'Daily Scrum',
        subtitle: widget.user.role == UserRole.scrumMaster 
            ? 'Pregledaj biljeske tima uzivo' 
            : 'Generisi brifing i uoci blokade',
        icon: Icons.wb_sunny_rounded,
        startColor: const Color(0xFFEC4899), 
        endColor: const Color(0xFFDB2777),
        onTap: () async {
          if (widget.user.role == UserRole.scrumMaster) {
            await Navigator.of(context).push(
              MaterialPageRoute(
                builder: (context) => ScrumMasterViewScreen(
                  projectId: widget.projectId,
                ),
              ),
            );
          } else {
            await Navigator.of(context).push(
              MaterialPageRoute(
                builder: (context) => DailyScrumScreen(
                  user: widget.user, 
                  projectId: widget.projectId,
                ),
              ),
            );
          }
          _izracunajZadatkeAktivnogSprinta();
        }, 
      ),
      _buildGridMenuCard(
        context,
        title: 'Retrospektiva',
        subtitle: 'AI grupisanje i akcione stavke',
        icon: Icons.forum_rounded,
        startColor: const Color(0xFFF43F5E), 
        endColor: const Color(0xFFE11D48),
        onTap: () async {
          await Navigator.of(context).push(
            MaterialPageRoute(
              builder: (context) => RetrospectiveScreen(
                projectId: widget.projectId,
                currentUserName: widget.user.fullName.isNotEmpty ? widget.user.fullName : 'Clan tima',
              ),
            ),
          );
        }, 
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final workspaceCards = _buildWorkspaceCards(context);
    final ceremonyCards = _buildCeremonyCards(context);

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC), 
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. ZAGLAVLJE
              Padding(
                padding: const EdgeInsets.fromLTRB(24.0, 24.0, 24.0, 20.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        GestureDetector(
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(builder: (context) => ProfileScreen(user: widget.user)),
                            );
                          },
                          child: Container(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: const Color(0xFF6366F1).withOpacity(0.2), width: 2),
                            ),
                            child: CircleAvatar(
                              radius: 26, 
                              backgroundColor: const Color(0xFF6366F1).withOpacity(0.1),
                              child: Text(
                                widget.user.fullName.isNotEmpty ? widget.user.fullName.substring(0, 1).toUpperCase() : "N",
                                style: const TextStyle(color: Color(0xFF4F46E5), fontWeight: FontWeight.bold, fontSize: 20),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _getRoleTitle(widget.user.role).toUpperCase(), 
                              style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 1.2),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              widget.user.fullName, 
                              style: const TextStyle(color: Color(0xFF0F172A), fontSize: 22, fontWeight: FontWeight.bold, letterSpacing: -0.5), 
                            ),
                          ],
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        IconButton(
                          icon: const Icon(Icons.refresh_rounded, color: Color(0xFF64748B), size: 26),
                          onPressed: _izracunajZadatkeAktivnogSprinta,
                        ),
                        IconButton(
                          icon: const Icon(Icons.logout_rounded, color: Color(0xFFF43F5E), size: 26),
                          onPressed: () {
                            context.read<AuthCubit>().logoutUser();
                            Navigator.of(context).pushAndRemoveUntil(
                              MaterialPageRoute(builder: (context) => const LoginScreen()),
                              (route) => false,
                            );
                          },
                        ),
                      ],
                    )
                  ],
                ),
              ),

              // 2. PROJEKTNA STATISTIKA
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 6.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Pregled Aktivnog Sprinta', 
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF0284C7)), 
                    ),
                    const SizedBox(height: 12),
                    _buildFullWidthStatCard(
                      title: 'STANJE TEKUCEG SPRINTA', 
                      value: _sprintZadaciTekst, 
                      icon: Icons.analytics_outlined, 
                      color: const Color(0xFF0EA5E9),
                      isLoading: _isStatsLoading,
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 18),

              // 3. GLAVNI KONTROLNI GRID
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 6.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Scrum Radni Prostor', 
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)), 
                    ),
                    const SizedBox(height: 14),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: workspaceCards.length,
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: 14,
                        mainAxisSpacing: 14,
                        childAspectRatio: 1.35, 
                      ),
                      itemBuilder: (context, index) => workspaceCards[index],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 18),

              // 4. SCRUM CEREMONIJE
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 6.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text(
                          'Scrum Ceremonije', 
                          style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF7C3AED)), 
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFFDDD6FE),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text('AKTIVNO', style: TextStyle(color: Color(0xFF6D28D9), fontSize: 9, fontWeight: FontWeight.bold)),
                        )
                      ],
                    ),
                    const SizedBox(height: 14),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: ceremonyCards.length,
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: 14,
                        mainAxisSpacing: 14,
                        childAspectRatio: 1.35, 
                      ),
                      itemBuilder: (context, index) => ceremonyCards[index],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // 5. SEKCIJA: SAVJET DANA
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 8.0),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [const Color(0xFFFEF3C7).withOpacity(0.5), const Color(0xFFFFF7ED).withOpacity(0.3)],
                    ),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFFDE68A).withOpacity(0.6)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: const BoxDecoration(color: Color(0xFFFEF3C7), shape: BoxShape.circle),
                        child: const Icon(Icons.lightbulb_outline_rounded, color: Color(0xFFD97706), size: 24),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Scrum Savjet Dana', 
                              style: TextStyle(
                                fontWeight: widget.user.fullName.isNotEmpty ? FontWeight.bold : FontWeight.normal, 
                                fontSize: 14, 
                                color: const Color(0xFF0F172A),
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Dobre korisnicke price prate INVEST kriterije. Koristite AI asistenta da ih precizno definisete.',
                              style: TextStyle(color: Color(0xFF475569), fontSize: 12, height: 1.35),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFullWidthStatCard({
    required String title, 
    required String value, 
    required IconData icon, 
    required Color color,
    required bool isLoading,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [BoxShadow(color: const Color(0xFF0F172A).withOpacity(0.015), blurRadius: 12, offset: const Offset(0, 4))],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withOpacity(0.08),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 0.5)),
                const SizedBox(height: 4),
                isLoading 
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2.5, color: Color(0xFF6366F1)))
                  : Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF0F172A))), 
              ],
            ),
          )
        ],
      ),
    );
  }

  Widget _buildGridMenuCard(
    BuildContext context, {
    required String title,
    required String subtitle,
    required IconData icon,
    required Color startColor,
    required Color endColor,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent, 
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Ink(
          padding: const EdgeInsets.all(12), 
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [startColor, endColor], 
              begin: Alignment.topLeft, 
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: startColor.withOpacity(0.2), 
                blurRadius: 8, 
                offset: const Offset(0, 3),
              )
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.all(6), 
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2), 
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: Colors.white, size: 18), 
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title, 
                    style: const TextStyle(
                      color: Colors.white, 
                      fontSize: 13.5,       
                      fontWeight: FontWeight.bold, 
                      letterSpacing: -0.4,
                    ), 
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle, 
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.8), 
                      fontSize: 10,                                                                               
                      height: 1.15,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              )
            ],
          ),
        ),
      ),
    );
  }
}
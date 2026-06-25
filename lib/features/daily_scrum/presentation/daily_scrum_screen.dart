import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:scrum_ai_app/features/auth/data/user_model.dart';

class DailyScrumScreen extends StatefulWidget {
  final UserModel user;
  final String projectId;

  const DailyScrumScreen({super.key, required this.user, required this.projectId});

  @override
  State<DailyScrumScreen> createState() => _DailyScrumScreenState();
}

class _DailyScrumScreenState extends State<DailyScrumScreen> {
  final _supabase = Supabase.instance.client;
  
  // Kontrola tajmera
  Timer? _timer;
  int _secondsRemaining = 15 * 60; // 15 minuta
  bool _isTimerRunning = true;

  // Kontroleri za tekstualne unose
  final TextEditingController _yesterdayCommentController = TextEditingController();
  final TextEditingController _todayCommentController = TextEditingController();
  final TextEditingController _impedimentsController = TextEditingController();
  
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _yesterdayCommentController.dispose();
    _todayCommentController.dispose();
    _impedimentsController.dispose();
    super.dispose();
  }

  void _startTimer() {
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_isTimerRunning) {
        if (_secondsRemaining > 0) {
          setState(() {
            _secondsRemaining--;
          });
        } else {
          _timer?.cancel();
          setState(() {
            _isTimerRunning = false;
          });
          _prikaziVremenskoUpozorenje();
        }
      }
    });
  }

  void _toggleTimer() {
    setState(() {
      _isTimerRunning = !_isTimerRunning;
    });
  }

  String _formatTime(int seconds) {
    final minutes = (seconds ~/ 60).toString().padLeft(2, '0');
    final secs = (seconds % 60).toString().padLeft(2, '0');
    return "$minutes:$secs";
  }

  Future<void> _zavrsiIzlaganje() async {
    // Validacija: Developer mora unijeti barem nešto prije slanja
    if (_yesterdayCommentController.text.trim().isEmpty &&
        _todayCommentController.text.trim().isEmpty &&
        _impedimentsController.text.trim().isEmpty) {
      _prikaziPoruku('Molimo unesite komentar prije slanja.', Colors.orange);
      return;
    }

    setState(() => _isSaving = true);

    try {
      // NAPOMENA: Ako tvoj UserModel ima npr. 'username' ili 'email', zamijeni ovo ispod sa tim.
      // Za sada stavljamo ID ili 'Developer' kako bi kod prošao kompajliranje.
      String devName = widget.user.fullName;
      
      // Primjer ako želiš provjeriti šta imaš u modelu:
      // Ako model ima email: devName = widget.user.email;
      // Ako model ima username: devName = widget.user.username;

      // Upis u bazu podataka - slanje Scrum Masteru
      await _supabase.from('daily_scrum_notes').insert({
        'project_id': widget.projectId,
        'user_id': widget.user.id,
        'developer_name': devName, 
        'yesterday_comment': _yesterdayCommentController.text.trim(),
        'today_comment': _todayCommentController.text.trim(),
        'impediments': _impedimentsController.text.trim(),
        'time_spent_seconds': (15 * 60) - _secondsRemaining,
        'created_at': DateTime.now().toIso8601String(),
      });

      _prikaziPoruku('Izlaganje uspješno predano Scrum Masteru!', Colors.green);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      setState(() => _isSaving = false);
      
      print('==============================================');
      print('❌ GREŠKA PRI UPISU U TABELU daily_scrum_notes:');
      print(e);
      print('==============================================');
      
      _prikaziPoruku('Greška pri slanju izlaganja.', Colors.red);
    }
  }

  void _prikaziVremenskoUpozorenje() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('⚠️ Isteklo je vrijeme od 15 minuta za Daily Scrum!'), backgroundColor: Colors.redAccent),
    );
  }

  void _prikaziPoruku(String poruka, Color boja) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(poruka), backgroundColor: boja));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text('Daily Scrum Sastanak', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF0F172A),
        elevation: 0,
        centerTitle: true,
      ),
      body: SafeArea(
        child: Column(
          children: [
            // 1. TAJMER SEKCIJA
            Container(
              width: double.infinity,
              margin: const EdgeInsets.all(16),
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
              decoration: BoxDecoration(
                color: _secondsRemaining < 120 ? const Color(0xFFFEE2E2) : const Color(0xFFE0F2FE),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(
                        _isTimerRunning ? Icons.timer_outlined : Icons.timer_off_outlined, 
                        color: _secondsRemaining < 120 ? const Color(0xFFEF4444) : const Color(0xFF0284C7),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        _isTimerRunning ? 'Preostalo vrijeme:' : 'Tajmer pauziran:', 
                        style: TextStyle(
                          fontWeight: FontWeight.w600, 
                          color: _secondsRemaining < 120 ? const Color(0xFF991B1B) : const Color(0xFF075985)
                        ),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      Text(
                        _formatTime(_secondsRemaining),
                        style: TextStyle(
                          fontSize: 20, 
                          fontWeight: FontWeight.bold, 
                          color: _secondsRemaining < 120 ? const Color(0xFFDC2626) : const Color(0xFF0369A1)
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        icon: Icon(_isTimerRunning ? Icons.pause_circle_filled : Icons.play_circle_filled),
                        color: const Color(0xFF0284C7),
                        iconSize: 28,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onPressed: _toggleTimer,
                      )
                    ],
                  ),
                ],
              ),
            ),

            // 2. INPUT POLJA ZA DEVELOPERA
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  children: [
                    _buildTextCard(
                      title: 'Šta sam uradio juče?',
                      hintText: 'Napiši ukratko na čemu si radio juče...',
                      icon: Icons.check_circle_rounded,
                      iconColor: const Color(0xFF10B981),
                      commentController: _yesterdayCommentController,
                    ),
                    const SizedBox(height: 14),
                    _buildTextCard(
                      title: 'Šta radim danas?',
                      hintText: 'Koji je tvoj plan i fokus za danas...',
                      icon: Icons.bolt_rounded,
                      iconColor: const Color(0xFF3B82F6),
                      commentController: _todayCommentController,
                    ),
                    const SizedBox(height: 14),
                    _buildTextCard(
                      title: 'Imam li blokade (Impediments)?',
                      hintText: 'Napiši ako te nešto koči (opcionalno)...',
                      icon: Icons.error_outline_rounded,
                      iconColor: const Color(0xFFEF4444),
                      commentController: _impedimentsController,
                    ),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),

            // 3. AI PANEL I DUGME ZA SLANJE
            _buildAiCopilotPanel(),
          ],
        ),
      ),
    );
  }

  Widget _buildTextCard({
    required String title,
    required String hintText,
    required IconData icon,
    required Color iconColor,
    required TextEditingController commentController,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: iconColor, size: 20),
              const SizedBox(width: 8),
              Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5, color: Color(0xFF0F172A))),
            ],
          ),
          const Divider(height: 24, thickness: 1, color: Color(0xFFF1F5F9)),
          TextField(
            controller: commentController,
            maxLines: 4,
            style: const TextStyle(fontSize: 13, color: Color(0xFF334155)),
            decoration: InputDecoration(
              hintText: hintText,
              hintStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 12.5),
              fillColor: const Color(0xFFF8FAFC),
              filled: true,
              contentPadding: const EdgeInsets.all(12),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0), width: 1),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: iconColor.withOpacity(0.7), width: 1.5),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAiCopilotPanel() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFFE2E8F0)),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(color: const Color(0xFFA855F7).withOpacity(0.1), shape: BoxShape.circle),
                child: const Icon(Icons.psychology_rounded, color: Color(0xFFA855F7), size: 20),
              ),
              const SizedBox(width: 12),
              const Text('AI Sastanak Kopilot', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5, color: Color(0xFF0F172A))),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Klikom na dugme ispod, tvoji odgovori će biti poslani na uvid Scrum Masteru isključivo unutar aplikacije.',
            style: TextStyle(color: Color(0xFF475569), fontSize: 12, height: 1.35),
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: _isSaving ? null : _zavrsiIzlaganje,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF6366F1), 
              minimumSize: const Size(double.infinity, 48),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              elevation: 0,
            ),
            child: _isSaving 
              ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
              : const Text('Završi i Pošalji Scrum Masteru', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }
}
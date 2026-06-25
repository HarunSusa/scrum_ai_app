import 'package:flutter/material.dart';
import 'package:scrum_ai_app/features/notifications/data/notification_repository.dart';
import 'package:scrum_ai_app/features/notifications/data/notification_model.dart';

class NotificationsScreen extends StatefulWidget {
  final String currentUserId;

  const NotificationsScreen({super.key, required this.currentUserId});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final _notificationRepo = NotificationRepository();
  List<NotificationModel> _notifications = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _ucitajNotifikacije();
  }

  Future<void> _ucitajNotifikacije() async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    try {
      final podaci = await _notificationRepo.dohvatiNotifikacije(widget.currentUserId);
      if (mounted) {
        setState(() {
          _notifications = podaci;
        });
      }
    } catch (e) {
      _prikaziGresku('Greška pri učitavanju obavještenja: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _oznaciKaoProcitano(String id) async {
    try {
      await _notificationRepo.oznaciKaoProcitano(id);
      // Osvježavamo lokalno stanje bez ponovnog povlačenja svih podataka s mreže
      setState(() {
        final indeks = _notifications.indexWhere((n) => n.id == id);
        if (indeks != -1) {
          // Pretpostavljamo da tvoj model ima copyWith ili direktno ažuriranje
          _notifications[indeks] = NotificationModel(
            id: _notifications[indeks].id,
            userId: _notifications[indeks].userId,
            title: _notifications[indeks].title,
            message: _notifications[indeks].message,
            type: _notifications[indeks].type,
            isRead: true,
            createdAt: _notifications[indeks].createdAt,
          );
        }
      });
    } catch (e) {
      _prikaziGresku('Greška pri ažuriranju: $e');
    }
  }

  void _prikaziGresku(String poruka) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(poruka), backgroundColor: Colors.red),
    );
  }

  // Pomoćna metoda za odabir ikonice i boje na osnovu tipa notifikacije
  Map<String, dynamic> _getTipStila(String tip) {
    switch (tip) {
      case 'task_assigned':
        return {'icon': Icons.assignment_ind, 'color': Colors.blue.shade700};
      case 'status_changed':
        return {'icon': Icons.trending_flat, 'color': Colors.orange.shade800};
      default:
        return {'icon': Icons.notifications, 'color': Colors.indigo};
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        title: const Text('Obavještenja 🔔', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20)),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.grey),
            onPressed: _ucitajNotifikacije,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _notifications.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.notifications_none_outlined, size: 64, color: Colors.grey.shade400),
                      const SizedBox(height: 12),
                      Text('Nemate novih obavještenja', style: TextStyle(color: Colors.grey.shade600, fontSize: 16)),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                  itemCount: _notifications.length,
                  itemBuilder: (context, index) {
                    final notifikacija = _notifications[index];
                    final stil = _getTipStila(notifikacija.type);

                    return Card(
                      elevation: 0,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(color: Colors.grey.shade200),
                      ),
                      // Ako nije pročitana, stavljamo blagu plavičastu pozadinu
                      color: notifikacija.isRead ? Colors.white : Colors.indigo.shade50.withOpacity(0.4),
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        leading: CircleAvatar(
                          backgroundColor: (stil['color'] as Color).withOpacity(0.1),
                          child: Icon(stil['icon'] as IconData, color: stil['color'] as Color),
                        ),
                        title: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                notifikacija.title,
                                style: TextStyle(
                                  fontWeight: notifikacija.isRead ? FontWeight.w600 : FontWeight.bold,
                                  fontSize: 15,
                                  color: Colors.black87,
                                ),
                              ),
                            ),
                            // Mala plava tačkica ako je obavještenje nepročitano
                            if (!notifikacija.isRead)
                              Container(
                                width: 8,
                                height: 8,
                                decoration: const BoxDecoration(color: Colors.indigo, shape: BoxShape.circle),
                              ),
                          ],
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 4.0),
                          child: Text(
                            notifikacija.message,
                            style: TextStyle(
                              fontSize: 13,
                              color: notifikacija.isRead ? Colors.grey.shade600 : Colors.black87,
                            ),
                          ),
                        ),
                        onTap: () {
                          if (!notifikacija.isRead) {
                            _oznaciKaoProcitano(notifikacija.id.toString());
                          }
                          // Ovdje opciono možeš dodati navigaciju na specifični projekt/sprint ako želiš
                        },
                      ),
                    );
                  },
                ),
    );
  }
}
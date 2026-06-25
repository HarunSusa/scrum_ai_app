import 'package:supabase_flutter/supabase_flutter.dart';
import 'notification_model.dart';

class NotificationRepository {
  final _supabase = Supabase.instance.client;

  // 1. Dohvati sve notifikacije za trenutnog korisnika
  Future<List<NotificationModel>> dohvatiNotifikacije(String userId) async {
    final response = await _supabase
        .from('notifications')
        .select()
        .eq('user_id', userId)
        .order('created_at', ascending: false);

    return (response as List).map((json) => NotificationModel.fromMap(json)).toList();
  }

  // 2. Kreiraj novu notifikaciju (Pozivaš je unutar npr. _preuzmiZadatak)
  Future<void> posaljiNotifikaciju({
    required String primaocId,
    required String naslov,
    required String poruka,
    required String tip,
  }) async {
    final novaNotifikacija = {
      'user_id': primaocId,
      'title': naslov,
      'message': poruka,
      'type': tip,
      'is_read': false,
    };
    await _supabase.from('notifications').insert(novaNotifikacija);
  }

  // 3. Označi notifikaciju kao pročitanu
  Future<void> oznaciKaoProcitano(String notificationId) async {
    await _supabase
        .from('notifications')
        .update({'is_read': true})
        .eq('id', notificationId);
  }
}
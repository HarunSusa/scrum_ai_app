import 'dart:convert';
import 'dart:math';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_dotenv/flutter_dotenv.dart'; // Uvezen dotenv paket
import 'user_model.dart';
import 'task_model.dart'; 

class MfaQrResult {
  final bool isMfaRequired;
  final String? qrCodeUri; 
  final String? factorId;  

  MfaQrResult({
    required this.isMfaRequired,
    this.qrCodeUri,
    this.factorId,
  });
}

class AuthRepository {
  final SupabaseClient _supabase = Supabase.instance.client;

  Future<MfaQrResult> loginWithPasswordAndPrepareMfa(String email, String password) async {
    try {
      final response = await _supabase.auth.signInWithPassword(
        email: email,
        password: password,
      );

      final user = response.user;
      if (user == null) throw Exception('Korisnik ne postoji.');

      final random = Random();
      final generisaniKod = (100000 + random.nextInt(900000)).toString();

      await _posaljiEmailPrekoBrevoApi(primatelj: email, kod: generisaniKod);

      return MfaQrResult(
        isMfaRequired: true,
        qrCodeUri: generisaniKod, 
        factorId: email, 
      );
    } catch (e) {
      throw Exception('Greška pri prijavi ili slanju koda: $e');
    }
  }

  Future<void> _posaljiEmailPrekoBrevoApi({required String primatelj, required String kod}) async {
    
    final String brevoApiKey = dotenv.env['BREVO_API_KEY'] ?? ''; 
    final url = Uri.parse('https://api.brevo.com/v3/smtp/email');

    if (brevoApiKey.isEmpty) {
      throw Exception('Brevo API ključ nije pronađen u .env fajlu!');
    }

    final response = await http.post(
      url,
      headers: {
        'accept': 'application/json',
        'api-key': brevoApiKey,
        'content-type': 'application/json',
      },
      body: jsonEncode({
        'sender': {'name': 'Harun', 'email': 'harunsusa56@gmail.com'},
        'to': [
          {'email': primatelj}
        ],
        'subject': '🔐 Tvoj verifikacijski kod: $kod',
        'htmlContent': """
          <div style="font-family: Arial, sans-serif; padding: 20px; border: 1px solid #ddd; max-width: 450px; border-radius: 8px;">
            <h2 style="color: #333; text-align: center;">Dvostruka Autentifikacija</h2>
            <p style="color: #555;">Unesite sljedeći 6-znamenkasti kod u aplikaciju kako biste potvrdili prijavu:</p>
            <div style="font-size: 32px; font-weight: bold; letter-spacing: 6px; color: #2196F3; padding: 15px 0; text-align: center; background-color: #f9f9f9; border-radius: 4px; margin: 15px 0;">
              $kod
            </div>
            <p style="font-size: 11px; color: #888; text-align: center;">Ovaj kod je generisan od strane klijentske aplikacije. Ako niste pokrenuli prijavu, odmah promijenite lozinku.</p>
          </div>
        """
      }),
    );

    if (response.statusCode != 201 && response.statusCode != 200) {
      throw Exception('Brevo API vratio grešku: ${response.body}');
    }
  }

  Future<UserModel?> verifyMfaCode({
    required String factorId, 
    required String code,      
    required String qrCodeUri, 
  }) async {
    try {
      if (code == qrCodeUri) {
        final trenutniKorisnik = _supabase.auth.currentUser;
        if (trenutniKorisnik != null) {
          return await getUserProfile(trenutniKorisnik.id);
        }
      }
      throw Exception('Uneseni kod je neispravan.');
    } catch (e) {
      throw Exception('$e');
    }
  }

  Future<UserModel> getUserProfile(String uid) async {
    try {
      final response = await _supabase
          .from('profiles')
          .select()
          .eq('id', uid)
          .maybeSingle();

      if (response != null) {
        return UserModel.fromJson(response);
      }
      
      final trenutnaSesijaUser = _supabase.auth.currentUser;
      final generisanoIme = trenutnaSesijaUser?.email != null 
          ? trenutnaSesijaUser!.email!.split('@')[0] 
          : "Novi Korisnik";

      print("Profil sa ID-jem $uid nije nađen u tabeli profiles. Kreiram dinamički fallback model.");

      return UserModel(
        id: uid,
        fullName: generisanoIme, 
        role: UserRole.developer, 
      );

    } catch (e) {
      print("Neočekivana greška pri mapiranju profila: $e");
      return UserModel(
        id: uid,
        fullName: "Novi Korisnik",
        role: UserRole.developer, 
      );
    }
  }

  Future<List<TaskModel>> getTasks({String? assignedTo}) async {
    try {
      var query = _supabase.from('tasks').select();
      
      if (assignedTo != null) {
        query = query.eq('assigned_to', assignedTo);
      }

      final List response = await query;
      
      return response.map((item) => TaskModel.fromJson(item)).toList();
    } catch (e) {
      print("Greška pri dohvatanju zadataka: $e");
      throw Exception('Greška pri dohvatu zadataka: $e');
    }
  }

  Future<void> logout() async {
    await _supabase.auth.signOut();
  }
}
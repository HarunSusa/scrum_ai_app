import 'package:flutter_bloc/flutter_bloc.dart';
import '../data/auth_repository.dart';
import '../data/user_model.dart';

abstract class AuthState {}
class AuthInitial extends AuthState {}
class AuthLoading extends AuthState {}


class AuthMfaRequired extends AuthState {
  final String? qrCodeUri; 
  final String factorId;   

  AuthMfaRequired({
    this.qrCodeUri, 
    required this.factorId,
  });
}

class AuthSuccess extends AuthState { 
  final UserModel user; 
  AuthSuccess(this.user); 
}

class AuthError extends AuthState { 
  final String message; 
  AuthError(this.message); 
}

class AuthCubit extends Cubit<AuthState> {
  final AuthRepository _authRepository;

  AuthCubit(this._authRepository) : super(AuthInitial());

  
  void loginUser(String email, String password) async {
    emit(AuthLoading());
    try {
      final mfaResult = await _authRepository.loginWithPasswordAndPrepareMfa(email, password);

     
      if (mfaResult.isMfaRequired && mfaResult.qrCodeUri != null && mfaResult.factorId != null) {
        
        emit(AuthMfaRequired(
          qrCodeUri: mfaResult.qrCodeUri, 
          factorId: mfaResult.factorId!,  
        ));
      } else {
        emit(AuthError('Prijava neuspješna.'));
      }
    } catch (e) {
      emit(AuthError(e.toString().replaceAll('Exception: ', '')));
    }
  }

  
  void verifyMfaCode({required String factorId, required String qrCodeUri, required String code}) async {
    emit(AuthLoading());
    try {
      final user = await _authRepository.verifyMfaCode(
        factorId: factorId,
        code: code,
        qrCodeUri: qrCodeUri, 
      );
      
      if (user != null) {
        emit(AuthSuccess(user));
      } else {
        
        emit(AuthError('Greška pri mapiranju profila: Korisnički profil ne postoji u bazi podataka.'));
        
        
        emit(AuthMfaRequired(
          qrCodeUri: qrCodeUri,
          factorId: factorId,
        ));
      }
    } catch (e) {
      final errorMsg = e.toString();
      
      
      if (errorMsg.contains('PGRST116') || errorMsg.contains('contains 0 rows')) {
        emit(AuthError('Profil nije pronađen u bazi podataka. Molimo kreirajte profil za ovog korisnika.'));
      } else {
        emit(AuthError(errorMsg.replaceAll('Exception: ', '')));
      }
      
      
      emit(AuthMfaRequired(
        qrCodeUri: qrCodeUri,
        factorId: factorId,
      ));
    }
  }


  void logoutUser() async {
    try {
      await _authRepository.logout();
    } catch (_) {
      
    }
    emit(AuthInitial());
  }
}
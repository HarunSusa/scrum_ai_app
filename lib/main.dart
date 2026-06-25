import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'features/auth/data/auth_repository.dart';
import 'features/auth/presentation/auth_cubit.dart';
import 'features/auth/presentation/login_screen.dart';
import 'features/project/presentation/project_screen.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart'; 

void main() async {
  // 1. Obavezno osiguraj inicijalizaciju Flutter veza na samom početku
  WidgetsFlutterBinding.ensureInitialized();
  
  // 2. Učitaj .env fajl
  await dotenv.load(fileName: "assets/cfg/config.env"); 
  
  // 3. Inicijalizuj Supabase koristeći podatke iz .env fajla (ili ih povuci odavde ako ih još nisi prebacio)
  await Supabase.initialize(
    url: 'https://yukqudgljldzwpuhhsyb.supabase.co',
    anonKey: 'sb_publishable_yLGWxpuFlY_Y_hwAIiO5_w_ToXoHIgj',
  );

  // 4. Tek na samom kraju, kada je sve spremno, pokreni aplikaciju SAMO JEDNOM
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return RepositoryProvider(
      // 1. Inicijalizujemo AuthRepository na samom vrhu stabla vidžeta
      create: (context) => AuthRepository(),
      child: BlocProvider(
        // 2. Prosljeđujemo kreirani AuthRepository direktno u AuthCubit preko contexta
        create: (context) => AuthCubit(context.read<AuthRepository>()),
        child: MaterialApp(
          title: 'Scrum AI Master',
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            useMaterial3: true,
            colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
          ),
          darkTheme: ThemeData.dark(useMaterial3: true),
          themeMode: ThemeMode.system, // Prati podešavanje telefona (Dark/Light)
          
          // Ovdje i dalje stoji LoginScreen kao početna tačka.
          // Nakon što se korisnik uspješno prijavi unutar LoginScreen-a,
          // preusmjeri ga na ProjectScreen(user: state.user) umjesto na DashboardScreen.
          home: const LoginScreen(),
        ),
      ),
    );
  }
}
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'auth_cubit.dart';
import '../../project/presentation/project_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}


class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isDialogOpen = false;
  bool _skrijLozinku = true; 

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _otvoriMfaDijalog(BuildContext parentContext, String factorId, String? qrCodeUri) async {
    setState(() => _isDialogOpen = true);

    await showDialog(
      context: parentContext,
      barrierDismissible: false,
      builder: (context) {
        return BlocProvider.value(
          value: parentContext.read<AuthCubit>(),
          child: MfaEmailDialog(factorId: factorId, qrCodeUri: qrCodeUri),
        );
      },
    );

    if (mounted) {
      setState(() => _isDialogOpen = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC), // Svijetla, moderna podloga (Slate-50)
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
            child: BlocListener<AuthCubit, AuthState>(
              listener: (context, state) {
                if (state is AuthError && !_isDialogOpen) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(state.message), 
                      backgroundColor: Colors.redAccent,
                      behavior: SnackBarBehavior.floating,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  );
                } else if (state is AuthMfaRequired) {
                  if (!_isDialogOpen) {
                    _otvoriMfaDijalog(context, state.factorId, state.qrCodeUri);
                  }
                } else if (state is AuthSuccess) {
                  if (_isDialogOpen) {
                    Navigator.of(context).pop();
                  }

                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Dobrodošao nazad, ${state.user.fullName}!'),
                      behavior: SnackBarBehavior.floating,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  );

                  Navigator.of(context).pushReplacement(
                    MaterialPageRoute(
                      builder: (context) => ProjectScreen(user: state.user),
                    ),
                  );
                }
              },
              child: BlocBuilder<AuthCubit, AuthState>(
                buildWhen: (previous, current) => current is! AuthMfaRequired,
                builder: (context, state) {
                  final isLoading = state is AuthLoading;

                  return Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // MODERAN LOGO / ZAGLAVLJE
                      Container(
                        height: 80,
                        width: 80,
                        decoration: BoxDecoration(
                          color: Colors.indigo.shade50,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.insights_rounded, // Scrum AI simbolika
                          size: 44,
                          color: Colors.indigo,
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Scrum AI',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF0F172A), // Tamna Charcoal boja
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Prijavite se kako biste upravljali vašim agilnim projektima',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey.shade600,
                        ),
                      ),
                      const SizedBox(height: 40),

                      // INPUT POLJA UNUTAR FINOG KONTEJNERA (CARD-A)
                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.03),
                              blurRadius: 20,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        child: Column(
                          children: [
                            // Email Polje
                            TextField(
                              controller: _emailController,
                              keyboardType: TextInputType.emailAddress,
                              enabled: !isLoading,
                              style: const TextStyle(fontSize: 15),
                              decoration: InputDecoration(
                                labelText: 'Email adresa',
                                labelStyle: TextStyle(color: Colors.grey.shade600),
                                prefixIcon: const Icon(Icons.mail_outline_rounded, size: 22),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: BorderSide(color: Colors.grey.shade200),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: BorderSide(color: Colors.grey.shade200),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: const BorderSide(color: Colors.indigo, width: 2),
                                ),
                              ),
                            ),
                            const SizedBox(height: 20),

                            // Password Polje
                            TextField(
                              controller: _passwordController,
                              obscureText: _skrijLozinku,
                              enabled: !isLoading,
                              style: const TextStyle(fontSize: 15),
                              decoration: InputDecoration(
                                labelText: 'Lozinka',
                                labelStyle: TextStyle(color: Colors.grey.shade600),
                                prefixIcon: const Icon(Icons.lock_open_rounded, size: 22),
                                suffixIcon: IconButton(
                                  icon: Icon(
                                    _skrijLozinku ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                                    size: 22,
                                  ),
                                  onPressed: () => setState(() => _skrijLozinku = !_skrijLozinku),
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: BorderSide(color: Colors.grey.shade200),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: BorderSide(color: Colors.grey.shade200),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: const BorderSide(color: Colors.indigo, width: 2),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 30),

                      // DUGME ZA PRIJAVU
                      isLoading
                          ? const Center(child: CircularProgressIndicator(color: Colors.indigo))
                          : ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                minimumSize: const Size.fromHeight(56),
                                backgroundColor: Colors.indigo,
                                foregroundColor: Colors.white,
                                elevation: 2,
                                shadowColor: Colors.indigo.withOpacity(0.3),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              ),
                              onPressed: () {
                                context.read<AuthCubit>().loginUser(
                                      _emailController.text.trim(),
                                      _passwordController.text.trim(),
                                    );
                              },
                              child: const Text(
                                'Prijavi se',
                                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                              ),
                            ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}



class MfaEmailDialog extends StatefulWidget {
  final String factorId;
  final String? qrCodeUri;

  const MfaEmailDialog({
    super.key,
    required this.factorId,
    this.qrCodeUri,
  });

  @override
  State<MfaEmailDialog> createState() => _MfaEmailDialogState();
}

class _MfaEmailDialogState extends State<MfaEmailDialog> {
  final _codeController = TextEditingController();

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<AuthCubit, AuthState>(
      listener: (context, state) {
        if (state is AuthError) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.message), 
              backgroundColor: Colors.redAccent,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      },
      builder: (context, state) {
        final isLoading = state is AuthLoading;

        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          contentPadding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.blue.shade50,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.mark_email_unread_rounded, color: Colors.blue, size: 36),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Verifikacija u dva koraka',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                ),
                const SizedBox(height: 10),
                Text(
                  'Poslali smo vam 6-cifreni kod na e-mail adresu.\nUnesite ga ispod za potvrdu.',
                  style: TextStyle(fontSize: 13, color: Colors.grey.shade600, height: 1.4),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                TextField(
                  controller: _codeController,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  enabled: !isLoading,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 26, 
                    fontWeight: FontWeight.bold, 
                    letterSpacing: 10,
                    color: Colors.indigo,
                  ),
                  decoration: InputDecoration(
                    hintText: '000000',
                    hintStyle: TextStyle(color: Colors.grey.shade300, letterSpacing: 10),
                    counterText: '',
                    filled: true,
                    fillColor: Colors.grey.shade50,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: Colors.grey.shade200),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: Colors.grey.shade200),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(color: Colors.indigo, width: 2),
                    ),
                  ),
                ),
              ],
            ),
          ),
          actionsAlignment: MainAxisAlignment.spaceEvenly,
          actions: [
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: Colors.grey.shade600,
                minimumSize: const Size(100, 44),
              ),
              onPressed: isLoading ? null : () => Navigator.of(context).pop(),
              child: const Text('Otkaži', style: TextStyle(fontWeight: FontWeight.w600)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.indigo,
                foregroundColor: Colors.white,
                minimumSize: const Size(140, 44),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                elevation: 0,
              ),
              onPressed: isLoading
                  ? null
                  : () {
                      final unetiKod = _codeController.text.trim();
                      if (unetiKod.length == 6) {
                        context.read<AuthCubit>().verifyMfaCode(
                              factorId: widget.factorId,
                              qrCodeUri: widget.qrCodeUri ?? '',
                              code: unetiKod,
                            );
                      }
                    },
              child: isLoading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                    )
                  : const Text('Potvrdi', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    );
  }
}
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/app_theme.dart';

class AuthGate extends StatelessWidget {
  const AuthGate({
    super.key,
    required this.auth,
    required this.signedInBuilder,
  });

  final GoTrueClient auth;
  final WidgetBuilder signedInBuilder;

  @override
  Widget build(BuildContext context) => StreamBuilder<AuthState>(
    stream: auth.onAuthStateChange,
    builder: (context, snapshot) {
      final session = snapshot.data?.session ?? auth.currentSession;
      return AnimatedSwitcher(
        duration: const Duration(milliseconds: 240),
        child: session == null
            ? GoogleAuthScreen(key: const ValueKey('auth'), auth: auth)
            : KeyedSubtree(
                key: ValueKey(session.user.id),
                child: signedInBuilder(context),
              ),
      );
    },
  );
}

class GoogleAuthScreen extends StatefulWidget {
  const GoogleAuthScreen({super.key, required this.auth});

  final GoTrueClient auth;

  @override
  State<GoogleAuthScreen> createState() => _GoogleAuthScreenState();
}

class _GoogleAuthScreenState extends State<GoogleAuthScreen> {
  bool _loading = false;
  String? _error;

  Future<void> _continueWithGoogle() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (kIsWeb) {
        await widget.auth.signInWithOAuth(OAuthProvider.google);
      } else {
        final account = await GoogleSignIn.instance.authenticate();
        final idToken = account.authentication.idToken;
        if (idToken == null) {
          throw const AuthException('Token Google tidak tersedia.');
        }
        await widget.auth.signInWithIdToken(
          provider: OAuthProvider.google,
          idToken: idToken,
        );
      }
    } catch (error) {
      if (mounted) {
        final details = error.toString().toLowerCase();
        final message = details.contains('initialize')
            ? 'Web Client ID Google belum dipasang. Jalankan aplikasi dengan --dart-define=GOOGLE_WEB_CLIENT_ID=...'
            : details.contains('canceled') || details.contains('cancelled')
            ? 'Login dibatalkan.'
            : 'Login Google gagal. Pastikan OAuth Client Android dan SHA-1 sudah terdaftar di Google Cloud.';
        setState(() => _error = message);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(26),
                  child: Image.asset(
                    'assets/dompet_bulanan_logo.png',
                    width: 92,
                    height: 92,
                    cacheWidth: 276,
                    cacheHeight: 276,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(height: 26),
                Text(
                  'Dompet Bulanan',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 10),
                const Text(
                  'Masuk atau buat akun untuk menyimpan transaksi dengan aman. Setelah login pertama, aplikasi tetap dapat dibuka tanpa internet.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.muted, height: 1.5),
                ),
                const SizedBox(height: 34),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: FilledButton.icon(
                    onPressed: _loading ? null : _continueWithGoogle,
                    icon: _loading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text(
                            'G',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                    label: Text(
                      _loading
                          ? 'Membuka Google...'
                          : 'Lanjutkan dengan Google',
                    ),
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 14),
                  Text(
                    _error!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.expense),
                  ),
                ],
                const SizedBox(height: 20),
                const Text(
                  'Perubahan saat offline disimpan di ponsel dan dikirim otomatis ketika internet kembali.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.muted, fontSize: 11),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

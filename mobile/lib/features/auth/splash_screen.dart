import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../core/session_storage.dart';
import '../../main.dart';
import '../home/main_shell.dart';
import 'auth_service.dart';
import 'login_screen.dart';

/// Screen 1: Checks for a saved session on startup and redirects accordingly.
///
/// Shows "Connecting..." status text while refreshing `/auth/me`, and offers
/// Retry / Continue offline actions if the network is unreachable.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  UserSession? _savedSession;
  String? _offlineMessage;
  bool _checking = true;

  @override
  void initState() {
    super.initState();
    _checkSession();
  }

  Future<void> _checkSession() async {
    setState(() {
      _checking = true;
      _offlineMessage = null;
    });

    final saved = await SessionStorage.load();
    if (!mounted) return;

    if (saved == null) {
      _goToLogin();
      return;
    }

    _savedSession = saved;

    try {
      final refreshed = await AuthService.refreshMe(saved);
      if (!mounted) return;
      _goToHome(refreshed);
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.statusCode == 401 || e.statusCode == 403) {
        await SessionStorage.clear();
        if (!mounted) return;
        _goToLogin();
      } else {
        setState(() {
          _checking = false;
          _offlineMessage = e.message;
        });
      }
    }
  }

  void _goToLogin() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
    );
  }

  void _goToHome(UserSession session) {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => MainShell(session: session)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: NovaColors.slate,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset(
                'assets/images/nova-logo.jpg',
                height: 110,
                fit: BoxFit.contain,
              ),
              const SizedBox(height: 28),
              if (_checking) ...[
                const CircularProgressIndicator(color: NovaColors.gold),
                const SizedBox(height: 16),
                Text(
                  'Connecting...',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.78),
                    fontSize: 13.5,
                  ),
                ),
              ] else ...[
                Text(
                  _offlineMessage ?? 'Unable to reach the server.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 20),
                Wrap(
                  spacing: 12,
                  runSpacing: 10,
                  alignment: WrapAlignment.center,
                  children: [
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: NovaColors.gold,
                        foregroundColor: NovaColors.slate,
                      ),
                      onPressed: _checkSession,
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: const Text('Retry'),
                    ),
                    if (_savedSession != null)
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: NovaColors.gold),
                        ),
                        onPressed: () => _goToHome(_savedSession!),
                        child: const Text('Continue Offline'),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

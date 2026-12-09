import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../core/session_storage.dart';
import '../../main.dart';
import '../home/main_shell.dart';
import 'auth_service.dart';
import 'login_screen.dart';

/// Screen 1: Checks for a saved session on startup and redirects accordingly.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _checkSession();
  }

  Future<void> _checkSession() async {
    final saved = await SessionStorage.load();
    if (!mounted) return;

    if (saved == null) {
      _goToLogin();
      return;
    }

    // Try refreshing role/permissions from the server; keep saved session if offline.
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
        // Offline or temporary server error: continue with cached session.
        _goToHome(saved);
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
              const CircularProgressIndicator(
                color: NovaColors.gold,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

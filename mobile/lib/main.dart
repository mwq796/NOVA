import 'package:flutter/material.dart';

import 'core/api_client.dart';
import 'core/session_storage.dart';
import 'features/auth/login_screen.dart';
import 'features/auth/splash_screen.dart';

final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();
final GlobalKey<ScaffoldMessengerState> rootMessengerKey =
    GlobalKey<ScaffoldMessengerState>();

void main() {
  // Global 401 handler: clear expired session and return user to LoginScreen.
  ApiClient.onUnauthorized = () async {
    await SessionStorage.clear();
    rootNavigatorKey.currentState?.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
    rootMessengerKey.currentState?.showSnackBar(
      const SnackBar(
        content: Text('Session expired, please sign in again.'),
      ),
    );
  };
  runApp(const NovaApp());
}

/// NOVA brand colors matching novaasia.org:
/// - Midnight Slate (#1B232B)
/// - Editorial Gold (#C5A267)
/// - Warm Paper (#F8F7F4)
class NovaColors {
  static const slate = Color(0xFF1B232B);
  static const gold = Color(0xFFC5A267);
  static const paper = Color(0xFFF8F7F4);
  static const border = Color(0xFFE6E2D8);
}

class NovaApp extends StatelessWidget {
  const NovaApp({super.key});

  @override
  Widget build(BuildContext context) {
    // Override container colors explicitly so Material seed generation never
    // leaks off-brand blue/lavender tints into FABs, chips, or banners.
    final colorScheme = ColorScheme.fromSeed(
      seedColor: NovaColors.slate,
      primary: NovaColors.slate,
      onPrimary: NovaColors.gold,
      primaryContainer: NovaColors.slate,
      onPrimaryContainer: NovaColors.gold,
      secondary: NovaColors.gold,
      onSecondary: NovaColors.slate,
      secondaryContainer: NovaColors.gold.withValues(alpha: 0.16),
      onSecondaryContainer: NovaColors.slate,
      tertiaryContainer: NovaColors.paper,
      onTertiaryContainer: NovaColors.slate,
      surface: Colors.white,
      onSurface: NovaColors.slate,
    );

    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(10),
    );

    return MaterialApp(
      title: 'NOVA',
      navigatorKey: rootNavigatorKey,
      scaffoldMessengerKey: rootMessengerKey,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: colorScheme,
        scaffoldBackgroundColor: NovaColors.paper,
        appBarTheme: const AppBarTheme(
          backgroundColor: NovaColors.slate,
          foregroundColor: Colors.white,
          elevation: 0,
          centerTitle: false,
        ),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: NovaColors.border),
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: NovaColors.slate,
            foregroundColor: NovaColors.gold,
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 20),
            shape: buttonShape,
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: NovaColors.slate,
            side: const BorderSide(color: NovaColors.slate),
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 20),
            shape: buttonShape,
          ),
        ),
        floatingActionButtonTheme: FloatingActionButtonThemeData(
          backgroundColor: NovaColors.slate,
          foregroundColor: NovaColors.gold,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: Colors.white,
          indicatorColor: NovaColors.gold.withValues(alpha: 0.25),
          labelTextStyle: WidgetStateProperty.resolveWith((states) {
            final isSelected = states.contains(WidgetState.selected);
            return TextStyle(
              fontSize: 11.5,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              color: isSelected
                  ? NovaColors.slate
                  : NovaColors.slate.withValues(alpha: 0.65),
            );
          }),
          iconTheme: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return const IconThemeData(color: NovaColors.slate);
            }
            return IconThemeData(color: NovaColors.slate.withValues(alpha: 0.55));
          }),
        ),
        inputDecorationTheme: InputDecorationTheme(
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: NovaColors.border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: NovaColors.gold, width: 1.5),
          ),
        ),
      ),
      home: const SplashScreen(),
    );
  }
}

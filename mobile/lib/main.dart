import 'package:flutter/material.dart';

import 'features/auth/splash_screen.dart';

void main() {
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
    final colorScheme = ColorScheme.fromSeed(
      seedColor: NovaColors.slate,
      primary: NovaColors.slate,
      secondary: NovaColors.gold,
      surface: Colors.white,
    );

    return MaterialApp(
      title: 'NOVA',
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
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: Colors.white,
          indicatorColor: NovaColors.gold.withValues(alpha: 0.25),
          iconTheme: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return const IconThemeData(color: NovaColors.slate);
            }
            return const IconThemeData(color: Colors.black54);
          }),
        ),
      ),
      home: const SplashScreen(),
    );
  }
}

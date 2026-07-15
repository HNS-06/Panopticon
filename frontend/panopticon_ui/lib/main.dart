import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'panopticon_state.dart';
import 'screens/connect_screen.dart';

void main() {
  runApp(
    ChangeNotifierProvider(
      create: (_) => PanopticonState(),
      child: const PanopticonApp(),
    ),
  );
}

class PanopticonApp extends StatelessWidget {
  const PanopticonApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final state = Provider.of<PanopticonState>(context);
    
    // Choose theme specs based on state
    Color primaryColor = const Color(0xFF39FF14); // Green
    Color secondaryColor = const Color(0xFFFFB300); // Amber
    Color bgColor = const Color(0xFF030303);
    Color cardColor = const Color(0xFF0E0E0E);

    if (state.themeMode == 'amber') {
      primaryColor = const Color(0xFFFFB300);
      secondaryColor = const Color(0xFFFF3D00); // Red-Orange
      bgColor = const Color(0xFF070400);
      cardColor = const Color(0xFF120B02);
    } else if (state.themeMode == 'blue') {
      primaryColor = const Color(0xFF00E5FF);
      secondaryColor = const Color(0xFFD500F9); // Pink/Purple
      bgColor = const Color(0xFF000814);
      cardColor = const Color(0xFF00122C);
    }

    return MaterialApp(
      title: 'Panopticon Console',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: bgColor,
        primaryColor: primaryColor,
        colorScheme: ColorScheme.dark(
          primary: primaryColor,
          secondary: secondaryColor,
          surface: cardColor,
          background: bgColor,
          error: const Color(0xFFFF2E2E),
        ),
        textTheme: TextTheme(
          displayLarge: TextStyle(fontFamily: 'monospace', color: primaryColor, fontWeight: FontWeight.bold),
          bodyLarge: const TextStyle(fontFamily: 'monospace', color: Colors.white, fontSize: 13),
          bodyMedium: const TextStyle(fontFamily: 'monospace', color: Colors.grey, fontSize: 12),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFF0A0A0A),
          border: OutlineInputBorder(
            borderSide: BorderSide(color: primaryColor, width: 1.5),
          ),
          enabledBorder: const OutlineInputBorder(
            borderSide: BorderSide(color: Colors.grey, width: 1.0),
          ),
          focusedBorder: OutlineInputBorder(
            borderSide: BorderSide(color: primaryColor, width: 2.0),
          ),
          labelStyle: const TextStyle(fontFamily: 'monospace', color: Colors.grey),
        ),
      ),
      home: const ConnectScreen(),
    );
  }
}

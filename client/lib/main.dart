import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'auth_gate.dart';

void main() => runApp(const FundbueroApp());

class FundbueroApp extends StatelessWidget {
  const FundbueroApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Digitales Fundbüro',
    debugShowCheckedModeBanner: false,
    locale: const Locale('de'),
    supportedLocales: const [Locale('de')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF14634D)),
      scaffoldBackgroundColor: const Color(0xFFF5F7F6),
      useMaterial3: true,
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(),
        filled: true,
        fillColor: Colors.white,
      ),
    ),
    home: const AuthGate(),
  );
}

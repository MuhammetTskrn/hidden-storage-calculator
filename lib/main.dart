import 'package:flutter/material.dart';
import 'package:hesap_makinesi/screens/calculator_screen.dart';
import 'package:hesap_makinesi/services/vault_service.dart';
import 'package:hesap_makinesi/services/theme_service.dart';
import 'package:provider/provider.dart';

void main() {
  runApp(
    ChangeNotifierProvider(
      create: (_) => ThemeService(),
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final themeService = Provider.of<ThemeService>(context);
    
    return MaterialApp(
      title: 'Hesap Makinesi',
      theme: themeService.lightTheme,
      darkTheme: themeService.darkTheme,
      themeMode: themeService.isDarkMode ? ThemeMode.dark : ThemeMode.light,
      home: const CalculatorScreen(),
      debugShowCheckedModeBanner: false,
    );
  }
}
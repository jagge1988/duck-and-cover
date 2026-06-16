import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'logic/game_controller.dart';
import 'ui/theme.dart';
import 'ui/home_screen.dart';

import 'package:firebase_core/firebase_core.dart';
import 'firebase_config.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (FirebaseConfig.isConfigured) {
    try {
      await Firebase.initializeApp(options: FirebaseConfig.firebaseOptions);
    } catch (e) {
      debugPrint('Fehler bei der Firebase-Initialisierung: $e');
    }
  }
  runApp(
    ChangeNotifierProvider(
      create: (context) => GameController(),
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Duck and Cover',
      debugShowCheckedModeBanner: false,
      theme: GameTheme.themeData,
      home: const HomeScreen(),
    );
  }
}

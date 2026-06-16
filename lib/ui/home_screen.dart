import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../logic/game_controller.dart';
import '../firebase_config.dart';
import '../version.dart';
import 'theme.dart';
import 'game_screen.dart';
import 'multiplayer_lobby_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _botCount = 3;
  String _difficulty = 'medium';
  String _duckFamily = GameController.duckFamilies[0];
  bool _sameStartingCards = false;

  void _showVersionDialog(BuildContext context) {
    final isFirebase = FirebaseConfig.isConfigured;
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: GameTheme.darkBlueBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: Color(0x3300ADB5), width: 1.5),
        ),
        title: const Row(
          children: [
            Text('🦆', style: TextStyle(fontSize: 28)),
            SizedBox(width: 12),
            Text(
              'Projekt-Information',
              style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Duck & Cover',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: GameTheme.primaryTeal),
            ),
            const SizedBox(height: 8),
            Text(
              'Aktuelle Version: $kAppVersion',
              style: const TextStyle(color: Colors.white70),
            ),
            const SizedBox(height: 16),
            const Divider(color: Colors.white10),
            const SizedBox(height: 12),
            Row(
              children: [
                const Text('Multiplayer-Status: ', style: TextStyle(color: Colors.grey, fontSize: 13)),
                Text(
                  isFirebase ? 'Live (Firebase)' : 'Demo / Mock-Modus',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: isFirebase ? Colors.greenAccent : Colors.orangeAccent,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Diese Version enthält optimierte mobile Layouts und eine verbesserte Multiplayer-Synchronisation.',
              style: TextStyle(color: Colors.grey, fontSize: 12, height: 1.4),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('SCHLIESSEN', style: TextStyle(color: GameTheme.primaryTeal, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = Provider.of<GameController>(context, listen: false);

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF0F262F), GameTheme.darkBlueBg],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 500),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Bubble animation container
                    const Center(
                      child: Text(
                        '🦆',
                        style: TextStyle(fontSize: 84),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Center(
                      child: Text(
                        'DUCK & COVER',
                        style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w900,
                          letterSpacing: 3,
                          color: GameTheme.textLight,
                          shadows: [
                            const Shadow(
                              color: GameTheme.secondaryBlue,
                              offset: Offset(0, 4),
                              blurRadius: 12,
                            ),
                          ],
                        ),
                      ),
                    ),
                    Center(
                      child: Text(
                        'Die digitale Badewannen-Schlacht',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: GameTheme.secondaryBlue,
                          letterSpacing: 1,
                        ),
                      ),
                    ),
                    const SizedBox(height: 48),

                    // Game Configuration Card
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Spieler-Konfiguration',
                              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                color: GameTheme.primaryTeal,
                              ),
                            ),
                            const Divider(color: Color(0x3300ADB5), height: 24),

                            // Opponents Selection
                            const Text('Gegner (Bots):', style: TextStyle(fontWeight: FontWeight.bold)),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: List.generate(5, (index) {
                                final count = index + 1;
                                final isSelected = _botCount == count;
                                return ChoiceChip(
                                  label: Text('$count'),
                                  selected: isSelected,
                                  onSelected: (val) {
                                    if (val) setState(() => _botCount = count);
                                  },
                                  selectedColor: GameTheme.primaryTeal,
                                  labelStyle: TextStyle(
                                    color: isSelected ? Colors.black : Colors.white,
                                    fontWeight: FontWeight.bold,
                                  ),
                                );
                              }),
                            ),
                            const SizedBox(height: 20),

                            // Difficulty Selection
                            const Text('Schwierigkeit des Bots:', style: TextStyle(fontWeight: FontWeight.bold)),
                            const SizedBox(height: 8),
                            DropdownButtonFormField<String>(
                              value: _difficulty,
                              decoration: InputDecoration(
                                filled: true,
                                fillColor: Colors.black.withOpacity(0.2),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                              items: const [
                                DropdownMenuItem(value: 'easy', child: Text('Einfach (Zufällig & Gierig)')),
                                DropdownMenuItem(value: 'medium', child: Text('Mittel (1-Schritt-Heuristik)')),
                                DropdownMenuItem(value: 'hard', child: Text('Schwer (ML-tuned Expectimax)')),
                                DropdownMenuItem(value: 'neural', child: Text('KI (Neuronales Netz)')),
                                DropdownMenuItem(value: 'neural_raw', child: Text('KI (Neuronales Netz - Rohdaten)')),
                                DropdownMenuItem(value: 'neural_cnn', child: Text('KI (Neuronales Netz - CNN Q-Learning)')),
                              ],
                              onChanged: (val) {
                                if (val != null) setState(() => _difficulty = val);
                              },
                            ),
                            const SizedBox(height: 20),

                            // Duck Family Selection
                            const Text('Deine Enten-Familie (Design):', style: TextStyle(fontWeight: FontWeight.bold)),
                            const SizedBox(height: 8),
                            DropdownButtonFormField<String>(
                              value: _duckFamily,
                              decoration: InputDecoration(
                                filled: true,
                                fillColor: Colors.black.withOpacity(0.2),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                              items: GameController.duckFamilies.map((family) {
                                return DropdownMenuItem(value: family, child: Text(family));
                              }).toList(),
                              onChanged: (val) {
                                if (val != null) setState(() => _duckFamily = val);
                              },
                            ),
                            const SizedBox(height: 16),

                            // Same Starting Pattern Toggle
                            SwitchListTile(
                              title: const Text(
                                'Gleiches Start-Muster 🦆',
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                              ),
                              subtitle: const Text(
                                'Alle Spieler erhalten zu Rundenbeginn dasselbe Kartenraster.',
                                style: TextStyle(fontSize: 11, color: Colors.grey),
                              ),
                              value: _sameStartingCards,
                              onChanged: (val) {
                                setState(() => _sameStartingCards = val);
                              },
                              activeColor: GameTheme.primaryTeal,
                              activeTrackColor: GameTheme.primaryTeal.withOpacity(0.3),
                              inactiveThumbColor: Colors.grey,
                              inactiveTrackColor: Colors.white10,
                              contentPadding: EdgeInsets.zero,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 32),

                    // Play Button
                    ElevatedButton(
                      onPressed: () {
                        controller.startGame(
                          botCount: _botCount,
                          difficulty: _difficulty,
                          humanFamily: _duckFamily,
                          sameStartingCards: _sameStartingCards,
                        );
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (context) => const GameScreen()),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: GameTheme.secondaryBlue,
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(vertical: 18),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        elevation: 12,
                        shadowColor: GameTheme.secondaryBlue.withOpacity(0.4),
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.play_circle_fill, size: 28),
                          SizedBox(width: 12),
                          Text(
                            'JETZT SPIELEN',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Multiplayer Lobby Button
                    OutlinedButton(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (context) => const MultiplayerLobbyScreen()),
                        );
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: GameTheme.primaryTeal,
                        side: const BorderSide(color: GameTheme.primaryTeal, width: 2),
                        padding: const EdgeInsets.symmetric(vertical: 18),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.people_alt, size: 28),
                          SizedBox(width: 12),
                          Text(
                            'MIT FREUNDEN SPIELEN',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Version display text
                    Center(
                      child: GestureDetector(
                        onTap: () => _showVersionDialog(context),
                        child: Text(
                          'Version $kAppVersion',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.white38,
                            decoration: TextDecoration.underline,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

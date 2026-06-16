import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:confetti/confetti.dart';
import '../logic/game_controller.dart';
import '../models/player.dart';
import 'theme.dart';
import 'home_screen.dart';
import 'history_analysis_screen.dart';

class GameOverScreen extends StatefulWidget {
  const GameOverScreen({super.key});

  @override
  State<GameOverScreen> createState() => _GameOverScreenState();
}

class _GameOverScreenState extends State<GameOverScreen> {
  late ConfettiController _confettiController;
  bool _humanWon = false;

  @override
  void initState() {
    super.initState();
    _confettiController = ConfettiController(duration: const Duration(seconds: 5));

    // Determine if human player won
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final controller = Provider.of<GameController>(context, listen: false);
      final sorted = List<Player>.from(controller.gameState.players)..sort((a, b) {
        final cmp = a.totalScore.compareTo(b.totalScore);
        if (cmp != 0) return cmp;
        return a.grid.occupiedPositions.length.compareTo(b.grid.occupiedPositions.length);
      });

      if (sorted.first.id == 'human_1') {
        setState(() {
          _humanWon = true;
        });
        _confettiController.play();
      }
    });
  }

  @override
  void dispose() {
    _confettiController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = Provider.of<GameController>(context);
    final players = controller.gameState.players;

    // Sort players by total score (lowest is best)
    final sortedPlayers = List<Player>.from(players)..sort((a, b) {
      final cmp = a.totalScore.compareTo(b.totalScore);
      if (cmp != 0) return cmp;
      return a.grid.occupiedPositions.length.compareTo(b.grid.occupiedPositions.length);
    });

    final winner = sortedPlayers.first;

    return Scaffold(
      body: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF0C191E), GameTheme.darkBlueBg],
              ),
            ),
            child: SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 550),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Title / Trophy Icon
                        Center(
                          child: Text(
                            _humanWon ? '🏆' : '💀',
                            style: const TextStyle(fontSize: 80),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Center(
                          child: Text(
                            _humanWon ? 'SIEGER!' : 'SPIEL BEENDET',
                            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                              fontWeight: FontWeight.w900,
                              letterSpacing: 2,
                              color: _humanWon ? GameTheme.accentAmber : GameTheme.textLight,
                            ),
                          ),
                        ),
                        Center(
                          child: Text(
                            _humanWon
                                ? 'Du hast die Badewannen-Schlacht gewonnen!'
                                : '${winner.name} gewinnt mit ${winner.totalScore} Punkten.',
                            style: const TextStyle(color: Colors.grey, fontSize: 16),
                            textAlign: TextAlign.center,
                          ),
                        ),
                        const SizedBox(height: 32),

                        // Leaderboard Card
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Rangliste',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: GameTheme.primaryTeal,
                                  ),
                                ),
                                const Divider(color: Color(0x3300ADB5), height: 24),
                                
                                // Leaderboard List
                                ...List.generate(sortedPlayers.length, (index) {
                                  final player = sortedPlayers[index];
                                  final isWinner = index == 0;
                                  final isHuman = player.id == 'human_1';

                                  return Container(
                                    margin: const EdgeInsets.only(bottom: 12),
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: isWinner
                                          ? GameTheme.accentAmber.withOpacity(0.08)
                                          : (isHuman
                                              ? GameTheme.primaryTeal.withOpacity(0.08)
                                              : Colors.white.withOpacity(0.02)),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: isWinner
                                            ? GameTheme.accentAmber.withOpacity(0.3)
                                            : (isHuman
                                                ? GameTheme.primaryTeal.withOpacity(0.3)
                                                : Colors.transparent),
                                        width: 1.5,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        // Rank Badge
                                        Container(
                                          width: 32,
                                          height: 32,
                                          decoration: BoxDecoration(
                                            color: isWinner
                                                ? GameTheme.accentAmber
                                                : (index == 1
                                                    ? Colors.grey
                                                    : (index == 2
                                                        ? const Color(0xFFCD7F32)
                                                        : Colors.black.withOpacity(0.3))),
                                            shape: BoxShape.circle,
                                          ),
                                          child: Center(
                                            child: Text(
                                              '${index + 1}',
                                              style: TextStyle(
                                                color: index <= 2 ? Colors.black : Colors.white,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 16),

                                        // Player Name and Theme
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                children: [
                                                  Text(
                                                    player.name,
                                                    style: TextStyle(
                                                      fontWeight: FontWeight.bold,
                                                      fontSize: 16,
                                                      color: isHuman ? GameTheme.primaryTeal : GameTheme.textLight,
                                                    ),
                                                  ),
                                                  if (isWinner) ...[
                                                    const SizedBox(width: 6),
                                                    const Text('👑', style: TextStyle(fontSize: 14)),
                                                  ],
                                                ],
                                              ),
                                              Text(
                                                '${player.duckFamily} • R1: ${player.roundScores[0]} | R2: ${player.roundScores[1]} | R3: ${player.roundScores[2]}',
                                                style: const TextStyle(fontSize: 12, color: Colors.grey),
                                              ),
                                            ],
                                          ),
                                        ),

                                        // Final Score
                                        Column(
                                          crossAxisAlignment: CrossAxisAlignment.end,
                                          children: [
                                            Text(
                                              '${player.totalScore}',
                                              style: TextStyle(
                                                fontSize: 20,
                                                fontWeight: FontWeight.w900,
                                                color: isWinner ? GameTheme.accentAmber : GameTheme.textLight,
                                              ),
                                            ),
                                            const Text('Punkte', style: TextStyle(fontSize: 9, color: Colors.grey)),
                                          ],
                                        ),
                                      ],
                                    ),
                                  );
                                }),
                              ],
                            ),
                          ),
                        ),
                        // Game Analysis Button
                        ElevatedButton(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (context) => const HistoryAnalysisScreen()),
                            );
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: GameTheme.secondaryBlue,
                            foregroundColor: Colors.black,
                            padding: const EdgeInsets.symmetric(vertical: 18),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            elevation: 8,
                          ),
                          child: const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.analytics),
                              SizedBox(width: 8),
                              Text(
                                'SPIEL-ANALYSE ANSEHEN 📊',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Back to Home Button
                        ElevatedButton(
                          onPressed: () {
                            if (controller.isMultiplayer) {
                              controller.leaveMultiplayerRoom();
                            }
                            Navigator.pushAndRemoveUntil(
                              context,
                              MaterialPageRoute(builder: (context) => const HomeScreen()),
                              (route) => false,
                            );
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: GameTheme.primaryTeal,
                            foregroundColor: Colors.black,
                            padding: const EdgeInsets.symmetric(vertical: 18),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            elevation: 8,
                          ),
                          child: const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.home),
                              SizedBox(width: 8),
                              Text(
                                'ZURÜCK ZUM HAUPTMENÜ',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Confetti widget
          Align(
            alignment: Alignment.topCenter,
            child: ConfettiWidget(
              confettiController: _confettiController,
              blastDirectionality: BlastDirectionality.explosive,
              shouldLoop: false,
              colors: const [
                GameTheme.primaryTeal,
                GameTheme.secondaryBlue,
                GameTheme.accentAmber,
                Colors.pinkAccent,
                Colors.purpleAccent,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../logic/game_controller.dart';
import '../models/game_state.dart';
import '../models/player.dart';
import '../models/player_grid.dart';
import '../ai/ai_explainer.dart';
import 'theme.dart';
import 'game_over_screen.dart';
import 'history_analysis_screen.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  Position? _selectedPosition;
  bool _showExplainer = true;
  final FocusNode _focusNode = FocusNode();

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = MediaQuery.of(context).size.width < 768;

    return Consumer<GameController>(
      builder: (context, controller, child) {
        final state = controller.gameState;
        final human = controller.humanPlayer;
        final activeVal = controller.gameState.currentCard != null
            ? controller.getActiveCardValueForPlayer(human, controller.gameState.currentCard!)
            : 0;

        final canQuack = (human.grid.findPositionOfNumber(activeVal) == null) &&
            controller.isWaitingForHuman &&
            state.phase != GamePhase.roundScoring &&
            state.phase != GamePhase.gameOver;

        // Auto-navigate to Game Over screen
        if (state.phase == GamePhase.gameOver) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (context) => const GameOverScreen()),
            );
          });
        }

        return KeyboardListener(
          focusNode: _focusNode,
          autofocus: true,
          onKeyEvent: (KeyEvent event) {
            if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.space) {
              if (canQuack) {
                controller.executeHumanQuack();
                setState(() {
                  _selectedPosition = null;
                });
              }
            }
          },
          child: Scaffold(
            key: _scaffoldKey,
          endDrawer: isMobile 
              ? Drawer(
                  backgroundColor: GameTheme.surfaceTeal,
                  child: SafeArea(
                    child: _buildSidebar(controller, isMobile: true),
                  ),
                )
              : null,
          appBar: AppBar(
            leading: IconButton(
              icon: const Icon(Icons.arrow_back),
              onPressed: () {
                if (controller.isMultiplayer) {
                  showDialog(
                    context: context,
                    builder: (context) => AlertDialog(
                      backgroundColor: GameTheme.darkBlueBg,
                      title: const Text('Spiel verlassen?', style: TextStyle(color: Colors.white)),
                      content: const Text('Möchtest du das Multiplayer-Spiel wirklich verlassen?', style: TextStyle(color: Colors.grey)),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('NEIN', style: TextStyle(color: GameTheme.secondaryBlue)),
                        ),
                        TextButton(
                          onPressed: () {
                            Navigator.pop(context);
                            controller.leaveMultiplayerRoom();
                            Navigator.pop(context);
                          },
                          child: const Text('JA', style: TextStyle(color: GameTheme.errorRed)),
                        ),
                      ],
                    ),
                  );
                } else {
                  Navigator.pop(context);
                }
              },
            ),
            title: Text(
              'Runde ${state.round}/3',
              style: TextStyle(
                fontWeight: FontWeight.bold, 
                fontSize: isMobile ? 18 : 22
              ),
            ),
            backgroundColor: Colors.transparent,
            elevation: 0,
            actions: [
              IconButton(
                icon: const Icon(Icons.history, color: GameTheme.primaryTeal),
                tooltip: 'Spiel-Analyse',
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => const HistoryAnalysisScreen()),
                  );
                },
              ),
              IconButton(
                icon: Icon(
                  (isMobile || _showExplainer) ? Icons.analytics : Icons.analytics_outlined, 
                  color: GameTheme.secondaryBlue
                ),
                tooltip: 'Strategie-Berater',
                onPressed: () {
                  if (isMobile) {
                    _scaffoldKey.currentState?.openEndDrawer();
                  } else {
                    setState(() {
                      _showExplainer = !_showExplainer;
                    });
                  }
                },
              ),
              Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Center(
                  child: Text(
                    'Punkte: ${human.totalScore}',
                    style: TextStyle(
                      fontSize: isMobile ? 15 : 18, 
                      fontWeight: FontWeight.bold, 
                      color: GameTheme.accentAmber
                    ),
                  ),
                ),
              ),
            ],
          ),
          body: Row(
            children: [
              // Main board area
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Opponents display row
                    _buildOpponentsBar(controller.opponents, controller.gameState.currentCard, isMobile),
                    
                    SizedBox(height: isMobile ? 8 : 16),
                    
                    // Central Bathtub area (Deck & Discard)
                    _buildCentralBathtub(controller, isMobile),

                    SizedBox(height: isMobile ? 8 : 16),

                    // Human player's title & score
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            isMobile ? 'DEINE WANNE' : 'DEINE BADEWANNE (${human.duckFamily})',
                            style: const TextStyle(
                              letterSpacing: 1.5,
                              fontWeight: FontWeight.bold,
                              color: GameTheme.primaryTeal,
                            ),
                          ),
                          Text(
                            'Sichtbar: ${human.grid.totalSplashPoints}💧',
                            style: const TextStyle(fontWeight: FontWeight.bold, color: GameTheme.accentAmber),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: isMobile ? 4 : 8),

                    // Human's 4x3 Grid
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: _buildGrid(human, activeVal, controller, isMobile),
                      ),
                    ),
                    
                    // Bottom actions bar
                    _buildBottomActionArea(human, activeVal, controller, isMobile),
                  ],
                ),
              ),

              // Sidebar strategy advisor (Only on desktop/landscape when toggled)
              if (!isMobile && _showExplainer)
                _buildSidebar(controller, isMobile: false),
            ],
          ),
        ),
      );
    },
  );
}

  // Sidebar widget for AI strategy explanation
  Widget _buildSidebar(GameController controller, {required bool isMobile}) {
    final human = controller.humanPlayer;
    final opponentClose = controller.opponents.any((b) => b.grid.occupiedPositions.length <= 2);
    final strategyAdvice = AIExplainer.getGeneralStrategyAdviceGerman(
      human.grid.occupiedPositions.length,
      human.grid.totalSplashPoints,
      opponentClose,
    );
    final deckAnalysis = AIExplainer.getDeckAnalysisGerman(controller.gameState);

    return Container(
      width: isMobile ? null : 320,
      decoration: BoxDecoration(
        color: GameTheme.surfaceTeal,
        border: isMobile 
            ? null 
            : const Border(left: BorderSide(color: Color(0x3300ADB5), width: 1.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.black.withOpacity(0.2),
            child: const Row(
              children: [
                Icon(Icons.psychology, color: GameTheme.primaryTeal, size: 28),
                SizedBox(width: 8),
                Text(
                  'KI-STRATEGIE-BERATER',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, letterSpacing: 1),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // Turn History Logs
                _buildLogPanel(controller.turnLogs),
                const SizedBox(height: 20),

                // AI Moves Explanations
                if (controller.botMoveExplanations.isNotEmpty) ...[
                  const Text(
                    'Entscheidungen der Bots:',
                    style: TextStyle(fontWeight: FontWeight.bold, color: GameTheme.primaryTeal),
                  ),
                  const SizedBox(height: 8),
                  ...controller.botMoveExplanations.entries.map((entry) {
                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.04),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            entry.key,
                            style: const TextStyle(fontWeight: FontWeight.bold, color: GameTheme.secondaryBlue),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            entry.value,
                            style: const TextStyle(fontSize: 13, height: 1.3),
                          ),
                        ],
                      ),
                    );
                  }),
                  const SizedBox(height: 20),
                ],

                // Deck analysis (card counting)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white.withOpacity(0.05)),
                  ),
                  child: Text(
                    deckAnalysis,
                    style: const TextStyle(fontSize: 13, height: 1.4),
                  ),
                ),
                const SizedBox(height: 20),

                // Strategy Advice
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: GameTheme.primaryTeal.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: GameTheme.primaryTeal.withOpacity(0.2)),
                  ),
                  child: Text(
                    strategyAdvice,
                    style: const TextStyle(fontSize: 13, height: 1.4),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Row showing opponent's minified grids with interactive popups
  Widget _buildOpponentsBar(List<Player> bots, int? currentCard, bool isMobile) {
    return Container(
      height: isMobile ? 120 : 180,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      color: Colors.black.withOpacity(0.15),
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: bots.length,
        itemBuilder: (context, index) {
          final bot = bots[index];
          return GestureDetector(
            onTap: () => _showOpponentDetailsDialog(context, bot),
            child: Container(
              width: isMobile ? 110 : 160,
              margin: EdgeInsets.only(
                right: 12, 
                top: isMobile ? 6 : 10, 
                bottom: isMobile ? 6 : 10
              ),
              padding: EdgeInsets.all(isMobile ? 6 : 10),
              decoration: BoxDecoration(
                color: GameTheme.cardGlass,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: bot.saidQuack
                      ? GameTheme.errorRed.withOpacity(0.4)
                      : GameTheme.secondaryBlue.withOpacity(0.2),
                  width: 1.5,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Bot info header
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          bot.name,
                          style: TextStyle(
                            fontWeight: FontWeight.bold, 
                            fontSize: isMobile ? 11 : 13
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(
                        '${bot.grid.occupiedPositions.length}🥞',
                        style: TextStyle(
                          fontSize: isMobile ? 10 : 11, 
                          color: GameTheme.secondaryBlue, 
                          fontWeight: FontWeight.bold
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Total: ${bot.totalScore} Pkt',
                        style: TextStyle(
                          fontSize: isMobile ? 8 : 10, 
                          color: Colors.grey
                        ),
                      ),
                      Text(
                        '${bot.grid.totalSplashPoints}💧',
                        style: TextStyle(
                          fontSize: isMobile ? 9 : 10, 
                          color: GameTheme.accentAmber, 
                          fontWeight: FontWeight.bold
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: isMobile ? 4 : 8),

                  // Mini Dynamic Grid Representation (min 4x3)
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.3),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Builder(
                        builder: (context) {
                          int minX = 0;
                          int maxX = 3;
                          int minY = 0;
                          int maxY = 2;

                          for (var pos in bot.grid.occupiedPositions) {
                            if (pos.x < minX) minX = pos.x;
                            if (pos.x > maxX) maxX = pos.x;
                            if (pos.y < minY) minY = pos.y;
                            if (pos.y > maxY) maxY = pos.y;
                          }

                          int cols = maxX - minX + 1;
                          int rows = maxY - minY + 1;

                          return LayoutBuilder(
                            builder: (context, constraints) {
                              final double parentWidth = constraints.maxWidth;
                              final double parentHeight = constraints.maxHeight;

                              const double spacing = 2.0;
                              const double cellAspectRatio = 1.2;

                              // Calculate size to fit constraints
                              final double maxWidthFit = (parentWidth - (cols - 1) * spacing) / cols;
                              final double maxHeightFit = ((parentHeight - (rows - 1) * spacing) / rows) * cellAspectRatio;

                              final double cellWidth = (maxWidthFit < maxHeightFit ? maxWidthFit : maxHeightFit).clamp(0.0, double.infinity);
                              final double cellHeight = cellWidth / cellAspectRatio;

                              final double gridWidth = cols * cellWidth + (cols - 1) * spacing;
                              final double gridHeight = rows * cellHeight + (rows - 1) * spacing;

                              return Center(
                                child: SizedBox(
                                  width: gridWidth,
                                  height: gridHeight,
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: List.generate(rows, (r) {
                                      final int y = minY + r;
                                      return Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: List.generate(cols, (c) {
                                          final int x = minX + c;
                                          final pos = Position(x, y);
                                          final stack = bot.grid.getStackAt(pos);

                                          Widget cellContent;

                                          if (stack == null) {
                                            cellContent = Container(
                                              decoration: BoxDecoration(
                                                color: Colors.white.withOpacity(0.02),
                                                borderRadius: BorderRadius.circular(3),
                                              ),
                                            );
                                          } else {
                                            final isCurrentCard = currentCard != null && 
                                                (stack.visibleNumber == currentCard || 
                                                 (currentCard == GameState.cardMax && 
                                                  stack.visibleNumber == bot.grid.stacks.values.fold<int>(-1, (m, s) => s.visibleNumber > m ? s.visibleNumber : m)));
                                            
                                            cellContent = Container(
                                              decoration: BoxDecoration(
                                                color: isCurrentCard 
                                                    ? GameTheme.secondaryBlue.withOpacity(0.3)
                                                    : GameTheme.primaryTeal.withOpacity(0.15),
                                                borderRadius: BorderRadius.circular(3),
                                                border: Border.all(
                                                  color: isCurrentCard 
                                                      ? GameTheme.secondaryBlue 
                                                      : GameTheme.primaryTeal.withOpacity(0.4),
                                                  width: 0.5,
                                                ),
                                              ),
                                              child: Center(
                                                child: Text(
                                                  '${stack.visibleNumber}',
                                                  style: TextStyle(
                                                    fontSize: isMobile ? 7 : 8,
                                                    fontWeight: FontWeight.bold,
                                                    color: isCurrentCard ? GameTheme.secondaryBlue : GameTheme.textLight,
                                                  ),
                                                ),
                                              ),
                                            );
                                          }

                                          return SizedBox(
                                            width: cellWidth,
                                            height: cellHeight,
                                            child: cellContent,
                                          );
                                        }),
                                      );
                                    }),
                                  ),
                                ),
                              );
                            },
                          );
                        }
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),

                  // Quack status indicator
                  if (bot.saidQuack)
                    Center(
                      child: Text(
                        '🦆 PASST ("Quack!")',
                        style: TextStyle(
                          fontSize: isMobile ? 8 : 9, 
                          color: GameTheme.errorRed, 
                          fontWeight: FontWeight.bold
                        ),
                      ),
                    )
                  else
                    Center(
                      child: Text(
                        'Tippen für Details',
                        style: TextStyle(
                          fontSize: isMobile ? 7 : 8, 
                          color: Colors.grey
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // Dialog showing detailed opponent board
  void _showOpponentDetailsDialog(BuildContext context, Player bot) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: GameTheme.surfaceTeal,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: const BorderSide(color: Color(0x3300ADB5), width: 1.5),
          ),
          title: Row(
            children: [
              const Text('🦆', style: TextStyle(fontSize: 28)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${bot.name}s Badewanne',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                    ),
                    Text(
                      'Thema: ${bot.duckFamily} • KI: ${bot.botDifficulty.toUpperCase()}',
                      style: const TextStyle(fontSize: 11, color: Colors.grey),
                    ),
                  ],
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 380,
            height: 380,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Quick stats summary
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      Column(
                        children: [
                          Text('${bot.grid.occupiedPositions.length}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: GameTheme.primaryTeal)),
                          const Text('Stapel übrig', style: TextStyle(fontSize: 10, color: Colors.grey)),
                        ],
                      ),
                      Column(
                        children: [
                          Text('${bot.grid.totalSplashPoints}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: GameTheme.accentAmber)),
                          const Text('Sichtbare Spritzer', style: TextStyle(fontSize: 10, color: Colors.grey)),
                        ],
                      ),
                      Column(
                        children: [
                          Text('${bot.totalScore}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: GameTheme.secondaryBlue)),
                          const Text('Gesamtpunkte', style: TextStyle(fontSize: 10, color: Colors.grey)),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // Dynamic Grid display (min 4x3)
                Expanded(
                  child: Builder(
                    builder: (context) {
                      int minX = 0;
                      int maxX = 3;
                      int minY = 0;
                      int maxY = 2;

                      for (var pos in bot.grid.occupiedPositions) {
                        if (pos.x < minX) minX = pos.x;
                        if (pos.x > maxX) maxX = pos.x;
                        if (pos.y < minY) minY = pos.y;
                        if (pos.y > maxY) maxY = pos.y;
                      }

                      int cols = maxX - minX + 1;
                      int rows = maxY - minY + 1;

                      return LayoutBuilder(
                        builder: (context, constraints) {
                          final double parentWidth = constraints.maxWidth;
                          final double parentHeight = constraints.maxHeight;

                          const double spacing = 8.0;
                          const double cellAspectRatio = 1.1;

                          // Calculate size to fit constraints
                          final double maxWidthFit = (parentWidth - (cols - 1) * spacing) / cols;
                          final double maxHeightFit = ((parentHeight - (rows - 1) * spacing) / rows) * cellAspectRatio;

                          final double cellWidth = (maxWidthFit < maxHeightFit ? maxWidthFit : maxHeightFit).clamp(0.0, double.infinity);
                          final double cellHeight = cellWidth / cellAspectRatio;

                          final double gridWidth = cols * cellWidth + (cols - 1) * spacing;
                          final double gridHeight = rows * cellHeight + (rows - 1) * spacing;

                          return Center(
                            child: SizedBox(
                              width: gridWidth,
                              height: gridHeight,
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: List.generate(rows, (r) {
                                  final int y = minY + r;
                                  return Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: List.generate(cols, (c) {
                                      final int x = minX + c;
                                      final pos = Position(x, y);
                                      final stack = bot.grid.getStackAt(pos);

                                      Widget cellContent;

                                      if (stack == null) {
                                        cellContent = Container(
                                          decoration: GameTheme.emptySlotDecoration,
                                        );
                                      } else {
                                        cellContent = Container(
                                          decoration: GameTheme.glassDecoration,
                                          child: Stack(
                                            children: [
                                              const Center(child: Text('🦆', style: TextStyle(fontSize: 22))),
                                              Positioned(
                                                top: 4,
                                                left: 6,
                                                child: Text(
                                                  '${stack.visibleNumber}',
                                                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                                                ),
                                              ),
                                              if (stack.size > 1)
                                                Positioned(
                                                  top: 4,
                                                  right: 6,
                                                  child: Container(
                                                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                                    decoration: BoxDecoration(
                                                      color: GameTheme.primaryTeal.withOpacity(0.8),
                                                      borderRadius: BorderRadius.circular(6),
                                                    ),
                                                    child: Text(
                                                      'x${stack.size}',
                                                      style: const TextStyle(fontSize: 8, fontWeight: FontWeight.bold, color: Colors.black),
                                                    ),
                                                  ),
                                                ),
                                              Positioned(
                                                bottom: 4,
                                                left: 0,
                                                right: 0,
                                                child: Row(
                                                  mainAxisAlignment: MainAxisAlignment.center,
                                                  children: List.generate(
                                                    stack.visibleSplashPoints,
                                                    (idx) => const Padding(
                                                      padding: EdgeInsets.symmetric(horizontal: 0.5),
                                                      child: Icon(Icons.water_drop, size: 8, color: GameTheme.secondaryBlue),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        );
                                      }

                                      return SizedBox(
                                        width: cellWidth,
                                        height: cellHeight,
                                        child: cellContent,
                                      );
                                    }),
                                  );
                                }),
                              ),
                            ),
                          );
                        },
                      );
                    }
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('SCHLIESSEN', style: TextStyle(color: GameTheme.primaryTeal, fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    );
  }

  // Central Bathtub display containing Captain Deck and Discard pile
  Widget _buildCentralBathtub(GameController controller, bool isMobile) {
    final state = controller.gameState;
    final String cardLabel = controller.gameState.currentCard != null
        ? _getCardLabelText(controller.gameState.currentCard!)
        : '?';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Container(
        height: isMobile ? 90 : 120,
        decoration: BoxDecoration(
          color: GameTheme.surfaceTeal,
          borderRadius: BorderRadius.circular(isMobile ? 12 : 20),
          border: Border.all(color: Colors.white.withOpacity(0.05)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.3),
              blurRadius: 16,
              offset: const Offset(0, 4),
            )
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            // Captain's Deck Card display
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'Kapitäns-Stapel', 
                  style: TextStyle(fontSize: isMobile ? 10 : 12, color: Colors.grey)
                ),
                SizedBox(height: isMobile ? 4 : 8),
                Container(
                  width: isMobile ? 70 : 90,
                  height: isMobile ? 45 : 60,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [GameTheme.primaryTeal, GameTheme.secondaryBlue],
                    ),
                    borderRadius: BorderRadius.circular(isMobile ? 8 : 12),
                    boxShadow: const [
                      BoxShadow(color: Colors.black26, blurRadius: 6, offset: Offset(0, 3)),
                    ],
                  ),
                  child: Center(
                    child: Text(
                      '${state.deck.length} übrig',
                      style: TextStyle(
                        color: Colors.black, 
                        fontWeight: FontWeight.bold, 
                        fontSize: isMobile ? 11 : 13
                      ),
                    ),
                  ),
                ),
              ],
            ),

            // Current Drawn Card
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'Gezogene Karte', 
                  style: TextStyle(fontSize: isMobile ? 10 : 12, color: Colors.grey)
                ),
                SizedBox(height: isMobile ? 4 : 8),
                Container(
                  width: isMobile ? 80 : 100,
                  height: isMobile ? 52 : 70,
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.4),
                    borderRadius: BorderRadius.circular(isMobile ? 8 : 12),
                    border: Border.all(
                      color: GameTheme.secondaryBlue.withOpacity(0.3), 
                      width: 1.5
                    ),
                  ),
                  child: Center(
                    child: Text(
                      cardLabel,
                      style: TextStyle(
                        fontSize: isMobile ? 16 : 22,
                        fontWeight: FontWeight.w900,
                        color: GameTheme.secondaryBlue,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ],
            ),

            // Discard Pile
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'Abwurf-Stapel', 
                  style: TextStyle(fontSize: isMobile ? 10 : 12, color: Colors.grey)
                ),
                SizedBox(height: isMobile ? 4 : 8),
                Container(
                  width: isMobile ? 70 : 90,
                  height: isMobile ? 45 : 60,
                  decoration: BoxDecoration(
                    color: state.discardPile.isNotEmpty ? Colors.black.withOpacity(0.3) : Colors.transparent,
                    borderRadius: BorderRadius.circular(isMobile ? 8 : 12),
                    border: Border.all(
                      color: state.discardPile.length >= state.discardThreshold
                          ? GameTheme.errorRed
                          : Colors.white.withOpacity(0.1),
                      width: 1.5,
                    ),
                  ),
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          '${state.discardPile.length}/${state.discardThreshold}',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: state.discardPile.length >= state.discardThreshold
                                ? GameTheme.errorRed
                                : GameTheme.textLight,
                          ),
                        ),
                        const Text('Limit', style: TextStyle(fontSize: 9, color: Colors.grey)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // Renders the human player's dynamic grid
  Widget _buildGrid(Player human, int activeVal, GameController controller, bool isMobile) {
    final grid = human.grid;
    final Position? activePos = grid.findPositionOfNumber(activeVal);
    final List<Position> validMoves = _selectedPosition != null
        ? grid.getValidMovesForPosition(_selectedPosition!)
        : [];

    // Calculate dynamic bounding box (min 4x3)
    int minX = 0;
    int maxX = 3;
    int minY = 0;
    int maxY = 2;

    // Use occupied positions + all orthogonally adjacent empty positions
    // to define a stable coordinate box that does not jump on selection.
    final Set<Position> boundsPositions = {};
    boundsPositions.addAll(grid.occupiedPositions);
    for (var pos in grid.occupiedPositions) {
      for (var offset in [
        const Position(0, 1),
        const Position(0, -1),
        const Position(1, 0),
        const Position(-1, 0),
      ]) {
        boundsPositions.add(Position(pos.x + offset.x, pos.y + offset.y));
      }
    }

    for (var pos in boundsPositions) {
      if (pos.x < minX) minX = pos.x;
      if (pos.x > maxX) maxX = pos.x;
      if (pos.y < minY) minY = pos.y;
      if (pos.y > maxY) maxY = pos.y;
    }

    int cols = maxX - minX + 1;
    int rows = maxY - minY + 1;

    return LayoutBuilder(
      builder: (context, constraints) {
        final double parentWidth = constraints.maxWidth;
        final double parentHeight = constraints.maxHeight;

        final double spacing = isMobile ? 4.0 : 8.0;
        const double cellAspectRatio = 1.15;

        // Calculate size to fit constraints
        final double maxWidthFit = (parentWidth - (cols - 1) * spacing) / cols;
        final double maxHeightFit = ((parentHeight - (rows - 1) * spacing) / rows) * cellAspectRatio;

        final double cellWidth = (maxWidthFit < maxHeightFit ? maxWidthFit : maxHeightFit).clamp(0.0, double.infinity);
        final double cellHeight = cellWidth / cellAspectRatio;

        final double gridWidth = cols * cellWidth + (cols - 1) * spacing;
        final double gridHeight = rows * cellHeight + (rows - 1) * spacing;

        return Center(
          child: SizedBox(
            width: gridWidth,
            height: gridHeight,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: List.generate(rows, (r) {
                final int y = minY + r;
                return Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: List.generate(cols, (c) {
                    final int x = minX + c;
                    final pos = Position(x, y);
                    final stack = grid.getStackAt(pos);

                    final isSelected = _selectedPosition == pos;
                    final isActiveCard = activePos == pos;
                    final isValidDestination = validMoves.contains(pos);

                    Widget cellContent;

                    if (stack == null) {
                      // Empty slot representation
                      cellContent = GestureDetector(
                        onTap: () {
                          if (isValidDestination && _selectedPosition != null) {
                            controller.executeHumanMove(_selectedPosition!, pos);
                            setState(() {
                              _selectedPosition = null;
                            });
                          }
                        },
                        child: Container(
                          decoration: isValidDestination
                              ? GameTheme.highlightSlotDecoration
                              : GameTheme.emptySlotDecoration,
                          child: isValidDestination
                              ? const Center(child: Icon(Icons.arrow_downward, color: GameTheme.secondaryBlue, size: 24))
                              : null,
                        ),
                      );
                    } else {
                      // CardStack representation
                      cellContent = GestureDetector(
                        onTap: () {
                          if (isValidDestination && _selectedPosition != null) {
                            // Execute move
                            controller.executeHumanMove(_selectedPosition!, pos);
                            setState(() {
                              _selectedPosition = null;
                            });
                          } else if (isActiveCard && controller.isWaitingForHuman) {
                            // Select active card
                            setState(() {
                              _selectedPosition = isSelected ? null : pos;
                            });
                          } else {
                            // Deselect
                            setState(() {
                              _selectedPosition = null;
                            });
                          }
                        },
                        child: Container(
                          decoration: isSelected
                              ? GameTheme.activeGlassDecoration
                              : (isValidDestination
                                  ? GameTheme.highlightSlotDecoration
                                  : (isActiveCard && controller.isWaitingForHuman
                                      ? BoxDecoration(
                                          color: GameTheme.secondaryBlue.withOpacity(0.05),
                                          borderRadius: BorderRadius.circular(16),
                                          border: Border.all(color: GameTheme.secondaryBlue.withOpacity(0.4), width: 1.5),
                                        )
                                      : GameTheme.glassDecoration)),
                          child: Stack(
                            children: [
                              // Cute Rubber Duck illustration
                              Center(
                                child: Padding(
                                  padding: EdgeInsets.only(bottom: isMobile ? 4.0 : 8.0),
                                  child: Text('🦆', style: TextStyle(fontSize: isMobile ? 22 : 30)),
                                ),
                              ),

                              // Large Card Number
                              Positioned(
                                top: isMobile ? 4 : 6,
                                left: isMobile ? 6 : 10,
                                child: Text(
                                  '${stack.visibleNumber}',
                                  style: TextStyle(
                                    fontSize: isMobile ? 12 : 16,
                                    fontWeight: FontWeight.w900,
                                    color: isActiveCard && controller.isWaitingForHuman
                                        ? GameTheme.secondaryBlue
                                        : GameTheme.textLight,
                                  ),
                                ),
                              ),

                              // Stack Size Badge (if size > 1)
                              if (stack.size > 1)
                                Positioned(
                                  top: isMobile ? 4 : 6,
                                  right: isMobile ? 6 : 10,
                                  child: Container(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: isMobile ? 3 : 5, 
                                      vertical: isMobile ? 1 : 2
                                    ),
                                    decoration: BoxDecoration(
                                      color: GameTheme.primaryTeal.withOpacity(0.8),
                                      borderRadius: BorderRadius.circular(isMobile ? 4 : 8),
                                    ),
                                    child: Text(
                                      'x${stack.size}',
                                      style: TextStyle(
                                        fontSize: isMobile ? 7 : 8, 
                                        fontWeight: FontWeight.bold, 
                                        color: Colors.black
                                      ),
                                    ),
                                  ),
                                ),

                              // Splash Droplets
                              Positioned(
                                bottom: isMobile ? 4 : 6,
                                left: 0,
                                right: 0,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: List.generate(
                                    stack.visibleSplashPoints,
                                    (idx) => Padding(
                                      padding: EdgeInsets.symmetric(horizontal: isMobile ? 0.5 : 1.0),
                                      child: Icon(
                                        Icons.water_drop, 
                                        size: isMobile ? 7 : 10, 
                                        color: GameTheme.secondaryBlue
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    return SizedBox(
                      width: cellWidth,
                      height: cellHeight,
                      child: cellContent,
                    );
                  }),
                );
              }),
            ),
          ),
        );
      },
    );
  }

  // Action area below grid (e.g. Quack! button, next turn transition)
  Widget _buildBottomActionArea(Player human, int activeVal, GameController controller, bool isMobile) {
    final hasActive = human.grid.findPositionOfNumber(activeVal) != null;
    final waiting = controller.isWaitingForHuman;
    final isScoring = controller.gameState.phase == GamePhase.roundScoring;

    if (isScoring) {
      return Padding(
        padding: EdgeInsets.all(isMobile ? 10 : 16),
        child: ElevatedButton(
          onPressed: () {
            controller.nextRoundOrEnd();
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: GameTheme.primaryTeal,
            foregroundColor: Colors.black,
            padding: EdgeInsets.symmetric(vertical: isMobile ? 12 : 16),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
          child: Text(
            controller.gameState.round >= 3 ? 'ZUR ENDWERTUNG' : 'NÄCHSTE RUNDE STARTEN',
            style: TextStyle(
              fontSize: isMobile ? 14 : 16, 
              fontWeight: FontWeight.bold, 
              letterSpacing: 1
            ),
          ),
        ),
      );
    }

    if (controller.isMultiplayer && !waiting) {
      return Container(
        padding: EdgeInsets.all(isMobile ? 10 : 16),
        child: Center(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                width: isMobile ? 16 : 20,
                height: isMobile ? 16 : 20,
                child: const CircularProgressIndicator(strokeWidth: 2, color: GameTheme.primaryTeal),
              ),
              const SizedBox(width: 12),
              Text(
                'Warte auf Züge der Mitspieler... ⏳',
                style: TextStyle(
                  fontWeight: FontWeight.bold, 
                  color: Colors.grey, 
                  fontSize: isMobile ? 11 : 13
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      padding: EdgeInsets.all(isMobile ? 10 : 16),
      child: Row(
        children: [
          // Quack Button (Enabled only if active card is not on board)
          Expanded(
            child: ElevatedButton(
              onPressed: (!hasActive && waiting)
                  ? () {
                      controller.executeHumanQuack();
                      setState(() {
                        _selectedPosition = null;
                      });
                    }
                  : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: GameTheme.errorRed,
                disabledBackgroundColor: GameTheme.errorRed.withOpacity(0.15),
                foregroundColor: Colors.white,
                padding: EdgeInsets.symmetric(vertical: isMobile ? 12 : 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('🦆', style: TextStyle(fontSize: isMobile ? 16 : 20)),
                  const SizedBox(width: 8),
                  Text(
                    isMobile ? 'QUACK! (Aussetzen)' : 'QUACK! (Aussetzen) [Leertaste]',
                    style: TextStyle(
                      fontSize: isMobile ? 13 : 15,
                      fontWeight: FontWeight.bold,
                      color: (!hasActive && waiting) ? Colors.white : Colors.white24,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Helper log panel inside sidebar
  Widget _buildLogPanel(List<String> logs) {
    return Container(
      height: 120,
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.3),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withOpacity(0.05)),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Spielprotokoll:', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey)),
          const SizedBox(height: 6),
          Expanded(
            child: ListView.builder(
              reverse: true,
              itemCount: logs.length,
              itemBuilder: (context, idx) {
                final log = logs[logs.length - 1 - idx];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    log,
                    style: TextStyle(
                      fontSize: 11,
                      color: log.contains('Karte gezogen')
                          ? GameTheme.secondaryBlue
                          : (log.contains('Quack') ? GameTheme.errorRed : Colors.grey[400]),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  String _getCardLabelText(int card) {
    if (card == GameState.cardMax) return 'MAX\n(Höchste Ente)';
    if (card == GameState.cardRepeat) return 'WIEDERHOLEN';
    return '$card';
  }
}

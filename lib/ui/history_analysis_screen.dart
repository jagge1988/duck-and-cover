import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../logic/game_controller.dart';
import '../models/game_state.dart';
import '../models/player_grid.dart';
import '../models/turn_record.dart';
import 'theme.dart';

class HistoryAnalysisScreen extends StatefulWidget {
  const HistoryAnalysisScreen({super.key});

  @override
  State<HistoryAnalysisScreen> createState() => _HistoryAnalysisScreenState();
}

class _HistoryAnalysisScreenState extends State<HistoryAnalysisScreen> {
  int _selectedRecordIndex = 0;
  String? _selectedPlayerName;
  bool _showAfterSnapshot = true;

  @override
  void initState() {
    super.initState();
    // Default selected record index to the last turn in history if available
    final controller = Provider.of<GameController>(context, listen: false);
    if (controller.gameHistory.isNotEmpty) {
      _selectedRecordIndex = controller.gameHistory.length - 1;
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = Provider.of<GameController>(context);
    final history = controller.gameHistory;

    if (history.isEmpty) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Spiel-Analyse 📊'),
          backgroundColor: GameTheme.darkBlueBg,
        ),
        body: const Center(
          child: Text(
            'Keine Spieldaten vorhanden.\nSpiele erst eine Runde, um die Analyse freizuschalten!',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey, fontSize: 16),
          ),
        ),
      );
    }

    final record = history[_selectedRecordIndex];
    
    // Set default selected player name to human player if not set
    if (_selectedPlayerName == null || !record.playerActions.any((a) => a.playerName == _selectedPlayerName)) {
      _selectedPlayerName = record.playerActions.firstWhere((a) => !a.isBot).playerName;
    }

    final actionRecord = record.playerActions.firstWhere((a) => a.playerName == _selectedPlayerName);
    
    // Determine moved positions for highlighting
    final Position? movedFrom = _findMovedFrom(actionRecord.gridSnapshotBefore, actionRecord.gridSnapshotAfter);
    final Position? movedTo = _findMovedTo(actionRecord.gridSnapshotBefore, actionRecord.gridSnapshotAfter);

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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.arrow_back, color: Colors.white),
                      onPressed: () => Navigator.pop(context),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Spiel-Analyse 📊',
                          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            color: GameTheme.primaryTeal,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const Text(
                          'Rückblick auf Züge & Entscheidungen',
                          style: TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Turn Selector Panel
              _buildTurnSelector(history),

              const SizedBox(height: 8),

              // Player Selector Chips
              _buildPlayerSelector(record),

              const SizedBox(height: 12),

              // Action and Intention explanation
              _buildIntentionCard(actionRecord),

              const SizedBox(height: 12),

              // Before / After Grid comparison
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final bool isLandscape = constraints.maxWidth > constraints.maxHeight;

                      if (isLandscape) {
                        return Row(
                          children: [
                            Expanded(
                              child: _buildGridComparisonColumn(
                                'Vor dem Zug (Davor)',
                                actionRecord.gridSnapshotBefore,
                                highlightPos: movedFrom,
                                highlightColor: GameTheme.errorRed,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: _buildGridComparisonColumn(
                                'Nach dem Zug (Danach)',
                                actionRecord.gridSnapshotAfter,
                                highlightPos: movedTo,
                                highlightColor: Colors.greenAccent,
                              ),
                            ),
                          ],
                        );
                      } else {
                        return Column(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: Colors.black.withOpacity(0.2),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  ChoiceChip(
                                    label: const Text('Vor dem Zug'),
                                    selected: !_showAfterSnapshot,
                                    onSelected: (val) {
                                      if (val) setState(() => _showAfterSnapshot = false);
                                    },
                                    selectedColor: GameTheme.errorRed.withOpacity(0.25),
                                    labelStyle: TextStyle(
                                      color: !_showAfterSnapshot ? GameTheme.errorRed : Colors.grey,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                    ),
                                    backgroundColor: Colors.transparent,
                                    side: BorderSide.none,
                                    showCheckmark: false,
                                  ),
                                  const SizedBox(width: 8),
                                  ChoiceChip(
                                    label: const Text('Nach dem Zug'),
                                    selected: _showAfterSnapshot,
                                    onSelected: (val) {
                                      if (val) setState(() => _showAfterSnapshot = true);
                                    },
                                    selectedColor: Colors.greenAccent.withOpacity(0.15),
                                    labelStyle: TextStyle(
                                      color: _showAfterSnapshot ? Colors.greenAccent : Colors.grey,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                    ),
                                    backgroundColor: Colors.transparent,
                                    side: BorderSide.none,
                                    showCheckmark: false,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                            Expanded(
                              child: _showAfterSnapshot
                                  ? _buildGridComparisonColumn(
                                      'Nach dem Zug (Danach)',
                                      actionRecord.gridSnapshotAfter,
                                      highlightPos: movedTo,
                                      highlightColor: Colors.greenAccent,
                                    )
                                  : _buildGridComparisonColumn(
                                      'Vor dem Zug (Davor)',
                                      actionRecord.gridSnapshotBefore,
                                      highlightPos: movedFrom,
                                      highlightColor: GameTheme.errorRed,
                                    ),
                            ),
                          ],
                        );
                      }
                    },
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  // Row with controls to step through rounds and turns
  Widget _buildTurnSelector(List<TurnRecord> history) {
    final record = history[_selectedRecordIndex];
    final String cardLabel = _getCardLabelText(record.drawnCard);

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: GameTheme.surfaceTeal,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.05)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_left, size: 32, color: GameTheme.primaryTeal),
            onPressed: _selectedRecordIndex > 0
                ? () => setState(() => _selectedRecordIndex--)
                : null,
          ),
          Column(
            children: [
              Text(
                'RUNDE ${record.round} • ZUG ${record.turnNumber}',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, letterSpacing: 1.2, color: GameTheme.primaryTeal),
              ),
              const SizedBox(height: 4),
              Text(
                'Gezogene Karte: $cardLabel',
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: GameTheme.secondaryBlue),
              ),
            ],
          ),
          IconButton(
            icon: const Icon(Icons.arrow_right, size: 32, color: GameTheme.primaryTeal),
            onPressed: _selectedRecordIndex < history.length - 1
                ? () => setState(() => _selectedRecordIndex++)
                : null,
          ),
        ],
      ),
    );
  }

  // Row of Chips to select whose action to analyze
  Widget _buildPlayerSelector(TurnRecord record) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: record.playerActions.map((action) {
          final isSelected = _selectedPlayerName == action.playerName;
          return Padding(
            padding: const EdgeInsets.only(right: 8.0),
            child: ChoiceChip(
              label: Text(action.playerName),
              selected: isSelected,
              onSelected: (val) {
                if (val) {
                  setState(() => _selectedPlayerName = action.playerName);
                }
              },
              selectedColor: GameTheme.primaryTeal,
              labelStyle: TextStyle(
                color: isSelected ? Colors.black : Colors.white,
                fontWeight: FontWeight.bold,
              ),
              backgroundColor: GameTheme.surfaceTeal,
            ),
          );
        }).toList(),
      ),
    );
  }

  // Details card showing action description and the AI intention
  Widget _buildIntentionCard(PlayerActionRecord actionRecord) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: GameTheme.cardGlass,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.info_outline, color: GameTheme.secondaryBlue, size: 18),
              const SizedBox(width: 8),
              const Text('Aktion:', style: TextStyle(fontWeight: FontWeight.bold, color: GameTheme.secondaryBlue)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  actionRecord.actionDescription,
                  style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13),
                ),
              ),
            ],
          ),
          if (actionRecord.isBot) ...[
            const Divider(color: Colors.white10, height: 16),
            const Text(
              'KI-Entscheidungsbegründung (Intention):',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Colors.grey, letterSpacing: 0.5),
            ),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: GameTheme.primaryTeal.withOpacity(0.05),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: GameTheme.primaryTeal.withOpacity(0.2)),
              ),
              child: Text(
                actionRecord.intention,
                style: const TextStyle(fontSize: 13, height: 1.4, color: GameTheme.textLight),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildGridComparisonColumn(String title, PlayerGrid grid, {Position? highlightPos, required Color highlightColor}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Text(
            title,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey),
          ),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.15),
              borderRadius: BorderRadius.circular(16),
            ),
            child: _buildStaticGrid(grid, highlightPos, highlightColor),
          ),
        ),
      ],
    );
  }

  // Renders a read-only dynamic scaled grid representing grid snapshots
  Widget _buildStaticGrid(PlayerGrid grid, Position? highlightPos, Color highlightColor) {
    int minX = 0;
    int maxX = 3;
    int minY = 0;
    int maxY = 2;

    // Use occupied positions + all orthogonally adjacent empty positions
    // to define the exact same coordinate box (constant size)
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

        const double spacing = 4.0;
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

                    final bool isHighlighted = highlightPos == pos;
                    Widget cellContent;

                    if (stack == null) {
                      cellContent = Container(
                        decoration: isHighlighted
                            ? BoxDecoration(
                                color: highlightColor.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: highlightColor, width: 2, style: BorderStyle.solid),
                              )
                            : GameTheme.emptySlotDecoration.copyWith(
                                borderRadius: BorderRadius.circular(10),
                              ),
                        child: isHighlighted
                            ? Center(child: Icon(Icons.close, color: highlightColor, size: 16))
                            : null,
                      );
                    } else {
                      cellContent = Container(
                        decoration: isHighlighted
                            ? BoxDecoration(
                                color: highlightColor.withOpacity(0.15),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: highlightColor, width: 2.5),
                                boxShadow: [
                                  BoxShadow(
                                    color: highlightColor.withOpacity(0.3),
                                    blurRadius: 10,
                                    offset: const Offset(0, 2),
                                  )
                                ],
                              )
                            : GameTheme.glassDecoration.copyWith(
                                borderRadius: BorderRadius.circular(10),
                              ),
                        child: Stack(
                          children: [
                            const Center(
                              child: Padding(
                                padding: EdgeInsets.only(bottom: 6.0),
                                child: Text('🦆', style: TextStyle(fontSize: 18)),
                              ),
                            ),
                            Positioned(
                              top: 4,
                              left: 6,
                              child: Text(
                                '${stack.visibleNumber}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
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
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    'x${stack.size}',
                                    style: const TextStyle(fontSize: 7, fontWeight: FontWeight.bold, color: Colors.black),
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
                                    child: Icon(Icons.water_drop, size: 7, color: GameTheme.secondaryBlue),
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

  // Find the position a card was moved FROM
  Position? _findMovedFrom(PlayerGrid before, PlayerGrid after) {
    for (var pos in before.occupiedPositions) {
      if (!after.occupiedPositions.contains(pos)) {
        return pos;
      }
    }
    return null;
  }

  // Find the position a card was moved TO
  Position? _findMovedTo(PlayerGrid before, PlayerGrid after) {
    for (var pos in after.occupiedPositions) {
      final stackBefore = before.getStackAt(pos);
      final stackAfter = after.getStackAt(pos);
      if (stackBefore == null && stackAfter != null) {
        return pos;
      }
      if (stackBefore != null && stackAfter != null) {
        if (stackAfter.size > stackBefore.size || stackAfter.visibleNumber != stackBefore.visibleNumber) {
          return pos;
        }
      }
    }
    return null;
  }

  String _getCardLabelText(int card) {
    if (card == GameState.cardMax) return 'MAX (Höchste Ente)';
    if (card == GameState.cardRepeat) return 'WIEDERHOLEN';
    return '$card';
  }
}

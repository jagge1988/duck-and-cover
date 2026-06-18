import '../models/game_state.dart';
import '../models/player_grid.dart';
import '../models/bot_weights.dart';
import '../models/player.dart';
import '../models/bot_neural_network.dart';
import '../models/bot_neural_network_raw.dart';
import '../models/bot_cnn_raw.dart';

class BotMove {
  final Position from;
  final Position to;
  final String explanation;

  BotMove({
    required this.from,
    required this.to,
    required this.explanation,
  });
}

class AIStrategy {
  // Heuristic weights, tuned via self-play concept
  // Higher weight means we want to minimize this feature (since features are penalty-oriented)
  static const double wSplashes = 1.8;      // Weight for total splash points
  static const double wStacks = 3.5;        // Weight for number of stacks (fewer is better)
  static const double wComponents = 2.0;    // Weight for connected components (fewer is better, means compact)
  
  // Custom bonus for successfully reaching a single stack
  static const double singleStackBonus = 50.0;

  // Evaluate the state of a grid. Lower score is better (golf scoring).
  static double evaluateGrid(PlayerGrid grid, bool opponentClose, {BotWeights weights = const BotWeights()}) {
    final rawGrid = grid.rawGrid;
    final int stacksCount = rawGrid.length;
    
    if (stacksCount == 1) {
      // Single stack: score is negative. We want this to be extremely good!
      // In the game, score is -topCard.splashPoints (which ranges from -1 to -5).
      // We represent this as a massive negative penalty (meaning high utility).
      final topCardSplash = rawGrid.values.first.visibleSplashPoints;
      return -weights.singleStackBonus - (topCardSplash * 5.0);
    }

    final double splashScore = grid.totalSplashPoints * weights.wSplashes;
    
    // Penalize having multiple stacks
    final double stacksScore = stacksCount * weights.wStacks;
    
    // Compactness: we want cards to stay connected so they can cover each other in the future.
    // If components = 1, all cards are connected. If components = 3, they are split up.
    final double compactnessScore = grid.compactness * weights.wComponents;

    // Calculate merge potential (sequential cards adjacent to each other)
    double mergePotential = 0.0;
    double centerX = 0.0;
    double centerY = 0.0;

    for (var entry in rawGrid.entries) {
      final pos = entry.key;
      final stack = entry.value;
      centerX += pos.x;
      centerY += pos.y;
      
      final val = stack.visibleNumber;
      
      for (var offset in [
        const Position(0, 1),
        const Position(0, -1),
        const Position(1, 0),
        const Position(-1, 0),
      ]) {
        final neighborPos = Position(pos.x + offset.x, pos.y + offset.y);
        final neighborStack = rawGrid[neighborPos];
        if (neighborStack != null) {
          final neighborVal = neighborStack.visibleNumber;
          if ((val - neighborVal).abs() == 1) {
            mergePotential += 1.0;
          }
        }
      }
    }
    // wComponents is a good base scaling factor for lookahead potential
    final double mergePotentialBonus = mergePotential * 1.5;

    centerX /= stacksCount;
    centerY /= stacksCount;

    double centralityPenalty = 0.0;
    for (var entry in rawGrid.entries) {
      final pos = entry.key;
      final stack = entry.value;
      if (stack.size > 1) {
        final double distSq = (pos.x - centerX) * (pos.x - centerX) + (pos.y - centerY) * (pos.y - centerY);
        // Penalize stacks based on distance to center and stack size
        centralityPenalty += distSq * (stack.size - 1);
      }
    }
    final double centralityScore = centralityPenalty * weights.wCentrality;

    // If opponent is close to winning (e.g. they have 2 stacks left),
    // we must prioritize immediate splash reduction (lower splash score)
    // and worry less about setting up future merges.
    final double opponentFactor = opponentClose ? 2.5 : 1.0;

    return (splashScore * opponentFactor) + stacksScore + compactnessScore + centralityScore - mergePotentialBonus;
  }

  // Evaluate the state of a grid using a Neural Network
  static double evaluateGridNeural(
    PlayerGrid grid,
    BotNeuralNetwork nn,
    double normalizedOpponentMinStacks,
    double normalizedScoreGap,
    double normalizedRound,
  ) {
    final rawGrid = grid.rawGrid;
    final int stacksCount = rawGrid.length;
    
    if (stacksCount == 1) {
      final topCardSplash = rawGrid.values.first.visibleSplashPoints;
      return -150.0 - (topCardSplash * 5.0); // Massively favor single stack consolidation
    }
    
    final double splashVal = grid.totalSplashPoints / 50.0;
    final double stacksVal = stacksCount / 12.0;
    final double compactnessVal = grid.compactness / 12.0;
    
    double centerX = 0.0;
    double centerY = 0.0;
    double mergePotential = 0.0;
    for (var entry in rawGrid.entries) {
      final pos = entry.key;
      final stack = entry.value;
      centerX += pos.x;
      centerY += pos.y;
      
      final val = stack.visibleNumber;
      for (var offset in [
        const Position(0, 1),
        const Position(0, -1),
        const Position(1, 0),
        const Position(-1, 0),
      ]) {
        final neighborPos = Position(pos.x + offset.x, pos.y + offset.y);
        final neighborStack = rawGrid[neighborPos];
        if (neighborStack != null) {
          final neighborVal = neighborStack.visibleNumber;
          if ((val - neighborVal).abs() == 1) {
            mergePotential += 1.0;
          }
        }
      }
    }
    centerX /= stacksCount;
    centerY /= stacksCount;
    
    double centralityPenalty = 0.0;
    for (var entry in rawGrid.entries) {
      final pos = entry.key;
      final stack = entry.value;
      if (stack.size > 1) {
        final double distSq = (pos.x - centerX) * (pos.x - centerX) + (pos.y - centerY) * (pos.y - centerY);
        centralityPenalty += distSq * (stack.size - 1);
      }
    }
    final double centralityVal = centralityPenalty / 30.0;
    final double mergeVal = mergePotential / 20.0;
    
    final inputs = [
      splashVal,
      stacksVal,
      compactnessVal,
      centralityVal,
      mergeVal,
      normalizedOpponentMinStacks,
      normalizedScoreGap,
      normalizedRound,
    ];
    
    return nn.evaluate(inputs);
  }

  // Evaluate the state of a grid using a Raw Board-State Neural Network (52 inputs)
  static double evaluateGridNeuralRaw(
    PlayerGrid grid,
    BotNeuralNetworkRaw nn,
    GameState gameState,
    Player botPlayer,
  ) {
    final rawGrid = grid.rawGrid;
    final int stacksCount = rawGrid.length;
    
    if (stacksCount == 1) {
      final topCardSplash = rawGrid.values.first.visibleSplashPoints;
      return -150.0 - (topCardSplash * 5.0); // Favor single stack consolidation
    }

    // 1. Grid alignment to 4x3 viewport (top-left aligned for translation invariance)
    int minX = 999;
    int minY = 999;
    for (var pos in rawGrid.keys) {
      if (pos.x < minX) minX = pos.x;
      if (pos.y < minY) minY = pos.y;
    }

    final numbers = List<double>.filled(12, 0.0);
    final splashes = List<double>.filled(12, 0.0);
    final sizes = List<double>.filled(12, 0.0);

    for (var entry in rawGrid.entries) {
      final pos = entry.key;
      final stack = entry.value;
      final int rx = pos.x - minX;
      final int ry = pos.y - minY;
      if (rx >= 0 && rx < 4 && ry >= 0 && ry < 3) {
        final int idx = ry * 4 + rx;
        numbers[idx] = stack.visibleNumber / 12.0;
        splashes[idx] = stack.visibleSplashPoints / 5.0;
        sizes[idx] = stack.size / 12.0;
      }
    }

    // 2. Deck remaining card counts
    final deckCounts = List<double>.filled(12, 0.0);
    final counts = gameState.getRemainingCardCounts();
    for (int i = 1; i <= 12; i++) {
      deckCounts[i - 1] = (counts[i] ?? 0) / 2.0; // max count is 2
    }

    // 3. Game state normalizations
    final double activeVal = gameState.currentCard != null
        ? (gameState.currentCard == GameState.cardMax
            ? 12.0
            : gameState.currentCard == GameState.cardRepeat
                ? (gameState.previousCard ?? 1.0).toDouble()
                : gameState.currentCard!.toDouble())
        : 0.0;
    final double normalizedActive = activeVal / 12.0;

    int opponentMinStacks = 12;
    for (var p in gameState.players) {
      if (p.id != botPlayer.id) {
        final stacks = p.grid.rawGrid.length;
        if (stacks < opponentMinStacks) {
          opponentMinStacks = stacks;
        }
      }
    }
    final double normOpponentMin = opponentMinStacks / 12.0;

    int leaderScore = 999;
    for (var p in gameState.players) {
      if (p.totalScore < leaderScore) {
        leaderScore = p.totalScore;
      }
    }
    final int scoreGap = botPlayer.totalScore - leaderScore;
    final double normScoreGap = scoreGap / 50.0;
    final double normRound = gameState.round / 3.0;

    final inputs = [
      ...numbers,
      ...splashes,
      ...sizes,
      ...deckCounts,
      normalizedActive,
      normOpponentMin,
      normScoreGap,
      normRound,
    ];

    return nn.evaluate(inputs);
  }

  // Evaluate the state of a grid using a Spatial CNN (5x5x3 spatial input + 16 non-spatial inputs)
  static double evaluateGridCNN(
    PlayerGrid grid,
    BotCNNRaw cnn,
    GameState gameState,
    Player botPlayer,
  ) {
    final rawGrid = grid.rawGrid;
    final int stacksCount = rawGrid.length;
    
    if (stacksCount == 1) {
      final topCardSplash = rawGrid.values.first.visibleSplashPoints;
      return -150.0 - (topCardSplash * 5.0); // Favor single stack consolidation
    }

    // 1. Calculate bounding box of occupied cells
    int minX = 999;
    int maxX = -999;
    int minY = 999;
    int maxY = -999;
    for (var pos in rawGrid.keys) {
      if (pos.x < minX) minX = pos.x;
      if (pos.x > maxX) maxX = pos.x;
      if (pos.y < minY) minY = pos.y;
      if (pos.y > maxY) maxY = pos.y;
    }

    final int width = maxX - minX + 1;
    final int height = maxY - minY + 1;

    // Center the bounding box inside a 5x5 spatial grid
    final int padX = (5 - width) ~/ 2;
    final int padY = (5 - height) ~/ 2;

    final spatialInput = List.generate(5, (_) =>
      List.generate(5, (_) =>
        List<double>.filled(3, 0.0)
      )
    );

    for (var entry in rawGrid.entries) {
      final pos = entry.key;
      final stack = entry.value;

      final int rx = pos.x - minX + padX;
      final int ry = pos.y - minY + padY;

      if (rx >= 0 && rx < 5 && ry >= 0 && ry < 5) {
        spatialInput[ry][rx][0] = stack.visibleNumber / 12.0;
        spatialInput[ry][rx][1] = stack.visibleSplashPoints / 5.0;
        spatialInput[ry][rx][2] = stack.size / 12.0;
      }
    }

    // 2. Prepare 16 non-spatial features
    final nonSpatialInput = List<double>.filled(16, 0.0);

    // Deck remaining counts (12 features)
    final counts = gameState.getRemainingCardCounts();
    for (int i = 1; i <= 12; i++) {
      nonSpatialInput[i - 1] = (counts[i] ?? 0) / 2.0;
    }

    // Active card value (1 feature)
    final double activeVal = gameState.currentCard != null
        ? (gameState.currentCard == GameState.cardMax
            ? 12.0
            : gameState.currentCard == GameState.cardRepeat
                ? (gameState.previousCard ?? 1.0).toDouble()
                : gameState.currentCard!.toDouble())
        : 0.0;
    nonSpatialInput[12] = activeVal / 12.0;

    // Opponent min stacks (1 feature)
    int opponentMinStacks = 12;
    for (var p in gameState.players) {
      if (p.id != botPlayer.id) {
        final stacks = p.grid.rawGrid.length;
        if (stacks < opponentMinStacks) {
          opponentMinStacks = stacks;
        }
      }
    }
    nonSpatialInput[13] = opponentMinStacks / 12.0;

    // Leader score gap (1 feature)
    int leaderScore = 999;
    for (var p in gameState.players) {
      if (p.totalScore < leaderScore) {
        leaderScore = p.totalScore;
      }
    }
    final int scoreGap = botPlayer.totalScore - leaderScore;
    nonSpatialInput[14] = scoreGap / 50.0;

    // Round number (1 feature)
    nonSpatialInput[15] = gameState.round / 3.0;

    final result = cnn.forward(spatialInput, nonSpatialInput);
    // Invert Q-value because Expectimax minimizes the score
    return -result.output;
  }

  // Expectimax Search (Depth 1 or 2)
  static BotMove? computeBestMove({
    required PlayerGrid grid,
    required int activeCardNumber,
    required GameState gameState,
    required String difficulty,
    required bool opponentClose,
    required Player botPlayer,
    BotWeights weights = const BotWeights(),
  }) {
    // 1. Find the card to move
    final Position? fromPos = grid.findPositionOfNumber(activeCardNumber);
    if (fromPos == null) {
      return null; // Must Quack
    }

    final validMoves = grid.getValidMovesForPosition(fromPos);
    if (validMoves.isEmpty) {
      return null; // Must Quack
    }

    // Adjust weights dynamically based on match standings (Point 3)
    double dynamicWSplashes = weights.wSplashes;
    double dynamicWComponents = weights.wComponents;
    double dynamicSingleStackBonus = weights.singleStackBonus;
    double dynamicWCentrality = weights.wCentrality;

    if (difficulty == 'hard') {
      // Find the leader's score and our standing
      int leaderScore = 999;
      for (var p in gameState.players) {
        if (p.totalScore < leaderScore) {
          leaderScore = p.totalScore;
        }
      }
      
      final int myScore = botPlayer.totalScore;
      final bool isLeading = myScore == leaderScore;
      final int scoreGap = myScore - leaderScore; // positive if we are behind

      if (isLeading) {
        // We are winning: play safe/defensively
        dynamicWSplashes *= 1.3;        // Minimize splash points even more
        dynamicWComponents *= 1.2;      // Keep cards compact to avoid getting stuck
        dynamicSingleStackBonus *= 0.8;   // Don't take unnecessary risks for single stack
        dynamicWCentrality *= 1.2;      // Solidify heavy stacks in the center
      } else if (scoreGap > 15 && gameState.round >= 2) {
        // We are trailing significantly in later rounds: play aggressively
        dynamicSingleStackBonus *= 1.5;   // Highly prioritize single stack attempts
        dynamicWComponents *= 0.8;      // Allow spreading out cards if it helps merge
        dynamicWSplashes *= 0.9;        // Focus less on small splash points, take risks
        dynamicWCentrality *= 0.8;      // Allow heavy stacks to be positioned anywhere
      }
    }

    final dynamicWeights = BotWeights(
      wSplashes: dynamicWSplashes,
      wStacks: weights.wStacks,
      wComponents: dynamicWComponents,
      singleStackBonus: dynamicSingleStackBonus,
      wCentrality: dynamicWCentrality,
    );

    final isNeural = difficulty == 'neural' || difficulty == 'neural_fast';
    final nn = botPlayer.neuralNetwork ?? BotNeuralNetwork.optimized;

    final isNeuralRaw = difficulty == 'neural_raw' || difficulty == 'neural_raw_fast';
    final nnRaw = botPlayer.neuralNetworkRaw ?? BotNeuralNetworkRaw.optimized;

    final isNeuralCnn = difficulty == 'neural_cnn' || difficulty == 'neural_cnn_fast';
    final cnnRaw = botPlayer.neuralNetworkCnn ?? BotCNNRaw.optimized;

    // Normalizations for Neural Network
    int leaderScore = 999;
    for (var p in gameState.players) {
      if (p.totalScore < leaderScore) {
        leaderScore = p.totalScore;
      }
    }
    final int scoreGap = botPlayer.totalScore - leaderScore;
    final double normScoreGap = scoreGap / 50.0;
    final double normRound = gameState.round / 3.0;

    int opponentMinStacks = 12;
    for (var p in gameState.players) {
      if (p.id != botPlayer.id) {
        final stacks = p.grid.rawGrid.length;
        if (stacks < opponentMinStacks) {
          opponentMinStacks = stacks;
        }
      }
    }
    final double normOpponentMin = opponentMinStacks / 12.0;

    double eval(PlayerGrid g) {
      if (isNeuralRaw) {
        return evaluateGridNeuralRaw(g, nnRaw, gameState, botPlayer);
      } else if (isNeuralCnn) {
        return evaluateGridCNN(g, cnnRaw, gameState, botPlayer);
      } else if (isNeural) {
        return evaluateGridNeural(g, nn, normOpponentMin, normScoreGap, normRound);
      } else {
        return evaluateGrid(g, opponentClose, weights: dynamicWeights);
      }
    }

    if (difficulty == 'easy') {
      // Easy: Just pick a random valid move, preferring a cover move
      final coverMoves = validMoves.where((p) => grid.rawGrid.containsKey(p)).toList();
      final selectedPos = coverMoves.isNotEmpty
          ? coverMoves[0]
          : validMoves[0];
      
      return BotMove(
        from: fromPos,
        to: selectedPos,
        explanation: 'Einfacher Bot: Wählt eine naheliegende Aktion ohne weite Voraussicht.',
      );
    }

    // Medium or Hard: Heuristic search
    double bestScore = double.infinity;
    Position? bestDest;

    // Get remaining deck card probabilities
    final remainingCounts = gameState.getRemainingCardCounts();
    final totalRemaining = remainingCounts.values.fold<int>(0, (a, b) => a + b);

    for (var dest in validMoves) {
      // Simulate move
      final clonedGrid = grid.clone();
      clonedGrid.executeMove(fromPos, dest);

      double score = 0.0;

      if (difficulty == 'medium' || difficulty == 'neural_fast' || difficulty == 'neural_raw_fast' || difficulty == 'neural_cnn_fast' || totalRemaining == 0) {
        // Medium: Depth 1 search (greedy evaluation of the next state)
        score = eval(clonedGrid);
      } else {
        // Hard / Neural: Depth 2 Expectimax lookahead
        // Calculate expected utility after the next card draw
        double expectedUtility = 0.0;
        
        for (var entry in remainingCounts.entries) {
          final int card = entry.key;
          final int count = entry.value;
          if (count == 0) continue;

          final double probability = count / totalRemaining;

          // Determine the active card for this simulated draw
          int simulatedActive = card;
          if (card == GameState.cardMax) {
            // Max card: highest visible card in this simulated grid
            int maxVal = -1;
            for (var stack in clonedGrid.rawGrid.values) {
              if (stack.visibleNumber > maxVal) maxVal = stack.visibleNumber;
            }
            simulatedActive = maxVal;
          } else if (card == GameState.cardRepeat) {
            // Repeat card: repeats the current turn's card
            simulatedActive = activeCardNumber;
          }

          // Simulate best response for this card
          final responsePos = clonedGrid.findPositionOfNumber(simulatedActive);
          if (responsePos == null) {
            // Quack: grid state remains unchanged
            expectedUtility += probability * eval(clonedGrid);
          } else {
            final responseMoves = clonedGrid.getValidMovesForPosition(responsePos);
            if (responseMoves.isEmpty) {
              expectedUtility += probability * eval(clonedGrid);
            } else {
              // Find the best move for the next turn
              double bestNextScore = double.infinity;
              for (var nextDest in responseMoves) {
                final nextCloned = clonedGrid.clone();
                nextCloned.executeMove(responsePos, nextDest);
                final double nextScore = eval(nextCloned);
                if (nextScore < bestNextScore) {
                  bestNextScore = nextScore;
                }
              }
              expectedUtility += probability * bestNextScore;
            }
          }
        }
        score = expectedUtility;
      }

      if (score < bestScore) {
        bestScore = score;
        bestDest = dest;
      }
    }

    if (bestDest == null) return null;

    // Generate German strategy explanation
    final isCover = grid.rawGrid.containsKey(bestDest);
    final targetCard = grid.rawGrid[bestDest];
    final activeStack = grid.rawGrid[fromPos]!;
    
    final explanationBuffer = StringBuffer();
    if (isCover) {
      explanationBuffer.write(
        'Ich habe die Ente ${activeStack.visibleNumber} (Wert: ${activeStack.visibleSplashPoints} Spritzer) '
        'auf die Ente ${targetCard!.visibleNumber} gelegt, um deren ${targetCard.visibleSplashPoints} Spritzer zu verdecken. '
      );
      if (targetCard.visibleSplashPoints >= 3) {
        explanationBuffer.write('Das verbirgt eine hohe Punktzahl und senkt mein Risiko direkt. ');
      }
    } else {
      explanationBuffer.write(
        'Ich habe die Ente ${activeStack.visibleNumber} auf ein freies Feld bewegt. '
        'Dadurch halte ich meine Enten kompakt zusammen und bereite zukünftige Deckungen vor. '
      );
    }

    if (difficulty == 'hard') {
      explanationBuffer.write(
        'Diese Entscheidung basiert auf einer Wahrscheinlichkeitsanalyse (Expectimax). '
        'Die verbleibenden Karten im Stapel wurden einbezogen, um den optimalen Folgeschritt abzusichern.'
      );
    } else if (difficulty == 'neural') {
      explanationBuffer.write(
        'Diese Entscheidung wurde durch ein künstliches neuronales Netz (Neuro-Evaluator) getroffen, '
        'das die aktuelle Spielsituation und die gegnerischen Stände nicht-linear bewertet.'
      );
    } else if (difficulty == 'neural_raw') {
      explanationBuffer.write(
        'Diese Entscheidung wurde durch ein künstliches neuronales Netz (Rohdaten-Evaluator) getroffen, '
        'das die rohen Kartenwerte und Gitterpositionen spatial analysiert.'
      );
    } else if (difficulty == 'neural_cnn') {
      explanationBuffer.write(
        'Diese Entscheidung wurde durch ein künstliches kognitives Faltungsnetzwerk (CNN Q-Learning) getroffen, '
        'das die adjazenten Kartenstapel und Abstände als 2D-Gitter analysiert.'
      );
    }

    return BotMove(
      from: fromPos,
      to: bestDest,
      explanation: explanationBuffer.toString(),
    );
  }
}

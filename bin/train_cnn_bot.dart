// ignore_for_file: avoid_print
import 'dart:math';
import 'dart:io';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:isolate';

import 'package:duck_and_cover/models/card_model.dart';
import 'package:duck_and_cover/models/card_stack.dart';
import 'package:duck_and_cover/models/game_state.dart';
import 'package:duck_and_cover/models/player.dart';
import 'package:duck_and_cover/models/player_grid.dart';
import 'package:duck_and_cover/models/bot_cnn_raw.dart';
import 'package:duck_and_cover/ai/ai_strategy.dart';

class RoundScenario {
  final List<List<CardModel>> playerLayouts;
  final List<int> deck;

  RoundScenario({required this.playerLayouts, required this.deck});
}

class GameScenario {
  final List<RoundScenario> rounds;

  GameScenario(this.rounds);
}

class CNNInputs {
  final Float64List spatial;
  final Float64List nonSpatial;
  CNNInputs(this.spatial, this.nonSpatial);
}

class TrajectoryStep {
  final CNNInputs actualAfterState;
  CNNInputs? nextGreedyAfterState;
  double stepReward = 0.0;
  TrajectoryStep(this.actualAfterState);
}

class Transition {
  final Float64List spatial;
  final Float64List nonSpatial;
  final Float64List? nextSpatial;
  final Float64List? nextNonSpatial;
  final double stepReward;
  final bool isTerminal;
  final double finalRoundScore;

  Transition({
    required this.spatial,
    required this.nonSpatial,
    this.nextSpatial,
    this.nextNonSpatial,
    required this.stepReward,
    required this.isTerminal,
    required this.finalRoundScore,
  });
}

class SimulationTask {
  final BotCNNRaw cnn;
  final double epsilon;
  final int games;
  final int epochSeed;
  SimulationTask(this.cnn, this.epsilon, this.games, this.epochSeed);
}

class ReplayBuffer {
  final int capacity;
  final List<Transition> _storage = [];
  final Random _random;

  ReplayBuffer(this.capacity, this._random);

  void add(Transition transition) {
    if (_storage.length >= capacity) {
      _storage.removeAt(0); // Evict oldest
    }
    _storage.add(transition);
  }

  int get length => _storage.length;

  List<Transition> sample(int batchSize) {
    final List<Transition> batch = [];
    for (int i = 0; i < batchSize; i++) {
      batch.add(_storage[_random.nextInt(_storage.length)]);
    }
    return batch;
  }
}

// Extract CNN inputs from grid and gameState as flat Float64Lists (no nested loops/allocations)
CNNInputs extractCNNInputs(PlayerGrid grid, GameState gameState, Player botPlayer) {
  final rawGrid = grid.rawGrid;
  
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

  final int width = (maxX - minX + 1).clamp(1, 5);
  final int height = (maxY - minY + 1).clamp(1, 5);

  // Center the bounding box inside a 5x5 spatial grid
  final int padX = (5 - width) ~/ 2;
  final int padY = (5 - height) ~/ 2;

  final spatialInput = Float64List(75);

  for (var entry in rawGrid.entries) {
    final pos = entry.key;
    final stack = entry.value;

    final int rx = pos.x - minX + padX;
    final int ry = pos.y - minY + padY;

    if (rx >= 0 && rx < 5 && ry >= 0 && ry < 5) {
      final int baseIdx = ry * 15 + rx * 3;
      spatialInput[baseIdx] = stack.visibleNumber / 12.0;
      spatialInput[baseIdx + 1] = stack.visibleSplashPoints / 5.0;
      spatialInput[baseIdx + 2] = stack.size / 12.0;
    }
  }

  // 2. Prepare 16 non-spatial features
  final nonSpatialInput = Float64List(16);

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

  return CNNInputs(spatialInput, nonSpatialInput);
}

int _getActiveCardValueForPlayer(Player player, int rawCard, GameState state) {
  if (rawCard == GameState.cardMax) {
    int maxVal = -1;
    for (var stack in player.grid.rawGrid.values) {
      if (stack.visibleNumber > maxVal) maxVal = stack.visibleNumber;
    }
    return maxVal;
  } else if (rawCard == GameState.cardRepeat) {
    return state.previousCard ?? 1;
  }
  return rawCard;
}

List<GameScenario> generateScenarios(int count, Random random) {
  return List.generate(count, (g) {
    final List<RoundScenario> rounds = List.generate(3, (r) {
      final List<CardModel> baseCards = List.generate(12, (i) => CardModel.fromNumber(i + 1));
      final List<CardModel> sharedLayout = List<CardModel>.from(baseCards)..shuffle(random);
      final List<List<CardModel>> layouts = List.generate(4, (p) => List<CardModel>.from(sharedLayout));
      
      final List<int> deck = [];
      for (int i = 1; i <= 12; i++) {
        deck.add(i);
        deck.add(i);
      }
      deck.add(GameState.cardMax);
      deck.add(GameState.cardRepeat);
      deck.shuffle(random);
      
      return RoundScenario(playerLayouts: layouts, deck: deck);
    });
    return GameScenario(rounds);
  });
}

Future<List<Transition>> simulateSelfPlayTask(SimulationTask task) async {
  final random = Random(task.epochSeed);
  final List<Transition> taskTransitions = [];

  for (int g = 0; g < task.games; g++) {
    final players = List.generate(4, (i) => Player(
      id: 'bot_$i',
      name: 'CNN Bot $i',
      isBot: true,
      botDifficulty: 'neural_cnn_fast',
      duckFamily: 'Space',
      neuralNetworkCnn: task.cnn,
    ));
    final gameState = GameState(players: players);

    for (int round = 1; round <= 3; round++) {
      final List<CardModel> baseCards = List.generate(12, (i) => CardModel.fromNumber(i + 1));
      final List<CardModel> sharedLayout = List<CardModel>.from(baseCards)..shuffle(random);
      for (var p in players) {
        p.resetGrid([], specificLayout: List<CardModel>.from(sharedLayout));
      }

      final List<int> deck = [];
      for (int i = 1; i <= 12; i++) {
        deck.add(i);
        deck.add(i);
      }
      deck.add(GameState.cardMax);
      deck.add(GameState.cardRepeat);
      deck.shuffle(random);

      gameState.deck = deck;
      gameState.discardPile.clear();
      gameState.playedCaptainCards.clear();
      gameState.currentCard = null;
      gameState.previousCard = null;
      gameState.round = round;

      final List<List<TrajectoryStep>> trajectories = List.generate(players.length, (_) => []);

      int turnCount = 0;
      while (true) {
        turnCount++;
        if (turnCount > 100) break;

        if (gameState.deck.isEmpty) {
          if (gameState.playedCaptainCards.isEmpty) break;
          gameState.deck = List.from(gameState.playedCaptainCards)..shuffle(random);
          gameState.playedCaptainCards.clear();
        }

        gameState.previousCard = gameState.currentCard;
        gameState.currentCard = gameState.deck.removeAt(0);

        if (gameState.currentCard == GameState.cardRepeat && gameState.previousCard == null) {
          if (gameState.deck.isNotEmpty) {
            gameState.deck.add(GameState.cardRepeat);
            gameState.deck.shuffle(random);
            gameState.currentCard = gameState.deck.removeAt(0);
          } else {
            gameState.currentCard = GameState.cardMax;
          }
        }

        bool everyoneQuacked = true;
        bool opponentClose = players.any((p) => p.grid.rawGrid.length <= 2);

        final List<CNNInputs?> greedyAfterStates = List.filled(players.length, null);
        final List<BotMove?> moves = [];
        final List<int> beforeStacksCount = List.filled(players.length, 0);
        final List<int> beforeCompactness = List.filled(players.length, 0);

        for (int i = 0; i < players.length; i++) {
          var p = players[i];
          final activeVal = _getActiveCardValueForPlayer(p, gameState.currentCard!, gameState);
          BotMove? move;
          
          beforeStacksCount[i] = p.grid.rawGrid.length;
          beforeCompactness[i] = p.grid.compactness;

          final greedyMove = AIStrategy.computeBestMove(
            grid: p.grid,
            activeCardNumber: activeVal,
            gameState: gameState,
            difficulty: 'neural_cnn_fast',
            opponentClose: opponentClose,
            botPlayer: p,
          );

          if (greedyMove != null) {
            final clonedGrid = p.grid.clone();
            clonedGrid.executeMove(greedyMove.from, greedyMove.to);
            greedyAfterStates[i] = extractCNNInputs(clonedGrid, gameState, p);
          } else {
            greedyAfterStates[i] = extractCNNInputs(p.grid, gameState, p);
          }

          if (trajectories[i].isNotEmpty) {
            trajectories[i].last.nextGreedyAfterState = greedyAfterStates[i];
          }

          if (random.nextDouble() < task.epsilon) {
            final Position? fromPos = p.grid.findPositionOfNumber(activeVal);
            if (fromPos != null) {
              final validMoves = p.grid.getValidMovesForPosition(fromPos);
              if (validMoves.isNotEmpty) {
                if (random.nextDouble() < 0.15) {
                  move = null;
                } else {
                  final dest = validMoves[random.nextInt(validMoves.length)];
                  move = BotMove(from: fromPos, to: dest, explanation: 'Explore');
                }
              }
            }
          } else {
            move = greedyMove;
          }
          moves.add(move);
        }

        for (int i = 0; i < players.length; i++) {
          final p = players[i];
          final m = moves[i];
          if (m != null) {
            p.grid.executeMove(m.from, m.to);
            everyoneQuacked = false;
          } else {
            p.saidQuack = true;
          }

          final afterStacksCount = p.grid.rawGrid.length;
          final afterCompactness = p.grid.compactness;
          
          double stepReward = -1.0; // Base penalty to encourage faster wins
          if (afterStacksCount < beforeStacksCount[i]) {
            stepReward += 10.0; // Huge reward for merging
          }
          // Compactness: smaller is better. If after < before, it means we became more compact, so reward > 0.
          stepReward += (beforeCompactness[i] - afterCompactness) * 2.0; 

          final step = TrajectoryStep(extractCNNInputs(p.grid, gameState, p));
          step.stepReward = stepReward;
          trajectories[i].add(step);
        }

        if (everyoneQuacked) {
          gameState.discardPile.add(gameState.currentCard!);
        } else {
          gameState.playedCaptainCards.add(gameState.currentCard!);
        }

        bool roundEnded = players.any((p) => p.hasOnlyOneStack) || 
                           gameState.discardPile.length >= gameState.discardThreshold;
        if (roundEnded) break;
      }

      final List<double> finalRoundScores = [];
      for (var p in players) {
        double score;
        if (p.hasOnlyOneStack) {
          final topCardSplash = p.grid.rawGrid.values.first.visibleSplashPoints;
          score = -topCardSplash.toDouble();
        } else {
          score = p.grid.totalSplashPoints.toDouble();
        }
        p.addRoundScore(score.toInt());
        finalRoundScores.add(score);
      }

      for (int i = 0; i < players.length; i++) {
        final traj = trajectories[i];
        final double finalScore = finalRoundScores[i];
        if (traj.isEmpty) continue;

        for (int t = 0; t < traj.length; t++) {
          final isLast = (t == traj.length - 1);
          taskTransitions.add(Transition(
            spatial: traj[t].actualAfterState.spatial,
            nonSpatial: traj[t].actualAfterState.nonSpatial,
            nextSpatial: traj[t].nextGreedyAfterState?.spatial,
            nextNonSpatial: traj[t].nextGreedyAfterState?.nonSpatial,
            stepReward: traj[t].stepReward,
            isTerminal: isLast,
            finalRoundScore: finalScore,
          ));
        }
      }
    }
  }
  return taskTransitions;
}

void main() async {
  print('=== DUCK & COVER SPATIAL CNN Q-LEARNING BOT TRAINING ===');
  print('Simuliere Self-Play-Spiele in 16 parallelen Isolates mit TD-Q-Learning...');

  final random = Random(1337);
  BotCNNRaw cnn;
  int startEpoch = 1;
  final checkpointFile = File('training_checkpoint.json');
  if (checkpointFile.existsSync()) {
    try {
      final data = jsonDecode(checkpointFile.readAsStringSync());
      startEpoch = data['epoch'] + 1;
      cnn = BotCNNRaw.fromJson(data['cnn']);
      print('>>> Fortsetzung des Trainings ab Epoche $startEpoch. (Checkpoint geladen)');
    } catch (e) {
      cnn = BotCNNRaw.random(random);
    }
  } else {
    cnn = BotCNNRaw.random(random);
  }
  
  final replayBuffer = ReplayBuffer(8000, random);

  const int epochs = 5000;
  const int gamesPerTask = 2;

  const int parallelTasks = 16;
  const int batchSize = 500;
  const double gamma = 0.98;
  const double initialLr = 0.0005;
  const double finalLr = 0.00005;
  const double initialEpsilon = 0.85;
  const double finalEpsilon = 0.05;

  final evalScenarios = generateScenarios(15, Random(42));
  double bestEvalScore = 999.0;
  double bestWinRate = -1.0;

  for (int epoch = startEpoch; epoch <= epochs; epoch++) {
    final double pct = epoch / epochs;
    final double epsilon = initialEpsilon - (initialEpsilon - finalEpsilon) * pct;
    final double lr = initialLr - (initialLr - finalLr) * pct;

    final tasks = List.generate(parallelTasks, (i) => 
      SimulationTask(cnn, epsilon, gamesPerTask, epoch * parallelTasks + i)
    );
    
    final results = await Future.wait(tasks.map((t) => Isolate.run(() => simulateSelfPlayTask(t))));
    
    for (var transitions in results) {
      for (var t in transitions) {
        replayBuffer.add(t);
      }
    }

    int trainSteps = 15;
    double totalLoss = 0.0;
    if (replayBuffer.length >= batchSize) {
      for (int step = 0; step < trainSteps; step++) {
        final batch = replayBuffer.sample(batchSize);
        for (final transition in batch) {
          double target;
          if (transition.isTerminal) {
            target = transition.finalRoundScore;
          } else {
            final nextResult = cnn.forwardFlat(transition.nextSpatial!, transition.nextNonSpatial!);
            target = (transition.stepReward + gamma * nextResult.output).clamp(-500.0, 500.0);
          }

          final forwardResult = cnn.forwardFlat(transition.spatial, transition.nonSpatial);
          totalLoss += (forwardResult.output - target) * (forwardResult.output - target);

          cnn.trainStepFlat(
            transition.spatial,
            forwardResult.denseInput,
            forwardResult.convOutput,
            forwardResult.hiddenOutput,
            forwardResult.output,
            target,
            lr,
          );
        }
      }
    }

    final double avgLoss = totalLoss / (trainSteps * batchSize);

    if (epoch % 10 == 0 || epoch == epochs) {
      double totalCnnScore = 0.0;
      int wins = 0;
      int totalGames = evalScenarios.length;

      // Evaluate CNN bot against 3 Medium bots using Isolates
      final evalFutures = <Future<List<double>>>[];
      for (int g = 0; g < totalGames; g++) {
        evalFutures.add(Isolate.run(() {
          final scenario = evalScenarios[g];
          final candidate = Player(
            id: 'candidate',
            name: 'CNN Candidate',
            isBot: true,
            botDifficulty: 'neural_cnn_fast',
            duckFamily: 'Space',
            neuralNetworkCnn: cnn,
          );
          final opponents = List.generate(3, (i) => Player(
            id: 'bot_$i',
            name: 'Opponent $i',
            isBot: true,
            botDifficulty: 'medium',
            duckFamily: 'Classic',
          ));

          final players = [candidate, ...opponents];
          final gameState = GameState(players: players);

          for (int round = 1; round <= 3; round++) {
            final roundScenario = scenario.rounds[round - 1];
            for (int pIdx = 0; pIdx < players.length; pIdx++) {
              players[pIdx].resetGrid([], specificLayout: roundScenario.playerLayouts[pIdx]);
            }

            gameState.deck = List<int>.from(roundScenario.deck);
            gameState.discardPile.clear();
            gameState.playedCaptainCards.clear();
            gameState.currentCard = null;
            gameState.previousCard = null;
            gameState.round = round;

            int turnCount = 0;
            while (true) {
              turnCount++;
              if (turnCount > 100) break;

              if (gameState.deck.isEmpty) {
                if (gameState.playedCaptainCards.isEmpty) break;
                gameState.deck = List.from(gameState.playedCaptainCards)..shuffle(random);
                gameState.playedCaptainCards.clear();
              }

              gameState.previousCard = gameState.currentCard;
              gameState.currentCard = gameState.deck.removeAt(0);

              if (gameState.currentCard == GameState.cardRepeat && gameState.previousCard == null) {
                if (gameState.deck.isNotEmpty) {
                  gameState.deck.add(GameState.cardRepeat);
                  gameState.deck.shuffle(random);
                  gameState.currentCard = gameState.deck.removeAt(0);
                } else {
                  gameState.currentCard = GameState.cardMax;
                }
              }

              bool everyoneQuacked = true;
              bool opponentClose = players.any((p) => p.grid.rawGrid.length <= 2);

              final List<BotMove?> moves = [];
              for (var p in players) {
                final activeVal = _getActiveCardValueForPlayer(p, gameState.currentCard!, gameState);
                final move = AIStrategy.computeBestMove(
                  grid: p.grid,
                  activeCardNumber: activeVal,
                  gameState: gameState,
                  difficulty: p.botDifficulty,
                  opponentClose: opponentClose,
                  botPlayer: p,
                );
                moves.add(move);
              }

              for (int i = 0; i < players.length; i++) {
                final p = players[i];
                final m = moves[i];
                if (m != null) {
                  p.grid.executeMove(m.from, m.to);
                  everyoneQuacked = false;
                } else {
                  p.saidQuack = true;
                }
              }

              if (everyoneQuacked) {
                gameState.discardPile.add(gameState.currentCard!);
              } else {
                gameState.playedCaptainCards.add(gameState.currentCard!);
              }

              bool roundEnded = players.any((p) => p.hasOnlyOneStack) || 
                                 gameState.discardPile.length >= gameState.discardThreshold;
              if (roundEnded) break;
            }

            for (var p in players) {
              int score;
              if (p.hasOnlyOneStack) {
                final topCardSplash = p.grid.rawGrid.values.first.visibleSplashPoints;
                score = -topCardSplash;
              } else {
                score = p.grid.totalSplashPoints;
              }
              p.addRoundScore(score);
            }
          }

          int bestOpponentScore = 9999;
          for (var opp in opponents) {
            if (opp.totalScore < bestOpponentScore) {
              bestOpponentScore = opp.totalScore;
            }
          }
          // Return candidate score and a 1.0 if won, else 0.0
          return [candidate.totalScore.toDouble(), candidate.totalScore < bestOpponentScore ? 1.0 : 0.0];
        }));
      }

      final evalResults = await Future.wait(evalFutures);
      for (var result in evalResults) {
        totalCnnScore += result[0];
        wins += result[1].toInt();
      }

      final double avgEvalScore = totalCnnScore / totalGames;
      final double winRate = wins / totalGames;

      print('Generation $epoch/$epochs | Epsilon: ${epsilon.toStringAsFixed(2)} | Lr: ${lr.toStringAsFixed(5)} | MSE-Loss: ${avgLoss.toStringAsFixed(4)}');
      print('  -> Eval-Durchschnittsscore: ${avgEvalScore.toStringAsFixed(2)} (Ziel: niedrig)');
      print('  -> Siege gegen Medium-Bots: $wins/$totalGames (${(winRate * 100.0).toStringAsFixed(1)}%)');

      if (winRate > bestWinRate || (winRate == bestWinRate && avgEvalScore < bestEvalScore)) {
        bestEvalScore = avgEvalScore;
        bestWinRate = winRate;
        final jsonWeights = jsonEncode(cnn.toJson());
        File('best_cnn_weights.json').writeAsStringSync(jsonWeights);
        print('  ==> Neue beste Gewichte gespeichert in best_cnn_weights.json!');
      }
    } else {
      if (epoch % 100 == 0) {
          print('Generation $epoch/$epochs | Epsilon: ${epsilon.toStringAsFixed(2)} | Lr: ${lr.toStringAsFixed(5)} | MSE-Loss: ${avgLoss.toStringAsFixed(4)}');
      }
    }

    // Checkpoint alle 10 Epochen speichern
    if (epoch % 10 == 0) {
      final checkpointData = {
        'epoch': epoch,
        'cnn': cnn.toJson(),
      };
      checkpointFile.writeAsStringSync(jsonEncode(checkpointData));
    }
  }

  print('\n=== CNN Q-LEARNING BOT OPTIMIERUNG ABGESCHLOSSEN ===');
}

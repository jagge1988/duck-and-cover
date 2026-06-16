// ignore_for_file: avoid_print
import 'dart:math';
import 'dart:io';
import 'dart:convert';
import 'dart:isolate';
import 'package:duck_and_cover/models/card_model.dart';
import 'package:duck_and_cover/models/game_state.dart';
import 'package:duck_and_cover/models/player.dart';
import 'package:duck_and_cover/models/bot_neural_network_raw.dart';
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

void main() async {
  print('=== DUCK & COVER RAW NEURAL BOT ML-TRAINING ===');
  print('Simuliere Self-Play-Spiele im Speicher...');
  
  final random = Random();
  const populationSize = 40;
  const generations = 200;
  const gamesPerEvaluation = 15;
  
  // 1. Initialisiere zufällige Population von Neuronalen Netzen (Rohdaten)
  List<RawNeuralBotChromosome> population = List.generate(populationSize, (idx) {
    return RawNeuralBotChromosome(
      nn: BotNeuralNetworkRaw.random(random),
    );
  });
  
  for (int gen = 1; gen <= generations; gen++) {
    print('\n--- GENERATION $gen/$generations ---');
    
    // 2. Pre-generate game scenarios for this generation (fair match grids & decks)
    final List<GameScenario> scenarios = List.generate(gamesPerEvaluation, (g) {
      final List<RoundScenario> rounds = List.generate(3, (r) {
        final List<CardModel> baseCards = List.generate(12, (i) => CardModel.fromNumber(i + 1));
        final List<CardModel> sharedLayout = List<CardModel>.from(baseCards)..shuffle(random);
        final List<List<CardModel>> layouts = List.generate(4, (p) => List<CardModel>.from(sharedLayout));
        
        // Generate deck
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
    
    // 3. Berechne Fitness für jedes Chromosom unter denselben Szenarien (parallelisiert per Isolate)
    print('Simuliere Spiele für die Population (parallelisiert)...');
    final futures = population.map((chromosome) {
      return Isolate.run(() {
        final randomInIsolate = Random();
        chromosome.evaluate(scenarios, randomInIsolate);
        return chromosome;
      });
    }).toList();
    
    population = await Future.wait(futures);
    
    // Sortiere nach Fitness absteigend (niedrigerer Durchschnittsscore = höhere Fitness)
    population.sort((a, b) => b.fitness.compareTo(a.fitness));
    
    final best = population.first;
    print('Bester Raw-Neural-Bot in dieser Generation:');
    print('  Durchschnittlicher Score: ${best.averageScore.toStringAsFixed(2)}');
    print('  Beste Einzelpartie (niedrigster Score): ${best.bestGameScore} Punkte');
    print('  Siege gegen Standard-Bots: ${best.wins}/${best.gamesPlayed} (${(best.wins/best.gamesPlayed * 100).toStringAsFixed(1)}%)');
    
    // Periodically save best weights
    if (gen % 10 == 0 || gen == generations) {
      final jsonWeightsTemp = jsonEncode({
        'weightsIH': best.nn.weightsIH,
        'biasesH': best.nn.biasesH,
        'weightsHO': best.nn.weightsHO,
        'biasO': best.nn.biasO,
      });
      File('best_raw_neural_weights.json').writeAsStringSync(jsonWeightsTemp);
      print('  -> Interims-Gewichte in best_raw_neural_weights.json gespeichert!');
    }

    // Selektion: Behalte Top 10 (Elite)
    final List<RawNeuralBotChromosome> nextGen = [];
    const eliteSize = 10;
    for (int i = 0; i < eliteSize; i++) {
      final elite = population[i];
      nextGen.add(RawNeuralBotChromosome(nn: elite.nn.clone()));
    }
    
    // Züchte die restlichen 40 Kinder
    while (nextGen.length < populationSize) {
      if (random.nextDouble() < 0.5) {
        // Crossover (Kreuzung)
        final parent1 = nextGen[random.nextInt(eliteSize)];
        final parent2 = nextGen[random.nextInt(eliteSize)];
        final childNN = crossover(parent1.nn, parent2.nn, random);
        nextGen.add(RawNeuralBotChromosome(nn: childNN));
      } else {
        // Mutation eines Eliten
        final parent = nextGen[random.nextInt(eliteSize)];
        final childNN = mutate(parent.nn, random);
        nextGen.add(RawNeuralBotChromosome(nn: childNN));
      }
    }
    
    population = nextGen;
  }
  
  final bestFinal = population.first;
  print('\n=== RAW NEURAL BOT OPTIMIERUNG ABGESCHLOSSEN ===');
  final jsonWeights = jsonEncode({
    'weightsIH': bestFinal.nn.weightsIH,
    'biasesH': bestFinal.nn.biasesH,
    'weightsHO': bestFinal.nn.weightsHO,
    'biasO': bestFinal.nn.biasO,
  });
  File('best_raw_neural_weights.json').writeAsStringSync(jsonWeights);
  print('Beste gefundene Gewichte wurden in best_raw_neural_weights.json gespeichert!');
}

BotNeuralNetworkRaw crossover(BotNeuralNetworkRaw p1, BotNeuralNetworkRaw p2, Random r) {
  final weightsIH = List<double>.generate(832, (i) => r.nextBool() ? p1.weightsIH[i] : p2.weightsIH[i]);
  final biasesH = List<double>.generate(16, (i) => r.nextBool() ? p1.biasesH[i] : p2.biasesH[i]);
  final weightsHO = List<double>.generate(16, (i) => r.nextBool() ? p1.weightsHO[i] : p2.weightsHO[i]);
  final biasO = r.nextBool() ? p1.biasO : p2.biasO;
  
  return BotNeuralNetworkRaw(
    weightsIH: weightsIH,
    biasesH: biasesH,
    weightsHO: weightsHO,
    biasO: biasO,
  );
}

BotNeuralNetworkRaw mutate(BotNeuralNetworkRaw p, Random r) {
  const double mutationRate = 0.25;
  const double mutationStrength = 0.3;
  
  double mutateValue(double val) {
    if (r.nextDouble() < mutationRate) {
      return (val + (r.nextDouble() - 0.5) * mutationStrength).clamp(-2.0, 2.0);
    }
    return val;
  }

  final weightsIH = List<double>.generate(832, (i) => mutateValue(p.weightsIH[i]));
  final biasesH = List<double>.generate(16, (i) => mutateValue(p.biasesH[i]));
  final weightsHO = List<double>.generate(16, (i) => mutateValue(p.weightsHO[i]));
  final biasO = mutateValue(p.biasO);
  
  return BotNeuralNetworkRaw(
    weightsIH: weightsIH,
    biasesH: biasesH,
    weightsHO: weightsHO,
    biasO: biasO,
  );
}

class RawNeuralBotChromosome {
  final BotNeuralNetworkRaw nn;
  double fitness = 0.0;
  double averageScore = 0.0;
  int wins = 0;
  int gamesPlayed = 0;
  int bestGameScore = 999;

  RawNeuralBotChromosome({required this.nn});

  void evaluate(List<GameScenario> scenarios, Random random) {
    int totalScore = 0;
    wins = 0;
    gamesPlayed = scenarios.length;
    bestGameScore = 999;
    
    for (int g = 0; g < scenarios.length; g++) {
      final scenario = scenarios[g];
      final candidate = Player(
        id: 'candidate', 
        name: 'Candidate', 
        isBot: true, 
        botDifficulty: 'neural_raw_fast', 
        duckFamily: 'Space', 
        neuralNetworkRaw: nn,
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
        
        int turnCount = 0;
        while (true) {
          turnCount++;
          if (turnCount > 100) {
            break; // Safety limit
          }
          
          if (gameState.deck.isEmpty) {
            if (gameState.playedCaptainCards.isEmpty) {
              break; 
            }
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
              weights: p.botWeights,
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
          
          bool roundEnded = false;
          for (var p in players) {
            if (p.hasOnlyOneStack) {
              roundEnded = true;
              break;
            }
          }
          if (gameState.discardPile.length >= gameState.discardThreshold) {
            roundEnded = true;
          }
          
          if (roundEnded) break;
        }
        
        for (var p in players) {
          int score = 0;
          if (p.hasOnlyOneStack) {
            final topCardSplash = p.grid.rawGrid.values.first.visibleSplashPoints;
            score = -topCardSplash;
          } else {
            score = p.grid.totalSplashPoints;
          }
          p.addRoundScore(score);
        }
      }
      
      final candidateScore = candidate.totalScore;
      totalScore += candidateScore;
      if (candidateScore < bestGameScore) {
        bestGameScore = candidateScore;
      }
      
      int bestOpponentScore = 9999;
      for (var opp in opponents) {
        if (opp.totalScore < bestOpponentScore) {
          bestOpponentScore = opp.totalScore;
        }
      }
      if (candidateScore < bestOpponentScore) {
        wins++;
      }
    }
    
    averageScore = totalScore / scenarios.length;
    fitness = -averageScore;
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
}

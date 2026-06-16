// ignore_for_file: avoid_print
import 'dart:math';
import 'package:duck_and_cover/models/card_model.dart';
import 'package:duck_and_cover/models/game_state.dart';
import 'package:duck_and_cover/models/player.dart';
import 'package:duck_and_cover/models/bot_weights.dart';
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

void main() {
  print('=== DUCK & COVER BOT ML-TRAINING (GENETISCHER ALGORITHMUS) ===');
  print('Simuliere Self-Play-Spiele im Speicher...');
  
  final random = Random();
  const populationSize = 50;
  const generations = 30;
  const gamesPerEvaluation = 30; // Anzahl der Spiele zur Evaluierung
  
  // 1. Initialisiere zufällige Population
  List<BotChromosome> population = List.generate(populationSize, (idx) {
    return BotChromosome(
      weights: BotWeights(
        wSplashes: 0.5 + random.nextDouble() * 4.0,
        wStacks: 1.0 + random.nextDouble() * 8.0,
        wComponents: 0.5 + random.nextDouble() * 5.0,
        singleStackBonus: 10.0 + random.nextDouble() * 100.0,
        wCentrality: 0.2 + random.nextDouble() * 3.0,
      ),
    );
  });
  
  for (int gen = 1; gen <= generations; gen++) {
    print('\n--- GENERATION $gen/$generations ---');
    
    // 2. Pre-generate game scenarios for this generation (fair match grids & decks)
    final List<GameScenario> scenarios = List.generate(gamesPerEvaluation, (g) {
      final List<RoundScenario> rounds = List.generate(3, (r) {
        // Generate a single starting layout and share it among all 4 players in the game (Gleiches Start-Muster)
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
    
    // 3. Berechne Fitness für jedes Chromosom unter denselben Szenarien
    print('Simuliere Spiele für die Population...');
    int completedBots = 0;
    for (var chromosome in population) {
      chromosome.evaluate(scenarios, random);
      completedBots++;
      if (completedBots % 10 == 0) {
        print('  Fortschritt: $completedBots/$populationSize Bots evaluiert...');
      }
    }
    
    // Sortiere nach Fitness absteigend (niedrigerer Durchschnittsscore = höhere Fitness)
    population.sort((a, b) => b.fitness.compareTo(a.fitness));
    
    final best = population.first;
    print('Bester Bot in dieser Generation:');
    print('  Gewichte: ${best.weights}');
    print('  Durchschnittlicher Score: ${best.averageScore.toStringAsFixed(2)}');
    print('  Beste Einzelpartie (niedrigster Score): ${best.bestGameScore} Punkte');
    print('  Siege gegen Standard-Bots: ${best.wins}/${best.gamesPlayed} (${(best.wins/best.gamesPlayed * 100).toStringAsFixed(1)}%)');
    
    // Selektion: Behalte Top 10 (Elite)
    final List<BotChromosome> nextGen = [];
    const eliteSize = 10;
    for (int i = 0; i < eliteSize; i++) {
      final elite = population[i];
      nextGen.add(BotChromosome(weights: elite.weights));
    }
    
    // Züchte die restlichen 40 Kinder
    while (nextGen.length < populationSize) {
      if (random.nextDouble() < 0.5) {
        // Crossover (Kreuzung)
        final parent1 = nextGen[random.nextInt(eliteSize)];
        final parent2 = nextGen[random.nextInt(eliteSize)];
        final childWeights = crossover(parent1.weights, parent2.weights, random);
        nextGen.add(BotChromosome(weights: childWeights));
      } else {
        // Mutation eines Eliten
        final parent = nextGen[random.nextInt(eliteSize)];
        final childWeights = mutate(parent.weights, random);
        nextGen.add(BotChromosome(weights: childWeights));
      }
    }
    
    population = nextGen;
  }
  
  print('\n=== OPTIMIERUNG ABGESCHLOSSEN ===');
  print('Beste gefundene Gewichte:');
  print(population.first.weights);
  print('Nutze diese Gewichte in lib/models/bot_weights.dart in der static const BotWeights.optimized Definition!');
}

BotWeights crossover(BotWeights p1, BotWeights p2, Random r) {
  return BotWeights(
    wSplashes: r.nextBool() ? p1.wSplashes : p2.wSplashes,
    wStacks: r.nextBool() ? p1.wStacks : p2.wStacks,
    wComponents: r.nextBool() ? p1.wComponents : p2.wComponents,
    singleStackBonus: r.nextBool() ? p1.singleStackBonus : p2.singleStackBonus,
    wCentrality: r.nextBool() ? p1.wCentrality : p2.wCentrality,
  );
}

BotWeights mutate(BotWeights p, Random r) {
  const double rate = 0.2;
  double wSplashes = p.wSplashes;
  double wStacks = p.wStacks;
  double wComponents = p.wComponents;
  double singleStackBonus = p.singleStackBonus;
  double wCentrality = p.wCentrality;
  
  if (r.nextDouble() < rate) wSplashes += (r.nextDouble() - 0.5) * 1.0;
  if (r.nextDouble() < rate) wStacks += (r.nextDouble() - 0.5) * 2.0;
  if (r.nextDouble() < rate) wComponents += (r.nextDouble() - 0.5) * 1.0;
  if (r.nextDouble() < rate) singleStackBonus += (r.nextDouble() - 0.5) * 20.0;
  if (r.nextDouble() < rate) wCentrality += (r.nextDouble() - 0.5) * 1.0;
  
  return BotWeights(
    wSplashes: wSplashes.clamp(0.1, 10.0),
    wStacks: wStacks.clamp(0.1, 15.0),
    wComponents: wComponents.clamp(0.1, 10.0),
    singleStackBonus: singleStackBonus.clamp(1.0, 200.0),
    wCentrality: wCentrality.clamp(0.1, 8.0),
  );
}

class BotChromosome {
  final BotWeights weights;
  double fitness = 0.0;
  double averageScore = 0.0;
  int wins = 0;
  int gamesPlayed = 0;
  int bestGameScore = 999;

  BotChromosome({required this.weights});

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
        botDifficulty: 'medium', 
        duckFamily: 'Space', 
        botWeights: weights,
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
        
        // Setup player grids using identical pre-generated layouts
        for (int pIdx = 0; pIdx < players.length; pIdx++) {
          players[pIdx].resetGrid([], specificLayout: roundScenario.playerLayouts[pIdx]);
        }
        
        // Setup deck using identical pre-generated card order
        gameState.deck = List<int>.from(roundScenario.deck);
        gameState.discardPile.clear();
        gameState.playedCaptainCards.clear();
        gameState.currentCard = null;
        gameState.previousCard = null;
        
        while (true) {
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

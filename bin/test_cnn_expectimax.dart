import 'dart:math';
import 'package:duck_and_cover/models/card_model.dart';
import 'package:duck_and_cover/models/game_state.dart';
import 'package:duck_and_cover/models/player.dart';
import 'package:duck_and_cover/ai/ai_strategy.dart';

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

void main() async {
  print('=== DUCK & COVER AI TOURNAMENT ===');
  print('Matchup: 1x CNN-Expectimax vs 3x Heuristic-Expectimax (Hard)');
  print('Simuliere 10 Matches (je 3 Runden). Bitte warten...');
  
  final random = Random(42);
  final int totalGames = 10;
  int cnnWins = 0;
  int hardWins = 0;
  double cnnTotalScore = 0.0;
  double hardTotalScore = 0.0;

  final stopwatch = Stopwatch()..start();

  for (int g = 0; g < totalGames; g++) {
    final candidate = Player(
      id: 'cnn',
      name: 'CNN Alpha',
      isBot: true,
      botDifficulty: 'neural_cnn', // This triggers Expectimax Depth 2 + CNN Eval
      duckFamily: 'Space',
    );
    final opponents = List.generate(3, (i) => Player(
      id: 'hard_\$i',
      name: 'Hard \$i',
      isBot: true,
      botDifficulty: 'hard', // Expectimax Depth 2 + Heuristic Eval
      duckFamily: 'Classic',
    ));

    final players = [candidate, ...opponents];
    final gameState = GameState(players: players);

    for (int round = 1; round <= 3; round++) {
      final List<CardModel> baseCards = List.generate(12, (i) => CardModel.fromNumber(i + 1));
      final List<CardModel> sharedLayout = List<CardModel>.from(baseCards)..shuffle(random);
      
      for (int pIdx = 0; pIdx < players.length; pIdx++) {
        players[pIdx].resetGrid([], specificLayout: List<CardModel>.from(sharedLayout));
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

    final candidateScore = candidate.totalScore;
    cnnTotalScore += candidateScore;
    
    double avgHardScore = 0.0;
    int bestOpponentScore = 9999;
    for (var opp in opponents) {
      avgHardScore += opp.totalScore;
      if (opp.totalScore < bestOpponentScore) {
        bestOpponentScore = opp.totalScore;
      }
    }
    avgHardScore /= opponents.length;
    hardTotalScore += avgHardScore;

    if (candidateScore < bestOpponentScore) {
      cnnWins++;
    } else {
      hardWins++;
    }
    
    print('Match ${g+1}: CNN Alpha (${candidateScore} Pkt) vs Beste Hard-Heuristik (${bestOpponentScore} Pkt)');
  }

  stopwatch.stop();
  print('\n=== TOURNAMENT RESULTS ===');
  print('Dauer: ${stopwatch.elapsed.inSeconds} Sekunden');
  print('CNN Alpha Siege: $cnnWins/$totalGames (${(cnnWins / totalGames * 100).toStringAsFixed(1)}%)');
  print('Heuristic Hard Siege: $hardWins/$totalGames');
  print('Durchschnittsscore CNN Alpha: ${(cnnTotalScore / totalGames).toStringAsFixed(2)}');
  print('Durchschnittsscore Hard (Avg over 3): ${(hardTotalScore / totalGames).toStringAsFixed(2)}');
}

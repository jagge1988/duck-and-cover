import 'package:flutter_test/flutter_test.dart';
import 'package:duck_and_cover/models/card_model.dart';
import 'package:duck_and_cover/models/card_stack.dart';
import 'package:duck_and_cover/models/player_grid.dart';
import 'package:duck_and_cover/models/game_state.dart';
import 'package:duck_and_cover/models/player.dart';
import 'package:duck_and_cover/ai/ai_strategy.dart';
import 'package:duck_and_cover/models/bot_weights.dart';

void main() {
  group('AI Strategy & Bot Tests', () {
    test('Heuristic evaluation function prioritizes lower splash scores', () {
      final gridA = PlayerGrid();
      final gridB = PlayerGrid();

      // Set up grid A with high splashes
      gridA.setStackAt(const Position(0, 0), CardStack(cards: [CardModel.fromNumber(12)])); // 5 splashes
      gridA.setStackAt(const Position(0, 1), CardStack(cards: [CardModel.fromNumber(11)])); // 4 splashes

      // Set up grid B with lower splashes
      gridB.setStackAt(const Position(0, 0), CardStack(cards: [CardModel.fromNumber(1)]));  // 0 splashes
      gridB.setStackAt(const Position(0, 1), CardStack(cards: [CardModel.fromNumber(2)]));  // 1 splash

      final scoreA = AIStrategy.evaluateGrid(gridA, false);
      final scoreB = AIStrategy.evaluateGrid(gridB, false);

      // Lower score is better (golf rules), so B should be smaller than A
      expect(scoreB, lessThan(scoreA));
    });

    test('Custom BotWeights change heuristic scoring evaluation', () {
      final grid = PlayerGrid();
      // Grid with 1 stack containing card 12 (5 splashes)
      grid.setStackAt(const Position(0, 0), CardStack(cards: [CardModel.fromNumber(12)]));

      // With default weights: singleStackBonus = 50.0.
      // Score for 1 stack is: -singleStackBonus - (topCardSplash * 5.0) = -50 - (5 * 5) = -75.
      final defaultScore = AIStrategy.evaluateGrid(grid, false);
      expect(defaultScore, equals(-75.0));

      // With custom weights: singleStackBonus = 100.0.
      // Expected score: -100 - (5 * 5) = -125.
      final customScore = AIStrategy.evaluateGrid(
        grid,
        false,
        weights: const BotWeights(singleStackBonus: 100.0),
      );
      expect(customScore, equals(-125.0));
    });

    test('Expectimax bot generates valid moves and explains them in German', () {
      final human = Player(id: 'human', name: 'Du', isBot: false, duckFamily: 'Classic');
      final bot = Player(id: 'bot_1', name: 'Einstein', isBot: true, duckFamily: 'Space');
      
      final gameState = GameState(players: [human, bot]);
      gameState.deck = [1, 2, 3];
      gameState.currentCard = 12; // Card 12 drawn

      // Manually arrange bot grid
      bot.grid.setStackAt(const Position(0, 0), CardStack(cards: [CardModel.fromNumber(12)])); // 5 splashes
      bot.grid.setStackAt(const Position(0, 1), CardStack(cards: [CardModel.fromNumber(9)]));  // 3 splashes

      // Compute best move for card 12
      final move = AIStrategy.computeBestMove(
        grid: bot.grid,
        activeCardNumber: 12,
        gameState: gameState,
        difficulty: 'hard',
        opponentClose: false,
        botPlayer: bot,
      );

      // The bot should choose to cover (0,1) since it has Card 9 (3 splashes) and is adjacent to Card 12
      expect(move, isNotNull);
      expect(move!.from, equals(const Position(0, 0)));
      expect(move.to, equals(const Position(0, 1)));
      
      // Verification of explainability: should contain German explanation text
      expect(move.explanation, contains('Ich habe die Ente 12'));
      expect(move.explanation, contains('gelegt, um deren 3 Spritzer zu verdecken'));
    });
  });
}

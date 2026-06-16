import 'package:flutter_test/flutter_test.dart';
import 'package:duck_and_cover/models/card_model.dart';
import 'package:duck_and_cover/models/card_stack.dart';
import 'package:duck_and_cover/models/player_grid.dart';
import 'package:duck_and_cover/models/game_state.dart';
import 'package:duck_and_cover/models/player.dart';
import 'package:duck_and_cover/models/bot_neural_network.dart';
import 'package:duck_and_cover/ai/ai_strategy.dart';

void main() {
  group('Neural Network Bot Tests', () {
    test('BotNeuralNetwork evaluation runs feed-forward successfully', () {
      const nn = BotNeuralNetwork.optimized;
      final inputs = [0.2, 0.4, 0.1, 0.3, 0.2, 0.5, 0.0, 0.33];
      
      final output = nn.evaluate(inputs);
      expect(output, isA<double>());
    });

    test('AIStrategy.evaluateGridNeural correctly evaluates board state', () {
      const nn = BotNeuralNetwork.optimized;
      final grid = PlayerGrid();
      grid.setStackAt(const Position(0, 0), CardStack(cards: [CardModel.fromNumber(12)]));
      grid.setStackAt(const Position(0, 1), CardStack(cards: [CardModel.fromNumber(9)]));

      final score = AIStrategy.evaluateGridNeural(grid, nn, 0.5, 0.0, 0.33);
      expect(score, isA<double>());
    });

    test('Neural bot computes best move and explains it in German', () {
      final human = Player(id: 'human', name: 'Du', isBot: false, duckFamily: 'Classic');
      final bot = Player(
        id: 'bot_1', 
        name: 'Neural Einstein', 
        isBot: true, 
        duckFamily: 'Space',
        botDifficulty: 'neural',
      );
      
      final gameState = GameState(players: [human, bot]);
      gameState.deck = [1, 2, 3];
      gameState.currentCard = 12;

      bot.grid.setStackAt(const Position(0, 0), CardStack(cards: [CardModel.fromNumber(12)]));
      bot.grid.setStackAt(const Position(0, 1), CardStack(cards: [CardModel.fromNumber(9)]));

      final move = AIStrategy.computeBestMove(
        grid: bot.grid,
        activeCardNumber: 12,
        gameState: gameState,
        difficulty: 'neural',
        opponentClose: false,
        botPlayer: bot,
      );

      expect(move, isNotNull);
      expect(move!.from, equals(const Position(0, 0)));
      expect(move.to, equals(const Position(0, 1)));
      expect(move.explanation, contains('künstliches neuronales Netz'));
    });
  });
}

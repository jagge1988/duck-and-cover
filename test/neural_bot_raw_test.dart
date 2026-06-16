import 'package:flutter_test/flutter_test.dart';
import 'package:duck_and_cover/models/card_model.dart';
import 'package:duck_and_cover/models/card_stack.dart';
import 'package:duck_and_cover/models/player_grid.dart';
import 'package:duck_and_cover/models/game_state.dart';
import 'package:duck_and_cover/models/player.dart';
import 'package:duck_and_cover/models/bot_neural_network_raw.dart';
import 'package:duck_and_cover/ai/ai_strategy.dart';

void main() {
  group('Raw Neural Network Bot Tests', () {
    test('BotNeuralNetworkRaw evaluation runs feed-forward successfully', () {
      final nn = BotNeuralNetworkRaw.optimized;
      final inputs = List<double>.generate(52, (i) => i / 100.0);
      
      final output = nn.evaluate(inputs);
      expect(output, isA<double>());
    });

    test('AIStrategy.evaluateGridNeuralRaw correctly evaluates board state', () {
      final nn = BotNeuralNetworkRaw.optimized;
      final grid = PlayerGrid();
      grid.setStackAt(const Position(0, 0), CardStack(cards: [CardModel.fromNumber(12)]));
      grid.setStackAt(const Position(0, 1), CardStack(cards: [CardModel.fromNumber(9)]));

      final bot = Player(
        id: 'bot_1', 
        name: 'Neural Einstein', 
        isBot: true, 
        duckFamily: 'Space',
        botDifficulty: 'neural_raw',
      );
      final human = Player(id: 'human', name: 'Du', isBot: false, duckFamily: 'Classic');
      final gameState = GameState(players: [human, bot]);

      final score = AIStrategy.evaluateGridNeuralRaw(grid, nn, gameState, bot);
      expect(score, isA<double>());
    });

    test('Raw neural bot computes best move and explains it in German', () {
      final human = Player(id: 'human', name: 'Du', isBot: false, duckFamily: 'Classic');
      final bot = Player(
        id: 'bot_1', 
        name: 'Raw Neural Einstein', 
        isBot: true, 
        duckFamily: 'Space',
        botDifficulty: 'neural_raw',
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
        difficulty: 'neural_raw',
        opponentClose: false,
        botPlayer: bot,
      );

      expect(move, isNotNull);
      expect(move!.from, equals(const Position(0, 0)));
      expect(move.to, equals(const Position(0, 1)));
      expect(move.explanation, contains('Rohdaten-Evaluator'));
    });
  });
}

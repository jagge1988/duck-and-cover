import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:duck_and_cover/models/card_model.dart';
import 'package:duck_and_cover/models/card_stack.dart';
import 'package:duck_and_cover/models/player_grid.dart';
import 'package:duck_and_cover/models/game_state.dart';
import 'package:duck_and_cover/models/player.dart';
import 'package:duck_and_cover/models/bot_cnn_raw.dart';
import 'package:duck_and_cover/ai/ai_strategy.dart';

void main() {
  group('CNN Bot Tests', () {
    test('CNN Model forward pass runs successfully', () {
      final cnn = BotCNNRaw.random(Random(42));
      final spatial = List.generate(5, (_) =>
        List.generate(5, (_) =>
          List<double>.filled(3, 0.5)
        )
      );
      final nonSpatial = List<double>.filled(16, 0.2);

      final result = cnn.forward(spatial, nonSpatial);
      expect(result.output, isA<double>());
      expect(result.convOutput.length, 5);
      expect(result.convOutput[0].length, 5);
      expect(result.convOutput[0][0].length, 4);
      expect(result.denseInput.length, 116);
      expect(result.hiddenOutput.length, 16);
    });

    test('CNN training step decreases loss on synthetic sample', () {
      final cnn = BotCNNRaw.random(Random(42));
      final spatial = List.generate(5, (_) =>
        List.generate(5, (_) =>
          List<double>.filled(3, 0.5)
        )
      );
      final nonSpatial = List<double>.filled(16, 0.2);
      const double targetValue = 5.0;

      // Calculate initial loss
      var forwardResult = cnn.forward(spatial, nonSpatial);
      final double initialLoss = (forwardResult.output - targetValue) * (forwardResult.output - targetValue);

      // Perform a training step
      cnn.trainStep(forwardResult, targetValue, 0.1);

      // Calculate new loss
      forwardResult = cnn.forward(spatial, nonSpatial);
      final double newLoss = (forwardResult.output - targetValue) * (forwardResult.output - targetValue);

      expect(newLoss, lessThan(initialLoss));
    });

    test('AIStrategy.evaluateGridCNN evaluates the board state using spatial CNN', () {
      final cnn = BotCNNRaw.random(Random(42));
      final grid = PlayerGrid();
      grid.setStackAt(const Position(0, 0), CardStack(cards: [CardModel.fromNumber(12)]));
      grid.setStackAt(const Position(0, 1), CardStack(cards: [CardModel.fromNumber(9)]));

      final bot = Player(
        id: 'bot_1',
        name: 'CNN Einstein',
        isBot: true,
        duckFamily: 'Space',
        botDifficulty: 'neural_cnn',
      );
      final human = Player(id: 'human', name: 'Du', isBot: false, duckFamily: 'Classic');
      final gameState = GameState(players: [human, bot]);

      final score = AIStrategy.evaluateGridCNN(grid, cnn, gameState, bot);
      expect(score, isA<double>());
    });

    test('CNN Bot computes best move and explains it in German', () {
      final human = Player(id: 'human', name: 'Du', isBot: false, duckFamily: 'Classic');
      final bot = Player(
        id: 'bot_1',
        name: 'CNN Q-Learning Bot',
        isBot: true,
        duckFamily: 'Space',
        botDifficulty: 'neural_cnn',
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
        difficulty: 'neural_cnn',
        opponentClose: false,
        botPlayer: bot,
      );

      expect(move, isNotNull);
      expect(move!.from, equals(const Position(0, 0)));
      expect(move.to, equals(const Position(0, 1)));
      expect(move.explanation, contains('Faltungsnetzwerk'));
    });
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:duck_and_cover/models/card_model.dart';
import 'package:duck_and_cover/models/card_stack.dart';
import 'package:duck_and_cover/models/player_grid.dart';

void main() {
  group('Duck & Cover Game Logic Tests', () {
    test('CardModel initial values are correctly mapped to splash points', () {
      final card1 = CardModel.fromNumber(1);
      final card5 = CardModel.fromNumber(5);
      final card12 = CardModel.fromNumber(12);

      expect(card1.splashPoints, equals(0));
      expect(card5.splashPoints, equals(2));
      expect(card12.splashPoints, equals(5));
    });

    test('PlayerGrid initialization sets up exactly 12 stacks of size 1', () {
      final List<CardModel> cards = List.generate(12, (i) => CardModel.fromNumber(i + 1));
      final grid = PlayerGrid.initializeRandom(cards);

      expect(grid.stacks.length, equals(12));
      expect(grid.occupiedPositions.length, equals(12));
      expect(grid.emptyPositions.length, equals(0));

      for (var stack in grid.stacks.values) {
        expect(stack.size, equals(1));
      }
    });

    test('Valid movement rules: Cover and Duck', () {
      final grid = PlayerGrid();
      
      // Manually set up known grid layout to avoid randomness in test
      // Position (0,0): Card 12 (5 splashes)
      // Position (0,1): Card 1 (0 splashes)
      // Position (1,0): Empty
      final card12 = CardModel.fromNumber(12);
      final card1 = CardModel.fromNumber(1);
      
      grid.setStackAt(const Position(0, 0), CardStack(cards: [card12]));
      grid.setStackAt(const Position(0, 1), CardStack(cards: [card1]));

      // Check valid moves for position (0,1)
      final validMoves = grid.getValidMovesForPosition(const Position(0, 1));
      
      // Pos (0,1) has occupied neighbor (0,0) -> Cover is valid
      expect(validMoves.contains(const Position(0, 0)), isTrue);
      
      // Pos (1,0) is empty but is it adjacent to another occupied slot?
      // Pos (1,0) is adjacent to (0,0) which is occupied. So Duck to (1,0) is valid!
      expect(validMoves.contains(const Position(1, 0)), isTrue);

      // Execute Cover move: (0,1) covers (0,0)
      final successCover = grid.executeMove(const Position(0, 1), const Position(0, 0));
      expect(successCover, isTrue);
      expect(grid.stacks.containsKey(const Position(0, 1)), isFalse);
      expect(grid.stacks[const Position(0, 0)]!.size, equals(2));
      expect(grid.stacks[const Position(0, 0)]!.visibleNumber, equals(1)); // Card 1 is now on top
      expect(grid.stacks[const Position(0, 0)]!.visibleSplashPoints, equals(0)); // visible splash points is 0
    });

    test('Scoring calculates correctly for multiple stacks vs single stack', () {
      // 1. Multiple stacks
      final List<CardModel> cards = List.generate(12, (i) => CardModel.fromNumber(i + 1));
      final grid = PlayerGrid.initializeRandom(cards);
      
      // Since all 12 cards are visible, total splash points is the sum of all cards' splashes
      // Splashes: 0 (card 1) + 1*2 (cards 2,3) + 2*3 (cards 4,5,6) + 3*3 (cards 7,8,9) + 4*2 (cards 10,11) + 5 (card 12) = 0 + 2 + 6 + 9 + 8 + 5 = 30
      expect(grid.totalSplashPoints, equals(30));

      // 2. Single stack (simulated)
      final singleGrid = PlayerGrid();
      final card12 = CardModel.fromNumber(12);
      singleGrid.setStackAt(const Position(0, 0), CardStack(cards: List.generate(12, (i) => card12)));

      expect(singleGrid.occupiedPositions.length, equals(1));
      expect(singleGrid.totalSplashPoints, equals(5)); // visible splash of top card is 5
    });

    test('PlayerGrid.initializeWithLayout sets up identical grids when given the same layout', () {
      final List<CardModel> baseCards = List.generate(12, (i) => CardModel.fromNumber(i + 1));
      
      // Shuffle layout once
      final shuffledLayout = List<CardModel>.from(baseCards)..shuffle();

      final grid1 = PlayerGrid.initializeWithLayout(shuffledLayout);
      final grid2 = PlayerGrid.initializeWithLayout(shuffledLayout);

      // Verify that occupied positions and stack values match exactly
      expect(grid1.occupiedPositions.length, equals(12));
      expect(grid2.occupiedPositions.length, equals(12));

      for (var pos in grid1.occupiedPositions) {
        expect(grid2.stacks.containsKey(pos), isTrue);
        expect(grid1.getStackAt(pos)!.visibleNumber, equals(grid2.getStackAt(pos)!.visibleNumber));
      }
    });
  });
}

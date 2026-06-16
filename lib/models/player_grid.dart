import 'dart:math';
import 'card_model.dart';
import 'card_stack.dart';

class Position {
  final int x;
  final int y;

  const Position(this.x, this.y);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Position &&
          runtimeType == other.runtimeType &&
          x == other.x &&
          y == other.y;

  @override
  int get hashCode => x.hashCode ^ y.hashCode;

  @override
  String toString() => '($x, $y)';

  bool isAdjacentTo(Position other) {
    return (x == other.x && (y - other.y).abs() == 1) ||
        (y == other.y && (x - other.x).abs() == 1);
  }
}

class PlayerGrid {
  final Map<Position, CardStack> _grid = {};

  PlayerGrid();

  // Initialize with 12 cards shuffled randomly
  PlayerGrid.initializeRandom(List<CardModel> cards) {
    assert(cards.length == 12);
    final shuffledCards = List<CardModel>.from(cards)..shuffle(Random());
    
    int index = 0;
    for (int y = 0; y < 3; y++) {
      for (int x = 0; x < 4; x++) {
        _grid[Position(x, y)] = CardStack(cards: [shuffledCards[index++]]);
      }
    }
  }

  // Initialize with 12 pre-shuffled cards (same layout for all players)
  PlayerGrid.initializeWithLayout(List<CardModel> shuffledCards) {
    assert(shuffledCards.length == 12);
    
    int index = 0;
    for (int y = 0; y < 3; y++) {
      for (int x = 0; x < 4; x++) {
        _grid[Position(x, y)] = CardStack(cards: [shuffledCards[index++]]);
      }
    }
  }

  Map<Position, CardStack> get stacks => Map.unmodifiable(_grid);
  Map<Position, CardStack> get rawGrid => _grid;

  CardStack? getStackAt(Position pos) => _grid[pos];

  void setStackAt(Position pos, CardStack stack) {
    _grid[pos] = stack;
  }

  void removeStackAt(Position pos) {
    _grid.remove(pos);
  }

  // Get position of stack that has the given number on top
  Position? findPositionOfNumber(int number) {
    for (var entry in _grid.entries) {
      if (entry.value.visibleNumber == number) {
        return entry.key;
      }
    }
    return null;
  }

  // Find all positions with visible stacks
  List<Position> get occupiedPositions => _grid.keys.toList();

  // Find all empty positions in the 4x3 grid
  List<Position> get emptyPositions {
    final List<Position> empty = [];
    for (int y = 0; y < 3; y++) {
      for (int x = 0; x < 4; x++) {
        final pos = Position(x, y);
        if (!_grid.containsKey(pos)) {
          empty.add(pos);
        }
      }
    }
    return empty;
  }

  // Calculate total visible splash points
  int get totalSplashPoints {
    int sum = 0;
    for (var stack in _grid.values) {
      sum += stack.visibleSplashPoints;
    }
    return sum;
  }

  // Get valid moves for a card stack currently at a position (no boundaries)
  List<Position> getValidMovesForPosition(Position fromPos) {
    final stackToMove = _grid[fromPos];
    if (stackToMove == null) return [];

    final List<Position> validDestinations = [];

    // 1. Cover moves: orthogonally adjacent occupied slots
    for (var offset in [
      const Position(0, 1),
      const Position(0, -1),
      const Position(1, 0),
      const Position(-1, 0),
    ]) {
      final adjPos = Position(fromPos.x + offset.x, fromPos.y + offset.y);
      if (_grid.containsKey(adjPos)) {
        validDestinations.add(adjPos);
      }
    }

    // 2. Duck moves: unoccupied positions that are adjacent to at least one OTHER stack
    final Set<Position> validEmpty = {};
    for (var occupiedPos in _grid.keys) {
      if (occupiedPos == fromPos) continue; // Must be adjacent to OTHER stack
      for (var offset in [
        const Position(0, 1),
        const Position(0, -1),
        const Position(1, 0),
        const Position(-1, 0),
      ]) {
        final neighbor = Position(occupiedPos.x + offset.x, occupiedPos.y + offset.y);
        if (!_grid.containsKey(neighbor)) {
          validEmpty.add(neighbor);
        }
      }
    }
    validDestinations.addAll(validEmpty);

    return validDestinations;
  }

  // Execute a move: move stack from fromPos to toPos
  bool executeMove(Position fromPos, Position toPos) {
    final stackToMove = _grid[fromPos];
    if (stackToMove == null) return false;

    final validMoves = getValidMovesForPosition(fromPos);
    if (!validMoves.contains(toPos)) return false;

    if (_grid.containsKey(toPos)) {
      // Cover (Stack) action: place on top of target stack
      // Clone target stack before mutating so shared instances in shallow grid clones are not affected
      final targetStack = _grid[toPos]!.clone();
      targetStack.addStackOnTop(stackToMove);
      _grid[toPos] = targetStack;
      _grid.remove(fromPos);
    } else {
      // Duck (Move) action: move to empty slot
      _grid[toPos] = stackToMove;
      _grid.remove(fromPos);
    }
    return true;
  }

  // Check compactness: number of connected components.
  // Ideally, we want all cards to be in 1 component (so compactness = 1).
  int get compactness {
    if (_grid.isEmpty) return 0;

    int components = 0;
    final visited = <Position>{};

    for (var pos in _grid.keys) {
      if (!visited.contains(pos)) {
        components++;
        _dfs(pos, visited);
      }
    }
    return components;
  }

  void _dfs(Position current, Set<Position> visited) {
    visited.add(current);
    for (var offset in [
      const Position(0, 1),
      const Position(0, -1),
      const Position(1, 0),
      const Position(-1, 0),
    ]) {
      final neighbor = Position(current.x + offset.x, current.y + offset.y);
      if (_grid.containsKey(neighbor) && !visited.contains(neighbor)) {
        _dfs(neighbor, visited);
      }
    }
  }

  // Clone grid state for AI simulation (shallow map copy is safe because stacks are only mutated on Cover moves where we clone)
  PlayerGrid clone() {
    final cloned = PlayerGrid();
    cloned._grid.addAll(_grid);
    return cloned;
  }

  @override
  String toString() {
    final buffer = StringBuffer();
    for (int y = 0; y < 3; y++) {
      for (int x = 0; x < 4; x++) {
        final stack = _grid[Position(x, y)];
        if (stack == null) {
          buffer.write('[ _ ] ');
        } else {
          buffer.write('[${stack.visibleNumber}(${stack.visibleSplashPoints})] ');
        }
      }
      buffer.writeln();
    }
    return buffer.toString();
  }
}

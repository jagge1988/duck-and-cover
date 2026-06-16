import 'player.dart';

enum GamePhase {
  setup,
  roundStart,
  playerTurn,
  roundScoring,
  gameOver,
}

class GameState {
  final List<Player> players;
  List<int> deck = [];
  List<int> discardPile = [];
  List<int> playedCaptainCards = [];
  int? currentCard;
  int? previousCard;
  int round = 1;
  GamePhase phase = GamePhase.setup;
  
  // Card log for the current round
  final List<int> drawnCardHistory = [];

  // Constants for special cards
  static const int cardMax = 13;
  static const int cardRepeat = 14;

  GameState({required this.players});

  int get discardThreshold {
    final count = players.length;
    if (count <= 2) return 9;
    if (count == 3) return 8;
    if (count == 4) return 7;
    if (count == 5) return 6;
    return 5; // For 6 or more players
  }

  // Get remaining card counts in Captain's deck
  Map<int, int> getRemainingCardCounts() {
    final Map<int, int> counts = {};
    for (int i = 1; i <= 12; i++) {
      counts[i] = 0;
    }
    counts[cardMax] = 0;
    counts[cardRepeat] = 0;

    for (var card in deck) {
      counts[card] = (counts[card] ?? 0) + 1;
    }
    
    return counts;
  }

  // Get total remaining cards in deck
  int get remainingDeckSize => deck.length;

  GameState clone() {
    final cloned = GameState(
      players: players.map((p) => p.clone()).toList(),
    );
    cloned.deck = List.from(deck);
    cloned.discardPile = List.from(discardPile);
    cloned.playedCaptainCards = List.from(playedCaptainCards);
    cloned.currentCard = currentCard;
    cloned.previousCard = previousCard;
    cloned.round = round;
    cloned.phase = phase;
    cloned.drawnCardHistory.addAll(drawnCardHistory);
    return cloned;
  }
}

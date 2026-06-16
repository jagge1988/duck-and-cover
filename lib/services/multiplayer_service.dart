import '../models/player_grid.dart';
import '../models/card_model.dart';
import '../models/card_stack.dart';

class PlayerRoomData {
  final String id;
  final String name;
  final String duckFamily;
  final bool saidQuack;
  final List<int> scores;
  final PlayerGrid grid;
  final bool isReady;

  PlayerRoomData({
    required this.id,
    required this.name,
    required this.duckFamily,
    required this.saidQuack,
    required this.scores,
    required this.grid,
    required this.isReady,
  });

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> gridJson = {};
    grid.stacks.forEach((pos, stack) {
      gridJson['${pos.x},${pos.y}'] = stack.cards.map((c) => c.number).toList();
    });

    return {
      'id': id,
      'name': name,
      'duckFamily': duckFamily,
      'saidQuack': saidQuack,
      'scores': scores,
      'grid': gridJson,
      'isReady': isReady,
    };
  }

  factory PlayerRoomData.fromJson(Map<String, dynamic> json) {
    final grid = PlayerGrid();
    final gridJson = json['grid'] as Map<String, dynamic>? ?? {};
    
    gridJson.forEach((key, val) {
      final coords = key.split(',');
      if (coords.length == 2) {
        final x = int.parse(coords[0]);
        final y = int.parse(coords[1]);
        final List<dynamic> cardNums = val as List<dynamic>;
        final List<CardModel> cards = cardNums.map((n) => CardModel.fromNumber(n as int)).toList();
        grid.setStackAt(Position(x, y), CardStack(cards: cards));
      }
    });

    return PlayerRoomData(
      id: json['id'] as String,
      name: json['name'] as String,
      duckFamily: json['duckFamily'] as String,
      saidQuack: json['saidQuack'] as bool? ?? false,
      scores: List<int>.from(json['scores'] as List<dynamic>? ?? []),
      grid: grid,
      isReady: json['isReady'] as bool? ?? false,
    );
  }
}

class MultiplayerRoom {
  final String roomId;
  final String status; // 'lobby', 'playing', 'finished'
  final String hostId;
  final int round;
  final int? currentCard;
  final int? previousCard;
  final List<int> deck;
  final List<int> discardPile;
  final List<int> playedCaptainCards;
  final List<PlayerRoomData> players;
  final Map<String, dynamic> movesSubmitted; // playerId -> {'from': {'x': x, 'y': y}, 'to': {'x': x, 'y': y}, 'type': 'move' | 'quack'}

  MultiplayerRoom({
    required this.roomId,
    required this.status,
    required this.hostId,
    required this.round,
    this.currentCard,
    this.previousCard,
    required this.deck,
    required this.discardPile,
    required this.playedCaptainCards,
    required this.players,
    required this.movesSubmitted,
  });

  Map<String, dynamic> toJson() {
    return {
      'roomId': roomId,
      'status': status,
      'hostId': hostId,
      'round': round,
      'currentCard': currentCard,
      'previousCard': previousCard,
      'deck': deck,
      'discardPile': discardPile,
      'playedCaptainCards': playedCaptainCards,
      'players': players.map((p) => p.toJson()).toList(),
      'movesSubmitted': movesSubmitted,
    };
  }

  factory MultiplayerRoom.fromJson(Map<String, dynamic> json) {
    final playersJson = json['players'] as List<dynamic>? ?? [];
    final players = playersJson
        .map((p) => PlayerRoomData.fromJson(Map<String, dynamic>.from(p as Map)))
        .toList();

    return MultiplayerRoom(
      roomId: json['roomId'] as String,
      status: json['status'] as String,
      hostId: json['hostId'] as String,
      round: json['round'] as int? ?? 1,
      currentCard: json['currentCard'] as int?,
      previousCard: json['previousCard'] as int?,
      deck: List<int>.from(json['deck'] as List<dynamic>? ?? []),
      discardPile: List<int>.from(json['discardPile'] as List<dynamic>? ?? []),
      playedCaptainCards: List<int>.from(json['playedCaptainCards'] as List<dynamic>? ?? []),
      players: players,
      movesSubmitted: Map<String, dynamic>.from(json['movesSubmitted'] as Map? ?? {}),
    );
  }
}

abstract class MultiplayerService {
  /// Sign in anonymously to get a unique user ID
  Future<String> signInAnonymously();

  /// Create a new game room
  Future<MultiplayerRoom> createRoom(String roomCode, String hostId, String hostName, String duckFamily);

  /// Join an existing game room
  Future<MultiplayerRoom> joinRoom(String roomCode, String playerId, String playerName, String duckFamily);

  /// Set the ready state of a player in a lobby
  Future<void> setReady(String roomCode, String playerId, bool isReady);

  /// Submit a valid grid move to the room
  Future<void> submitMove(String roomCode, String playerId, Position from, Position to);

  /// Submit a "Quack" action to the room
  Future<void> submitQuack(String roomCode, String playerId);

  /// Update the entire room document (typically done by the host to transition phases/rounds)
  Future<void> updateRoom(String roomCode, Map<String, dynamic> data);

  /// Stream of the room's real-time state changes
  Stream<MultiplayerRoom> streamRoom(String roomCode);

  /// Leave a room
  Future<void> leaveRoom(String roomCode, String playerId);
}

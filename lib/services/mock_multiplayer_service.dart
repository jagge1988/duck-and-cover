import 'dart:async';
import 'dart:math';
import '../models/player_grid.dart';
import '../models/card_model.dart';
import '../models/game_state.dart';
import '../models/player.dart';
import '../ai/ai_strategy.dart';
import 'multiplayer_service.dart';

class MockMultiplayerService implements MultiplayerService {
  final Map<String, MultiplayerRoom> _rooms = {};
  final Map<String, StreamController<MultiplayerRoom>> _streams = {};
  final Random _random = Random();

  void _notify(String roomCode) {
    final room = _rooms[roomCode];
    if (room != null && _streams.containsKey(roomCode)) {
      _streams[roomCode]!.add(room);
    }
  }

  @override
  Future<String> signInAnonymously() async {
    return 'player_mock_${_random.nextInt(10000)}';
  }

  @override
  Future<MultiplayerRoom> createRoom(
    String roomCode,
    String hostId,
    String hostName,
    String duckFamily,
  ) async {
    final host = PlayerRoomData(
      id: hostId,
      name: hostName,
      duckFamily: duckFamily,
      saidQuack: false,
      scores: [],
      grid: PlayerGrid(),
      isReady: true,
    );

    final room = MultiplayerRoom(
      roomId: roomCode,
      status: 'lobby',
      hostId: hostId,
      round: 1,
      currentCard: null,
      previousCard: null,
      deck: [],
      discardPile: [],
      playedCaptainCards: [],
      players: [host],
      movesSubmitted: {},
    );

    _rooms[roomCode] = room;
    _streams[roomCode] = StreamController<MultiplayerRoom>.broadcast();
    _notify(roomCode);

    // Simulate two mock players joining the lobby shortly after
    _simulateOpponentJoining(roomCode);

    return room;
  }

  void _simulateOpponentJoining(String roomCode) async {
    await Future.delayed(const Duration(milliseconds: 1200));
    var room = _rooms[roomCode];
    if (room == null || room.status != 'lobby') return;

    final bot1 = PlayerRoomData(
      id: 'bot_alex',
      name: 'Alex (Simuliert)',
      duckFamily: 'Piratenenten',
      saidQuack: false,
      scores: [],
      grid: PlayerGrid.initializeRandom(List.generate(12, (i) => CardModel.fromNumber(i + 1))),
      isReady: false,
    );
    room.players.add(bot1);
    _notify(roomCode);

    await Future.delayed(const Duration(milliseconds: 1500));
    room = _rooms[roomCode];
    if (room == null || room.status != 'lobby') return;

    final bot2 = PlayerRoomData(
      id: 'bot_sophia',
      name: 'Sophia (Simuliert)',
      duckFamily: 'Weltraumenten',
      saidQuack: false,
      scores: [],
      grid: PlayerGrid.initializeRandom(List.generate(12, (i) => CardModel.fromNumber(i + 1))),
      isReady: false,
    );
    room.players.add(bot2);
    _notify(roomCode);

    // Ready up simulated players after a delay
    await Future.delayed(const Duration(milliseconds: 1000));
    await setReady(roomCode, 'bot_alex', true);
    await Future.delayed(const Duration(milliseconds: 800));
    await setReady(roomCode, 'bot_sophia', true);
  }

  @override
  Future<MultiplayerRoom> joinRoom(
    String roomCode,
    String playerId,
    String playerName,
    String duckFamily,
  ) async {
    final room = _rooms[roomCode];
    if (room == null) {
      throw Exception('Raum $roomCode existiert nicht!');
    }

    if (room.status != 'lobby') {
      throw Exception('Spiel hat bereits begonnen!');
    }

    if (room.players.any((p) => p.id == playerId)) {
      return room;
    }

    final newPlayer = PlayerRoomData(
      id: playerId,
      name: playerName,
      duckFamily: duckFamily,
      saidQuack: false,
      scores: [],
      grid: PlayerGrid(),
      isReady: false,
    );

    room.players.add(newPlayer);
    _notify(roomCode);
    return room;
  }

  @override
  Future<void> setReady(String roomCode, String playerId, bool isReady) async {
    final room = _rooms[roomCode];
    if (room == null) return;

    final idx = room.players.indexWhere((p) => p.id == playerId);
    if (idx != -1) {
      final p = room.players[idx];
      room.players[idx] = PlayerRoomData(
        id: p.id,
        name: p.name,
        duckFamily: p.duckFamily,
        saidQuack: p.saidQuack,
        scores: p.scores,
        grid: p.grid,
        isReady: isReady,
      );
      _notify(roomCode);
    }
  }

  @override
  Future<void> submitMove(String roomCode, String playerId, Position from, Position to) async {
    final room = _rooms[roomCode];
    if (room == null) return;

    room.movesSubmitted[playerId] = {
      'from': {'x': from.x, 'y': from.y},
      'to': {'x': to.x, 'y': to.y},
      'type': 'move',
    };
    _notify(roomCode);

    _checkAndSimulateTurnResolution(roomCode);
  }

  @override
  Future<void> submitQuack(String roomCode, String playerId) async {
    final room = _rooms[roomCode];
    if (room == null) return;

    room.movesSubmitted[playerId] = {
      'type': 'quack',
    };
    _notify(roomCode);

    _checkAndSimulateTurnResolution(roomCode);
  }

  @override
  Future<void> updateRoom(String roomCode, Map<String, dynamic> data) async {
    final room = _rooms[roomCode];
    if (room == null) return;

    // Simulate simple fields updates
    if (data.containsKey('status')) {
      final status = data['status'] as String;
      final updatedRoom = MultiplayerRoom(
        roomId: room.roomId,
        status: status,
        hostId: room.hostId,
        round: data['round'] as int? ?? room.round,
        currentCard: data['currentCard'] as int?,
        previousCard: data['previousCard'] as int?,
        deck: List<int>.from(data['deck'] as List? ?? room.deck),
        discardPile: List<int>.from(data['discardPile'] as List? ?? room.discardPile),
        playedCaptainCards: List<int>.from(data['playedCaptainCards'] as List? ?? room.playedCaptainCards),
        players: room.players,
        movesSubmitted: room.movesSubmitted,
      );
      _rooms[roomCode] = updatedRoom;
    }
    _notify(roomCode);

    // If status transitioned to playing, schedule AI bot turns if cards are drawn
    if (data['status'] == 'playing') {
      _triggerBotTurnSimulation(roomCode);
    }
  }

  void _triggerBotTurnSimulation(String roomCode) async {
    await Future.delayed(const Duration(milliseconds: 1000));
    final room = _rooms[roomCode];
    if (room == null || room.status != 'playing') return;

    // Simulate moves for bot players automatically using AIStrategy
    for (var p in room.players) {
      if (p.id.startsWith('bot_')) {
        _simulateBotResponse(roomCode, p);
      }
    }
  }

  void _simulateBotResponse(String roomCode, PlayerRoomData bot) async {
    final room = _rooms[roomCode];
    if (room == null || room.currentCard == null) return;

    // Random choice delay to simulate online thinking
    await Future.delayed(Duration(milliseconds: 800 + _random.nextInt(1200)));

    final card = room.currentCard!;
    int activeVal = card;
    if (card == GameState.cardMax) {
      int maxVal = -1;
      for (var stack in bot.grid.stacks.values) {
        if (stack.visibleNumber > maxVal) maxVal = stack.visibleNumber;
      }
      activeVal = maxVal;
    } else if (card == GameState.cardRepeat) {
      activeVal = room.previousCard ?? 1;
    }

    // Standard dummy gamestate for AIStrategy evaluation
    final playersList = room.players.map((p) => p.id == bot.id
        ? bot
        : PlayerRoomData(
            id: p.id,
            name: p.name,
            duckFamily: p.duckFamily,
            saidQuack: p.saidQuack,
            scores: p.scores,
            grid: p.grid,
            isReady: p.isReady,
          )).toList();
    
    // Check if opponents close
    bool opponentClose = playersList.any((p) => p.grid.occupiedPositions.length <= 2);

    final dummyBot = Player(
      id: bot.id,
      name: bot.name,
      isBot: true,
      duckFamily: bot.duckFamily,
    );
    dummyBot.roundScores.addAll(bot.scores);

    final dummyPlayers = playersList.map((p) {
      final dp = Player(
        id: p.id,
        name: p.name,
        isBot: true,
        duckFamily: p.duckFamily,
      );
      dp.roundScores.addAll(p.scores);
      return dp;
    }).toList();

    final move = AIStrategy.computeBestMove(
      grid: bot.grid,
      activeCardNumber: activeVal,
      gameState: GameState(players: dummyPlayers),
      difficulty: 'medium',
      opponentClose: opponentClose,
      botPlayer: dummyBot,
    );

    if (move != null) {
      await submitMove(roomCode, bot.id, move.from, move.to);
    } else {
      await submitQuack(roomCode, bot.id);
    }
  }

  void _checkAndSimulateTurnResolution(String roomCode) async {
    final room = _rooms[roomCode];
    if (room == null || room.status != 'playing') return;

    // Wait until all players have submitted their moves
    if (room.movesSubmitted.length < room.players.length) {
      return;
    }

    // Resolve the turn (act as host processing state change)
    await Future.delayed(const Duration(milliseconds: 600));
    final currentRoom = _rooms[roomCode]!;

    bool everyoneQuacked = true;

    // Apply moves to each player's grid
    final updatedPlayers = currentRoom.players.map((p) {
      final moveData = currentRoom.movesSubmitted[p.id];
      bool saidQuack = p.saidQuack;
      
      if (moveData != null) {
        if (moveData['type'] == 'move') {
          everyoneQuacked = false;
          saidQuack = false;
          final fromJson = moveData['from'] as Map<String, dynamic>;
          final toJson = moveData['to'] as Map<String, dynamic>;
          
          final from = Position(fromJson['x'] as int, fromJson['y'] as int);
          final to = Position(toJson['x'] as int, toJson['y'] as int);
          
          p.grid.executeMove(from, to);
        } else if (moveData['type'] == 'quack') {
          saidQuack = true;
        }
      }

      return PlayerRoomData(
        id: p.id,
        name: p.name,
        duckFamily: p.duckFamily,
        saidQuack: saidQuack,
        scores: p.scores,
        grid: p.grid,
        isReady: p.isReady,
      );
    }).toList();

    final List<int> updatedDiscard = List<int>.from(currentRoom.discardPile);
    final List<int> updatedPlayedCaptain = List<int>.from(currentRoom.playedCaptainCards);

    if (everyoneQuacked) {
      updatedDiscard.add(currentRoom.currentCard!);
    } else {
      updatedPlayedCaptain.add(currentRoom.currentCard!);
    }

    // Check round end
    bool roundEnded = false;
    for (var p in updatedPlayers) {
      if (p.grid.occupiedPositions.length == 1) {
        roundEnded = true;
        break;
      }
    }

    // Threshold of discard pile
    final discardThreshold = _getDiscardThreshold(updatedPlayers.length);
    if (updatedDiscard.length >= discardThreshold) {
      roundEnded = true;
    }

    if (roundEnded) {
      // Complete round, calculate scores
      for (int i = 0; i < updatedPlayers.length; i++) {
        final p = updatedPlayers[i];
        int score = 0;
        if (p.grid.occupiedPositions.length == 1) {
          final topSplash = p.grid.stacks.values.first.visibleSplashPoints;
          score = -topSplash;
        } else {
          score = p.grid.totalSplashPoints;
        }
        final updatedScores = List<int>.from(p.scores)..add(score);
        
        // Reset player state
        updatedPlayers[i] = PlayerRoomData(
          id: p.id,
          name: p.name,
          duckFamily: p.duckFamily,
          saidQuack: false,
          scores: updatedScores,
          grid: PlayerGrid.initializeRandom(List.generate(12, (j) => CardModel.fromNumber(j + 1))),
          isReady: p.isReady,
        );
      }

      final nextRound = currentRoom.round + 1;
      final isGameOver = nextRound > 3;

      final updatedRoom = MultiplayerRoom(
        roomId: currentRoom.roomId,
        status: isGameOver ? 'finished' : 'playing',
        hostId: currentRoom.hostId,
        round: isGameOver ? currentRoom.round : nextRound,
        currentCard: null,
        previousCard: null,
        deck: [],
        discardPile: [],
        playedCaptainCards: [],
        players: updatedPlayers,
        movesSubmitted: {},
      );

      _rooms[roomCode] = updatedRoom;
      _notify(roomCode);

      if (!isGameOver) {
        // Redraw initial card for new round
        _startNextRoundInMock(roomCode);
      }
    } else {
      // Draw next card
      final List<int> currentDeck = List<int>.from(currentRoom.deck);
      final List<int> currentPlayedCaptain = List<int>.from(updatedPlayedCaptain);
      
      int? nextCard;
      int? nextPrevious = currentRoom.currentCard;

      if (currentDeck.isEmpty) {
        currentDeck.addAll(currentPlayedCaptain..shuffle());
        currentPlayedCaptain.clear();
      }

      if (currentDeck.isNotEmpty) {
        nextCard = currentDeck.removeAt(0);
      }

      final updatedRoom = MultiplayerRoom(
        roomId: currentRoom.roomId,
        status: 'playing',
        hostId: currentRoom.hostId,
        round: currentRoom.round,
        currentCard: nextCard,
        previousCard: nextPrevious,
        deck: currentDeck,
        discardPile: updatedDiscard,
        playedCaptainCards: currentPlayedCaptain,
        players: updatedPlayers,
        movesSubmitted: {},
      );

      _rooms[roomCode] = updatedRoom;
      _notify(roomCode);

      // Trigger bots moves for new turn
      _triggerBotTurnSimulation(roomCode);
    }
  }

  void _startNextRoundInMock(String roomCode) async {
    await Future.delayed(const Duration(milliseconds: 1500));
    final room = _rooms[roomCode];
    if (room == null || room.status != 'playing') return;

    // Generate shared deck
    final List<int> nextDeck = [];
    for (int i = 1; i <= 12; i++) {
      nextDeck.add(i);
      nextDeck.add(i);
    }
    nextDeck.add(GameState.cardMax);
    nextDeck.add(GameState.cardRepeat);
    nextDeck.shuffle(_random);

    final card = nextDeck.removeAt(0);

    final updatedRoom = MultiplayerRoom(
      roomId: room.roomId,
      status: 'playing',
      hostId: room.hostId,
      round: room.round,
      currentCard: card,
      previousCard: null,
      deck: nextDeck,
      discardPile: [],
      playedCaptainCards: [],
      players: room.players,
      movesSubmitted: {},
    );

    _rooms[roomCode] = updatedRoom;
    _notify(roomCode);
    _triggerBotTurnSimulation(roomCode);
  }

  int _getDiscardThreshold(int count) {
    if (count <= 2) return 9;
    if (count == 3) return 8;
    if (count == 4) return 7;
    if (count == 5) return 6;
    return 5;
  }

  @override
  Stream<MultiplayerRoom> streamRoom(String roomCode) {
    return _streams[roomCode]?.stream ?? const Stream.empty();
  }

  @override
  Future<void> leaveRoom(String roomCode, String playerId) async {
    final room = _rooms[roomCode];
    if (room == null) return;

    room.players.removeWhere((p) => p.id == playerId);
    room.movesSubmitted.remove(playerId);

    if (room.players.isEmpty) {
      _rooms.remove(roomCode);
      _streams[roomCode]?.close();
      _streams.remove(roomCode);
    } else {
      _notify(roomCode);
    }
  }
}

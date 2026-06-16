import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import '../models/card_model.dart';
import '../models/card_stack.dart';
import '../models/game_state.dart';
import '../models/player.dart';
import '../models/player_grid.dart';
import '../ai/ai_strategy.dart';
import '../models/turn_record.dart';
import '../models/bot_weights.dart';
import '../firebase_config.dart';
import '../services/multiplayer_service.dart';
import '../services/firebase_multiplayer_service.dart';
import '../services/mock_multiplayer_service.dart';

class GameController extends ChangeNotifier {
  late GameState gameState;
  List<String> turnLogs = [];
  Map<String, String> botMoveExplanations = {};
  
  // Turn history for post-game analysis
  List<TurnRecord> gameHistory = [];
  Map<String, PlayerGrid> _beforeGrids = {};
  final Map<String, String> _currentTurnActions = {};
  final Map<String, String> _currentTurnIntentions = {};
  
  // Track if human has completed their action for the current drawn card
  bool isWaitingForHuman = false;

  // Toggle for same starting card layout mode
  bool sameStartingCards = false;

  // Multiplayer fields
  late final MultiplayerService multiplayerService;
  bool isMultiplayer = false;
  String? currentRoomCode;
  String? activePlayerId;
  MultiplayerRoom? currentRoomData;
  StreamSubscription<MultiplayerRoom>? _roomSubscription;

  // Cosmetic duck families list
  static const List<String> duckFamilies = [
    'Badeenten (Klassisch)',
    'Weltraumenten',
    'Piratenenten',
    'Ritterenten',
    'Superheldenenten',
    'Historische Enten'
  ];

  GameController() {
    multiplayerService = FirebaseConfig.isConfigured
        ? FirebaseMultiplayerService()
        : MockMultiplayerService();
    // Initialize with a default state (e.g., 1 human, 3 bots)
    _initDefaultGame();
  }

  void _initDefaultGame() {
    final human = Player(
      id: 'human_1',
      name: 'Du',
      isBot: false,
      duckFamily: duckFamilies[0],
    );
    final bots = List.generate(3, (i) => Player(
      id: 'bot_${i + 1}',
      name: _getBotName(i),
      isBot: true,
      botDifficulty: 'medium',
      duckFamily: duckFamilies[(i + 1) % duckFamilies.length],
      botWeights: const BotWeights(),
    ));

    gameState = GameState(players: [human, ...bots]);
  }

  String _getBotName(int index) {
    const names = ['Napoleon', 'Einstein', 'Caesar', 'Cleopatra', 'Aristoteles'];
    if (index < names.length) return names[index];
    return 'Ente ${index + 1}';
  }

  // Start a new game
  void startGame({
    required int botCount,
    required String difficulty,
    required String humanFamily,
    required bool sameStartingCards,
  }) {
    this.sameStartingCards = sameStartingCards;
    final human = Player(
      id: 'human_1',
      name: 'Du',
      isBot: false,
      duckFamily: humanFamily,
    );

    final bots = List.generate(botCount, (i) {
      // Rotate duck families for variety
      final familyIndex = (duckFamilies.indexOf(humanFamily) + i + 1) % duckFamilies.length;
      return Player(
        id: 'bot_${i + 1}',
        name: _getBotName(i),
        isBot: true,
        botDifficulty: difficulty,
        duckFamily: duckFamilies[familyIndex],
        botWeights: difficulty == 'hard' ? BotWeights.optimized : const BotWeights(),
      );
    });

    gameState = GameState(players: [human, ...bots]);
    gameState.round = 1;
    gameState.phase = GamePhase.roundStart;
    gameHistory.clear();
    
    startRound();
  }

  // Start a new round
  void startRound() {
    // 1. Reset players' grids
    List<CardModel>? sharedLayout;
    if (sameStartingCards) {
      final List<CardModel> baseCards = List.generate(12, (i) => CardModel.fromNumber(i + 1));
      sharedLayout = List<CardModel>.from(baseCards)..shuffle(Random());
    }

    for (var player in gameState.players) {
      final List<CardModel> cards = List.generate(12, (i) => CardModel.fromNumber(i + 1));
      player.resetGrid(cards, specificLayout: sharedLayout);
    }

    // 2. Build Captain's deck
    final List<int> deckList = [];
    // 2 sets of 1-12
    for (int i = 1; i <= 12; i++) {
      deckList.add(i);
      deckList.add(i);
    }
    deckList.add(GameState.cardMax);
    deckList.add(GameState.cardRepeat);

    // Shuffle deck
    deckList.shuffle(Random());
    gameState.deck = deckList;
    gameState.discardPile.clear();
    gameState.playedCaptainCards.clear();
    gameState.drawnCardHistory.clear();
    gameState.currentCard = null;
    gameState.previousCard = null;
    turnLogs.clear();
    botMoveExplanations.clear();

    gameState.phase = GamePhase.playerTurn;
    
    // Draw the first card
    drawNextCard();
  }

  // Get active card value for player grids (resolves Max and Repeat)
  int getActiveCardValueForPlayer(Player player, int rawCard) {
    if (rawCard == GameState.cardMax) {
      // Find highest visible card on player's grid
      int maxVal = -1;
      for (var stack in player.grid.stacks.values) {
        if (stack.visibleNumber > maxVal) {
          maxVal = stack.visibleNumber;
        }
      }
      return maxVal;
    } else if (rawCard == GameState.cardRepeat) {
      return gameState.previousCard ?? 1; // Fallback if Repeat drawn first
    }
    return rawCard;
  }

  // Draw next card
  void drawNextCard() {
    if (gameState.deck.isEmpty) {
      if (gameState.playedCaptainCards.isEmpty) {
        _endRound();
        return;
      }
      gameState.deck = List.from(gameState.playedCaptainCards);
      gameState.deck.shuffle(Random());
      gameState.playedCaptainCards.clear();
      turnLogs.add('--- Nachziehstapel leer! Gespielte Karten wurden neu gemischt ---');
    }

    gameState.previousCard = gameState.currentCard;
    gameState.currentCard = gameState.deck.removeAt(0);

    // If Repeat card is drawn first, redraw
    if (gameState.currentCard == GameState.cardRepeat && gameState.previousCard == null) {
      if (gameState.deck.isNotEmpty) {
        // Shuffle the Repeat card back in or discard it
        gameState.deck.add(GameState.cardRepeat);
        gameState.deck.shuffle(Random());
        gameState.currentCard = gameState.deck.removeAt(0);
      } else {
        // If it's the only card left, just make it a Max card or discard
        gameState.currentCard = GameState.cardMax;
      }
    }

    gameState.drawnCardHistory.add(gameState.currentCard!);
    
    // Capture grid snapshots before the turn starts
    _beforeGrids = {
      for (var p in gameState.players) p.id: p.grid.clone()
    };
    _currentTurnActions.clear();
    _currentTurnIntentions.clear();
    
    // Reset players saidQuack status for this turn
    for (var p in gameState.players) {
      p.saidQuack = false;
    }

    turnLogs.add('--- Runde ${gameState.round}: Karte gezogen: ${_getCardLabel(gameState.currentCard!)} ---');
    botMoveExplanations.clear();

    // Always wait for human action (either move or quack)
    isWaitingForHuman = true;

    notifyListeners();
  }

  // Execute human's card movement
  void executeHumanMove(Position from, Position to) {
    if (!isWaitingForHuman) return;

    final human = gameState.players.firstWhere((p) => p.id == (activePlayerId ?? 'human_1'));
    final activeVal = getActiveCardValueForPlayer(human, gameState.currentCard!);
    
    // Ensure we are moving the correct card
    final posOfActive = human.grid.findPositionOfNumber(activeVal);
    if (posOfActive != from) return;

    if (isMultiplayer) {
      isWaitingForHuman = false;
      multiplayerService.submitMove(currentRoomCode!, activePlayerId!, from, to);
      notifyListeners();
      return;
    }

    final isCover = human.grid.stacks.containsKey(to);
    final targetCardNumber = isCover ? human.grid.stacks[to]!.visibleNumber : null;
    _currentTurnActions[human.id] = isCover
        ? 'Ente $activeVal auf Ente $targetCardNumber gelegt.'
        : 'Ente $activeVal nach $to verschoben (Duck).';
    _currentTurnIntentions[human.id] = 'Manuelle Entscheidung des Spielers.';

    final success = human.grid.executeMove(from, to);
    if (!success) return;

    turnLogs.add('Du hast Ente $activeVal bewegt.');
    isWaitingForHuman = false;

    // Execute bots turns and complete the turn
    _executeBotTurns();
  }

  // Human clicks "Quack!"
  void executeHumanQuack() {
    final human = gameState.players.firstWhere((p) => p.id == (activePlayerId ?? 'human_1'));
    final activeVal = getActiveCardValueForPlayer(human, gameState.currentCard!);
    final posOfActive = human.grid.findPositionOfNumber(activeVal);

    // Only allow quacking if card is actually not available
    if (posOfActive != null) return;

    if (isMultiplayer) {
      isWaitingForHuman = false;
      multiplayerService.submitQuack(currentRoomCode!, activePlayerId!);
      notifyListeners();
      return;
    }

    human.saidQuack = true;
    _currentTurnActions[human.id] = 'Quack gerufen.';
    _currentTurnIntentions[human.id] = 'Ente $activeVal ist bereits abgedeckt.';
    turnLogs.add('Du rufst "Quack!" 🦆');
    isWaitingForHuman = false;

    // Execute bots turns and complete the turn
    _executeBotTurns();
  }

  // Execute bot actions simultaneously
  void _executeBotTurns() {
    bool everyoneQuacked = true;
    final human = gameState.players.firstWhere((p) => !p.isBot);
    if (!human.saidQuack) {
      everyoneQuacked = false;
    }

    // Check if any opponent is close to consolidating (stacks <= 2)
    bool opponentClose = false;
    for (var p in gameState.players) {
      if (p.grid.occupiedPositions.length <= 2) {
        opponentClose = true;
        break;
      }
    }

    for (var player in gameState.players) {
      if (!player.isBot) continue;

      final botActiveVal = getActiveCardValueForPlayer(player, gameState.currentCard!);
      
      // Calculate move
      final move = AIStrategy.computeBestMove(
        grid: player.grid,
        activeCardNumber: botActiveVal,
        gameState: gameState,
        difficulty: player.botDifficulty,
        opponentClose: opponentClose,
        botPlayer: player,
        weights: player.botWeights,
      );

      if (move != null) {
        final isCover = player.grid.stacks.containsKey(move.to);
        final targetCardNumber = isCover ? player.grid.stacks[move.to]!.visibleNumber : null;
        _currentTurnActions[player.id] = isCover
            ? 'Ente $botActiveVal auf Ente $targetCardNumber gelegt.'
            : 'Ente $botActiveVal nach ${move.to} verschoben (Duck).';
        _currentTurnIntentions[player.id] = move.explanation;

        player.grid.executeMove(move.from, move.to);
        everyoneQuacked = false;
        turnLogs.add('${player.name} hat Ente $botActiveVal bewegt.');
        botMoveExplanations[player.name] = move.explanation;
      } else {
        player.saidQuack = true;
        _currentTurnActions[player.id] = 'Quack gerufen.';
        _currentTurnIntentions[player.id] = 'Ente $botActiveVal ist bereits abgedeckt.';
        turnLogs.add('${player.name} ruft "Quack!" 🦆');
        botMoveExplanations[player.name] = 'Ich habe Ente $botActiveVal nicht offen auf meinem Feld, daher muss ich aussetzen ("Quack").';
      }
    }

    // If everyone said quack, card goes to discard pile
    if (everyoneQuacked) {
      gameState.discardPile.add(gameState.currentCard!);
      turnLogs.add('Alle Spieler haben "Quack" gerufen! Die Karte wandert auf den Abwurfstapel (${gameState.discardPile.length}/${gameState.discardThreshold}).');
    } else {
      gameState.playedCaptainCards.add(gameState.currentCard!);
    }

    // Save turn record to history
    final List<PlayerActionRecord> actions = [];
    for (var p in gameState.players) {
      actions.add(PlayerActionRecord(
        playerName: p.name,
        isBot: p.isBot,
        actionDescription: _currentTurnActions[p.id] ?? 'Keine Aktion',
        intention: _currentTurnIntentions[p.id] ?? '',
        gridSnapshotBefore: _beforeGrids[p.id] ?? p.grid.clone(),
        gridSnapshotAfter: p.grid.clone(),
      ));
    }
    gameHistory.add(TurnRecord(
      round: gameState.round,
      turnNumber: gameState.drawnCardHistory.length,
      drawnCard: gameState.currentCard!,
      playerActions: actions,
    ));

    // Check if round should end
    if (_checkRoundEnd()) {
      _endRound();
    } else {
      drawNextCard();
    }
  }

  // Check round end conditions
  bool _checkRoundEnd() {
    // 1. Any player has exactly 1 stack left
    for (var player in gameState.players) {
      if (player.hasOnlyOneStack) {
        turnLogs.add('${player.name} hat alle Enten auf einen Stapel gestapelt! Die Runde endet.');
        return true;
      }
    }

    // 2. Discard pile matches threshold
    if (gameState.discardPile.length >= gameState.discardThreshold) {
      turnLogs.add('Abwurfstapel-Grenze von ${gameState.discardThreshold} Karten erreicht. Die Runde endet.');
      return true;
    }

    return false;
  }

  // Calculate scores and end round
  void _endRound() {
    gameState.phase = GamePhase.roundScoring;
    turnLogs.add('--- Wertung für Runde ${gameState.round} ---');

    for (var player in gameState.players) {
      int score = 0;
      if (player.hasOnlyOneStack) {
        // Negative points bonus!
        final topCardSplash = player.grid.stacks.values.first.visibleSplashPoints;
        score = -topCardSplash;
        turnLogs.add('${player.name} erhält den Ein-Stapel-Bonus: $score Punkte (Wert von Ente ${player.grid.stacks.values.first.visibleNumber}).');
      } else {
        score = player.grid.totalSplashPoints;
        turnLogs.add('${player.name} erhält $score Punkte (Summe der sichtbaren Wasserspritzer).');
      }
      player.addRoundScore(score);
    }

    notifyListeners();
  }

  // Progress to next round or end game
  void nextRoundOrEnd() {
    if (gameState.round >= 3) {
      gameState.phase = GamePhase.gameOver;
      turnLogs.add('--- Spiel vorbei! Endstand ---');
      
      // Sort players by total score ascending (lowest score wins)
      final sorted = List<Player>.from(gameState.players)..sort((a, b) {
        final cmp = a.totalScore.compareTo(b.totalScore);
        if (cmp != 0) return cmp;
        // Tie-breaker: fewest visible cards remaining in Round 3 grid
        return a.grid.occupiedPositions.length.compareTo(b.grid.occupiedPositions.length);
      });

      final winner = sorted.first;
      turnLogs.add('Gewinner: ${winner.name} mit ${winner.totalScore} Punkten!');
    } else {
      gameState.round++;
      gameState.phase = GamePhase.roundStart;
      startRound();
    }
    notifyListeners();
  }

  String _getCardLabel(int card) {
    if (card == GameState.cardMax) return 'MAX';
    if (card == GameState.cardRepeat) return 'WIEDERHOLEN';
    return '$card';
  }

  Player get humanPlayer => gameState.players.firstWhere((p) => p.id == (activePlayerId ?? 'human_1'), orElse: () => gameState.players.firstWhere((p) => !p.isBot));
  List<Player> get botPlayers => gameState.players.where((p) => p.isBot).toList();
  List<Player> get opponents {
    if (isMultiplayer) {
      return gameState.players.where((p) => p.id != activePlayerId).toList();
    } else {
      return gameState.players.where((p) => p.isBot).toList();
    }
  }

  // === MULTIPLAYER ACTION HANDLERS ===

  Future<void> hostMultiplayerGame(String playerName, String duckFamily) async {
    isMultiplayer = true;
    
    // Generate simple 4-letter code
    final r = Random();
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
    final code = List.generate(4, (i) => chars[r.nextInt(chars.length)]).join();
    currentRoomCode = code;

    activePlayerId = await multiplayerService.signInAnonymously();
    currentRoomData = await multiplayerService.createRoom(code, activePlayerId!, playerName, duckFamily);

    _roomSubscription?.cancel();
    _roomSubscription = multiplayerService.streamRoom(code).listen(_listenToRoomUpdates);
    
    notifyListeners();
  }

  Future<void> joinMultiplayerGame(String roomCode, String playerName, String duckFamily) async {
    isMultiplayer = true;
    final upperCode = roomCode.trim().toUpperCase();
    currentRoomCode = upperCode;

    activePlayerId = await multiplayerService.signInAnonymously();
    currentRoomData = await multiplayerService.joinRoom(upperCode, activePlayerId!, playerName, duckFamily);

    _roomSubscription?.cancel();
    _roomSubscription = multiplayerService.streamRoom(upperCode).listen(_listenToRoomUpdates);

    notifyListeners();
  }

  Future<void> toggleReadyMultiplayer(bool isReady) async {
    if (currentRoomCode != null && activePlayerId != null) {
      await multiplayerService.setReady(currentRoomCode!, activePlayerId!, isReady);
    }
  }

  Future<void> startMultiplayerGameFromLobby() async {
    if (currentRoomCode == null || currentRoomData == null) return;

    final room = currentRoomData!;
    
    // 1. Reset players' grids
    List<CardModel>? sharedLayout;
    if (sameStartingCards) {
      final List<CardModel> baseCards = List.generate(12, (i) => CardModel.fromNumber(i + 1));
      sharedLayout = List<CardModel>.from(baseCards)..shuffle(Random());
    }

    final updatedPlayersJson = room.players.map((p) {
      final pGrid = PlayerGrid();
      final List<CardModel> baseCards = List.generate(12, (i) => CardModel.fromNumber(i + 1));
      final layout = sharedLayout ?? (List<CardModel>.from(baseCards)..shuffle(Random()));
      
      int index = 0;
      for (int y = 0; y < 3; y++) {
        for (int x = 0; x < 4; x++) {
          pGrid.setStackAt(Position(x, y), CardStack(cards: [layout[index++]]));
        }
      }

      final updatedPlayer = PlayerRoomData(
        id: p.id,
        name: p.name,
        duckFamily: p.duckFamily,
        saidQuack: false,
        scores: [],
        grid: pGrid,
        isReady: p.isReady,
      );
      return updatedPlayer.toJson();
    }).toList();

    // 2. Build Captain's deck
    final List<int> deckList = [];
    for (int i = 1; i <= 12; i++) {
      deckList.add(i);
      deckList.add(i);
    }
    deckList.add(GameState.cardMax);
    deckList.add(GameState.cardRepeat);
    deckList.shuffle(Random());

    // Draw first card
    final firstCard = deckList.removeAt(0);

    await multiplayerService.updateRoom(currentRoomCode!, {
      'status': 'playing',
      'round': 1,
      'currentCard': firstCard,
      'previousCard': null,
      'deck': deckList,
      'discardPile': [],
      'playedCaptainCards': [],
      'players': updatedPlayersJson,
      'movesSubmitted': {},
    });
  }

  void _listenToRoomUpdates(MultiplayerRoom room) {
    currentRoomData = room;

    final List<Player> updatedPlayers = [];
    for (var rp in room.players) {
      final player = Player(
        id: rp.id,
        name: rp.name,
        isBot: rp.id.startsWith('bot_'),
        botDifficulty: 'medium',
        duckFamily: rp.duckFamily,
      );
      player.grid = rp.grid;
      player.saidQuack = rp.saidQuack;
      player.roundScores.addAll(rp.scores);
      updatedPlayers.add(player);
    }

    // Sort players locally so that Du/active player is always first in list, for consistent rendering
    updatedPlayers.sort((a, b) {
      if (a.id == activePlayerId) return -1;
      if (b.id == activePlayerId) return 1;
      return a.id.compareTo(b.id);
    });

    gameState = GameState(players: updatedPlayers);
    gameState.round = room.round;
    gameState.currentCard = room.currentCard;
    gameState.previousCard = room.previousCard;
    gameState.deck = room.deck;
    gameState.discardPile = room.discardPile;
    gameState.playedCaptainCards = room.playedCaptainCards;

    if (room.status == 'lobby') {
      gameState.phase = GamePhase.setup;
    } else if (room.status == 'playing') {
      gameState.phase = GamePhase.playerTurn;
      if (room.currentCard != null) {
        final hasMoved = room.movesSubmitted.containsKey(activePlayerId);
        isWaitingForHuman = !hasMoved;
      } else {
        isWaitingForHuman = false;
      }

      // If we are host, check if all active moves are submitted to resolve the turn
      if (room.hostId == activePlayerId && room.movesSubmitted.length == room.players.length && room.currentCard != null) {
        _resolveMultiplayerTurn(room);
      }
    } else if (room.status == 'finished') {
      gameState.phase = GamePhase.gameOver;
    }

    notifyListeners();
  }

  Future<void> _resolveMultiplayerTurn(MultiplayerRoom room) async {
    bool everyoneQuacked = true;

    final updatedPlayers = room.players.map((p) {
      final move = room.movesSubmitted[p.id];
      bool saidQuack = p.saidQuack;
      if (move != null) {
        if (move['type'] == 'move') {
          everyoneQuacked = false;
          saidQuack = false;
          final fromJson = move['from'] as Map<String, dynamic>;
          final toJson = move['to'] as Map<String, dynamic>;
          final from = Position(fromJson['x'] as int, fromJson['y'] as int);
          final to = Position(toJson['x'] as int, toJson['y'] as int);
          p.grid.executeMove(from, to);
        } else {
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

    final List<int> updatedDiscard = List<int>.from(room.discardPile);
    final List<int> updatedPlayedCaptain = List<int>.from(room.playedCaptainCards);

    if (everyoneQuacked) {
      updatedDiscard.add(room.currentCard!);
    } else {
      updatedPlayedCaptain.add(room.currentCard!);
    }

    // Check round end
    bool roundEnded = false;
    for (var p in updatedPlayers) {
      if (p.grid.occupiedPositions.length == 1) {
        roundEnded = true;
        break;
      }
    }
    
    // Discard threshold
    final discardThreshold = gameState.discardThreshold;
    if (updatedDiscard.length >= discardThreshold) {
      roundEnded = true;
    }

    if (roundEnded) {
      // Calculate scores
      final finishedPlayers = updatedPlayers.map((p) {
        int score = 0;
        if (p.grid.occupiedPositions.length == 1) {
          score = -p.grid.stacks.values.first.visibleSplashPoints;
        } else {
          score = p.grid.totalSplashPoints;
        }
        final updatedScores = List<int>.from(p.scores)..add(score);
        return PlayerRoomData(
          id: p.id,
          name: p.name,
          duckFamily: p.duckFamily,
          saidQuack: false,
          scores: updatedScores,
          grid: p.grid,
          isReady: p.isReady,
        );
      }).toList();

      final nextRound = room.round + 1;
      final isGameOver = nextRound > 3;

      if (isGameOver) {
        await multiplayerService.updateRoom(room.roomId, {
          'status': 'finished',
          'players': finishedPlayers.map((p) => p.toJson()).toList(),
          'movesSubmitted': {},
        });
      } else {
        // Prepare grids for next round
        List<CardModel>? sharedLayout;
        if (sameStartingCards) {
          final List<CardModel> baseCards = List.generate(12, (i) => CardModel.fromNumber(i + 1));
          sharedLayout = List<CardModel>.from(baseCards)..shuffle(Random());
        }

        final resetPlayers = finishedPlayers.map((p) {
          final pGrid = PlayerGrid();
          final List<CardModel> baseCards = List.generate(12, (i) => CardModel.fromNumber(i + 1));
          final layout = sharedLayout ?? (List<CardModel>.from(baseCards)..shuffle(Random()));
          
          int index = 0;
          for (int y = 0; y < 3; y++) {
            for (int x = 0; x < 4; x++) {
              pGrid.setStackAt(Position(x, y), CardStack(cards: [layout[index++]]));
            }
          }

          return PlayerRoomData(
            id: p.id,
            name: p.name,
            duckFamily: p.duckFamily,
            saidQuack: false,
            scores: p.scores,
            grid: pGrid,
            isReady: p.isReady,
          );
        }).toList();

        // Build Captain's deck
        final List<int> deckList = [];
        for (int i = 1; i <= 12; i++) {
          deckList.add(i);
          deckList.add(i);
        }
        deckList.add(GameState.cardMax);
        deckList.add(GameState.cardRepeat);
        deckList.shuffle(Random());

        // Draw first card
        final firstCard = deckList.removeAt(0);

        await multiplayerService.updateRoom(room.roomId, {
          'status': 'playing',
          'round': nextRound,
          'currentCard': firstCard,
          'previousCard': null,
          'deck': deckList,
          'discardPile': [],
          'playedCaptainCards': [],
          'players': resetPlayers.map((p) => p.toJson()).toList(),
          'movesSubmitted': {},
        });
      }
    } else {
      // Continue turn, draw next card
      final List<int> currentDeck = List<int>.from(room.deck);
      final List<int> currentPlayedCaptain = List<int>.from(updatedPlayedCaptain);
      int? nextCard;
      int? nextPrevious = room.currentCard;

      if (currentDeck.isEmpty) {
        currentDeck.addAll(currentPlayedCaptain..shuffle());
        currentPlayedCaptain.clear();
      }

      if (currentDeck.isNotEmpty) {
        nextCard = currentDeck.removeAt(0);
      }

      // Reset saidQuack on card draw
      final resetQuacksPlayers = updatedPlayers.map((p) {
        return PlayerRoomData(
          id: p.id,
          name: p.name,
          duckFamily: p.duckFamily,
          saidQuack: false,
          scores: p.scores,
          grid: p.grid,
          isReady: p.isReady,
        );
      }).toList();

      await multiplayerService.updateRoom(room.roomId, {
        'currentCard': nextCard,
        'previousCard': nextPrevious,
        'deck': currentDeck,
        'discardPile': updatedDiscard,
        'playedCaptainCards': currentPlayedCaptain,
        'players': resetQuacksPlayers.map((p) => p.toJson()).toList(),
        'movesSubmitted': {},
      });
    }
  }

  void leaveMultiplayerRoom() {
    if (isMultiplayer && currentRoomCode != null && activePlayerId != null) {
      multiplayerService.leaveRoom(currentRoomCode!, activePlayerId!);
    }
    _roomSubscription?.cancel();
    _roomSubscription = null;
    isMultiplayer = false;
    currentRoomCode = null;
    activePlayerId = null;
    currentRoomData = null;
    _initDefaultGame();
  }

  @override
  void dispose() {
    _roomSubscription?.cancel();
    super.dispose();
  }
}

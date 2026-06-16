import 'player_grid.dart';

class PlayerActionRecord {
  final String playerName;
  final bool isBot;
  final String actionDescription; // e.g. "Ente 5 bewegt von (0,1) nach (1,1)" or "Quack gerufen"
  final String intention; // German explanation of why this was chosen
  final PlayerGrid gridSnapshotBefore;
  final PlayerGrid gridSnapshotAfter;

  PlayerActionRecord({
    required this.playerName,
    required this.isBot,
    required this.actionDescription,
    required this.intention,
    required this.gridSnapshotBefore,
    required this.gridSnapshotAfter,
  });
}

class TurnRecord {
  final int round;
  final int turnNumber;
  final int drawnCard;
  final List<PlayerActionRecord> playerActions;

  TurnRecord({
    required this.round,
    required this.turnNumber,
    required this.drawnCard,
    required this.playerActions,
  });
}

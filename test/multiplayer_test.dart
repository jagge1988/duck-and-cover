import 'package:flutter_test/flutter_test.dart';
import 'package:duck_and_cover/models/player_grid.dart';
import 'package:duck_and_cover/services/multiplayer_service.dart';
import 'package:duck_and_cover/services/mock_multiplayer_service.dart';

void main() {
  group('Mock Multiplayer Service Tests', () {
    late MultiplayerService service;

    setUp(() {
      service = MockMultiplayerService();
    });

    test('Lobby creation initializes host correctly', () async {
      const hostId = 'player_host';
      final room = await service.createRoom('ABCD', hostId, 'HostName', 'Piratenenten');

      expect(room.roomId, equals('ABCD'));
      expect(room.hostId, equals(hostId));
      expect(room.status, equals('lobby'));
      expect(room.players.length, equals(1));
      
      final hostPlayer = room.players.first;
      expect(hostPlayer.id, equals(hostId));
      expect(hostPlayer.name, equals('HostName'));
      expect(hostPlayer.duckFamily, equals('Piratenenten'));
      expect(hostPlayer.isReady, isTrue);
    });

    test('Lobby supports ready state toggles', () async {
      const hostId = 'player_host';
      await service.createRoom('ABCD', hostId, 'HostName', 'Piratenenten');
      
      // Add a guest player
      const guestId = 'player_guest';
      var room = await service.joinRoom('ABCD', guestId, 'GuestName', 'Weltraumenten');
      
      expect(room.players.length, equals(2));
      final guestPlayer = room.players.firstWhere((p) => p.id == guestId);
      expect(guestPlayer.isReady, isFalse);

      // Ready up guest
      await service.setReady('ABCD', guestId, true);

      // Fetch updated room stream update (or check memory since mock service updates in memory)
      final roomStream = service.streamRoom('ABCD');
      final updatedRoom = await roomStream.first;
      
      final updatedGuest = updatedRoom.players.firstWhere((p) => p.id == guestId);
      expect(updatedGuest.isReady, isTrue);
    });

    test('Lobby triggers simulated bot joins', () async {
      const hostId = 'player_host';
      await service.createRoom('ABCD', hostId, 'HostName', 'Piratenenten');

      // Wait for mock service's simulated player join timer
      await Future.delayed(const Duration(milliseconds: 1500));

      final roomStream = service.streamRoom('ABCD');
      final roomState = await roomStream.first;

      // At least one simulated bot player should have joined
      expect(roomState.players.length, greaterThanOrEqualTo(2));
      expect(roomState.players.any((p) => p.id.startsWith('bot_')), isTrue);
    });

    test('Executing turn applies moves to grids and updates card', () async {
      const hostId = 'host';
      await service.createRoom('XYZW', hostId, 'Host', 'Classic');

      // Join guest
      const guestId = 'guest';
      await service.joinRoom('XYZW', guestId, 'Guest', 'Space');

      // Set room status to playing and populate initial deck/cards
      await service.updateRoom('XYZW', {
        'status': 'playing',
        'currentCard': 5,
        'deck': [8, 12, 10],
      });

      final roomStream = service.streamRoom('XYZW');

      // Submit moves
      await service.submitMove('XYZW', hostId, const Position(0, 0), const Position(0, 1));
      await service.submitMove('XYZW', guestId, const Position(0, 0), const Position(0, 1));

      // Wait until the mock service resolves the turn and resets the moves submitted list
      // (while transitioning currentCard away from 5)
      final finalRoom = await roomStream.firstWhere((r) => r.movesSubmitted.isEmpty && r.currentCard != 5);
      
      expect(finalRoom.currentCard, equals(8));
      expect(finalRoom.movesSubmitted.isEmpty, isTrue);
    });
  });
}

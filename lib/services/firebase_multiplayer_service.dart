import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/player_grid.dart';
import 'multiplayer_service.dart';

class FirebaseMultiplayerService implements MultiplayerService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  @override
  Future<String> signInAnonymously() async {
    final credential = await _auth.signInAnonymously();
    return credential.user!.uid;
  }

  @override
  Future<MultiplayerRoom> createRoom(
    String roomCode,
    String hostId,
    String hostName,
    String duckFamily,
  ) async {
    final player = PlayerRoomData(
      id: hostId,
      name: hostName,
      duckFamily: duckFamily,
      saidQuack: false,
      scores: [],
      grid: PlayerGrid(),
      isReady: true, // Host is ready by default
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
      players: [player],
      movesSubmitted: {},
    );

    await _firestore.collection('rooms').doc(roomCode).set(room.toJson());
    return room;
  }

  @override
  Future<MultiplayerRoom> joinRoom(
    String roomCode,
    String playerId,
    String playerName,
    String duckFamily,
  ) async {
    final docRef = _firestore.collection('rooms').doc(roomCode);
    
    return await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(docRef);
      if (!snapshot.exists) {
        throw Exception('Raum $roomCode existiert nicht!');
      }

      final room = MultiplayerRoom.fromJson(snapshot.data()!);
      if (room.status != 'lobby') {
        throw Exception('Spiel hat bereits begonnen!');
      }

      if (room.players.any((p) => p.id == playerId)) {
        // Player already in room
        return room;
      }

      if (room.players.length >= 6) {
        throw Exception('Raum ist voll! (Max. 6 Spieler)');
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

      final updatedPlayers = List<PlayerRoomData>.from(room.players)..add(newPlayer);

      transaction.update(docRef, {
        'players': updatedPlayers.map((p) => p.toJson()).toList(),
      });

      return MultiplayerRoom(
        roomId: room.roomId,
        status: room.status,
        hostId: room.hostId,
        round: room.round,
        currentCard: room.currentCard,
        previousCard: room.previousCard,
        deck: room.deck,
        discardPile: room.discardPile,
        playedCaptainCards: room.playedCaptainCards,
        players: updatedPlayers,
        movesSubmitted: room.movesSubmitted,
      );
    });
  }

  @override
  Future<void> setReady(String roomCode, String playerId, bool isReady) async {
    final docRef = _firestore.collection('rooms').doc(roomCode);
    
    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(docRef);
      if (!snapshot.exists) return;

      final room = MultiplayerRoom.fromJson(snapshot.data()!);
      final updatedPlayers = room.players.map((p) {
        if (p.id == playerId) {
          return PlayerRoomData(
            id: p.id,
            name: p.name,
            duckFamily: p.duckFamily,
            saidQuack: p.saidQuack,
            scores: p.scores,
            grid: p.grid,
            isReady: isReady,
          );
        }
        return p;
      }).toList();

      transaction.update(docRef, {
        'players': updatedPlayers.map((p) => p.toJson()).toList(),
      });
    });
  }

  @override
  Future<void> submitMove(String roomCode, String playerId, Position from, Position to) async {
    final docRef = _firestore.collection('rooms').doc(roomCode);
    await docRef.update({
      'movesSubmitted.$playerId': {
        'from': {'x': from.x, 'y': from.y},
        'to': {'x': to.x, 'y': to.y},
        'type': 'move',
      }
    });
  }

  @override
  Future<void> submitQuack(String roomCode, String playerId) async {
    final docRef = _firestore.collection('rooms').doc(roomCode);
    await docRef.update({
      'movesSubmitted.$playerId': {
        'type': 'quack',
      }
    });
  }

  @override
  Future<void> updateRoom(String roomCode, Map<String, dynamic> data) async {
    await _firestore.collection('rooms').doc(roomCode).update(data);
  }

  @override
  Stream<MultiplayerRoom> streamRoom(String roomCode) {
    return _firestore
        .collection('rooms')
        .doc(roomCode)
        .snapshots()
        .where((snap) => snap.exists && snap.data() != null)
        .map((snap) => MultiplayerRoom.fromJson(snap.data()!));
  }

  @override
  Future<void> leaveRoom(String roomCode, String playerId) async {
    final docRef = _firestore.collection('rooms').doc(roomCode);

    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(docRef);
      if (!snapshot.exists) return;

      final room = MultiplayerRoom.fromJson(snapshot.data()!);
      final updatedPlayers = room.players.where((p) => p.id != playerId).toList();

      if (updatedPlayers.isEmpty) {
        // Delete room if no players left
        transaction.delete(docRef);
      } else {
        final newHostId = room.hostId == playerId ? updatedPlayers.first.id : room.hostId;
        transaction.update(docRef, {
          'hostId': newHostId,
          'players': updatedPlayers.map((p) => p.toJson()).toList(),
          'movesSubmitted.$playerId': FieldValue.delete(),
        });
      }
    });
  }
}

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../logic/game_controller.dart';
import '../firebase_config.dart';
import 'theme.dart';
import 'game_screen.dart';

class MultiplayerLobbyScreen extends StatefulWidget {
  const MultiplayerLobbyScreen({super.key});

  @override
  State<MultiplayerLobbyScreen> createState() => _MultiplayerLobbyScreenState();
}

class _MultiplayerLobbyScreenState extends State<MultiplayerLobbyScreen> {
  final TextEditingController _nameController = TextEditingController(text: 'Spieler');
  final TextEditingController _codeController = TextEditingController();
  
  String _selectedFamily = GameController.duckFamilies[0];
  bool _isHosting = false;
  bool _isJoining = false;
  bool _isInRoom = false;
  bool _isReady = false;
  String _errorText = '';

  @override
  void dispose() {
    _nameController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  void _handleHost(GameController controller) async {
    if (_nameController.text.trim().isEmpty) {
      setState(() => _errorText = 'Bitte gib deinen Namen ein!');
      return;
    }
    setState(() {
      _isHosting = true;
      _errorText = '';
    });
    try {
      await controller.hostMultiplayerGame(
        _nameController.text.trim(),
        _selectedFamily,
      );
      setState(() {
        _isInRoom = true;
        _isReady = true; // Host is automatically ready
      });
    } catch (e) {
      setState(() => _errorText = 'Fehler beim Erstellen der Lobby: $e');
    } finally {
      setState(() => _isHosting = false);
    }
  }

  void _handleJoin(GameController controller) async {
    if (_nameController.text.trim().isEmpty) {
      setState(() => _errorText = 'Bitte gib deinen Namen ein!');
      return;
    }
    if (_codeController.text.trim().length != 4) {
      setState(() => _errorText = 'Der Raum-Code muss genau 4 Buchstaben lang sein!');
      return;
    }
    setState(() {
      _isJoining = true;
      _errorText = '';
    });
    try {
      await controller.joinMultiplayerGame(
        _codeController.text.trim(),
        _nameController.text.trim(),
        _selectedFamily,
      );
      setState(() {
        _isInRoom = true;
        _isReady = false;
      });
    } catch (e) {
      setState(() => _errorText = 'Lobby konnte nicht beigetreten werden: $e');
    } finally {
      setState(() => _isJoining = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = Provider.of<GameController>(context);
    final isFirebase = FirebaseConfig.isConfigured;

    // Detect if game started to navigate to game screen
    if (_isInRoom && controller.currentRoomData != null && controller.currentRoomData!.status == 'playing') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const GameScreen()),
        );
      });
    }

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF0F262F), GameTheme.darkBlueBg],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24.0),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 500),
                child: Column(
                  children: [
                    // Header Area
                    const Text('🦆', style: TextStyle(fontSize: 64)),
                    const SizedBox(height: 8),
                    Text(
                      'MULTIPLAYER LOBBY',
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                            letterSpacing: 2,
                            color: GameTheme.primaryTeal,
                          ),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: isFirebase
                            ? Colors.green.withOpacity(0.2)
                            : Colors.orange.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isFirebase ? Colors.green : Colors.orange,
                          width: 1,
                        ),
                      ),
                      child: Text(
                        isFirebase
                            ? 'LIVE MULTIPLAYER (Firebase)'
                            : 'DEMO/SIMULATION MODUS (Lokales Mocking)',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: isFirebase ? Colors.greenAccent : Colors.orangeAccent,
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Error text
                    if (_errorText.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Text(
                          _errorText,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: GameTheme.errorRed, fontWeight: FontWeight.bold),
                        ),
                      ),

                    // Lobby views
                    if (!_isInRoom)
                      _buildSetupCard(controller)
                    else
                      _buildLobbyCard(controller),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSetupCard(GameController controller) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Dein Name:', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            TextField(
              controller: _nameController,
              decoration: InputDecoration(
                filled: true,
                fillColor: Colors.black.withOpacity(0.2),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                hintText: 'Spielername...',
              ),
            ),
            const SizedBox(height: 20),

            const Text('Deine Enten-Familie (Design):', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              value: _selectedFamily,
              decoration: InputDecoration(
                filled: true,
                fillColor: Colors.black.withOpacity(0.2),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
              items: GameController.duckFamilies.map((family) {
                return DropdownMenuItem(value: family, child: Text(family));
              }).toList(),
              onChanged: (val) {
                if (val != null) setState(() => _selectedFamily = val);
              },
            ),
            const SizedBox(height: 24),
            const Divider(color: Colors.white10),
            const SizedBox(height: 16),

            // HOST Game Button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _isHosting || _isJoining ? null : () => _handleHost(controller),
                icon: _isHosting
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.add_box),
                label: const Text('SPIEL ERSTELLEN (HOST)', style: TextStyle(fontWeight: FontWeight.bold)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: GameTheme.primaryTeal,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // JOIN Game Form
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _codeController,
                    autocorrect: false,
                    textCapitalization: TextCapitalization.characters,
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: Colors.black.withOpacity(0.2),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                      hintText: 'RAUM CODE...',
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                ElevatedButton.icon(
                  onPressed: _isHosting || _isJoining ? null : () => _handleJoin(controller),
                  icon: _isJoining
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.login),
                  label: const Text('BEITRETEN', style: TextStyle(fontWeight: FontWeight.bold)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: GameTheme.secondaryBlue,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Center(
              child: TextButton.icon(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.arrow_back, color: Colors.grey),
                label: const Text('Zurück zum Hauptmenü', style: TextStyle(color: Colors.grey)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLobbyCard(GameController controller) {
    final room = controller.currentRoomData;
    if (room == null) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(40.0),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }

    final isHost = room.hostId == controller.activePlayerId;
    final allReady = room.players.every((p) => p.isReady) && room.players.length >= 2;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Code Display
            Center(
              child: Column(
                children: [
                  const Text('TEILE DIESEN RAUMCODE:', style: TextStyle(fontSize: 11, color: Colors.grey, letterSpacing: 1.5)),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.3),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: GameTheme.primaryTeal.withOpacity(0.3), width: 1.5),
                    ),
                    child: Text(
                      room.roomId,
                      style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w900, color: GameTheme.primaryTeal, letterSpacing: 4),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Game Options for host
            if (isHost) ...[
              SwitchListTile(
                title: const Text('Gleiches Start-Muster', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                subtitle: const Text('Alle Spieler erhalten dieselben Startkarten.', style: TextStyle(fontSize: 11, color: Colors.grey)),
                value: controller.sameStartingCards,
                onChanged: (val) {
                  setState(() => controller.sameStartingCards = val);
                },
                activeColor: GameTheme.primaryTeal,
                contentPadding: EdgeInsets.zero,
              ),
              const Divider(color: Colors.white10),
              const SizedBox(height: 12),
            ],

            // Players List Header
            Text(
              'Spieler (${room.players.length}/6):',
              style: const TextStyle(fontWeight: FontWeight.bold, color: GameTheme.secondaryBlue),
            ),
            const SizedBox(height: 12),

            // Players List
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: room.players.length,
              itemBuilder: (context, idx) {
                final player = room.players[idx];
                final isSelf = player.id == controller.activePlayerId;
                final isPlayerHost = player.id == room.hostId;

                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.04),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isSelf ? GameTheme.secondaryBlue.withOpacity(0.3) : Colors.transparent,
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Text(isPlayerHost ? '👑' : '🦆', style: const TextStyle(fontSize: 18)),
                          const SizedBox(width: 8),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                player.name + (isSelf ? ' (Du)' : ''),
                                style: TextStyle(fontWeight: FontWeight.bold, color: isSelf ? GameTheme.secondaryBlue : Colors.white),
                              ),
                              Text(
                                player.duckFamily,
                                style: const TextStyle(fontSize: 10, color: Colors.grey),
                              ),
                            ],
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: player.isReady
                              ? Colors.green.withOpacity(0.15)
                              : Colors.red.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: player.isReady ? Colors.green : Colors.red, width: 0.5),
                        ),
                        child: Text(
                          player.isReady ? 'Bereit' : 'Wartet...',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: player.isReady ? Colors.greenAccent : Colors.redAccent,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 24),

            // Action Buttons
            if (isHost)
              ElevatedButton.icon(
                onPressed: allReady ? () => controller.startMultiplayerGameFromLobby() : null,
                icon: const Icon(Icons.play_arrow),
                label: const Text('SPIEL STARTEN', style: TextStyle(fontWeight: FontWeight.w900)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: GameTheme.secondaryBlue,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  disabledBackgroundColor: Colors.white10,
                ),
              )
            else
              ElevatedButton.icon(
                onPressed: () {
                  final nextReady = !_isReady;
                  setState(() => _isReady = nextReady);
                  controller.toggleReadyMultiplayer(nextReady);
                },
                icon: Icon(_isReady ? Icons.close : Icons.check),
                label: Text(_isReady ? 'NICHT BEREIT MELDEN' : 'BEREIT MELDEN', style: const TextStyle(fontWeight: FontWeight.bold)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _isReady ? GameTheme.errorRed : GameTheme.primaryTeal,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
            const SizedBox(height: 16),

            // Exit Button
            TextButton.icon(
              onPressed: () {
                controller.leaveMultiplayerRoom();
                setState(() => _isInRoom = false);
              },
              icon: const Icon(Icons.exit_to_app, color: Colors.grey),
              label: const Text('Raum verlassen', style: TextStyle(color: Colors.grey)),
            ),
          ],
        ),
      ),
    );
  }
}

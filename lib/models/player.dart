import 'card_model.dart';
import 'player_grid.dart';
import 'bot_weights.dart';
import 'bot_neural_network.dart';
import 'bot_neural_network_raw.dart';
import 'bot_cnn_raw.dart';

class Player {
  final String id;
  final String name;
  final bool isBot;
  String botDifficulty; // 'easy', 'medium', 'hard', 'neural', 'neural_raw'
  PlayerGrid grid;
  final List<int> roundScores = [];
  bool saidQuack = false;
  BotWeights botWeights;
  BotNeuralNetwork? neuralNetwork;
  BotNeuralNetworkRaw? neuralNetworkRaw;
  BotCNNRaw? neuralNetworkCnn;
  
  // Custom duck family style
  final String duckFamily;

  Player({
    required this.id,
    required this.name,
    required this.isBot,
    this.botDifficulty = 'medium',
    required this.duckFamily,
    PlayerGrid? grid,
    this.botWeights = const BotWeights(),
    this.neuralNetwork,
    this.neuralNetworkRaw,
    this.neuralNetworkCnn,
  }) : grid = grid ?? PlayerGrid();

  int get totalScore => roundScores.fold(0, (sum, score) => sum + score);

  bool get hasOnlyOneStack => grid.occupiedPositions.length == 1;

  void resetGrid(List<CardModel> cards, {List<CardModel>? specificLayout}) {
    if (specificLayout != null) {
      grid = PlayerGrid.initializeWithLayout(specificLayout);
    } else {
      grid = PlayerGrid.initializeRandom(cards);
    }
    saidQuack = false;
  }

  void addRoundScore(int score) {
    roundScores.add(score);
  }

  Player clone() {
    final cloned = Player(
      id: id,
      name: name,
      isBot: isBot,
      botDifficulty: botDifficulty,
      duckFamily: duckFamily,
      grid: grid.clone(),
      botWeights: botWeights,
      neuralNetwork: neuralNetwork?.clone(),
      neuralNetworkRaw: neuralNetworkRaw?.clone(),
      neuralNetworkCnn: neuralNetworkCnn?.clone(),
    );
    cloned.roundScores.addAll(roundScores);
    cloned.saidQuack = saidQuack;
    return cloned;
  }
}

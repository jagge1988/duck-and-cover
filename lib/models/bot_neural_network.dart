import 'dart:math';

class BotNeuralNetwork {
  final List<double> weightsIH; // Flat 8 inputs * 6 hidden = 48 weights
  final List<double> biasesH;   // 6 biases
  final List<double> weightsHO; // 6 hidden * 1 output = 6 weights
  final double biasO;           // 1 bias

  const BotNeuralNetwork({
    required this.weightsIH,
    required this.biasesH,
    required this.weightsHO,
    required this.biasO,
  });

  // Default optimized neural network weights (will be overwritten after training)
  static const BotNeuralNetwork optimized = BotNeuralNetwork(
    weightsIH: [
      0.5043279417986797, 0.25352138891389725, -0.06753351919400027, 0.3533966816273204, -1.0560083825965574, -0.947082963573217, 0.49137346813933885, -0.0063236315906902985, -0.7857492132390708, -0.5969996084758751, 0.34941369352217344, -0.7403882255989784, 0.764707526326528, 0.4418343040796179, 0.5713159905256395, -0.7950820563741352, 0.09348723257638325, -0.32861948545617947, -0.23938942251802903, -0.35814712241285207, 0.5770381843726659, 1.0368443701955035, -0.2571061649520672, -0.6275034069818755, 0.1383076760309399, 0.8314278183571132, 0.7785300692395833, 0.3558573380097592, 0.8913474523550341, 0.5291769628675084, 0.748032535327118, -0.1173569950911453, -0.38433329705376074, -0.7779193750371007, 0.8116648826898258, 0.23792219792864605, 0.6483837725732222, -0.3358782204478007, 0.13712951018695946, 0.37170555820710105, 0.4938186998529724, 0.6850278196602071, -0.1707171703622995, 0.14169313157200264, 0.9222125673864323, 1.0791852737876573, 0.047149978258388014, -0.5588030264886378
    ],
    biasesH: [0.5882600464234318, 0.5775337884333563, -0.897039297325654, 0.4274908611347871, -0.9604354053951962, -0.33258742955731346],
    weightsHO: [0.7465450629640393, -0.0943639175015043, 0.055302641252178125, 0.1565097637641708, 0.437126772286274, 0.8540647297116702],
    biasO: -0.15060712768194107,
  );

  factory BotNeuralNetwork.random(Random r) {
    double randVal() => (r.nextDouble() - 0.5) * 2.0; // range -1 to 1
    return BotNeuralNetwork(
      weightsIH: List.generate(48, (_) => randVal()),
      biasesH: List.generate(6, (_) => randVal()),
      weightsHO: List.generate(6, (_) => randVal()),
      biasO: randVal(),
    );
  }

  // Predict grid state evaluation score. Lower is better.
  double evaluate(List<double> inputs) {
    assert(inputs.length == 8);
    // Hidden layer
    final hidden = List<double>.filled(6, 0.0);
    for (int i = 0; i < 6; i++) {
      double sum = biasesH[i];
      for (int j = 0; j < 8; j++) {
        sum += inputs[j] * weightsIH[j * 6 + i];
      }
      // ReLU activation
      hidden[i] = sum > 0.0 ? sum : 0.0;
    }
    // Output layer
    double output = biasO;
    for (int i = 0; i < 6; i++) {
      output += hidden[i] * weightsHO[i];
    }
    return output;
  }

  BotNeuralNetwork clone() {
    return BotNeuralNetwork(
      weightsIH: List<double>.from(weightsIH),
      biasesH: List<double>.from(biasesH),
      weightsHO: List<double>.from(weightsHO),
      biasO: biasO,
    );
  }

  factory BotNeuralNetwork.fromJson(Map<String, dynamic> json) {
    return BotNeuralNetwork(
      weightsIH: List<double>.from((json['weightsIH'] as List).map((x) => (x as num).toDouble())),
      biasesH: List<double>.from((json['biasesH'] as List).map((x) => (x as num).toDouble())),
      weightsHO: List<double>.from((json['weightsHO'] as List).map((x) => (x as num).toDouble())),
      biasO: (json['biasO'] as num).toDouble(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'weightsIH': weightsIH,
      'biasesH': biasesH,
      'weightsHO': weightsHO,
      'biasO': biasO,
    };
  }
}

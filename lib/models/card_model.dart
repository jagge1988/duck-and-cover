class CardModel {
  final int number;
  final int splashPoints;

  const CardModel({
    required this.number,
    required this.splashPoints,
  });

  // Default mapping of card numbers to splash points
  static int getSplashPointsForNumber(int number) {
    if (number == 1) return 0;
    if (number >= 2 && number <= 3) return 1;
    if (number >= 4 && number <= 6) return 2;
    if (number >= 7 && number <= 9) return 3;
    if (number >= 10 && number <= 11) return 4;
    if (number == 12) return 5;
    return 0; // Default fallback
  }

  factory CardModel.fromNumber(int number) {
    return CardModel(
      number: number,
      splashPoints: getSplashPointsForNumber(number),
    );
  }

  @override
  String toString() => 'Card(N: $number, S: $splashPoints)';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CardModel &&
          runtimeType == other.runtimeType &&
          number == other.number &&
          splashPoints == other.splashPoints;

  @override
  int get hashCode => number.hashCode ^ splashPoints.hashCode;
}

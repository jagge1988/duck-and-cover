import '../models/game_state.dart';

class AIExplainer {
  static String getDeckAnalysisGerman(GameState gameState) {
    final remainingCounts = gameState.getRemainingCardCounts();
    final totalRemaining = remainingCounts.values.fold<int>(0, (a, b) => a + b);

    if (totalRemaining == 0) {
      return 'Der Stapel ist leer. Die Runde endet nach diesem Zug.';
    }

    final buffer = StringBuffer();
    buffer.writeln('**Karten-Wahrscheinlichkeiten (Kartenzählen):**');
    buffer.writeln('Noch $totalRemaining Karten im Stapel.');

    // Find highest probability cards
    final List<MapEntry<int, double>> probs = [];
    remainingCounts.forEach((card, count) {
      if (count > 0) {
        probs.add(MapEntry(card, count / totalRemaining));
      }
    });

    // Sort by probability descending
    probs.sort((a, b) => b.value.compareTo(a.value));

    buffer.writeln('\nHäufigste verbleibende Karten:');
    for (var entry in probs.take(4)) {
      final cardName = _getCardNameGerman(entry.key);
      final pct = (entry.value * 100).toStringAsFixed(1);
      buffer.writeln('- $cardName: $pct% Chance (noch ${remainingCounts[entry.key]}x)');
    }

    return buffer.toString();
  }

  static String getGeneralStrategyAdviceGerman(int numStacks, int totalSplashes, bool opponentClose) {
    if (opponentClose) {
      return '⚠️ **Achtung:** Ein Gegner steht kurz vor dem Rundenende (nur noch 2 oder weniger Stapel)! '
          'Priorisiere das sofortige Zudecken von Enten mit hohen Spritzern (z. B. Ente 12 oder 11), '
          'um Minuspunkte bei Rundenende zu minimieren. Ein Ein-Stapel-Bonus ist jetzt sehr riskant.';
    }

    if (numStacks <= 3) {
      return '🎯 **Tipp:** Du hast nur noch $numStacks Stapel! Versuche, sie eng beieinander zu halten. '
          'Wenn du es schaffst, alle Enten auf einen einzigen Stapel zu legen, erhältst du den **Ein-Stapel-Bonus (Minuspunkte)**!';
    }

    if (totalSplashes > 20) {
      return '💧 **Tipp:** Deine Badewanne hat sehr viele Wasserspritzer ($totalSplashes). '
          'Nutze den nächsten Zug, um eine Ente mit 3, 4 oder 5 Spritzern abzudecken, anstatt sie nur zu verschieben.';
    }

    return '✨ **Tipp:** Deine Auslage sieht solide aus. Positioniere deine Enten so, dass sie '
        'orthogonal nebeneinander liegen, um flexibel auf zukünftige Kartenziehungen reagieren zu können.';
  }

  static String _getCardNameGerman(int card) {
    if (card == GameState.cardMax) return 'MAX-Karte';
    if (card == GameState.cardRepeat) return 'Wiederholen-Karte';
    return 'Karte $card';
  }
}

import 'card_model.dart';

class CardStack {
  final List<CardModel> cards;

  CardStack({required List<CardModel> cards}) : cards = List.from(cards);

  CardModel get topCard => cards.last;

  int get size => cards.length;

  int get visibleNumber => topCard.number;
  int get visibleSplashPoints => topCard.splashPoints;

  void addStackOnTop(CardStack other) {
    cards.addAll(other.cards);
  }

  CardStack clone() {
    return CardStack(cards: cards);
  }

  @override
  String toString() => 'Stack(Top: ${topCard.number}, Size: ${cards.length})';
}

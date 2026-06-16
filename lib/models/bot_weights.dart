class BotWeights {
  final double wSplashes;
  final double wStacks;
  final double wComponents;
  final double singleStackBonus;
  final double wCentrality;

  static const BotWeights optimized = BotWeights(
    wSplashes: 4.02,
    wStacks: 2.93,
    wComponents: 2.58,
    singleStackBonus: 97.39,
    wCentrality: 0.57,
  );

  const BotWeights({
    this.wSplashes = 1.8,
    this.wStacks = 3.5,
    this.wComponents = 2.0,
    this.singleStackBonus = 50.0,
    this.wCentrality = 1.5,
  });

  factory BotWeights.fromJson(Map<String, dynamic> json) {
    return BotWeights(
      wSplashes: (json['wSplashes'] as num?)?.toDouble() ?? 1.8,
      wStacks: (json['wStacks'] as num?)?.toDouble() ?? 3.5,
      wComponents: (json['wComponents'] as num?)?.toDouble() ?? 2.0,
      singleStackBonus: (json['singleStackBonus'] as num?)?.toDouble() ?? 50.0,
      wCentrality: (json['wCentrality'] as num?)?.toDouble() ?? 1.5,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'wSplashes': wSplashes,
      'wStacks': wStacks,
      'wComponents': wComponents,
      'singleStackBonus': singleStackBonus,
      'wCentrality': wCentrality,
    };
  }

  @override
  String toString() {
    return 'BotWeights(Splashes: ${wSplashes.toStringAsFixed(2)}, Stacks: ${wStacks.toStringAsFixed(2)}, Components: ${wComponents.toStringAsFixed(2)}, SingleStackBonus: ${singleStackBonus.toStringAsFixed(2)}, Centrality: ${wCentrality.toStringAsFixed(2)})';
  }
}

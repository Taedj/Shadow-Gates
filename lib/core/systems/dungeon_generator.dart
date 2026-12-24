import 'dart:math';

import '../models/entity.dart';
import '../models/enums.dart';

class DungeonLayout {
  const DungeonLayout({
    required this.rank,
    required this.halfWidth,
    required this.halfHeight,
    required this.pillars,
    required this.totalWaves,
    required this.seed,
  });

  final GateRank rank;
  final double halfWidth;
  final double halfHeight;
  final List<PillarProp> pillars;
  final int totalWaves;
  final int seed;
}

class DungeonGenerator {
  static DungeonLayout generate(GateRank rank, {int? seed}) {
    final actualSeed = seed ?? DateTime.now().microsecondsSinceEpoch;
    final rng = Random(actualSeed);
    final halfW = rank.isSpecial ? 11.5 : 10.0;
    final halfH = rank.isSpecial ? 9.5 : 8.5;

    // Symmetrical-ish pillars with subtle seeded variation so arenas look intentional
    final pillars = <PillarProp>[];
    final baseOffsets = [
      Vec2(-halfW * 0.48, -halfH * 0.42),
      Vec2(halfW * 0.48, -halfH * 0.42),
      Vec2(-halfW * 0.48, halfH * 0.42),
      Vec2(halfW * 0.48, halfH * 0.42),
    ];

    for (final offset in baseOffsets) {
      pillars.add(
        PillarProp(
          x: offset.x + (rng.nextDouble() - 0.5) * 0.8,
          y: offset.y + (rng.nextDouble() - 0.5) * 0.7,
          radius: 0.72,
          height: 2.2 + rng.nextDouble() * 0.9,
        ),
      );
    }

    if (rank.index >= GateRank.b.index) {
      pillars.add(PillarProp(x: -halfW * 0.22, y: 0, radius: 0.62, height: 1.9));
      pillars.add(PillarProp(x: halfW * 0.22, y: 0, radius: 0.62, height: 1.9));
    }

    final totalWaves = rank.isSpecial ? 4 : 3;
    return DungeonLayout(
      rank: rank,
      halfWidth: halfW,
      halfHeight: halfH,
      pillars: pillars,
      totalWaves: totalWaves,
      seed: actualSeed,
    );
  }
}

import 'dart:math';

import '../models/encounter_contract.dart';
import '../models/entity.dart';
import '../models/enums.dart';
import '../models/game_catalog.dart';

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
  static DungeonLayout generate(GateRank rank, {int? seed, int? waveCount, ArenaLayout layout = ArenaLayout.standard}) {
    final actualSeed = seed ?? DateTime.now().microsecondsSinceEpoch;
    final rng = Random(actualSeed);
    final halfW = rank.isSpecial ? 11.5 : 10.0;
    final halfH = rank.isSpecial ? 9.5 : 8.5;

    // Symmetrical-ish pillars with subtle seeded variation so arenas look intentional
    final pillars = <PillarProp>[];
    final baseOffsets = switch (layout) {
      ArenaLayout.open => <Vec2>[],
      ArenaLayout.lanes => [
        for (final x in [-0.36, 0.36])
          for (final y in [-0.55, 0.0, 0.55]) Vec2(halfW * x, halfH * y),
      ],
      ArenaLayout.standard => [
      Vec2(-halfW * 0.48, -halfH * 0.42),
      Vec2(halfW * 0.48, -halfH * 0.42),
      Vec2(-halfW * 0.48, halfH * 0.42),
      Vec2(halfW * 0.48, halfH * 0.42),
      ],
    };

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

    if (layout == ArenaLayout.standard && rank.index >= GateRank.b.index) {
      pillars.add(PillarProp(x: -halfW * 0.22, y: 0, radius: 0.62, height: 1.9));
      pillars.add(PillarProp(x: halfW * 0.22, y: 0, radius: 0.62, height: 1.9));
    }

    final defaultWaves = switch (rank) {
      GateRank.e || GateRank.d => 4,
      GateRank.c || GateRank.b => 5,
      GateRank.a || GateRank.s => 6,
      GateRank.red => 7,
    };
    final totalWaves = waveCount ?? GameCatalog.active?.gates[rank]?.waves ?? defaultWaves;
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

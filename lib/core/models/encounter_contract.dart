/// Pure-Dart encounter, wave, and boss-phase definition contract (`M5.1`)
/// enforcing bounded spawn caps and valid descending boss HP thresholds.
class EncounterWaveDef {
  const EncounterWaveDef({
    required this.enemyIds,
    required this.maxAlive,
    this.eliteCount = 0,
    this.miniBossId,
  });

  final List<String> enemyIds;
  final int maxAlive;
  final int eliteCount;
  final String? miniBossId;

  int get guardCount => enemyIds.length + (miniBossId == null ? 0 : 1);

  void validate(String encounterId, int waveIndex) {
    if (enemyIds.isEmpty) {
      throw FormatException('$encounterId wave $waveIndex has no enemies.');
    }
    if (maxAlive < 1 || maxAlive > 40) {
      throw FormatException('$encounterId wave $waveIndex maxAlive out of range: $maxAlive');
    }
    if (eliteCount < 0 || eliteCount > maxAlive) {
      throw FormatException('$encounterId wave $waveIndex eliteCount invalid: $eliteCount');
    }
  }
}

enum ArenaLayout { standard, lanes, open }

class EncounterDef {
  const EncounterDef({
    required this.id,
    required this.waves,
    this.bossId,
    this.layoutSeed,
    this.layout = ArenaLayout.standard,
    this.bossPhaseThresholds = const [0.5],
  });

  final String id;
  final List<EncounterWaveDef> waves;
  final String? bossId;
  final int? layoutSeed;
  final ArenaLayout layout;

  /// Strictly descending HP ratios in `(0, 1)` where boss phase shifts fire.
  final List<double> bossPhaseThresholds;

  void validate() {
    if (waves.isEmpty) {
      throw FormatException('Encounter $id must define at least one wave.');
    }
    for (var i = 0; i < waves.length; i++) {
      waves[i].validate(id, i + 1);
    }
    var prev = 1.0;
    for (final ratio in bossPhaseThresholds) {
      if (!ratio.isFinite || ratio <= 0 || ratio >= prev) {
        throw FormatException(
          'Encounter $id bossPhaseThresholds must strictly descend in (0, 1).',
        );
      }
      prev = ratio;
    }
  }
}

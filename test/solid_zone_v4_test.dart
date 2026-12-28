import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shadow_gates/core/models/solid_zone.dart';
import 'package:shadow_gates/core/models/world.dart';
import 'package:shadow_gates/core/models/world_map_patch.dart';

void main() {
  group('SolidZone schema v4', () {
    test('ellipse blocks inside radiusX/radiusY and stays open outside', () {
      final zone = SolidZone(
        SolidKind.ellipse,
        const [WorldPosition(0, 0)],
        10.0,
        radiusY: 4.0,
      );
      expect(zone.covers(8.0, 0.0), isTrue);
      expect(zone.covers(0.0, 6.0), isFalse);
      expect(zone.covers(0.0, 3.0), isTrue);
    });

    test('hollow ring blocks only the perimeter and leaves center walkable', () {
      final ring = SolidZone(
        SolidKind.circle,
        const [WorldPosition(0, 0)],
        5.0,
        fill: false,
      );
      expect(ring.covers(0.0, 0.0), isFalse);
      expect(ring.covers(5.0, 0.0), isTrue);
      expect(ring.covers(8.0, 0.0), isFalse);
    });

    test('exterior containment keeps player strictly inside ellipse and polygon', () {
      final ellipseBound = SolidZone(
        SolidKind.ellipse,
        const [WorldPosition(0, 0)],
        12.0,
        radiusY: 8.0,
        fill: false,
        side: SolidSide.exterior,
        role: ZoneRole.boundary,
      );
      expect(ellipseBound.covers(0.0, 0.0), isFalse);
      expect(ellipseBound.covers(13.0, 0.0), isTrue);
      expect(ellipseBound.covers(0.0, 9.0), isTrue);

      final polyBound = SolidZone(
        SolidKind.polygon,
        const [
          WorldPosition(-10, -10),
          WorldPosition(10, -10),
          WorldPosition(10, 10),
          WorldPosition(-10, 10),
        ],
        0.0,
        fill: false,
        side: SolidSide.exterior,
        role: ZoneRole.boundary,
      );
      expect(polyBound.covers(0.0, 0.0), isFalse);
      expect(polyBound.covers(12.0, 0.0), isTrue);

      final moved = moveAroundSolids(
        [polyBound],
        0,
        0,
        const WorldPosition(15, 0),
        (x, y) => WorldPosition(x, y),
      );
      expect(moved.x, lessThan(10.0));
    });

    test('non-blocking zone roles do not impede movement', () {
      final safe = SolidZone(
        SolidKind.circle,
        const [WorldPosition(0, 0)],
        5.0,
        role: ZoneRole.noCombat,
      );
      final trigger = SolidZone(
        SolidKind.circle,
        const [WorldPosition(0, 0)],
        5.0,
        role: ZoneRole.trigger,
      );
      expect(safe.covers(0.0, 0.0), isFalse);
      expect(trigger.covers(0.0, 0.0), isFalse);
    });

    test('WorldMapPatch parses schemaVersion 4 with ellipse, fill, side, and role', () {
      final raw = jsonEncode({
        'schemaVersion': 4,
        'revision': 11,
        'maps': {
          'city_main': {
            'size': [64, 64],
            'objects': {
              'city_main_north_gate': [0, -28],
            },
            'spawns': {
              'plaza': [0, 0],
              'north_gate_arrival': [0, -25],
            },
            'solids': [
              {
                'type': 'ellipse',
                'name': 'City Island Edge',
                'role': 'boundary',
                'fill': false,
                'side': 'exterior',
                'points': [
                  [0, 0],
                ],
                'radius': 28,
                'radiusY': 26,
                'enabled': true,
              },
            ],
          },
        },
      });
      final patch = WorldMapPatch.parse(raw);
      final solids = patch.maps['city_main']!.solids;
      expect(solids, hasLength(1));
      expect(solids.single.kind, SolidKind.ellipse);
      expect(solids.single.side, SolidSide.exterior);
      expect(solids.single.fill, isFalse);
      expect(solids.single.role, ZoneRole.boundary);
      expect(solids.single.radiusY, 26.0);
    });
  });
}

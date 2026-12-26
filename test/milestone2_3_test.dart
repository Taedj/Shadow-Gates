import 'package:flutter_test/flutter_test.dart';
import 'package:shadow_gates/core/models/world.dart';

void main() {
  test('initial world has city and wilderness', () {
    expect(kInitialWorld.regions.length, 2);
    expect(kInitialWorld.hasRegion('city_main'), true);
    expect(kInitialWorld.hasRegion('wilderness_north'), true);
  });

  test('start region is city', () {
    expect(kInitialWorld.startRegionId, 'city_main');
  });

  test('region connections', () {
    final city = kInitialWorld.regionById('city_main')!;
    expect(city.neighborIds, contains('wilderness_north'));
  });

  test('unknown region returns null', () {
    expect(kInitialWorld.regionById('nope'), isNull);
  });

  test('regionForPosition city center', () {
    final r = kInitialWorld.regionForPosition(const WorldPosition(0, 0));
    expect(r?.id, 'city_main');
  });

  test('regionForPosition wilderness', () {
    final r = kInitialWorld.regionForPosition(const WorldPosition(0, -40));
    expect(r?.id, 'wilderness_north');
  });

  test('regionForPosition outside all', () {
    final r = kInitialWorld.regionForPosition(const WorldPosition(100, 100));
    expect(r, isNull);
  });

  test('shared boundary owned by city (first registered)', () {
    final r = kInitialWorld.regionForPosition(const WorldPosition(0, -20));
    expect(r?.id, 'city_main');
  });

  test('invalid bounds throws', () {
    expect(() => RegionBounds(minX: 5, minY: 0, maxX: 0, maxY: 0), throwsAssertionError);
  });

  test('duplicate region id throws', () {
    expect(
      () => WorldDefinition(
        id: 'w',
        startRegionId: 'a',
        regions: [
          Region(id: 'a', nameKey: 'a', type: RegionType.city, bounds: RegionBounds(minX: 0, minY: 0, maxX: 1, maxY: 1)),
          Region(id: 'a', nameKey: 'b', type: RegionType.wilderness, bounds: RegionBounds(minX: 0, minY: 0, maxX: 1, maxY: 1)),
        ],
      ),
      throwsAssertionError,
    );
  });

  test('missing start region throws', () {
    expect(
      () => WorldDefinition(
        id: 'w',
        startRegionId: 'nope',
        regions: [
          Region(id: 'a', nameKey: 'a', type: RegionType.city, bounds: RegionBounds(minX: 0, minY: 0, maxX: 1, maxY: 1)),
        ],
      ),
      throwsAssertionError,
    );
  });

  test('unknown neighbor throws', () {
    expect(
      () => WorldDefinition(
        id: 'w',
        startRegionId: 'a',
        regions: [
          Region(id: 'a', nameKey: 'a', type: RegionType.city, bounds: RegionBounds(minX: 0, minY: 0, maxX: 1, maxY: 1), neighborIds: ['ghost']),
        ],
      ),
      throwsAssertionError,
    );
  });
}


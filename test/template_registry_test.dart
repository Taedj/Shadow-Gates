import 'package:flutter_test/flutter_test.dart';
import 'package:shadow_gates/core/models/template_registry.dart';

void main() {
  group('M3.1 TemplateRegistry', () {
    test('template edits propagate to inherited fields while preserving instance overrides', () {
      var registry = TemplateRegistry([
        const TemplateDef(
          id: 'enemy.goblin',
          kind: 'actor',
          defaults: {'hp': 58, 'dmg': 11, 'speed': 2.45, 'scale': 1.0},
        ),
        const TemplateDef(
          id: 'enemy.goblin.elite',
          kind: 'actor',
          parentId: 'enemy.goblin',
          defaults: {'hp': 150, 'tier': 'elite'},
        ),
      ]);
      const placed = TemplateInstance(
        id: 'spawn_1',
        templateId: 'enemy.goblin.elite',
        overrides: {'dmg': 22, 'scale': 1.3},
      );

      final before = registry.resolveInstance(placed);
      expect(before['hp'], 150);
      expect(before['dmg'], 22);
      expect(before['speed'], 2.45);
      expect(before['scale'], 1.3);

      // Update base template speed & dmg: speed propagates, local dmg override stays!
      registry = registry.withTemplate(const TemplateDef(
        id: 'enemy.goblin',
        kind: 'actor',
        defaults: {'hp': 58, 'dmg': 15, 'speed': 2.90, 'scale': 1.0},
      ));
      final after = registry.resolveInstance(placed);
      expect(after['speed'], 2.90);
      expect(after['dmg'], 22);
      expect(after['scale'], 1.3);
    });

    test('retired templates keep existing references resolving and hide from active list', () {
      final registry = TemplateRegistry([
        const TemplateDef(
          id: 'prop.old_tree',
          kind: 'prop',
          defaults: {'scale': 1.1, 'variant': 'oak'},
          retired: true,
          replacedBy: 'prop.ancient_tree',
        ),
        const TemplateDef(
          id: 'prop.ancient_tree',
          kind: 'prop',
          defaults: {'scale': 1.25, 'variant': 'ancient'},
        ),
      ]);

      expect(registry.activeTemplates.map((t) => t.id), ['prop.ancient_tree']);
      expect(registry.replacementFor('prop.old_tree'), 'prop.ancient_tree');
      final resolved = registry.resolveInstance(const TemplateInstance(
        id: 'tree_4',
        templateId: 'prop.old_tree',
        overrides: {'x': 12},
      ));
      expect(resolved['variant'], 'oak');
      expect(resolved['x'], 12);
    });

    test('detects inheritance cycles and unknown template references', () {
      final cyclic = TemplateRegistry([
        const TemplateDef(id: 'a', kind: 'actor', parentId: 'b'),
        const TemplateDef(id: 'b', kind: 'actor', parentId: 'a'),
      ]);
      expect(() => cyclic.inheritanceChain('a'), throwsFormatException);
      expect(() => cyclic.inheritanceChain('missing'), throwsFormatException);
    });
  });
}

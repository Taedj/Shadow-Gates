/// Pure-Dart reusable template system supporting stable IDs, inheritance,
/// per-instance overrides, cycle detection, and safe retirement (`M3.1`).
class TemplateDef {
  const TemplateDef({
    required this.id,
    required this.kind,
    this.parentId,
    this.defaults = const {},
    this.retired = false,
    this.replacedBy,
  });

  final String id;
  final String kind;
  final String? parentId;
  final Map<String, Object?> defaults;
  final bool retired;
  final String? replacedBy;

  Map<String, dynamic> toJson() => {
    'id': id,
    'kind': kind,
    if (parentId != null) 'parentId': parentId,
    'defaults': Map<String, Object?>.from(defaults),
    if (retired) 'retired': true,
    if (replacedBy != null) 'replacedBy': replacedBy,
  };
}

class TemplateInstance {
  const TemplateInstance({
    required this.id,
    required this.templateId,
    this.overrides = const {},
  });

  final String id;
  final String templateId;
  final Map<String, Object?> overrides;
}

class TemplateRegistry {
  TemplateRegistry(Iterable<TemplateDef> templates)
      : _templates = {for (final t in templates) t.id: t};

  final Map<String, TemplateDef> _templates;

  TemplateDef? operator [](String id) => _templates[id];

  /// Returns an updated registry with [template] added or replaced, without
  /// mutating any existing instance overrides or references.
  TemplateRegistry withTemplate(TemplateDef template) =>
      TemplateRegistry([..._templates.values.where((t) => t.id != template.id), template]);

  /// Resolves the inheritance chain (`root -> ... -> template`) and detects cycles.
  List<TemplateDef> inheritanceChain(String templateId) {
    final chain = <TemplateDef>[];
    final visited = <String>{};
    String? currentId = templateId;
    while (currentId != null) {
      if (!visited.add(currentId)) {
        throw FormatException('Template inheritance cycle detected at $currentId.');
      }
      final def = _templates[currentId];
      if (def == null) {
        throw FormatException('Unknown template reference: $currentId.');
      }
      chain.add(def);
      currentId = def.parentId;
    }
    return chain.reversed.toList(growable: false);
  }

  /// Resolves effective properties for [instance]:
  /// base template defaults -> child defaults -> local instance overrides.
  /// Retired templates still resolve so existing references never break.
  Map<String, Object?> resolveInstance(TemplateInstance instance) {
    final chain = inheritanceChain(instance.templateId);
    final resolved = <String, Object?>{};
    for (final def in chain) {
      resolved.addAll(def.defaults);
    }
    resolved.addAll(instance.overrides);
    return Map.unmodifiable(resolved);
  }

  /// Returns the recommended replacement ID if [templateId] is retired.
  String? replacementFor(String templateId) {
    final def = _templates[templateId];
    if (def == null || !def.retired) return null;
    return def.replacedBy;
  }

  /// Active (non-retired) templates suitable for new placements in the Builder.
  List<TemplateDef> get activeTemplates =>
      _templates.values.where((t) => !t.retired).toList(growable: false);
}

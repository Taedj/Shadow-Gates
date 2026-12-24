class CodexEntry {
  const CodexEntry({
    required this.id,
    required this.categoryKey,
    required this.titleKey,
    required this.loreKey,
    required this.colorHex,
  });

  final String id;
  final String categoryKey;
  final String titleKey;
  final String loreKey;
  final int colorHex;

  static const List<CodexEntry> catalog = [
    CodexEntry(
      id: 'lore_fracture',
      categoryKey: 'codex_cat_world',
      titleKey: 'codex_fracture_title',
      loreKey: 'codex_fracture_lore',
      colorHex: 0xFF38BDF8,
    ),
    CodexEntry(
      id: 'lore_factions',
      categoryKey: 'codex_cat_world',
      titleKey: 'codex_factions_title',
      loreKey: 'codex_factions_lore',
      colorHex: 0xFFA855F7,
    ),
    CodexEntry(
      id: 'lore_system',
      categoryKey: 'codex_cat_world',
      titleKey: 'codex_system_title',
      loreKey: 'codex_system_lore',
      colorHex: 0xFFFACC15,
    ),
    CodexEntry(
      id: 'mob_goblin',
      categoryKey: 'codex_cat_bestiary',
      titleKey: 'enemy_goblin',
      loreKey: 'codex_goblin_lore',
      colorHex: 0xFF4ADE80,
    ),
    CodexEntry(
      id: 'mob_archer',
      categoryKey: 'codex_cat_bestiary',
      titleKey: 'enemy_archer',
      loreKey: 'codex_archer_lore',
      colorHex: 0xFFFB923C,
    ),
    CodexEntry(
      id: 'mob_brute',
      categoryKey: 'codex_cat_bestiary',
      titleKey: 'enemy_brute',
      loreKey: 'codex_brute_lore',
      colorHex: 0xFF94A3B8,
    ),
    CodexEntry(
      id: 'mob_frostElf',
      categoryKey: 'codex_cat_bestiary',
      titleKey: 'enemy_frostElf',
      loreKey: 'codex_frost_lore',
      colorHex: 0xFF38BDF8,
    ),
    CodexEntry(
      id: 'mob_boss',
      categoryKey: 'codex_cat_bestiary',
      titleKey: 'enemy_boss',
      loreKey: 'codex_boss_lore',
      colorHex: 0xFFEF4444,
    ),
  ];
}

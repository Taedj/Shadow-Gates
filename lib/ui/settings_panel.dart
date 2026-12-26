import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/i18n/app_locale.dart';
import '../core/models/enums.dart';
import '../core/models/world_map_patch.dart';
import '../engine/game_controller.dart';
import '../engine/sfx_service.dart';
import 'system_theme.dart';

class SettingsPanel extends StatelessWidget {
  const SettingsPanel({
    super.key,
    required this.controller,
    required this.onClose,
  });

  final GameController controller;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final sim = controller.sim;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460, maxHeight: 420),
        child: Container(
          margin: const EdgeInsets.all(16),
          padding: const EdgeInsets.all(16),
          decoration: SystemTheme.systemBox(accent: SystemTheme.border),
          child: Material(
            type: MaterialType.transparency,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.settings_outlined, color: SystemTheme.border),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          AppLocale.t('settings_title'),
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: onClose,
                        icon: const Icon(Icons.close, color: Colors.white70),
                      ),
                    ],
                  ),
                  const Divider(color: Colors.white24, height: 14),
                  if (kDebugMode && sim.phase == GamePhase.hub)
                    _MapImport(controller: controller),
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.language, color: SystemTheme.border),
                    title: Text(
                      AppLocale.t('setting_language'),
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                    ),
                    trailing: OutlinedButton(
                      onPressed: AppLocale.toggle,
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: SystemTheme.border),
                        foregroundColor: Colors.white,
                      ),
                      child: Text(AppLocale.isAr ? 'العربية / EN' : 'English / عربي'),
                    ),
                  ),
                  SwitchListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      AppLocale.t('setting_auto_aim'),
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                    ),
                    value: sim.autoAimEnabled,
                    activeThumbColor: SystemTheme.border,
                    onChanged: (v) {
                      sim.autoAimEnabled = v;
                      sim.saveVersion++;
                      controller.frameTick.value++;
                    },
                  ),
                  SwitchListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      AppLocale.t('setting_haptics'),
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                    ),
                    value: sim.hapticsEnabled,
                    activeThumbColor: SystemTheme.violet,
                    onChanged: (v) {
                      sim.hapticsEnabled = v;
                      sim.saveVersion++;
                      controller.frameTick.value++;
                    },
                  ),
                  SwitchListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      AppLocale.t('setting_sfx'),
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                    ),
                    value: sim.sfxEnabled,
                    activeThumbColor: SystemTheme.success,
                    onChanged: (v) {
                      sim.sfxEnabled = v;
                      SfxService.enabled = v;
                      sim.saveVersion++;
                      if (v) SfxService.tap();
                      controller.frameTick.value++;
                    },
                  ),
                  SwitchListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      AppLocale.t('setting_hitboxes'),
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                    ),
                    value: sim.showDebugHitboxes,
                    activeThumbColor: SystemTheme.gold,
                    onChanged: (v) {
                      sim.showDebugHitboxes = v;
                      controller.frameTick.value++;
                    },
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () {
                      sim.resetProgress();
                      controller.frameTick.value++;
                      onClose();
                    },
                    icon: const Icon(Icons.restart_alt, color: SystemTheme.danger),
                    label: Text(
                      AppLocale.t('setting_reset'),
                      style: const TextStyle(color: SystemTheme.danger, fontWeight: FontWeight.w800),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: SystemTheme.danger.withValues(alpha: 0.7)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MapImport extends StatefulWidget {
  const _MapImport({required this.controller});
  final GameController controller;

  @override
  State<_MapImport> createState() => _MapImportState();
}

class _MapImportState extends State<_MapImport> {
  static const _picker = MethodChannel('shadow_gates/maps');
  bool _busy = false;
  bool _failed = false;

  Future<void> _pick() async {
    setState(() => _busy = true);
    try {
      final bytes = await _picker.invokeMethod<Uint8List>('pick');
      if (!mounted || bytes == null) return;
      final patch = WorldMapPatch.parse(utf8.decode(bytes));
      widget.controller.applyMapPatch(patch);
      _failed = false;
    } on Exception {
      _failed = true;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final revision = widget.controller.sim.mapRevision;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.map_outlined, color: SystemTheme.border),
      title: Text(AppLocale.t('editor_import')),
      onTap: _busy ? null : _pick,
      subtitle: _failed
          ? Text(AppLocale.t('editor_invalid'))
          : revision == null
              ? null
              : Text(AppLocale.t('editor_applied', {'revision': '$revision'})),
      trailing: revision == null
          ? const Icon(Icons.file_open_outlined)
          : IconButton(
              tooltip: AppLocale.t('editor_revert'),
              icon: const Icon(Icons.undo),
              onPressed: _busy ? null : () {
                widget.controller.applyMapPatch(null);
                setState(() => _failed = false);
              },
            ),
    );
  }
}

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/i18n/app_locale.dart';
import '../core/models/enums.dart';
import '../core/models/world_map_patch.dart';
import '../engine/game_controller.dart';
import '../engine/sfx_service.dart';
import '../engine/world_map_sync.dart';
import 'design_system.dart';
import 'system_theme.dart';

class SettingsPanel extends StatelessWidget {
  const SettingsPanel({
    super.key,
    required this.controller,
    required this.onClose,
    this.onToggleDebug,
    this.onTogglePause,
  });

  final GameController controller;
  final VoidCallback onClose;
  final VoidCallback? onToggleDebug;
  final VoidCallback? onTogglePause;

  @override
  Widget build(BuildContext context) {
    final sim = controller.sim;
    final inDungeon = sim.phase == GamePhase.inDungeon;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 740, maxHeight: 356),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
          decoration: SystemTheme.systemBox(accent: SgTokens.spectralCyan),
          child: Material(
            type: MaterialType.transparency,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(Icons.settings_outlined,
                        color: SgTokens.spectralCyan, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        AppLocale.t('settings_title'),
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                      padding: EdgeInsets.zero,
                      onPressed: onClose,
                      icon: const Icon(Icons.close, color: Colors.white70, size: 20),
                    ),
                  ],
                ),
                const Divider(color: Colors.white12, height: 10),
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Left column: Gameplay & Language toggles
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            _CompactSettingRow(
                              icon: Icons.language,
                              iconColor: SgTokens.spectralCyan,
                              label: AppLocale.t('setting_language'),
                              trailing: SizedBox(
                                height: 30,
                                child: OutlinedButton(
                                  onPressed: AppLocale.toggle,
                                  style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(horizontal: 10),
                                    side: const BorderSide(color: SgTokens.spectralCyan),
                                    foregroundColor: Colors.white,
                                  ),
                                  child: Text(
                                    AppLocale.isAr ? 'العربية / EN' : 'English / عربي',
                                    style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800),
                                  ),
                                ),
                              ),
                            ),
                            _CompactSwitchRow(
                              icon: Icons.track_changes,
                              color: SgTokens.spectralCyan,
                              label: AppLocale.t('setting_auto_aim'),
                              value: sim.autoAimEnabled,
                              onChanged: (v) {
                                sim.autoAimEnabled = v;
                                sim.saveVersion++;
                                controller.frameTick.value++;
                              },
                            ),
                            _CompactSwitchRow(
                              icon: Icons.vibration,
                              color: SgTokens.arcaneViolet,
                              label: AppLocale.t('setting_haptics'),
                              value: sim.hapticsEnabled,
                              onChanged: (v) {
                                sim.hapticsEnabled = v;
                                sim.saveVersion++;
                                controller.frameTick.value++;
                              },
                            ),
                            _CompactSwitchRow(
                              icon: Icons.volume_up_outlined,
                              color: SgTokens.success,
                              label: AppLocale.t('setting_sfx'),
                              value: sim.sfxEnabled,
                              onChanged: (v) {
                                sim.sfxEnabled = v;
                                SfxService.enabled = v;
                                sim.saveVersion++;
                                if (v) SfxService.tap();
                                controller.frameTick.value++;
                              },
                            ),
                          ],
                        ),
                      ),
                      const VerticalDivider(color: Colors.white12, width: 18),
                      // Right column: Controls (Debug/Pause moved here), World tools & Reset
                      Expanded(
                        child: SingleChildScrollView(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _CompactSwitchRow(
                                icon: Icons.grid_on,
                                color: SgTokens.emberGold,
                                label: AppLocale.t('setting_hitboxes'),
                                value: sim.showDebugHitboxes,
                                onChanged: (v) {
                                  sim.showDebugHitboxes = v;
                                  controller.frameTick.value++;
                                },
                              ),
                              const SizedBox(height: 6),
                              _CompactSwitchRow(
                                icon: Icons.developer_mode,
                                color: SgTokens.arcaneViolet,
                                label: AppLocale.t('setting_dev_mode'),
                                value: sim.devModeEnabled,
                                onChanged: (v) {
                                  sim.devModeEnabled = v;
                                  controller.frameTick.value++;
                                },
                              ),
                              if (sim.devModeEnabled) ...[
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    Expanded(
                                      child: SizedBox(
                                        height: 30,
                                        child: OutlinedButton(
                                          key: const Key('settings_dev_lvl1'),
                                          onPressed: () {
                                            sim.debugLevelUp();
                                            controller.frameTick.value++;
                                          },
                                          style: OutlinedButton.styleFrom(
                                            padding: const EdgeInsets.symmetric(horizontal: 4),
                                            side: const BorderSide(color: SgTokens.arcaneViolet),
                                          ),
                                          child: Text(
                                            AppLocale.t('dev_lvl_1'),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(color: SgTokens.parchment, fontSize: 10, fontWeight: FontWeight.w800),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: SizedBox(
                                        height: 30,
                                        child: OutlinedButton(
                                          key: const Key('settings_dev_lvl5'),
                                          onPressed: () {
                                            for (var i = 0; i < 5; i++) {
                                              sim.debugLevelUp();
                                            }
                                            controller.frameTick.value++;
                                          },
                                          style: OutlinedButton.styleFrom(
                                            padding: const EdgeInsets.symmetric(horizontal: 4),
                                            side: const BorderSide(color: SgTokens.arcaneViolet),
                                          ),
                                          child: Text(
                                            AppLocale.t('dev_lvl_5'),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(color: SgTokens.parchment, fontSize: 10, fontWeight: FontWeight.w800),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: SizedBox(
                                        height: 30,
                                        child: OutlinedButton(
                                          key: const Key('settings_dev_res'),
                                          onPressed: () {
                                            sim.debugGrantResources();
                                            controller.frameTick.value++;
                                          },
                                          style: OutlinedButton.styleFrom(
                                            padding: const EdgeInsets.symmetric(horizontal: 4),
                                            side: const BorderSide(color: SgTokens.emberGold),
                                          ),
                                          child: Text(
                                            AppLocale.t('dev_resources'),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(color: SgTokens.emberGold, fontSize: 10, fontWeight: FontWeight.w800),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  Expanded(
                                    child: SizedBox(
                                      height: 36,
                                      child: OutlinedButton.icon(
                                        key: const Key('settings_debug_btn'),
                                        onPressed: onToggleDebug,
                                        icon: const Icon(Icons.bug_report,
                                            size: 16, color: SgTokens.emberGold),
                                        label: Text(
                                          AppLocale.t('tt_debug'),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: SgTokens.emberGold,
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        style: OutlinedButton.styleFrom(
                                          padding: const EdgeInsets.symmetric(horizontal: 8),
                                          side: BorderSide(
                                            color: SgTokens.emberGold.withValues(alpha: 0.65),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: SizedBox(
                                      height: 36,
                                      child: OutlinedButton.icon(
                                        key: const Key('settings_pause_btn'),
                                        onPressed: inDungeon ? onTogglePause : null,
                                        icon: Icon(
                                          sim.paused ? Icons.play_arrow : Icons.pause,
                                          size: 16,
                                          color: inDungeon
                                              ? SgTokens.parchment
                                              : Colors.white24,
                                        ),
                                        label: Text(
                                          sim.paused
                                              ? AppLocale.t('resume')
                                              : AppLocale.t('tt_pause'),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: inDungeon
                                                ? SgTokens.parchment
                                                : Colors.white24,
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        style: OutlinedButton.styleFrom(
                                          padding: const EdgeInsets.symmetric(horizontal: 8),
                                          side: BorderSide(
                                            color: inDungeon
                                                ? Colors.white38
                                                : Colors.white12,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              if (sim.phase == GamePhase.hub) ...[
                                const SizedBox(height: 6),
                                if (controller.worldSync case final sync?)
                                  _MapUpdates(
                                    sync: sync,
                                    controller: controller,
                                  ),
                                if (kDebugMode) ...[
                                  const SizedBox(height: 6),
                                  _MapImport(controller: controller),
                                ],
                              ],
                              const SizedBox(height: 6),
                              SizedBox(
                                height: 34,
                                child: OutlinedButton.icon(
                                  onPressed: () {
                                    sim.resetProgress();
                                    controller.frameTick.value++;
                                    onClose();
                                  },
                                  icon: const Icon(Icons.restart_alt,
                                      size: 16, color: SystemTheme.danger),
                                  label: Text(
                                    AppLocale.t('setting_reset'),
                                    style: const TextStyle(
                                      color: SystemTheme.danger,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    side: BorderSide(
                                      color: SystemTheme.danger.withValues(alpha: 0.7),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CompactSettingRow extends StatelessWidget {
  const _CompactSettingRow({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.trailing,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white10),
      ),
      child: Row(
        children: [
          Icon(icon, color: iconColor, size: 17),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          trailing,
        ],
      ),
    );
  }
}

class _CompactSwitchRow extends StatelessWidget {
  const _CompactSwitchRow({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final Color color;
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return _CompactSettingRow(
      icon: icon,
      iconColor: color,
      label: label,
      trailing: SizedBox(
        height: 26,
        child: Transform.scale(
          scale: 0.8,
          child: Switch(
            value: value,
            activeThumbColor: color,
            onChanged: onChanged,
          ),
        ),
      ),
    );
  }
}

class _MapUpdates extends StatelessWidget {
  const _MapUpdates({required this.sync, required this.controller});

  final WorldMapSync sync;
  final GameController controller;

  Future<void> _copyReport(BuildContext context, String report) async {
    var message = 'bundle_copied';
    try {
      await Clipboard.setData(ClipboardData(text: report));
    } on PlatformException {
      message = 'bundle_copy_failed';
    }
    if (context.mounted && Scaffold.maybeOf(context) != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocale.t(message))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([sync, controller]),
      builder: (context, _) {
        final revision = controller.sim.mapRevision;
        final latestPatch = sync.latest;
        final latest = latestPatch?.revision;
        final queued = !sync.usesBundles && latest != null && latest != revision;
        final bundle = sync.activeBundleRevision;
        final manifest = sync.activeManifestRevision;
        final preview = sync.usesBundles && controller.previewRevision != null;
        final report = preview ? null : sync.activeBundleReport;
        final next = sync.queuedBundleRevision;
        final mapLabel = revision == null
            ? AppLocale.t('world_bundled')
            : AppLocale.t('world_published', {'revision': '$revision'});
        final label = switch (bundle) {
          _ when preview => AppLocale.t('editor_applied', {'revision': '$revision'}),
          null => mapLabel,
          _ => AppLocale.t('bundle_active', {'bundle': '$bundle', 'map': '$revision'}),
        };
        final status = switch (sync.status) {
          MapSyncStatus.idle => '',
          MapSyncStatus.checking => AppLocale.t('world_checking'),
          MapSyncStatus.current when queued || next != null => '',
          MapSyncStatus.current => AppLocale.t(sync.usesBundles ? 'bundle_current' : 'world_current'),
          MapSyncStatus.failed => AppLocale.t(sync.usesBundles ? 'bundle_failed' : 'world_failed'),
        };
        final details = [
          if (manifest != null)
            AppLocale.t('bundle_assets', {'revision': '$manifest'}),
          if (next != null) AppLocale.t('world_next', {'revision': '$next'}),
          if (status.isNotEmpty) status,
          if (queued) AppLocale.t('world_next', {'revision': '$latest'}),
        ];
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0xFF0F172A),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.white10),
          ),
          child: Row(
            children: [
              const Icon(Icons.cloud_outlined, color: SystemTheme.border, size: 16),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w700)),
                    if (details.isNotEmpty)
                      Text(details.join(' • '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white54, fontSize: 9.5)),
                  ],
                ),
              ),
              if (report != null)
                IconButton(
                  tooltip: AppLocale.t('bundle_copy'),
                  onPressed: () => _copyReport(context, report),
                  icon: const Icon(Icons.copy_outlined, size: 16),
                ),
              if (queued && latestPatch != null)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                  padding: EdgeInsets.zero,
                  tooltip: AppLocale.t('world_apply'),
                  onPressed: () => controller.applyMapPatch(latestPatch),
                  icon: const Icon(Icons.download_done, size: 16),
                ),
              IconButton(
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                padding: EdgeInsets.zero,
                tooltip: AppLocale.t(sync.usesBundles ? 'bundle_refresh' : 'world_refresh'),
                onPressed: sync.status == MapSyncStatus.checking ? null : sync.refresh,
                icon: const Icon(Icons.refresh, size: 16),
              ),
            ],
          ),
        );
      },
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
    final revision = widget.controller.previewRevision;
    return InkWell(
      onTap: _busy ? null : _pick,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: const Color(0xFF0F172A),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.white10),
        ),
        child: Row(
          children: [
            const Icon(Icons.map_outlined, color: SystemTheme.border, size: 16),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(AppLocale.t('editor_import'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w700)),
                  if (_failed)
                    Text(AppLocale.t('editor_invalid'),
                        style: const TextStyle(color: SystemTheme.danger, fontSize: 9.5))
                  else if (revision != null)
                    Text(AppLocale.t('editor_applied', {'revision': '$revision'}),
                        style: const TextStyle(color: SgTokens.success, fontSize: 9.5)),
                ],
              ),
            ),
            if (revision == null)
              const Icon(Icons.file_open_outlined, size: 16, color: Colors.white54)
            else
              IconButton(
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                padding: EdgeInsets.zero,
                tooltip: AppLocale.t('editor_revert'),
                icon: const Icon(Icons.undo, size: 16),
                onPressed: _busy ? null : () {
                  widget.controller.applyMapPatch(null);
                  setState(() => _failed = false);
                },
              ),
          ],
        ),
      ),
    );
  }
}

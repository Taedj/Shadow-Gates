import 'package:flutter/material.dart';

import '../core/i18n/app_locale.dart';
import '../engine/game_controller.dart';
import 'system_theme.dart';

class DebugOverlay extends StatelessWidget {
  const DebugOverlay({
    super.key,
    required this.controller,
    required this.mobileFrameMode,
    required this.onToggleMobileFrame,
    required this.onClose,
  });

  final GameController controller;
  final bool mobileFrameMode;
  final VoidCallback onToggleMobileFrame;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final sim = controller.sim;
    final maxH = (MediaQuery.sizeOf(context).height - 90).clamp(180.0, 420.0);
    return Positioned(
      right: 12,
      top: 68,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxH, maxWidth: 256),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: SystemTheme.systemBox(accent: SystemTheme.gold, radius: 10),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(Icons.bug_report, color: SystemTheme.gold, size: 16),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        AppLocale.t('debug_title'),
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: SystemTheme.gold, fontWeight: FontWeight.w900, fontSize: 12),
                      ),
                    ),
                    InkWell(
                      onTap: onClose,
                      child: const Icon(Icons.close, color: Colors.white70, size: 16),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  AppLocale.t('dbg_counts', {
                    'f': '${sim.enemies.length}',
                    's': '${sim.shadows.length}',
                    'p': '${sim.projectiles.length}',
                  }),
                  style: const TextStyle(color: Colors.white60, fontSize: 10.5),
                ),
                const SizedBox(height: 6),
                Material(
                  type: MaterialType.transparency,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SwitchListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(AppLocale.t('mobile_frame'), style: const TextStyle(color: Colors.white, fontSize: 11.5)),
                        value: mobileFrameMode,
                        activeThumbColor: SystemTheme.border,
                        onChanged: (_) => onToggleMobileFrame(),
                      ),
                      SwitchListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(AppLocale.t('show_hitboxes'), style: const TextStyle(color: Colors.white, fontSize: 11.5)),
                        value: sim.showDebugHitboxes,
                        activeThumbColor: SystemTheme.violet,
                        onChanged: (v) {
                          sim.showDebugHitboxes = v;
                          controller.frameTick.value++;
                        },
                      ),
                    ],
                  ),
                ),
                const Divider(color: Colors.white24, height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _DbgBtn(AppLocale.t('dbg_resources'), () {
                      sim.debugGrantResources();
                      controller.frameTick.value++;
                    }),
                    _DbgBtn(AppLocale.t('dbg_level_up'), () {
                      sim.debugLevelUp();
                      controller.frameTick.value++;
                    }),
                    _DbgBtn(AppLocale.t('dbg_spawn_boss'), () {
                      sim.debugSpawnBoss();
                      controller.frameTick.value++;
                    }),
                    _DbgBtn(AppLocale.t('dbg_clear_wave'), () {
                      sim.debugClearWave();
                      controller.frameTick.value++;
                    }),
                    _DbgBtn(AppLocale.t('dbg_drop_arise'), () {
                      sim.debugSpawnAriseCorpse();
                      controller.frameTick.value++;
                    }),
                    _DbgBtn(AppLocale.t('dbg_epic_loot'), () {
                      sim.debugForceEpicDrop();
                      controller.frameTick.value++;
                    }),
                    _DbgBtn(
                      controller.coopConnected
                          ? AppLocale.t('coop_disconnect')
                          : AppLocale.t('coop_connect'),
                      () {
                        controller.toggleCoop();
                      },
                    ),
                    if (controller.coopConnected)
                      _DbgBtn(
                        controller.coopRoom == 'raid_1' ? 'global_gate' : 'raid_1',
                        () => controller.joinCoopRoom(
                          controller.coopRoom == 'raid_1' ? 'global_gate' : 'raid_1',
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  controller.coopConnected
                      ? '${AppLocale.t('coop_online', {'n': '${sim.remoteHunters.length + 1}'})} • ${AppLocale.t('coop_room', {'r': controller.coopRoom})}'
                      : AppLocale.t('coop_offline'),
                  style: TextStyle(
                    color: controller.coopConnected ? SystemTheme.success : Colors.white54,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (controller.coopConnected && controller.sharedBossHp != null)
                  Text(
                    AppLocale.t('coop_boss', {'hp': '${controller.sharedBossHp!.ceil()}'}),
                    style: const TextStyle(
                      color: Color(0xFFFCA5A5),
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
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

class _DbgBtn extends StatelessWidget {
  const _DbgBtn(this.label, this.onTap);
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        foregroundColor: Colors.white,
        side: const BorderSide(color: Colors.white30),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        minimumSize: const Size(0, 28),
      ),
      child: Text(label, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700)),
    );
  }
}

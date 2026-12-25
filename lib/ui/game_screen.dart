import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/i18n/app_locale.dart';
import '../core/models/commands.dart';
import '../core/models/enums.dart';
import '../engine/dungeon_painter.dart';
import '../engine/game_controller.dart';
import '../engine/sfx_service.dart';
import 'character_panel.dart';
import 'debug_overlay.dart';
import 'forge_panel.dart';
import 'gate_select_screen.dart';
import 'quest_panel.dart';
import 'settings_panel.dart';
import 'shop_panel.dart';
import 'story_dialog.dart';
import 'system_theme.dart';

enum _ActiveModal { none, gates, character, forge, quests, shop, settings }

class GameScreen extends StatefulWidget {
  const GameScreen({super.key});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen>
    with SingleTickerProviderStateMixin {
  late final GameController _controller;
  final FocusNode _focusNode = FocusNode();
  final Set<LogicalKeyboardKey> _pressedKeys = {};
  _ActiveModal _modal = _ActiveModal.none;
  bool _showDebug = false;
  bool _mobileFrameMode = false;
  Offset? _joyOrigin;
  Offset _joyDelta = Offset.zero;

  @override
  void initState() {
    super.initState();
    _controller = GameController()..attachTicker(this);
    _controller.addListener(_onStateChanged);
    AppLocale.current.addListener(_onStateChanged);
  }

  void _onStateChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    AppLocale.current.removeListener(_onStateChanged);
    _controller.removeListener(_onStateChanged);
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _togglePause() {
    if (_controller.sim.phase != GamePhase.inDungeon) return;
    setState(() => _controller.sim.paused = !_controller.sim.paused);
  }

  void _syncMoveFromKeys() {
    var dx = 0.0;
    var dy = 0.0;
    if (_pressedKeys.contains(LogicalKeyboardKey.keyW) ||
        _pressedKeys.contains(LogicalKeyboardKey.arrowUp)) {
      dy -= 1;
    }
    if (_pressedKeys.contains(LogicalKeyboardKey.keyS) ||
        _pressedKeys.contains(LogicalKeyboardKey.arrowDown)) {
      dy += 1;
    }
    if (_pressedKeys.contains(LogicalKeyboardKey.keyA) ||
        _pressedKeys.contains(LogicalKeyboardKey.arrowLeft)) {
      dx -= 1;
    }
    if (_pressedKeys.contains(LogicalKeyboardKey.keyD) ||
        _pressedKeys.contains(LogicalKeyboardKey.arrowRight)) {
      dx += 1;
    }
    _controller.send(GameCommand(type: CommandType.move, dx: dx, dy: dy));
  }

  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    final key = event.logicalKey;
    if (event is KeyDownEvent) {
      _pressedKeys.add(key);
      if (key == LogicalKeyboardKey.f9) {
        setState(() => _showDebug = !_showDebug);
        return KeyEventResult.handled;
      } else if (key == LogicalKeyboardKey.escape) {
        if (_modal != _ActiveModal.none) {
          setState(() => _modal = _ActiveModal.none);
        } else {
          _togglePause();
        }
        return KeyEventResult.handled;
      } else if (key == LogicalKeyboardKey.space || key == LogicalKeyboardKey.keyJ) {
        _controller.send(const GameCommand(type: CommandType.skill, skill: SkillId.slash));
      } else if (key == LogicalKeyboardKey.shiftLeft || key == LogicalKeyboardKey.keyK) {
        _controller.send(const GameCommand(type: CommandType.skill, skill: SkillId.dash));
      } else if (key == LogicalKeyboardKey.keyQ || key == LogicalKeyboardKey.digit1) {
        _controller.send(const GameCommand(type: CommandType.skill, skill: SkillId.storm));
      } else if (key == LogicalKeyboardKey.keyR || key == LogicalKeyboardKey.digit2) {
        _controller.send(const GameCommand(type: CommandType.skill, skill: SkillId.monarchBurst));
      } else if (key == LogicalKeyboardKey.keyE || key == LogicalKeyboardKey.keyF) {
        _controller.send(const GameCommand(type: CommandType.arise));
      } else if (key == LogicalKeyboardKey.keyH) {
        _controller.send(const GameCommand(type: CommandType.useHpPotion));
      } else if (key == LogicalKeyboardKey.keyM) {
        _controller.send(const GameCommand(type: CommandType.useMpPotion));
      } else if (key == LogicalKeyboardKey.keyC) {
        setState(() => _modal = _modal == _ActiveModal.character ? _ActiveModal.none : _ActiveModal.character);
      } else if (key == LogicalKeyboardKey.keyG) {
        setState(() => _modal = _modal == _ActiveModal.gates ? _ActiveModal.none : _ActiveModal.gates);
      } else if (key == LogicalKeyboardKey.keyB) {
        setState(() => _modal = _modal == _ActiveModal.shop ? _ActiveModal.none : _ActiveModal.shop);
      }
      _syncMoveFromKeys();
    } else if (event is KeyUpEvent) {
      _pressedKeys.remove(key);
      _syncMoveFromKeys();
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final sim = _controller.sim;
    final boss = sim.activeBoss;

    final gameContent = Stack(
      fit: StackFit.expand,
      children: [
        // 2.5D Game World Canvas
        Positioned.fill(
          child: CustomPaint(
            painter: DungeonPainter(
              sim,
              repaintListenable: _controller.frameTick,
            ),
          ),
        ),

        // Dynamic Left-Side Floating Joystick Zone
        if (sim.phase == GamePhase.inDungeon && !sim.paused && _modal == _ActiveModal.none)
          Positioned(
            left: 0,
            top: 76,
            bottom: 0,
            width: MediaQuery.sizeOf(context).width * 0.42,
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onPanStart: (d) => setState(() {
                _joyOrigin = d.localPosition;
                _joyDelta = Offset.zero;
              }),
              onPanUpdate: (d) {
                final origin = _joyOrigin ?? d.localPosition;
                var delta = d.localPosition - origin;
                if (delta.distance > 48) {
                  delta = delta / delta.distance * 48;
                }
                setState(() => _joyDelta = delta);
                _controller.send(GameCommand(
                  type: CommandType.move,
                  dx: delta.dx / 48,
                  dy: delta.dy / 48,
                ));
              },
              onPanEnd: (_) {
                setState(() {
                  _joyOrigin = null;
                  _joyDelta = Offset.zero;
                });
                _controller.send(const GameCommand(type: CommandType.move));
              },
              child: _joyOrigin == null
                  ? const SizedBox.shrink()
                  : CustomPaint(
                      painter: _JoystickPainter(_joyOrigin!, _joyDelta),
                    ),
            ),
          ),

        // Top System HUD (ultra-slim on phones)
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              child: _TopHud(
                controller: _controller,
                onOpenGates: () => setState(() => _modal = _ActiveModal.gates),
                onOpenCharacter: () => setState(() => _modal = _ActiveModal.character),
                onOpenShop: () => setState(() => _modal = _ActiveModal.shop),
                onOpenSettings: () => setState(() => _modal = _ActiveModal.settings),
                onTogglePause: _togglePause,
                onToggleDebug: () => setState(() => _showDebug = !_showDebug),
              ),
            ),
          ),
        ),

        // Boss HP Bar (ultra-slim top-edge strip so arena stays clear)
        if (sim.phase == GamePhase.inDungeon && boss != null && _modal == _ActiveModal.none)
          Positioned(
            top: 52,
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: Center(
                child: Container(
                  width: 240,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(
                    color: const Color(0xAA0B1222),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: SystemTheme.danger.withValues(alpha: 0.7)),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            AppLocale.t('boss_${boss.rank.name}'),
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 9.5),
                          ),
                          Text(
                            '${boss.hp.ceil()}/${boss.maxHp.ceil()}',
                            style: const TextStyle(color: Color(0xFFFCA5A5), fontWeight: FontWeight.bold, fontSize: 9),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      _Bar(
                        ratio: (boss.hp / boss.maxHp).clamp(0.0, 1.0),
                        color: SystemTheme.danger,
                        height: 5,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

        // System Banner Toast (compact, fading, click-through top pill)
        if (sim.statusBannerTimer > 0 &&
            _modal == _ActiveModal.none &&
            boss == null &&
            sim.activeStoryTitle == null)
          Positioned(
            top: sim.phase == GamePhase.inDungeon ? 52 : 58,
            left: 24,
            right: 24,
            child: IgnorePointer(
              child: Center(
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 200),
                  opacity: sim.statusBannerTimer.clamp(0.0, 1.0),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xAA0B1222),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: SystemTheme.border.withValues(alpha: 0.45)),
                    ),
                    child: Text(
                      sim.statusBanner,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ),
            ),
          ),

        // Combo counter (tucked cleanly in top-right corner under HUD)
        if (sim.phase == GamePhase.inDungeon && sim.comboCount >= 2)
          Positioned(
            right: 16,
            top: 62,
            child: IgnorePointer(
              child: Text(
                '${sim.comboCount} ${AppLocale.t('hit')}',
                style: const TextStyle(
                  color: SystemTheme.gold,
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  fontStyle: FontStyle.italic,
                  shadows: [Shadow(color: Colors.black, blurRadius: 6)],
                ),
              ),
            ),
          ),

        // Hub Story Banner (slim top strip — keeps center 2.5D Hunter fully visible!)
        if (sim.phase == GamePhase.hub && _modal == _ActiveModal.none) ...[
          Positioned(
            left: 16,
            right: 16,
            bottom: 62,
            child: IgnorePointer(
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
                  decoration: BoxDecoration(
                    color: const Color(0x990B1222),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: SystemTheme.violet.withValues(alpha: 0.45)),
                  ),
                  child: Text(
                    sim.economy.totalGatesCleared == 0
                        ? AppLocale.t('story_prologue')
                        : (sim.economy.totalGatesCleared < 3
                            ? AppLocale.t('story_act1')
                            : (sim.economy.redGatesCleared == 0
                                ? AppLocale.t('story_act2')
                                : AppLocale.t('story_season'))),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Color(0xFFE9D5FF), fontSize: 10.5, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 10,
            right: 10,
            bottom: 8,
            child: Center(
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _HubNavBtn(
                    icon: Icons.person_outline,
                    label: sim.statPoints > 0 ? '${AppLocale.t('hero')} (+${sim.statPoints})' : AppLocale.t('hero'),
                    accent: SystemTheme.violet,
                    onTap: () => setState(() => _modal = _ActiveModal.character),
                  ),
                  _HubNavBtn(
                    icon: Icons.hardware,
                    label: AppLocale.t('forge'),
                    accent: Colors.orangeAccent,
                    onTap: () => setState(() => _modal = _ActiveModal.forge),
                  ),
                  ElevatedButton.icon(
                    onPressed: () => setState(() => _modal = _ActiveModal.gates),
                    icon: const Icon(Icons.blur_circular, size: 17),
                    label: Text(AppLocale.t('enter_gate'), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: SystemTheme.border,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    ),
                  ),
                  _HubNavBtn(
                    icon: Icons.auto_awesome,
                    label: '${AppLocale.t('shadows')} (${sim.shadows.length})',
                    accent: const Color(0xFFC084FC),
                    onTap: () => setState(() => _modal = _ActiveModal.character),
                  ),
                  _HubNavBtn(
                    icon: Icons.menu_book_outlined,
                    label: sim.hasClaimableQuest
                        ? '${AppLocale.t('quests')} •'
                        : AppLocale.t('quests'),
                    accent: SystemTheme.success,
                    onTap: () => setState(() => _modal = _ActiveModal.quests),
                  ),
                  _HubNavBtn(
                    icon: Icons.diamond_outlined,
                    label: AppLocale.t('shop'),
                    accent: SystemTheme.gold,
                    onTap: () => setState(() => _modal = _ActiveModal.shop),
                  ),
                ],
              ),
            ),
          ),
        ],

        // Mobile-First Curved Thumb-Arc Combat Controls
        if (sim.phase == GamePhase.inDungeon && !sim.paused && _modal == _ActiveModal.none)
          Positioned(
            right: 16,
            bottom: 16,
            child: _ThumbArcControls(controller: _controller),
          ),

        // Pause Overlay
        if (sim.paused && sim.phase == GamePhase.inDungeon)
          Positioned.fill(
            child: Container(
              color: Colors.black54,
              child: Center(
                child: Container(
                  width: 300,
                  padding: const EdgeInsets.all(20),
                  decoration: SystemTheme.systemBox(),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        AppLocale.t('paused'),
                        style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900),
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: _togglePause,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: SystemTheme.border,
                            foregroundColor: Colors.black,
                          ),
                          child: Text(AppLocale.t('resume'), style: const TextStyle(fontWeight: FontWeight.w900)),
                        ),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton(
                          onPressed: () {
                            sim.paused = false;
                            _controller.send(const GameCommand(type: CommandType.returnHub));
                          },
                          style: OutlinedButton.styleFrom(foregroundColor: Colors.white),
                          child: Text(AppLocale.t('return_hub')),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

        // Victory / Defeat overlay
        if ((sim.phase == GamePhase.victory || sim.phase == GamePhase.defeat) &&
            _modal == _ActiveModal.none)
          _ResultOverlay(
            controller: _controller,
            onSelectGate: () => setState(() => _modal = _ActiveModal.gates),
          ),

        // Story System Dialog Card (Prologue / Boss / First Clear)
        if (sim.activeStoryTitle != null &&
            sim.activeStoryBody != null &&
            _modal == _ActiveModal.none)
          StoryDialogCard(
            title: sim.activeStoryTitle!,
            body: sim.activeStoryBody!,
            onDismiss: () {
              sim.dismissStory();
              setState(() {});
            },
          ),

        // Active System Modals
        if (_modal != _ActiveModal.none)
          Positioned.fill(
            child: Container(
              color: Colors.black54,
              child: switch (_modal) {
                _ActiveModal.gates => GateSelectPanel(
                    controller: _controller,
                    onClose: () => setState(() => _modal = _ActiveModal.none),
                  ),
                _ActiveModal.character => CharacterPanel(
                    controller: _controller,
                    onClose: () => setState(() => _modal = _ActiveModal.none),
                  ),
                _ActiveModal.forge => ForgePanel(
                    controller: _controller,
                    onClose: () => setState(() => _modal = _ActiveModal.none),
                  ),
                _ActiveModal.quests => QuestPanel(
                    controller: _controller,
                    onClose: () => setState(() => _modal = _ActiveModal.none),
                  ),
                _ActiveModal.shop => ShopPanel(
                    controller: _controller,
                    onClose: () => setState(() => _modal = _ActiveModal.none),
                  ),
                _ActiveModal.settings => SettingsPanel(
                    controller: _controller,
                    onClose: () => setState(() => _modal = _ActiveModal.none),
                  ),
                _ActiveModal.none => const SizedBox.shrink(),
              },
            ),
          ),

        // Chrome / Windows Debug Overlay (F9)
        if (_showDebug)
          DebugOverlay(
            controller: _controller,
            mobileFrameMode: _mobileFrameMode,
            onToggleMobileFrame: () => setState(() => _mobileFrameMode = !_mobileFrameMode),
            onClose: () => setState(() => _showDebug = false),
          ),
      ],
    );

    return Focus(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: _handleKey,
      child: Scaffold(
        backgroundColor: const Color(0xFF020617),
        body: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: () => _focusNode.requestFocus(),
          child: _mobileFrameMode
              ? Center(
                  child: AspectRatio(
                    aspectRatio: 19.5 / 9,
                    child: Container(
                      margin: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: SystemTheme.border, width: 3),
                        boxShadow: [
                          BoxShadow(
                            color: SystemTheme.border.withValues(alpha: 0.25),
                            blurRadius: 24,
                          ),
                        ],
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: gameContent,
                    ),
                  ),
                )
              : gameContent,
        ),
      ),
    );
  }
}

class _HubNavBtn extends StatelessWidget {
  const _HubNavBtn({
    required this.icon,
    required this.label,
    required this.accent,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 15, color: accent),
      label: Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
      style: OutlinedButton.styleFrom(
        foregroundColor: Colors.white,
        backgroundColor: const Color(0xCC0B1222),
        side: BorderSide(color: accent.withValues(alpha: 0.65), width: 1.2),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        minimumSize: const Size(0, 36),
      ),
    );
  }
}

class _ThumbArcControls extends StatelessWidget {
  const _ThumbArcControls({required this.controller});
  final GameController controller;

  @override
  Widget build(BuildContext context) {
    final sim = controller.sim;
    return SizedBox(
      width: 248,
      height: 185,
      child: Stack(
        alignment: Alignment.bottomRight,
        children: [
          // Primary SLASH button (72x72dp)
          Positioned(
            right: 4,
            bottom: 4,
            child: _ArcSkillBtn(
              size: 74,
              label: AppLocale.t('slash'),
              hotkey: AppLocale.t('hotkey_spc'),
              cooldown: sim.skillCooldowns[SkillId.slash] ?? 0,
              color: SystemTheme.border,
              onTap: () {
                if (sim.hapticsEnabled) HapticFeedback.lightImpact();
                SfxService.tap();
                controller.send(const GameCommand(type: CommandType.skill, skill: SkillId.slash));
              },
            ),
          ),
          // DASH (inner left)
          Positioned(
            right: 92,
            bottom: 8,
            child: _ArcSkillBtn(
              size: 56,
              label: AppLocale.t('dash'),
              hotkey: AppLocale.t('hotkey_shf'),
              cooldown: sim.skillCooldowns[SkillId.dash] ?? 0,
              color: const Color(0xFF38BDF8),
              onTap: () {
                if (sim.hapticsEnabled) HapticFeedback.lightImpact();
                controller.send(const GameCommand(type: CommandType.skill, skill: SkillId.dash));
              },
            ),
          ),
          // Q Storm (top-left of arc)
          Positioned(
            right: 84,
            bottom: 76,
            child: _ArcSkillBtn(
              size: 54,
              label: AppLocale.t('storm'),
              hotkey: 'Q',
              cooldown: sim.skillCooldowns[SkillId.storm] ?? 0,
              color: const Color(0xFFA855F7),
              onTap: () {
                if (sim.hapticsEnabled) HapticFeedback.mediumImpact();
                controller.send(const GameCommand(type: CommandType.skill, skill: SkillId.storm));
              },
            ),
          ),
          // R Monarch Burst (directly above slash)
          Positioned(
            right: 12,
            bottom: 92,
            child: _ArcSkillBtn(
              size: 54,
              label: AppLocale.t('domain'),
              hotkey: 'R',
              cooldown: sim.skillCooldowns[SkillId.monarchBurst] ?? 0,
              color: SystemTheme.violet,
              onTap: () {
                if (sim.hapticsEnabled) HapticFeedback.heavyImpact();
                SfxService.alert();
                controller.send(const GameCommand(type: CommandType.skill, skill: SkillId.monarchBurst));
              },
            ),
          ),
          // Context-sensitive ARISE button
          if (sim.canAriseNearby)
            Positioned(
              right: 142,
              bottom: 112,
              child: _ArcSkillBtn(
                size: 62,
                label: AppLocale.t('arise'),
                hotkey: 'E',
                cooldown: 0,
                color: const Color(0xFFC084FC),
                onTap: () {
                  if (sim.hapticsEnabled) HapticFeedback.heavyImpact();
                  SfxService.alert();
                  controller.send(const GameCommand(type: CommandType.arise));
                },
              ),
            ),
          // Quick HP / MP Potions + AUTO toggle
          Positioned(
            right: 158,
            bottom: 10,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                InkWell(
                  onTap: () {
                    sim.autoBattleEnabled = !sim.autoBattleEnabled;
                    sim.saveVersion++;
                    if (!sim.autoBattleEnabled) {
                      controller.send(const GameCommand(type: CommandType.move));
                    }
                    controller.frameTick.value++;
                  },
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    decoration: BoxDecoration(
                      color: sim.autoBattleEnabled
                          ? SystemTheme.success.withValues(alpha: 0.32)
                          : const Color(0xCC0F172A),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: sim.autoBattleEnabled ? SystemTheme.success : Colors.white24,
                        width: 1.4,
                      ),
                    ),
                    child: Text(
                      AppLocale.t('auto_btn'),
                      style: TextStyle(
                        color: sim.autoBattleEnabled ? SystemTheme.success : Colors.white70,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                _PotionMiniBtn(
                  hotkey: 'H',
                  count: sim.economy.hpPotions,
                  color: SystemTheme.success,
                  onTap: () => controller.send(const GameCommand(type: CommandType.useHpPotion)),
                ),
                const SizedBox(width: 6),
                _PotionMiniBtn(
                  hotkey: 'M',
                  count: sim.economy.mpPotions,
                  color: SystemTheme.border,
                  onTap: () => controller.send(const GameCommand(type: CommandType.useMpPotion)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PotionMiniBtn extends StatelessWidget {
  const _PotionMiniBtn({
    required this.hotkey,
    required this.count,
    required this.color,
    required this.onTap,
  });

  final String hotkey;
  final int count;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final available = count > 0;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: available ? onTap : null,
        customBorder: const CircleBorder(),
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: available ? color.withValues(alpha: 0.25) : const Color(0xCC0F172A),
            border: Border.all(color: available ? color : Colors.white24, width: 1.5),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(hotkey, style: TextStyle(color: available ? color : Colors.white38, fontSize: 8.5, fontWeight: FontWeight.w900)),
              Text('$count', style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.bold)),
            ],
          ),
        ),
      ),
    );
  }
}

class _ArcSkillBtn extends StatelessWidget {
  const _ArcSkillBtn({
    required this.size,
    required this.label,
    required this.hotkey,
    required this.cooldown,
    required this.color,
    required this.onTap,
  });

  final double size;
  final String label;
  final String hotkey;
  final double cooldown;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ready = cooldown <= 0.01;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: ready ? onTap : null,
        customBorder: const CircleBorder(),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: ready ? color.withValues(alpha: 0.28) : const Color(0xCC0F172A),
            border: Border.all(color: ready ? color : Colors.white24, width: ready ? 2.2 : 1.2),
            boxShadow: ready
                ? [BoxShadow(color: color.withValues(alpha: 0.3), blurRadius: 10)]
                : null,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                hotkey,
                style: TextStyle(color: ready ? color : Colors.white38, fontSize: 9, fontWeight: FontWeight.w900),
              ),
              Text(
                ready ? label : cooldown.toStringAsFixed(1),
                style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TopHud extends StatelessWidget {
  const _TopHud({
    required this.controller,
    required this.onOpenGates,
    required this.onOpenCharacter,
    required this.onOpenShop,
    required this.onOpenSettings,
    required this.onTogglePause,
    required this.onToggleDebug,
  });

  final GameController controller;
  final VoidCallback onOpenGates;
  final VoidCallback onOpenCharacter;
  final VoidCallback onOpenShop;
  final VoidCallback onOpenSettings;
  final VoidCallback onTogglePause;
  final VoidCallback onToggleDebug;

  @override
  Widget build(BuildContext context) {
    final sim = controller.sim;
    final hpRatio = (sim.playerHp / sim.derived.maxHp).clamp(0.0, 1.0);
    final mpRatio = (sim.playerMp / sim.derived.maxMp).clamp(0.0, 1.0);

    final compact = MediaQuery.sizeOf(context).width < 920;

    return Row(
      children: [
        // Hunter Status Card
        Container(
          width: compact ? 185 : 220,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: SystemTheme.systemBox(radius: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${AppLocale.t('lv')}${sim.level} ${AppLocale.t('class_${sim.hunterClass.name}')}',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 11.5),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '${AppLocale.t('cp')} ${sim.powerScore}',
                    style: const TextStyle(color: SystemTheme.gold, fontWeight: FontWeight.bold, fontSize: 10.5),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              _Bar(ratio: hpRatio, color: SystemTheme.danger, height: 7),
              const SizedBox(height: 3),
              _Bar(ratio: mpRatio, color: SystemTheme.border, height: 5),
              const SizedBox(height: 2),
              _Bar(ratio: sim.xpRatio, color: SystemTheme.gold, height: 3),
            ],
          ),
        ),
        const SizedBox(width: 6),
        if (sim.phase == GamePhase.inDungeon)
          Flexible(
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: SystemTheme.systemBox(accent: Color(sim.currentRank.colorHex), radius: 10),
                child: Text(
                  sim.inTowerMode
                      ? '${AppLocale.t('tower_floor', {'f': '${sim.currentTowerFloor}'})} • ${AppLocale.t('foes')} ${sim.enemies.length}'
                      : '${sim.currentRank.label} • ${AppLocale.t('wave_short')} ${sim.currentWave}/${sim.layout.totalWaves} • ${AppLocale.t('foes')} ${sim.enemies.length}',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 10.5),
                ),
              ),
            ),
          )
        else
          const Spacer(),
        const SizedBox(width: 6),
        // Currencies + Quick Icons
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          decoration: SystemTheme.systemBox(radius: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${sim.economy.silver}${AppLocale.t('silver_short')} • ${sim.economy.gold}${AppLocale.t('gold_short')} • ${sim.economy.manaCrystals}${AppLocale.t('crystals_short')} • ${sim.economy.gateKeys}${AppLocale.t('keys_short')}',
                style: TextStyle(color: Colors.white, fontSize: compact ? 9.5 : 10.5, fontWeight: FontWeight.bold),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: AppLocale.t('tt_lang'),
                onPressed: AppLocale.toggle,
                icon: Text(
                  AppLocale.isAr ? 'EN' : 'ع',
                  style: const TextStyle(color: SystemTheme.border, fontSize: 11.5, fontWeight: FontWeight.w900),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: AppLocale.t('tt_debug'),
                onPressed: onToggleDebug,
                icon: const Icon(Icons.bug_report, color: SystemTheme.gold, size: 17),
              ),
              if (sim.phase == GamePhase.inDungeon)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: AppLocale.t('tt_pause'),
                  onPressed: onTogglePause,
                  icon: const Icon(Icons.pause, color: Colors.white, size: 18),
                )
              else ...[
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: AppLocale.t('tt_gates'),
                  onPressed: onOpenGates,
                  icon: const Icon(Icons.blur_circular, color: SystemTheme.border, size: 18),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: AppLocale.t('tt_char'),
                  onPressed: onOpenCharacter,
                  icon: Icon(
                    Icons.person,
                    color: sim.statPoints > 0 ? SystemTheme.success : Colors.white70,
                    size: 18,
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: AppLocale.t('tt_settings'),
                  onPressed: onOpenSettings,
                  icon: const Icon(Icons.settings_outlined, color: Colors.white70, size: 18),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.ratio, required this.color, required this.height});
  final double ratio;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: Container(
        height: height,
        color: Colors.white12,
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: ratio,
          child: Container(color: color),
        ),
      ),
    );
  }
}

class _ResultOverlay extends StatelessWidget {
  const _ResultOverlay({required this.controller, required this.onSelectGate});
  final GameController controller;
  final VoidCallback onSelectGate;

  @override
  Widget build(BuildContext context) {
    final sim = controller.sim;
    final won = sim.phase == GamePhase.victory;
    final accent = won ? SystemTheme.success : SystemTheme.danger;

    return Center(
      child: Container(
        width: 400,
        padding: const EdgeInsets.all(20),
        decoration: SystemTheme.systemBox(accent: accent),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              won ? AppLocale.t('gate_cleared') : AppLocale.t('gate_failed'),
              style: TextStyle(
                color: accent,
                fontSize: 24,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 10),
            if (won && sim.lastRunLoot.isNotEmpty) ...[
              Text(AppLocale.t('loot_acquired'), style: const TextStyle(color: Colors.white60, fontSize: 11, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              for (final item in sim.lastRunLoot)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    AppLocale.itemDisplayName(
                      slotName: item.slot.name,
                      rarityName: item.rarity.name,
                      fallback: item.name,
                    ),
                    style: TextStyle(color: Color(item.rarity.colorHex), fontWeight: FontWeight.bold),
                  ),
                ),
            ],
            const SizedBox(height: 16),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 10,
              runSpacing: 8,
              children: [
                OutlinedButton(
                  onPressed: () => controller.send(const GameCommand(type: CommandType.returnHub)),
                  style: OutlinedButton.styleFrom(foregroundColor: Colors.white),
                  child: Text(AppLocale.t('hub')),
                ),
                if (sim.inTowerMode && won)
                  ElevatedButton(
                    onPressed: () => controller.send(const GameCommand(type: CommandType.enterTowerFloor)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: SystemTheme.violet,
                      foregroundColor: Colors.white,
                    ),
                    child: Text(
                      AppLocale.t('next_floor', {'f': '${sim.currentTowerFloor}'}),
                      style: const TextStyle(fontWeight: FontWeight.w900),
                    ),
                  )
                else if (!won)
                  ElevatedButton(
                    onPressed: () => controller.send(
                      sim.inTowerMode
                          ? const GameCommand(type: CommandType.enterTowerFloor)
                          : GameCommand(type: CommandType.enterGate, gateRank: sim.currentRank),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: SystemTheme.danger,
                      foregroundColor: Colors.white,
                    ),
                    child: Text(AppLocale.t('retry'), style: const TextStyle(fontWeight: FontWeight.w900)),
                  ),
                ElevatedButton(
                  onPressed: onSelectGate,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: SystemTheme.border,
                    foregroundColor: Colors.black,
                  ),
                  child: Text(AppLocale.t('next_gate'), style: const TextStyle(fontWeight: FontWeight.w900)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _JoystickPainter extends CustomPainter {
  const _JoystickPainter(this.origin, this.delta);
  final Offset origin;
  final Offset delta;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawCircle(origin, 48, Paint()..color = const Color(0x3338BDF8));
    canvas.drawCircle(
      origin,
      48,
      Paint()
        ..color = const Color(0x8838BDF8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    canvas.drawCircle(origin + delta, 18, Paint()..color = const Color(0xCC38BDF8));
  }

  @override
  bool shouldRepaint(covariant _JoystickPainter oldDelegate) =>
      oldDelegate.origin != origin || oldDelegate.delta != delta;
}

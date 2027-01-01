import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/i18n/app_locale.dart';
import '../core/models/commands.dart';
import '../core/models/engine_config.dart';
import '../core/models/enums.dart';
import '../core/models/world_map.dart';
import '../engine/dungeon_painter.dart';
import '../engine/asset_sync.dart';
import '../engine/game_controller.dart';
import '../engine/world_art_assets.dart';
import '../engine/world_map_sync.dart';
import 'character_panel.dart';
import 'debug_overlay.dart';
import 'design_system.dart';
import 'forge_panel.dart';
import 'gate_select_screen.dart';
import 'hud/hud_layout.dart';
import 'hud/hud_menu.dart';
import 'hud/hud_minimap.dart';
import 'hud/hud_nameplate.dart';
import 'hud/hud_quest_pill.dart';
import 'hud/hud_radial.dart';
import 'hud/hud_region.dart';
import 'hud/hud_status_cluster.dart';
import 'hud/hud_top_right.dart';
import 'hud/hud_widgets.dart';
import 'quest_panel.dart';
import 'save_recovery.dart';
import 'sg_joystick.dart';
import 'settings_panel.dart';
import 'shop_panel.dart';
import 'story_dialog.dart';
import 'system_theme.dart';

enum _ActiveModal { none, gates, entrance, character, forge, quests, shop, settings, map }

class GameScreen extends StatefulWidget {
  const GameScreen({super.key, this.worldSync, this.assetSync});
  final WorldMapSync? worldSync;
  final AssetSync? assetSync;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final GameController _controller;
  late final DungeonPainter _worldPainter;
  final FocusNode _focusNode = FocusNode();
  final Set<LogicalKeyboardKey> _pressedKeys = {};
  _ActiveModal _modal = _ActiveModal.none;
  (GamePhase, String, bool)? _inputContext;
  int _inputEpoch = 0;
  bool _joystickMoving = false;
  bool _appActive = true;
  bool _showDebug = false;
  bool _mobileFrameMode = false;
  bool _menuOpen = false;
  int _characterTab = 0;

  @override
  void initState() {
    super.initState();
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _appActive = lifecycle == null || lifecycle == AppLifecycleState.resumed;
    WidgetsBinding.instance.addObserver(this);
    _controller = GameController(worldSync: widget.worldSync)..attachTicker(this);
    _updateInputContext();
    _worldPainter = DungeonPainter(
      _controller.sim,
      readCamera: () => _controller.cameraSnapshot,
      repaintListenable: Listenable.merge([
        _controller.frameTick,
        AppLocale.current,
      ]),
    );
    _controller.addListener(_onStateChanged);
    AppLocale.current.addListener(_onStateChanged);
    widget.assetSync?.addListener(_onAssetSyncChanged);
    WorldArtAssets.ensureLoaded(
      onLoaded: () {
        if (mounted) _controller.frameTick.value++;
      },
    );
  }

  void _onAssetSyncChanged() {
    if (mounted) _controller.frameTick.value++;
  }

  void _onStateChanged() {
    if (!mounted) return;
    _updateInputContext();
    setState(() {});
  }

  bool get _joystickEnabled {
    final sim = _controller.sim;
    return _appActive &&
        !_controller.isSaveBlocked &&
        !sim.paused &&
        sim.activeStoryTitle == null &&
        _modal == _ActiveModal.none &&
        !_menuOpen &&
        (sim.phase == GamePhase.hub || sim.phase == GamePhase.inDungeon);
  }

  void _onJoystickChanged(int epoch, SgJoystickOutput output) {
    if (!mounted || epoch != _inputEpoch || !_joystickEnabled) return;
    if (output.dx == 0 && output.dy == 0) {
      if (!_joystickMoving) return;
      _joystickMoving = false;
      _syncMoveFromKeys();
      return;
    }
    _joystickMoving = true;
    _controller.send(
      GameCommand(type: CommandType.move, dx: output.dx, dy: output.dy),
    );
  }

  void _updateInputContext() {
    final sim = _controller.sim;
    final enabled = _joystickEnabled;
    final context = (sim.phase, sim.overworldRegionId, enabled);
    if (_inputContext == context) return;
    _inputContext = context;
    _inputEpoch++;
    _pressedKeys.clear();
    _joystickMoving = false;
    sim.resetControlInput(suspended: !enabled);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final active = state == AppLifecycleState.resumed;
    if (_appActive == active) return;
    _appActive = active;
    _updateInputContext();
    setState(() {});
  }

  void _setModal(_ActiveModal modal) {
    setState(() {
      _modal = modal;
      _menuOpen = false;
    });
    _updateInputContext();
  }

  void _openCharacter(int tab) {
    _characterTab = tab.clamp(0, 2);
    _setModal(_ActiveModal.character);
  }

  void _toggleMenu() {
    setState(() => _menuOpen = !_menuOpen);
    _updateInputContext();
  }

  void _closeMenu() {
    if (!_menuOpen) return;
    setState(() => _menuOpen = false);
    _updateInputContext();
  }

  void _toggleDebug() {
    setState(() => _menuOpen = false);
    setState(() => _showDebug = !_showDebug);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.assetSync?.removeListener(_onAssetSyncChanged);
    AppLocale.current.removeListener(_onStateChanged);
    _controller.removeListener(_onStateChanged);
    _worldPainter.dispose();
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _togglePause() {
    if (_controller.sim.phase != GamePhase.inDungeon) return;
    setState(() {
      _menuOpen = false;
      _controller.sim.paused = !_controller.sim.paused;
    });
    _updateInputContext();
  }

  void _syncMoveFromKeys() {
    if (_joystickMoving || !_joystickEnabled) return;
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
      if (_joystickEnabled) _pressedKeys.add(key);
      if (key == LogicalKeyboardKey.f9) {
        setState(() => _showDebug = !_showDebug);
        return KeyEventResult.handled;
      } else if (key == LogicalKeyboardKey.escape) {
        if (_modal != _ActiveModal.none) {
          _setModal(_ActiveModal.none);
        } else if (_menuOpen) {
          _closeMenu();
        } else {
          _togglePause();
        }
        return KeyEventResult.handled;
      } else if (!_joystickEnabled) {
        return KeyEventResult.ignored;
      } else if (key == LogicalKeyboardKey.space ||
          key == LogicalKeyboardKey.keyJ) {
        _controller.send(
          const GameCommand(type: CommandType.skill, skill: SkillId.slash),
        );
      } else if (key == LogicalKeyboardKey.shiftLeft ||
          key == LogicalKeyboardKey.keyK) {
        _controller.send(
          const GameCommand(type: CommandType.skill, skill: SkillId.dash),
        );
      } else if (key == LogicalKeyboardKey.keyQ ||
          key == LogicalKeyboardKey.digit1) {
        _controller.send(
          const GameCommand(type: CommandType.skill, skill: SkillId.storm),
        );
      } else if (key == LogicalKeyboardKey.keyR ||
          key == LogicalKeyboardKey.digit2) {
        _controller.send(
          const GameCommand(
            type: CommandType.skill,
            skill: SkillId.monarchBurst,
          ),
        );
      } else if (key == LogicalKeyboardKey.keyE ||
          key == LogicalKeyboardKey.keyF) {
        _controller.send(const GameCommand(type: CommandType.arise));
      } else if (key == LogicalKeyboardKey.keyH) {
        _controller.send(const GameCommand(type: CommandType.useHpPotion));
      } else if (key == LogicalKeyboardKey.keyM) {
        _controller.send(const GameCommand(type: CommandType.useMpPotion));
      } else if (key == LogicalKeyboardKey.keyC) {
        _setModal(
          _modal == _ActiveModal.character
              ? _ActiveModal.none
              : _ActiveModal.character,
        );
      } else if (key == LogicalKeyboardKey.keyG && !_controller.sim.inMappedGate) {
        _setModal(
          _modal == _ActiveModal.gates ? _ActiveModal.none : _ActiveModal.gates,
        );
      } else if (key == LogicalKeyboardKey.keyB) {
        _setModal(
          _modal == _ActiveModal.shop ? _ActiveModal.none : _ActiveModal.shop,
        );
      }
      _syncMoveFromKeys();
    } else if (event is KeyUpEvent && _pressedKeys.remove(key)) {
      _syncMoveFromKeys();
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    if (_controller.isSaveBlocked) {
      return CorruptSaveRecoveryScreen(controller: _controller);
    }
    final sim = _controller.sim;
    final phase = sim.phase;
    final inputEpoch = _inputEpoch;
    final inHub = phase == GamePhase.hub;
    final modalNone = _modal == _ActiveModal.none;
    final region = sim.usesSceneMap && modalNone && !_menuOpen
        ? sim.sceneMap
        : null;
    final boss = sim.activeBoss;
    final safePadding = MediaQuery.paddingOf(context);

    final gameContent = LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        _controller.updateViewport(
          size.width,
          size.height,
          DungeonPainter.baseScaleForViewport(size.width, size.height),
        );
        final layout = HudLayout.resolve(
          size: size,
          safePadding: safePadding,
          config: EngineConfig.active,
        );
        final metrics = layout.metrics;
        final storyActive =
            sim.activeStoryTitle != null && sim.activeStoryBody != null;
        final hudControlsVisible = _appActive && modalNone && !_menuOpen && !storyActive;
        final heroIsDungeon =
            phase == GamePhase.inDungeon && !sim.paused;
        final showRegionPill = hudControlsVisible &&
            (inHub ? region != null : true);
        final showHubRadial = inHub && hudControlsVisible;
        final showDungeonRadial = heroIsDungeon && hudControlsVisible;
        final showQuestPill = hudControlsVisible && !sim.paused;
        final showStoryBanner = inHub && hudControlsVisible;
        final storyText = sim.economy.totalGatesCleared == 0
            ? AppLocale.t('story_prologue')
            : (sim.economy.totalGatesCleared < 3
                ? AppLocale.t('story_act1')
                : (sim.economy.redGatesCleared == 0
                    ? AppLocale.t('story_act2')
                    : AppLocale.t('story_season')));

        return Stack(
          fit: StackFit.expand,
          children: [
            // 2.5D Game World Canvas (cached inside its own RepaintBoundary).
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(painter: _worldPainter),
              ),
            ),

            // World-space floating nameplate (kept in combat areas & outside Main City).
            if (!inHub || sim.overworldRegionId != cityMapId)
              Positioned.fill(
                child: IgnorePointer(
                  child: HudWorldNameplate(
                    controller: _controller,
                    size: size,
                  ),
                ),
              ),

            // Top-left: portrait + status panel (Language/Debug/Pause moved to Settings).
            Positioned.fromRect(
              rect: layout.portraitRect,
              child: HudPortrait(controller: _controller, layout: layout),
            ),
            Positioned.fromRect(
              rect: layout.statusPanelRect,
              child: HudStatusPanel(controller: _controller, layout: layout),
            ),

            // Top-center region pill.
            if (showRegionPill)
              Positioned.fromRect(
                rect: layout.regionPillRect,
                child: HudRegionPill(
                  controller: _controller,
                  layout: layout,
                  regionLabel: region == null
                      ? null
                      : AppLocale.t(region.nameKey),
                ),
              ),

            // Top-right: circular functional minimap + settings/menu + currency.
            Positioned.fromRect(
              rect: layout.minimapRect,
              child: HudMinimapZone(
                controller: _controller,
                layout: layout,
                onOpenMap: region == null
                    ? null
                    : () => _setModal(_ActiveModal.map),
              ),
            ),
            Positioned.fromRect(
              rect: layout.currencyStripRect,
              child: HudCurrencyStrip(controller: _controller, layout: layout),
            ),
            Positioned.fromRect(
              rect: layout.settingsRect,
              child: HudSettingsButton(
                layout: layout,
                onOpenSettings: () => _setModal(_ActiveModal.settings),
              ),
            ),
            Positioned.fromRect(
              rect: layout.menuRect,
              child: HudMenuButton(
                layout: layout,
                menuOpen: _menuOpen,
                notification: sim.statPoints > 0 ||
                    sim.skillPoints > 0 ||
                    sim.hasClaimableQuest ||
                    sim.hasClaimableAchievement ||
                    !sim.economy.dailyClaimed,
                onToggleMenu: _toggleMenu,
              ),
            ),

            // Persistent non-interrupting save status / recovery indicator.
            Positioned(
              top: layout.saveStatusRect.top,
              left: 0,
              right: 0,
              child: Center(
                child: SaveStatusIndicator(controller: _controller),
              ),
            ),

            // Boss HP bar (compact strip under the region pill).
            if (sim.canUseCombatActions &&
                boss != null &&
                hudControlsVisible)
              Positioned.fromRect(
                rect: layout.bossBarRect,
                child: IgnorePointer(
                  child: Container(
                    key: const Key('hud_boss_bar'),
                    padding: EdgeInsets.symmetric(
                      horizontal: mathMax(6.0, layout.bossBarRect.height * 0.24),
                      vertical: mathMax(1.0, layout.bossBarRect.height * 0.06),
                    ),
                    decoration: BoxDecoration(
                      color: SgTokens.midnight,
                      borderRadius:
                          BorderRadius.circular(layout.bossBarRect.height * 0.34),
                      border: Border.all(
                        color: SgTokens.bloodRed.withValues(alpha: 0.72),
                        width: 1.0,
                      ),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.center,
                      child: SizedBox(
                        width: mathMax(120.0, layout.bossBarRect.width - 16.0),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Flexible(
                                  child: Text(
                                    AppLocale.t(inHub ? 'camp_captain' : 'boss_${boss.rank.name}'),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: SgTokens.parchment,
                                      fontWeight: FontWeight.w800,
                                      fontSize: metrics.sp(9.2),
                                      height: 1.0,
                                    ),
                                  ),
                                ),
                                SizedBox(width: metrics.gap * 0.5),
                                Text(
                                  '${boss.hp.ceil()}/${boss.maxHp.ceil()}',
                                  maxLines: 1,
                                  style: TextStyle(
                                    color: const Color(0xFFFCA5A5),
                                    fontWeight: FontWeight.w800,
                                    fontSize: metrics.sp(8.6),
                                    height: 1.0,
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(height: mathMax(1.2, layout.bossBarRect.height * 0.06)),
                            HudStatBar(
                              ratio: boss.maxHp <= 0
                                  ? 0.0
                                  : (boss.hp / boss.maxHp).clamp(0.0, 1.0),
                              fillColor: SgTokens.bloodRed,
                              backColor: SgTokens.hpBack,
                              height: mathMax(3.0, layout.bossBarRect.height * 0.20),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),

            // System Banner Toast (compact, fading, click-through pill).
            if (sim.statusBannerTimer > 0 &&
                hudControlsVisible &&
                boss == null &&
                sim.activeStoryTitle == null)
              Positioned.fromRect(
                rect: layout.statusBannerRect,
                child: IgnorePointer(
                  child: Center(
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 200),
                      opacity: sim.statusBannerTimer.clamp(0.0, 1.0),
                      child: Container(
                        key: const Key('hud_status_banner'),
                        padding: EdgeInsets.symmetric(
                          horizontal: metrics.gap * 1.8,
                        ),
                        decoration: BoxDecoration(
                          color: SgTokens.midnight,
                          borderRadius: BorderRadius.circular(
                            layout.statusBannerRect.height / 2,
                          ),
                          border: Border.all(
                            color: SgTokens.spectralCyan.withValues(alpha: 0.45),
                          ),
                        ),
                        child: Center(
                          child: Text(
                            sim.statusBanner,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: SgTokens.parchment,
                              fontSize: metrics.sp(10.0),
                              fontWeight: FontWeight.w700,
                              height: 1.1,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),

            // Combo counter (tucked under the currency strip).
            if (sim.canUseCombatActions &&
                sim.comboCount >= 2 &&
                hudControlsVisible)
              Positioned.fromRect(
                rect: layout.comboRect,
                child: IgnorePointer(
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '${sim.comboCount} ${AppLocale.t('hit')}',
                        key: const Key('hud_combo'),
                        maxLines: 1,
                        style: TextStyle(
                          color: SgTokens.emberGold,
                          fontSize: metrics.sp(20),
                          fontWeight: FontWeight.w900,
                          fontStyle: FontStyle.italic,
                          shadows: const [
                            Shadow(color: Colors.black, blurRadius: 6),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),

            // Hub Story Banner above the quest pill.
            if (showStoryBanner && layout.hubStoryRect.width > 0)
              Positioned.fromRect(
                rect: layout.hubStoryRect,
                child: IgnorePointer(
                  child: Container(
                    key: const Key('hud_hub_story'),
                    padding: EdgeInsets.symmetric(
                      horizontal: metrics.gap * 1.6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0x990B1222),
                      borderRadius: BorderRadius.circular(
                        layout.hubStoryRect.height / 2,
                      ),
                      border: Border.all(
                        color: SgTokens.arcaneViolet.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Center(
                      child: Text(
                        storyText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: const Color(0xFFE9D5FF),
                          fontSize: metrics.sp(9.6),
                          fontWeight: FontWeight.w600,
                          height: 1.1,
                        ),
                      ),
                    ),
                  ),
                ),
              ),

            // Bottom-center compact quest pill bound to active objective.
            if (showQuestPill)
              Positioned.fromRect(
                rect: layout.questPillTouchRect,
                child: HudQuestPill(
                  controller: _controller,
                  layout: layout,
                  onOpenQuests: () => _setModal(_ActiveModal.quests),
                ),
              ),

            // Key the Stack children so transient banners cannot displace live touches.
            if (_joystickEnabled)
              Positioned.fromRect(
                key: const ValueKey('hud_joystick_slot'),
                rect: layout.joystickRect,
                child: SgJoystick(
                  key: ValueKey(inputEpoch),
                  radius: metrics.joystickRadius,
                  deadZone: metrics.joystickDeadZone,
                  accent: inHub
                      ? SgTokens.spectralCyan
                      : Color(sim.currentRank.colorHex),
                  onChanged: (output) => _onJoystickChanged(inputEpoch, output),
                ),
              ),

            // Bottom-right radial action cluster (fixed corner, not mirrored).
            if (showHubRadial || showDungeonRadial)
              Positioned.fill(
                key: const ValueKey('hud_radial_slot'),
                child: HudRadialCluster(
                  key: ValueKey(inputEpoch),
                  controller: _controller,
                  layout: layout,
                  onOpenGates: () => _setModal(_ActiveModal.entrance),
                  onOpenCharacter: _openCharacter,
                  onOpenForge: () => _setModal(_ActiveModal.forge),
                  onOpenShop: () => _setModal(_ActiveModal.shop),
                  onOpenQuests: () => _setModal(_ActiveModal.quests),
                  onTravel: (doorId) {
                    _controller.send(
                      GameCommand(type: CommandType.travelDoor, doorId: doorId),
                    );
                  },
                ),
              ),

            // Lightweight quick menu over the HUD.
            if (_menuOpen)
              Positioned.fill(
                child: HudQuickMenu(
                  layout: layout,
                  onClose: _closeMenu,
                  onOpenGates: sim.inMappedGate ? null : () => _setModal(_ActiveModal.gates),
                  onOpenCharacter: () => _openCharacter(0),
                  onOpenForge: () => _setModal(_ActiveModal.forge),
                  onOpenQuests: () => _setModal(_ActiveModal.quests),
                  onOpenShop: () => _setModal(_ActiveModal.shop),
                  characterNotice: sim.statPoints > 0 || sim.skillPoints > 0,
                  questsNotice:
                      sim.hasClaimableQuest || sim.hasClaimableAchievement,
                  shopNotice: !sim.economy.dailyClaimed,
                  onReturnCity:
                      sim.phase == GamePhase.hub &&
                              sim.overworldRegionId != cityMapId
                          ? () {
                              sim.resetOverworldPositionToCity();
                              _updateInputContext();
                              _controller.frameTick.value++;
                            }
                          : null,
                ),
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
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                            ),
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
                              child: Text(
                                AppLocale.t('resume'),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton(
                              onPressed: () {
                                sim.paused = false;
                                _controller.send(
                                  const GameCommand(
                                    type: CommandType.returnHub,
                                  ),
                                );
                              },
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.white,
                              ),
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
            if ((sim.phase == GamePhase.victory ||
                    sim.phase == GamePhase.defeat) &&
                modalNone)
              _ResultOverlay(
                controller: _controller,
                onSelectGate: () => _setModal(_ActiveModal.gates),
              ),

            // Story System Dialog Card (Prologue / Boss / First Clear)
            if (sim.activeStoryTitle != null &&
                sim.activeStoryBody != null &&
                modalNone)
              StoryDialogCard(
                title: sim.activeStoryTitle!,
                body: sim.activeStoryBody!,
                onDismiss: () {
                  sim.dismissStory();
                  _updateInputContext();
                  setState(() {});
                },
              ),

            // Active System Modals
            if (_modal != _ActiveModal.none)
              Positioned.fill(
                child: Container(
                  color: Colors.black54,
                  child: switch (_modal) {
                    _ActiveModal.gates || _ActiveModal.entrance => GateSelectPanel(
                        entranceOnly: _modal == _ActiveModal.entrance,
                        controller: _controller,
                        onClose: () => _setModal(_ActiveModal.none),
                      ),
                    _ActiveModal.character => CharacterPanel(
                        controller: _controller,
                        initialTab: _characterTab,
                        onClose: () => _setModal(_ActiveModal.none),
                      ),
                    _ActiveModal.forge => ForgePanel(
                        controller: _controller,
                        onClose: () => _setModal(_ActiveModal.none),
                      ),
                    _ActiveModal.quests => QuestPanel(
                        controller: _controller,
                        onClose: () => _setModal(_ActiveModal.none),
                      ),
                    _ActiveModal.shop => ShopPanel(
                        controller: _controller,
                        onClose: () => _setModal(_ActiveModal.none),
                      ),
                    _ActiveModal.settings => SettingsPanel(
                        controller: _controller,
                        onClose: () => _setModal(_ActiveModal.none),
                        onToggleDebug: () {
                          _setModal(_ActiveModal.none);
                          _toggleDebug();
                        },
                        onTogglePause: () {
                          _setModal(_ActiveModal.none);
                          _togglePause();
                        },
                      ),
                    _ActiveModal.map => Center(
                        child: HudMapPanel(
                          controller: _controller,
                          diameter: (size.height * 0.53).clamp(100.0, 420.0),
                          onClose: () => _setModal(_ActiveModal.none),
                        ),
                      ),
                    _ActiveModal.none => const SizedBox.shrink(),
                  },
                ),
              ),

            // In-game Debug Overlay (touch icon or F9)
            if (_showDebug)
              DebugOverlay(
                controller: _controller,
                mobileFrameMode: _mobileFrameMode,
                onToggleMobileFrame: () =>
                    setState(() => _mobileFrameMode = !_mobileFrameMode),
                onClose: () => setState(() => _showDebug = false),
              ),
          ],
        );
      },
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
                        border: Border.all(
                          color: SystemTheme.border,
                          width: 3,
                        ),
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

double mathMax(double a, double b) => a > b ? a : b;

class _ResultOverlay extends StatelessWidget {
  const _ResultOverlay({required this.controller, required this.onSelectGate});
  final GameController controller;
  final VoidCallback onSelectGate;

  @override
  Widget build(BuildContext context) {
    final sim = controller.sim;
    final won = sim.phase == GamePhase.victory;
    final accent = won ? SgTokens.success : SgTokens.bloodRed;

    return Positioned.fill(
      child: Material(
        color: const Color(0xCC020617),
        child: SafeArea(
          child: Center(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 500),
              margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    accent.withValues(alpha: 0.14),
                    const Color(0xF50A1020),
                    const Color(0xF5060912),
                  ],
                ),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: accent.withValues(alpha: 0.8),
                  width: 1.6,
                ),
                boxShadow: [
                  BoxShadow(
                    color: accent.withValues(alpha: 0.28),
                    blurRadius: 28,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: accent.withValues(alpha: 0.6)),
                    ),
                    child: Text(
                      sim.inTowerMode
                          ? '${AppLocale.t('tower_title')} • ${sim.displayedTowerFloor}'
                          : AppLocale.t('rank_${sim.currentRank.name}'),
                      style: TextStyle(
                        color: accent,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    won ? AppLocale.t('gate_cleared') : AppLocale.t('gate_failed'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: accent,
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      shadows: [
                        Shadow(color: accent.withValues(alpha: 0.55), blurRadius: 14),
                      ],
                    ),
                  ),
                  if (won && sim.lastRunLoot.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Container(
                      height: 1,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Colors.transparent,
                            accent.withValues(alpha: 0.55),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      AppLocale.t('loot_acquired'),
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final item in sim.lastRunLoot)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Color(item.rarity.colorHex)
                                  .withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: Color(item.rarity.colorHex)
                                    .withValues(alpha: 0.78),
                              ),
                            ),
                            child: Text(
                              item.displayName,
                              style: TextStyle(
                                color: Color(item.rarity.colorHex),
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 16),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      SizedBox(
                        height: 40,
                        child: OutlinedButton(
                          onPressed: () => controller.send(
                            const GameCommand(type: CommandType.returnHub),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: const BorderSide(color: Colors.white30),
                          ),
                          child: Text(AppLocale.t('hub')),
                        ),
                      ),
                      if (sim.inTowerMode && won)
                        SizedBox(
                          height: 40,
                          child: ElevatedButton(
                            onPressed: () => controller.send(
                              const GameCommand(type: CommandType.enterTowerFloor),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: SgTokens.arcaneViolet,
                              foregroundColor: Colors.white,
                            ),
                            child: Text(
                              AppLocale.t('next_floor', {
                                'f': '${sim.currentTowerFloor}',
                              }),
                              style: const TextStyle(fontWeight: FontWeight.w900),
                            ),
                          ),
                        )
                      else if (!won)
                        SizedBox(
                          height: 40,
                          child: ElevatedButton(
                            onPressed: () => controller.send(
                              sim.inTowerMode
                                  ? const GameCommand(
                                      type: CommandType.enterTowerFloor,
                                    )
                                  : GameCommand(
                                      type: CommandType.enterGate,
                                      gateRank: sim.currentRank,
                                    ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: SgTokens.bloodRed,
                              foregroundColor: Colors.white,
                            ),
                            child: Text(
                              AppLocale.t('retry'),
                              style: const TextStyle(fontWeight: FontWeight.w900),
                            ),
                          ),
                        ),
                      if (!sim.inMappedGate)
                        SizedBox(
                          height: 40,
                          child: ElevatedButton(
                            onPressed: onSelectGate,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: SgTokens.spectralCyan,
                              foregroundColor: Colors.black,
                            ),
                            child: Text(
                              AppLocale.t('next_gate'),
                              style: const TextStyle(fontWeight: FontWeight.w900),
                            ),
                          ),
                        ),
                    ],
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

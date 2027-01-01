import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

import '../core/i18n/app_locale.dart';
import '../core/models/entity.dart';
import '../core/models/enums.dart';
import '../core/models/quest.dart';
import '../core/models/solid_zone.dart';
import '../core/models/world_object.dart';
import '../core/systems/simulation.dart';
import 'game_controller.dart';
import 'iso_projection.dart';
import 'overworld_renderer.dart';
import 'procedural_rig.dart';
import 'world_art_assets.dart';

class DungeonPainter extends CustomPainter {
  DungeonPainter(this.sim, {
    required this.readCamera,
    required this.repaintListenable,
  })
      : super(repaint: repaintListenable);

  final GameSimulation sim;
  final CameraSnapshot Function() readCamera;
  final Listenable repaintListenable;
  final _overworld = OverworldRenderer();
  final _drawables = <WorldDrawable>[];
  final _combatLabels = <(AppLanguage, String), TextPainter>{};

  static double baseScaleForViewport(double width, double height) =>
      min(width / 23.0, height / 15.0).clamp(24.0, 56.0);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final center = Offset(size.width * 0.5, size.height * 0.54);
    final camera = readCamera();

    // Subtle camera follow + juice screen shake
    final rngShakeX = sin(sim.worldTime * 80) * sim.shakeIntensity;
    final rngShakeY = cos(sim.worldTime * 95) * sim.shakeIntensity;
    final proj = IsoProjection(
      center: Offset(center.dx + rngShakeX, center.dy + rngShakeY),
      scale: camera.baseScale * camera.zoom,
      cameraX: camera.x,
      cameraY: camera.y,
    );

    final useMap = sim.usesSceneMap;
    final drawables = _drawables;
    if (useMap) {
      canvas.save();
      canvas.clipRect(Offset.zero & size);
      final regionId = sim.sceneMap.id;
      _overworld.paintGround(canvas, size, proj, regionId,
          map: sim.sceneMap, doors: sim.visibleTravelDoors);
      if (sim.inMappedGate) _drawRoute(canvas, size, proj);
      if (sim.inTowerMode) {
        _drawHazards(canvas, proj);
        _drawResourceNodes(canvas, proj);
      }
      for (final entry in sim.visibleEntrances) {
        final prop = WorldObject(
          id: entry.gate.id, regionId: regionId, kind: WorldObjectKind.gateArch,
          x: entry.point.x, y: entry.point.y, radius: 1.4, height: 3.2,
          scale: 1, variant: 'hub_portal', authored: true,
        );
        drawables.add(WorldDrawable(prop.y, () {
          _drawHubGatePortal(canvas, proj, prop);
          final label = _combatLabel('rank_${entry.gate.rank.name}', rank: entry.gate.rank);
          final anchor = proj.project(prop.x, prop.y, 3.6);
          label.paint(canvas, anchor - Offset(label.width / 2, label.height));
        }, id: prop.id, priority: 2));
      }
      for (final entry in sim.visibleNpcs) {
        final point = entry.point;
        final slot = entry.npc.prefab.assetSlot;
        drawables.add(WorldDrawable(point.y, () {
          final anchor = proj.project(point.x, point.y, 0);
          if (sim.gateDefinitions.any((g) => g.guide?.enabled == true &&
              g.guide?.npcId == entry.npc.prefab.id)) {
            final label = _combatLabel('gate_guide');
            label.paint(canvas, anchor - Offset(label.width / 2, 2.6 * proj.scale + label.height));
          }
          if (slot != null && WorldArtAssets.drawAnchoredMatch(
            canvas, [slot], anchor, baseHeight: 2.4 * proj.scale,
            time: sim.worldTime, state: 'idle',
          )) {
            return;
          }
          canvas.drawCircle(anchor, 9, Paint()..color = const Color(0xFF3FD9FF));
          canvas.drawCircle(anchor, 6, Paint()..color = const Color(0xFF182442));
        }, id: entry.npc.prefab.id, priority: 2));
      }
      final paintedCity = sim.sceneMap.terrain == 'city' &&
          (WorldArtAssets.resolve('world.$regionId.bg') != null ||
              WorldArtAssets.cityMainBg != null);
      for (final prop in _overworld.visibleProps(
        size, proj, regionId, objects: sim.sceneObjects, map: sim.sceneMap,
      )) {
        if (prop.kind == WorldObjectKind.gateArch && !sim.isGateVisible(prop.id)) continue;
        final isPortal = prop.variant == 'hub_portal';
        // Painted city templates are hidden only when no prop image covers them;
        // an attached prop image draws exactly like the Builder.
        if (paintedCity && !prop.authored && !isPortal &&
            !OverworldRenderer.propSlotCandidates(prop)
                .any((slotId) => WorldArtAssets.resolve(slotId) != null)) {
          continue;
        }
        drawables.add(WorldDrawable(
          prop.y,
          isPortal
              ? () => _drawHubGatePortal(canvas, proj, prop)
              : () => _overworld.paintProp(canvas, proj, prop, time: sim.worldTime),
          id: prop.id,
        ));
      }
    } else {
      _drawBackground(canvas, size, sim.currentRank);
      _drawFloor(canvas, proj);
      _drawHazards(canvas, proj);
      _drawResourceNodes(canvas, proj);
      _drawAfterImages(canvas, proj);
      for (final p in sim.layout.pillars) {
        drawables.add(WorldDrawable(
          p.y,
          () => _drawPillar(canvas, proj, p.x, p.y, p.radius, p.height),
        ));
      }
    }

    _drawTelegraphs(canvas, proj);
    _drawCorpses(canvas, proj);
    final bell = sim.campAlarm;
    if (bell != null) {
      final p = proj.project(bell.x, bell.y);
      canvas.drawOval(Rect.fromCenter(center: p, width: 3.5 * proj.scale, height: 1.75 * proj.scale),
          Paint()..color = const Color(0xFFFFCB66)..style = PaintingStyle.stroke..strokeWidth = 2);
      final label = _combatLabel('camp_bell');
      label.paint(canvas, p - Offset(label.width / 2, label.height / 2));
    }
    for (final s in sim.deployedShadows) {
      drawables.add(WorldDrawable(
        s.y,
        () => _drawWithOcclusion(
          canvas, s.x, s.y, const Color(0xFFA78BFA),
          () => ProceduralRig.drawShadowUnit(canvas, proj, s, sim.worldTime),
        ),
        id: s.id,
        priority: 1,
      ));
    }

    for (final e in sim.enemies) {
      drawables.add(WorldDrawable(
        e.y,
        () => _drawWithOcclusion(
          canvas, e.x, e.y, const Color(0xFFF43F5E),
          () => ProceduralRig.drawEnemy(canvas, proj, e, sim.worldTime),
        ),
        id: e.id, priority: 1,
      ));
    }

    for (final peer in sim.remoteHunters.values) {
      drawables.add(WorldDrawable(
        peer.y,
        () => ProceduralRig.drawHunter(
          canvas,
          proj,
          x: peer.x,
          y: peer.y,
          facingX: peer.facingX,
          facingY: peer.facingY,
          animPhase: peer.animPhase,
          squash: 1.0,
          flash: 0,
          aura: AuraSkin.violetMonarch,
          weaponRarity: ItemRarity.rare,
          hunterClass: HunterClass.assassin,
          time: sim.worldTime,
          alpha: 0.88,
        ),
        id: peer.id,
        priority: 2,
      ));
    }

    final moving = sim.playerVx.abs() > 0.05 || sim.playerVy.abs() > 0.05;
    // Auto-aim can turn independently of movement during combat.
    final followMovement = moving && sim.playerActionState == null;
    final weaponRarity =
        sim.equipped[EquipmentSlot.weapon]?.rarity ?? ItemRarity.common;
    final armorRarity = sim.equipped[EquipmentSlot.armor]?.rarity;
    final variantSlots = <String>[
      if (armorRarity != null)
        'char.hunter.${sim.hunterClass.name}.armor_${armorRarity.name}',
      'char.hunter.${sim.hunterClass.name}.weapon_${weaponRarity.name}',
      if (armorRarity != null)
        'char.hunter.novice.armor_${armorRarity.name}',
      'char.hunter.novice.weapon_${weaponRarity.name}',
    ];
    drawables.add(WorldDrawable(
      sim.playerY,
      () => _drawWithOcclusion(
        canvas, sim.playerX, sim.playerY, const Color(0xFF38BDF8),
        () => ProceduralRig.drawHunter(
          canvas,
          proj,
          x: sim.playerX,
          y: sim.playerY,
          facingX: followMovement ? sim.playerVx : sim.facingX,
          facingY: followMovement ? sim.playerVy : sim.facingY,
          animPhase: sim.playerAnimPhase,
          squash: sim.playerSquash,
          flash: sim.playerFlash,
          aura: sim.economy.equippedAura,
          weaponRarity: weaponRarity,
          hunterClass: sim.hunterClass,
          time: sim.worldTime,
          isMoving: moving,
          actionState: sim.playerActionState,
          actionElapsed: sim.playerActionElapsed,
          variantSlots: variantSlots,
        ),
      ),
      priority: 3,
    ));

    drawables.sort(
      useMap ? WorldDrawable.compareDepth : (a, b) => a.sortY.compareTo(b.sortY),
    );
    for (final d in drawables) {
      d.draw();
    }
    drawables.clear();

    for (final effect in sim.combatEffects) {
      if (WorldArtAssets.resolve(effect.slot) == null) continue;
      WorldArtAssets.drawAnchoredMatch(
        canvas,
        [effect.slot],
        proj.project(effect.x, effect.y, 0.5),
        baseHeight: effect.size * proj.scale,
        time: effect.elapsed,
        opacity: 1.0 - effect.elapsed / 0.4,
      );
    }

    if (sim.canUseCombatActions) {
      if (useMap) _drawAfterImages(canvas, proj);
      _drawSlashArcs(canvas, proj);
      _drawProjectiles(canvas, proj);
      _drawParticles(canvas, proj);
      _drawFloatingTexts(canvas, proj);
    }
    if (sim.showDebugHitboxes) {
      _drawDebugHitboxes(canvas, proj);
    }
    _drawVignette(canvas, size, sim.currentRank);
    if (useMap) {
      _overworld.paintAtmosphere(
        canvas,
        size,
        sim.worldTime,
        weather: sim.sceneMap.weather,
        density: sim.sceneMap.weatherDensity,
      );
      canvas.restore();
    } else {
      final biomeWeather = switch (sim.currentRank) {
        GateRank.b => 'snow',
        GateRank.a => 'embers',
        GateRank.c || GateRank.d => 'spores',
        GateRank.red => 'crimson_ash',
        _ => 'mana_motes',
      };
      _overworld.paintAtmosphere(
        canvas,
        size,
        sim.worldTime,
        weather: biomeWeather,
        density: 0.55,
      );
    }
  }

  void _drawBackground(Canvas canvas, Size size, GateRank rank) {
    final (topGlow, midBg, deepBg, particleColor, fallDown) = switch (rank) {
      GateRank.e => (const Color(0xFF334155), const Color(0xFF1A2232), const Color(0xFF0B101B), const Color(0xFF94A3B8), false),
      GateRank.d => (const Color(0xFF14532D), const Color(0xFF10241A), const Color(0xFF06120C), const Color(0xFF86EFAC), false),
      GateRank.c => (const Color(0xFF1E3A8A), const Color(0xFF102138), const Color(0xFF07111F), const Color(0xFF60A5FA), false),
      GateRank.b => (const Color(0xFF0E7490), const Color(0xFF122C3B), const Color(0xFF081822), const Color(0xFFE0F2FE), true),
      GateRank.a => (const Color(0xFF7C2D12), const Color(0xFF2B1218), const Color(0xFF12070A), const Color(0xFFFB923C), false),
      GateRank.s => (const Color(0xFF581C87), const Color(0xFF1E1233), const Color(0xFF0B0616), const Color(0xFFC084FC), false),
      GateRank.red => (const Color(0xFF7F1D1D), const Color(0xFF2B0B14), const Color(0xFF120307), const Color(0xFFF87171), false),
    };
    final rect = Offset.zero & size;
    final bg = Paint()
      ..shader = RadialGradient(
        center: const Alignment(0, -0.08),
        radius: 1.05,
        colors: [
          topGlow.withValues(alpha: 0.42),
          midBg,
          deepBg,
        ],
      ).createShader(rect);
    canvas.drawRect(rect, bg);

    // Biome weather particles (falling snow in B-Rank, rising embers elsewhere)
    final pPaint = Paint();
    for (var i = 0; i < 22; i++) {
      final t = (sim.worldTime * (fallDown ? 0.14 : 0.09) + i * 0.137) % 1.0;
      final drift = sin(sim.worldTime * 1.4 + i) * 14.0;
      final ex = ((i * 83.7) % size.width) + drift;
      final ey = fallDown ? size.height * t : size.height * (1.0 - t);
      pPaint.color = particleColor.withValues(alpha: (fallDown ? 0.65 : (1 - t) * 0.45));
      canvas.drawCircle(Offset(ex, ey), fallDown ? 2.4 : (1.7 + (i % 2)), pPaint);
    }
  }

  void _drawFloor(Canvas canvas, IsoProjection proj) {
    final hw = sim.layout.halfWidth;
    final hh = sim.layout.halfHeight;
    final accent = Color(sim.currentRank.colorHex);
    final (floorTop, floorBottom, slabColor) = switch (sim.currentRank) {
      GateRank.e => (const Color(0xFF334155), const Color(0xFF1E293B), const Color(0xFF0F172A)),
      GateRank.d => (const Color(0xFF1E3A2F), const Color(0xFF13261F), const Color(0xFF0A1611)),
      GateRank.c => (const Color(0xFF1E344D), const Color(0xFF122336), const Color(0xFF091420)),
      GateRank.b => (const Color(0xFF2B4B62), const Color(0xFF1B3447), const Color(0xFF0E202E)),
      GateRank.a => (const Color(0xFF3F2329), const Color(0xFF281318), const Color(0xFF14090C)),
      GateRank.s => (const Color(0xFF2E2146), const Color(0xFF1D132E), const Color(0xFF0D0717)),
      GateRank.red => (const Color(0xFF451A1E), const Color(0xFF2A0E12), const Color(0xFF140608)),
    };

    final tl = proj.project(-hw, -hh);
    final tr = proj.project(hw, -hh);
    final br = proj.project(hw, hh);
    final bl = proj.project(-hw, hh);

    final floorPath = Path()
      ..moveTo(tl.dx, tl.dy)
      ..lineTo(tr.dx, tr.dy)
      ..lineTo(br.dx, br.dy)
      ..lineTo(bl.dx, bl.dy)
      ..close();

    // Extruded abyss edge under the floating dungeon platform
    final slabPath = Path()
      ..moveTo(bl.dx, bl.dy)
      ..lineTo(br.dx, br.dy)
      ..lineTo(br.dx, br.dy + 26)
      ..lineTo(bl.dx, bl.dy + 26)
      ..close();
    canvas.drawPath(slabPath, Paint()..color = slabColor);

    canvas.drawPath(
      floorPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [floorTop, floorBottom],
        ).createShader(Rect.fromPoints(tl, br)),
    );

    // Subtle procedural tile grid tinted by biome accent
    final gridPaint = Paint()
      ..color = accent.withValues(alpha: 0.20)
      ..strokeWidth = 1.0;
    for (var gx = -hw.floor() + 1; gx < hw.ceil(); gx += 2) {
      final a = proj.project(gx.toDouble(), -hh);
      final b = proj.project(gx.toDouble(), hh);
      canvas.drawLine(a, b, gridPaint);
    }
    for (var gy = -hh.floor() + 1; gy < hh.ceil(); gy += 2) {
      final a = proj.project(-hw, gy.toDouble());
      final b = proj.project(hw, gy.toDouble());
      canvas.drawLine(a, b, gridPaint);
    }

    // Central Gate Rune Circle
    final c = proj.project(0, 0);
    final pulse = 1.0 + sin(sim.worldTime * 2.0) * 0.03;
    canvas.drawOval(
      Rect.fromCenter(
        center: c,
        width: proj.scale * 5.2 * pulse,
        height: proj.scale * 5.2 * IsoProjection.ySquash * pulse,
      ),
      Paint()
        ..color = accent.withValues(alpha: 0.25)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    // Arena glowing border
    canvas.drawPath(
      floorPath,
      Paint()
        ..color = accent.withValues(alpha: 0.65)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4,
    );
  }

  void _drawPillar(
    Canvas canvas,
    IsoProjection proj,
    double x,
    double y,
    double radius,
    double height,
  ) {
    final base = proj.project(x, y, 0);
    final top = proj.project(x, y, height);
    final w = radius * proj.scale * 2.0;
    final h = radius * proj.scale * IsoProjection.ySquash * 1.4;
    final accent = Color(sim.currentRank.colorHex);

    // Shadow
    canvas.drawOval(
      Rect.fromCenter(center: base + const Offset(0, 5), width: w * 1.25, height: h * 1.25),
      Paint()..color = const Color(0x88000000),
    );

    // Pillar shaft
    final shaft = Rect.fromLTRB(base.dx - w / 2, top.dy, base.dx + w / 2, base.dy);
    canvas.drawRect(
      shaft,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF1E293B), Color(0xFF0F172A)],
        ).createShader(shaft),
    );

    // Glowing rune stripe
    canvas.drawLine(
      Offset(base.dx, top.dy + 8),
      Offset(base.dx, base.dy - 6),
      Paint()
        ..color = accent.withValues(alpha: 0.45)
        ..strokeWidth = 2.2,
    );

    // Top cap
    canvas.drawOval(
      Rect.fromCenter(center: top, width: w, height: h),
      Paint()..color = const Color(0xFF334155),
    );
    canvas.drawOval(
      Rect.fromCenter(center: top, width: w, height: h),
      Paint()
        ..color = accent.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
  }

  /// Renders an actor normally outside occlusion zones, or as a glowing
  /// silhouette outline (hiding its filled body) when inside a ZoneRole.occlusion mask.
  void _drawWithOcclusion(
    Canvas canvas,
    double worldX,
    double worldY,
    Color outlineColor,
    VoidCallback draw,
  ) {
    if (!sim.usesSceneMap || !sim.sceneMap.isOccludedAt(worldX, worldY)) {
      draw();
      return;
    }
    final rimPaint = Paint()
      ..colorFilter = ColorFilter.mode(
        outlineColor.withValues(alpha: 0.9),
        BlendMode.srcIn,
      );
    for (final offset in const [
      Offset(-1.5, 0),
      Offset(1.5, 0),
      Offset(0, -1.5),
      Offset(0, 1.5),
    ]) {
      canvas.save();
      canvas.translate(offset.dx, offset.dy);
      canvas.saveLayer(null, rimPaint);
      draw();
      canvas.restore();
      canvas.restore();
    }
    canvas.saveLayer(
      null,
      Paint()
        ..colorFilter = const ColorFilter.mode(
          Color(0xFF0A1020),
          BlendMode.srcIn,
        )
        ..color = const Color(0xD8FFFFFF),
    );
    draw();
    canvas.restore();
  }

  void _drawHubGatePortal(Canvas canvas, IsoProjection proj, WorldObject prop) {
    final base = proj.project(prop.x, prop.y);
    final gateImg = WorldArtAssets.resolve('prop.hub_portal');
    if (gateImg != null) {
      final gateSrc = WorldArtAssets.frameRect(
        gateImg,
        WorldArtAssets.metaFor('prop.hub_portal'),
        sim.worldTime,
        state: 'idle',
      );
      final dest = OverworldRenderer.portalImageRect(
        prop,
        proj.scale,
        gateSrc.height > 0 ? gateSrc.width / gateSrc.height : 1.0,
      );
      final w = dest.width;
      // Soft animated aura beneath the painted gate sprite
      final pulse = 1.0 + sin(sim.worldTime * 2.2) * 0.06;
      canvas.drawOval(
        Rect.fromCenter(
          center: base,
          width: w * 0.85 * pulse,
          height: w * 0.30 * pulse,
        ),
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0x5538BDF8),
              const Color(0x28A855F7),
              const Color(0x00000000),
            ],
          ).createShader(Rect.fromCenter(center: base, width: w, height: w * 0.38)),
      );
      canvas.save();
      canvas.translate(base.dx, base.dy);
      if (prop.hasOrientation) {
        canvas.transform(IsoProjection.propOrientation(prop).storage);
      }
      canvas.drawImageRect(
        gateImg,
        gateSrc,
        dest,
        Paint()..filterQuality = FilterQuality.medium,
      );
      canvas.restore();
      return;
    }

    final w = proj.scale * prop.scale * prop.radius * (4.2 / 2.5);
    final h = proj.scale * prop.scale * prop.height * (4.6 / 6);
    canvas.save();
    canvas.translate(base.dx, base.dy);
    if (prop.hasOrientation) {
      canvas.transform(IsoProjection.propOrientation(prop).storage);
    }
    final archRect = Rect.fromCenter(
      center: Offset(0, -h * 0.48),
      width: w,
      height: h,
    );

    // Outer volumetric aura
    canvas.drawOval(
      archRect.inflate(18),
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0x6638BDF8),
            const Color(0x33A855F7),
            const Color(0x00000000),
          ],
        ).createShader(archRect.inflate(22)),
    );

    // Deep dimensional core
    canvas.drawOval(
      archRect,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFF38BDF8).withValues(alpha: 0.45),
            const Color(0xFF581C87).withValues(alpha: 0.65),
            const Color(0xFF090418),
          ],
        ).createShader(archRect),
    );

    // Rotating glowing rune arcs
    for (var i = 0; i < 3; i++) {
      final rot = sim.worldTime * (i.isEven ? 1.0 : -0.75) + i * 1.3;
      canvas.drawArc(
        archRect.deflate(i * 10.0),
        rot,
        pi * 1.2,
        false,
        Paint()
          ..color = (i == 1 ? const Color(0xFFA855F7) : const Color(0xFF38BDF8))
              .withValues(alpha: 0.72)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.8 - i * 0.5,
      );
    }

    canvas.restore();
    // Ground reflection ring
    canvas.drawOval(
      Rect.fromCenter(center: base, width: w * 1.25, height: proj.scale * 1.0),
      Paint()
        ..color = const Color(0x5538BDF8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );
  }

  void _drawHazards(Canvas canvas, IsoProjection proj) {
    for (final h in sim.hazards) {
      final c = proj.project(h.x, h.y);
      final pulse = 0.92 + sin(sim.worldTime * 3.8 + h.phaseOffset) * 0.08;
      final w = h.radius * proj.scale * 2.0 * pulse;
      final ht = w * IsoProjection.ySquash;
      final color = switch (h.kind) {
        HazardKind.web => const Color(0xFF94A3B8),
        HazardKind.frost => const Color(0xFF38BDF8),
        HazardKind.abyssFire => const Color(0xFFEF4444),
      };
      canvas.drawOval(
        Rect.fromCenter(center: c, width: w, height: ht),
        Paint()..color = color.withValues(alpha: h.kind == HazardKind.web ? 0.22 : 0.26),
      );
      canvas.drawOval(
        Rect.fromCenter(center: c, width: w, height: ht),
        Paint()
          ..color = color.withValues(alpha: 0.72)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8,
      );
      if (h.kind == HazardKind.web) {
        // Crossed web strands
        final strand = Paint()
          ..color = const Color(0xFFE2E8F0).withValues(alpha: 0.45)
          ..strokeWidth = 1.1;
        canvas.drawLine(c - Offset(w * 0.4, 0), c + Offset(w * 0.4, 0), strand);
        canvas.drawLine(c - Offset(0, ht * 0.4), c + Offset(0, ht * 0.4), strand);
      }
    }
  }

  void _drawResourceNodes(Canvas canvas, IsoProjection proj) {
    for (final n in sim.resourceNodes) {
      if (n.collected) continue;
      final c = proj.project(n.x, n.y);
      final bob = sin(sim.worldTime * 4.2 + n.x) * 4.0;
      final crystal = c + Offset(0, -10 + bob);
      final color = switch (n.kind) {
        ResourceKind.scrapIron => const Color(0xFFCBD5E1),
        ResourceKind.manaHerb => const Color(0xFF4ADE80),
        ResourceKind.venomGland => const Color(0xFFA3E635),
        ResourceKind.frostCrystal => const Color(0xFF38BDF8),
        ResourceKind.demonEmber => const Color(0xFFFB923C),
        ResourceKind.abyssHeart => const Color(0xFFC084FC),
      };

      // Glowing ground ring
      canvas.drawOval(
        Rect.fromCenter(center: c, width: 32, height: 18),
        Paint()..color = color.withValues(alpha: 0.28),
      );
      canvas.drawOval(
        Rect.fromCenter(center: c, width: 32, height: 18),
        Paint()
          ..color = color.withValues(alpha: 0.85)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6,
      );

      // Diamond crystal shard
      final diamond = Path()
        ..moveTo(crystal.dx, crystal.dy - 11)
        ..lineTo(crystal.dx + 8, crystal.dy)
        ..lineTo(crystal.dx, crystal.dy + 9)
        ..lineTo(crystal.dx - 8, crystal.dy)
        ..close();
      canvas.drawPath(diamond, Paint()..color = color);
      canvas.drawPath(
        diamond,
        Paint()
          ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.8)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
    }
  }

  void _drawTelegraphs(Canvas canvas, IsoProjection proj) {
    for (final t in sim.telegraphs) {
      final c = proj.project(t.x, t.y);
      final w = t.radius * proj.scale * 2.0;
      final h = w * IsoProjection.ySquash;
      final color = Color(t.colorHex);
      canvas.drawOval(
        Rect.fromCenter(center: c, width: w, height: h),
        Paint()..color = color.withValues(alpha: 0.14),
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: c,
          width: w * t.progress,
          height: h * t.progress,
        ),
        Paint()..color = color.withValues(alpha: 0.3),
      );
      canvas.drawOval(
        Rect.fromCenter(center: c, width: w, height: h),
        Paint()
          ..color = color.withValues(alpha: 0.85)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2,
      );
    }
  }

  void _drawRoute(Canvas canvas, Size size, IsoProjection proj) {
    // Draw the same authored boundaries that constrain the hunter.
    for (final zone in sim.sceneMap.solids.where((zone) => zone.blocksMovement)) {
      final path = Path();
      final first = zone.points.first;
      if (zone.kind == SolidKind.circle || zone.kind == SolidKind.ellipse) {
        path.addOval(Rect.fromCenter(center: proj.project(first.x, first.y),
            width: zone.radius * 2 * proj.scale,
            height: zone.effectiveRadiusY * 2 * proj.scale * IsoProjection.ySquash));
      } else {
        path.addPolygon([for (final p in zone.points) proj.project(p.x, p.y)],
            zone.kind == SolidKind.polygon);
      }
      final outline = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = max(2.0, zone.radius * 2 * proj.scale)
        ..color = const Color(0xFF51486B);
      canvas.drawPath(path, outline);
      if (zone.kind == SolidKind.wall || !zone.fill) continue;
      if (zone.side == SolidSide.exterior) {
        path.fillType = PathFillType.evenOdd;
        path.addRect(Offset.zero & size);
      }
      canvas.drawPath(path, Paint()..color = const Color(0xEB0C0C19));
    }
    void mark(Offset point, Color color) {
      final ring = Rect.fromCenter(center: point, width: proj.scale * 3, height: proj.scale * 1.5);
      canvas.drawOval(ring, Paint()..color = color.withValues(alpha: 0.16));
      canvas.drawOval(ring, Paint()..color = color..style = PaintingStyle.stroke..strokeWidth = 2);
    }
    final rescue = sim.routeRescue;
    if (rescue != null) {
      final p = proj.project(rescue.x, rescue.y);
      mark(p, const Color(0xFFF5C35C));
      final label = _combatLabel('route_rescue');
      label.paint(canvas, p - Offset(label.width / 2, label.height / 2));
    }
  }

  TextPainter _combatLabel(String key, {GateRank? rank}) {
    return _combatLabels.putIfAbsent(
      (AppLocale.current.value, key),
      () => TextPainter(
        text: TextSpan(
          text: rank == null ? AppLocale.t(key) : '${rank.label} · ${AppLocale.t(key)}',
          style: const TextStyle(
            color: Color(0xFFE9D5FF),
            fontSize: 10,
            fontWeight: FontWeight.w800,
          ),
        ),
        textDirection: AppLocale.isAr ? TextDirection.rtl : TextDirection.ltr,
      )..layout(),
    );
  }

  void _drawCorpses(Canvas canvas, IsoProjection proj) {
    if (sim.corpses.isEmpty) return;
    final label = _combatLabel('arise');
    for (final c in sim.corpses) {
      final p = proj.project(c.x, c.y);
      final pulse = 0.85 + sin(sim.worldTime * 8) * 0.15;
      // Vertical ARISE soul beacon beam so players instantly spot extractable shadows
      final beamRect = Rect.fromLTRB(p.dx - 11, p.dy - 115, p.dx + 11, p.dy);
      canvas.drawRect(
        beamRect,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [
              Color(0x99A855F7),
              Color(0x337C3AED),
              Color(0x007C3AED),
            ],
          ).createShader(beamRect),
      );
      canvas.drawOval(
        Rect.fromCenter(center: p, width: 44 * pulse, height: 26 * pulse),
        Paint()..color = const Color(0x997C3AED),
      );
      canvas.drawOval(
        Rect.fromCenter(center: p, width: 44 * pulse, height: 26 * pulse),
        Paint()
          ..color = const Color(0xFFC084FC)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0,
      );

      label.paint(canvas, p + Offset(-label.width / 2, -26));
    }
  }

  void _drawAfterImages(Canvas canvas, IsoProjection proj) {
    final rarity = sim.equipped[EquipmentSlot.weapon]?.rarity ?? ItemRarity.common;
    for (final a in sim.afterImages) {
      ProceduralRig.drawHunter(
        canvas,
        proj,
        x: a.x,
        y: a.y,
        facingX: a.facingX,
        facingY: a.facingY,
        animPhase: sim.playerAnimPhase,
        squash: 1.0,
        flash: 0.1,
        aura: sim.economy.equippedAura,
        weaponRarity: rarity,
        hunterClass: sim.hunterClass,
        time: sim.worldTime,
        alpha: (a.ttl / a.maxTtl) * 0.42,
      );
    }
  }

  void _drawSlashArcs(Canvas canvas, IsoProjection proj) {
    for (final s in sim.slashArcs) {
      final center = proj.project(s.x, s.y, 0.8);
      final r = s.range * proj.scale;
      final alpha = (1.0 - s.progress).clamp(0.0, 1.0);
      final slots = [if (s.vfxSlot != null) s.vfxSlot!, 'vfx.slash_arc'];
      if (slots.any((slot) => WorldArtAssets.resolve(slot) != null)) {
        canvas.save();
        canvas.translate(center.dx, center.dy);
        canvas.rotate(s.angle);
        WorldArtAssets.drawAnchoredMatch(
          canvas,
          slots,
          Offset.zero,
          baseHeight: r * 1.4,
          time: s.progress * 0.4,
          opacity: alpha,
        );
        canvas.restore();
        continue;
      }
      final rect = Rect.fromCenter(
        center: center,
        width: r * 1.9,
        height: r * 1.9 * IsoProjection.ySquash,
      );
      canvas.drawArc(
        rect,
        s.angle - 1.05,
        2.1,
        false,
        Paint()
          ..color = Color(s.colorHex).withValues(alpha: alpha * 0.88)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 14 * (1 - s.progress * 0.5)
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawArc(
        rect,
        s.angle - 0.9,
        1.8,
        false,
        Paint()
          ..color = const Color(0xFFFFFFFF).withValues(alpha: alpha * 0.75)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  void _drawProjectiles(Canvas canvas, IsoProjection proj) {
    for (final p in sim.projectiles) {
      final pos = proj.project(p.x, p.y, 0.7);
      if (p.skill == SkillId.storm && WorldArtAssets.drawAnchoredMatch(
        canvas,
        [if (p.vfxSlot != null) p.vfxSlot!, 'vfx.dagger_storm'],
        pos,
        baseHeight: 28,
        time: p.initialTtl - p.ttl,
        flipX: p.vx < 0,
      )) {
        continue;
      }
      final color = Color(p.colorHex);
      canvas.drawCircle(pos, 7, Paint()..color = color.withValues(alpha: 0.35));
      canvas.drawCircle(pos, 4, Paint()..color = color);
      canvas.drawCircle(pos, 2, Paint()..color = const Color(0xFFFFFFFF));
    }
  }

  void _drawParticles(Canvas canvas, IsoProjection proj) {
    for (final p in sim.particles) {
      final pos = proj.project(p.x, p.y, p.z);
      final a = (p.ttl / p.maxTtl).clamp(0.0, 1.0);
      canvas.drawCircle(
        pos,
        p.size * a,
        Paint()..color = Color(p.colorHex).withValues(alpha: a),
      );
    }
  }

  void _drawFloatingTexts(Canvas canvas, IsoProjection proj) {
    for (final f in sim.floatingTexts) {
      final pos = proj.project(f.x, f.y, f.z);
      final a = (f.ttl / f.maxTtl).clamp(0.0, 1.0);
      final tp = TextPainter(
        text: TextSpan(
          text: f.text,
          style: TextStyle(
            color: Color(f.colorHex).withValues(alpha: a),
            fontSize: f.isCrit ? 19 : 14,
            fontWeight: f.isCrit ? FontWeight.w900 : FontWeight.w700,
            shadows: const [
              Shadow(color: Color(0xFF000000), blurRadius: 4, offset: Offset(0, 1)),
            ],
          ),
        ),
        textDirection: AppLocale.isAr ? TextDirection.rtl : TextDirection.ltr,
      )..layout();
      tp.paint(canvas, pos - Offset(tp.width / 2, tp.height / 2));
      tp.dispose();
    }
  }

  void _drawDebugHitboxes(Canvas canvas, IsoProjection proj) {
    final pPaint = Paint()
      ..color = const Color(0xFF22C55E)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final ePaint = Paint()
      ..color = const Color(0xFFEF4444)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final oPaint = Paint()
      ..color = const Color(0xFFFACC15)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    void ring(double x, double y, double r, Paint paint) {
      final c = proj.project(x, y);
      final w = r * proj.scale * 2.0;
      canvas.drawOval(
        Rect.fromCenter(center: c, width: w, height: w * IsoProjection.ySquash),
        paint,
      );
    }

    ring(sim.playerX, sim.playerY, hunterRadius, pPaint);
    if (sim.usesSceneMap) {
      canvas.save();
      canvas.translate(proj.center.dx, proj.center.dy);
      canvas.scale(proj.scale, proj.scale * IsoProjection.ySquash);
      canvas.translate(-proj.cameraX, -proj.cameraY);
      final fill = Paint()
        ..color = const Color(0x66FF6655)
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      for (final zone in sim.sceneMap.solids) {
        final first = zone.points.first;
        fill.style = PaintingStyle.fill;
        if (zone.kind == SolidKind.circle) {
          canvas.drawCircle(Offset(first.x, first.y), zone.radius, fill);
          continue;
        }
        final path = Path()..moveTo(first.x, first.y);
        for (final p in zone.points.skip(1)) {
          path.lineTo(p.x, p.y);
        }
        if (zone.kind == SolidKind.polygon) {
          path.close();
        } else {
          fill.style = PaintingStyle.stroke;
          fill.strokeWidth = zone.radius * 2;
        }
        canvas.drawPath(path, fill);
      }
      canvas.restore();
      return;
    }
    for (final e in sim.enemies) {
      ring(e.x, e.y, e.radius, ePaint);
    }
    for (final p in sim.layout.pillars) {
      ring(p.x, p.y, p.radius, oPaint);
    }
  }

  void _drawVignette(Canvas canvas, Size size, GateRank rank) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          radius: 0.85,
          colors: [
            const Color(0x00000000),
            const Color(0x99020617),
          ],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant DungeonPainter oldDelegate) =>
      !identical(oldDelegate.sim, sim) ||
      !identical(oldDelegate.readCamera, readCamera) ||
      !identical(oldDelegate.repaintListenable, repaintListenable);

  void dispose() {
    for (final label in _combatLabels.values) {
      label.dispose();
    }
    _combatLabels.clear();
  }
}

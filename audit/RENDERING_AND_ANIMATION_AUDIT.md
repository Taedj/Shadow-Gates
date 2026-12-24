# RENDERING_AND_ANIMATION_AUDIT.md — Shadow Gates

> Covers `lib/engine/iso_projection.dart`, `lib/engine/procedural_rig.dart`, `lib/engine/dungeon_painter.dart`, `lib/engine/game_controller.dart`, and `lib/ui/title_screen.dart`.

---

## 1. Rendering Stack
- **Technology:** Raw Flutter `CustomPainter` (`DungeonPainter`) on a single full-screen `Canvas`.
- **Repaint Strategy:** `super(repaint: repaintListenable)` bound to `GameController.frameTick` (`ValueNotifier<int>`), incremented every `Ticker` frame (`~60Hz`).
- **Caveat:** `shouldRepaint(...) => true` always returns `true`. Combined with `frameTick` incrementing even while `sim.paused == true`, the canvas continuously repaints every frame even on static paused screens.
- **No Flame, No Fragment Shaders, No Offscreen Layer Caching:** Every floor tile grid line, gradient, shadow, pillar, character, particle, and `TextPainter` layout is re-computed from scratch on CPU/GPU every frame.

---

## 2. Projection System (`IsoProjection`)
```dart
static const double ySquash = 0.66;
Offset project(double x, double y, [double z = 0]) {
  final sx = center.dx + (x - cameraX) * scale;
  final sy = center.dy + (y - cameraY) * scale * ySquash - z * scale * 0.9;
  return Offset(sx, sy);
}
```
- **Type:** True **oblique top-down 2.5D** (orthographic X, foreshortened Y by `0.66`, vertical Z lift by `0.9`), **not** true rotated isometric (no 45° diamond axis swap).
- **Pros:** Very intuitive for twin-stick / virtual joystick movement (`dx, dy` map directly to screen left/right/up/down).
- **Cons:** No inverse `unproject(Offset screenPos)` helper exists (so click-to-move, tap-to-target, or mouse-aim cannot be implemented cleanly yet without adding it).

---

## 3. Draw Order / Painter's Algorithm
In `DungeonPainter.paint()`:
1. `_drawBackground` (radial gradient + 22 ambient weather particles; falling snow for Rank `B`, rising motes otherwise)
2. `_drawFloor` (extruded bottom slab `26px`, gradient rectangle, grid lines, central pulsing rune oval, glowing border)
3. `_drawHubGatePortal` (Hub phase only — positioned at world `(0, -3.8, 0)`)
4. `_drawHazards` (Web / Frost / Abyss Fire ground ovals)
5. `_drawResourceNodes` (bobbing diamond crystals with ground ring)
6. `_drawTelegraphs` (expanding red/violet ground ovals)
7. `_drawCorpses` (vertical violet soul beacon beam + oval + `TextPainter` label `'ARISE'`/`'انهض'`)
8. `_drawAfterImages` (fading Hunter rig copies during Dash)
9. **Y-Sorted Drawables** (sorted by raw ground `y` ascending):
   - Pillars (`p.y`)
   - Shadow Units (`s.y`)
   - Enemies (`e.y`)
   - Remote Co-op Hunters (`peer.y`)
   - Local Player (`sim.playerY`)
10. `_drawSlashArcs` (thick stroked arcs + white inner core)
11. `_drawProjectiles` (3 concentric circles: glow, core, white center)
12. `_drawParticles` (simple filled circles with gravity `vz -= 9.5*dt`)
13. `_drawFloatingTexts` (new `TextPainter` created and laid out **every frame per text**)
14. `_drawDebugHitboxes` (optional green/red/yellow ovals)
15. `_drawVignette` (full-screen radial gradient overlay)
16. `_drawMiniRadar` (top-left `88×64` hardcoded rect, only in dungeon)

### Visual & Layout Issues Observed
- **Hardcoded `Mini-Radar` position:** `left: 12.0, top: 66.0` is not RTL-aware and does not use `SafeArea` padding (can overlap notch/punch-hole cameras on phones like `RMX3850` or sit under the top HUD on very short screens).
- **Hardcoded `TextPainter` allocations:** `_drawCorpses` and `_drawFloatingTexts` allocate and call `.layout()` on new `TextPainter` instances every single frame. Acceptable at low counts, risky with 40+ damage numbers during big `Monarch Domain` combos.
- **No `FloatingText` RTL flag:** `_drawFloatingTexts` hardcodes `textDirection: TextDirection.ltr`, which can affect punctuation ordering on Arabic strings like `+2 بلورة صقيع` or `ترقية مستوى!`.
- **Single-height shadow/player sorting:** Pillars draw as flat ovals + rectangles without real 3D side shading or occlusion fade when the Hunter stands behind a tall pillar.

---

## 4. Character & Creature Animation Systems (`ProceduralRig`)
There is **no sprite system, no animation controller per entity, and no state-machine clip system**. All motion is **sinusoidal math driven by `animPhase` and scalar timers**:

| Entity | Animated Properties | Visual Distinctions | Missing States |
| :--- | :--- | :--- | :--- |
| **Hunter** | `bob` (`sin(animPhase)`), `cloak sway`, `leg stride`, `weapon swing`, `squash` (attack impulse), `flash` (hit/dash white torso), `aura pulse` | 4 aura colors (`solarAscendant` adds 4 orbiting orbs), weapon length + bloom scaled by `ItemRarity`, crossguard hilt, dark indigo cloak for `monarch` | No distinct `attack` windup/recovery pose, no `hurt` recoil, no `death` anim, no armor/cloak/helmet visual changes from equipped gear |
| **Shadow Units** | `hover` (`sin(animPhase)`), facing flip (`dir = ±1`) | Size scales slightly with `tier.index`, ground ring for `knight+`, crown plume for `boss` or `commander`, color matches `tier.auraColorHex` | No attack lunge, no spawn-from-corpse rising animation, no hit flash drawn (even though `s.flashTimer` exists in `ShadowUnit`!) |
| **Enemies (5 kinds)** | `bob`, `squash`, `flashTimer` white tint, Boss Phase 2 pulsing red ground ring | `goblin` (pointed ears), `archer` (hood + curved bow), `brute` (wide tank armor), `frostElf` (tall + floating spear), `boss` (horned mantle + thicker bar) | No attack anticipation pose, no projectile firing pose, no death dissolve, no unique Boss visuals per Gate Rank (all 7 named bosses share identical silhouette!) |
| **Remote Hunters** | Hardcoded `facingX`, `animPhase += 0.4` per network message | Hardcoded `violetMonarch` aura, `rare` weapon, `assassin` class | Does **not** reflect peer's actual class, aura, weapon rarity, HP bar, or name tag |

---

## 5. Title Screen (`TitleScreen`)
- Uses its own `AnimationController(duration: 6s)..repeat()` driving `_GatePortalPainter` (swirling arcs, radial glow, 18 rising embers).
- Clean and lightweight; fully decoupled from `GameSimulation`.

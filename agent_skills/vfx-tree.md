# Skill: Executable VFX Effect Trees

Inspired by `3AGameFactory-VFX` (`arXiv:2612.03822`) and tailored for Shadow Gates' Android Flutter `CustomPainter`.

## Closed Vocabulary
- `kind`: `particle` | `ring` | `ribbon` | `slashArc` | `beam` | `groundDecal` | `screenPulse`
- `space`: `local` | `world`
- `blend`: `normal` | `additive`
- `curve`: `linear` | `easeIn` | `easeOut` | `easeInOut`
- `shape`: `point` | `circle` | `cone` | `line`

## Hard Android Budgets
- Max **12 elements** per effect tree.
- Max **64 particles** per element / spawn burst.
- Duration envelope in seconds (`0.05..10.0`).
- `screenPulse` is **automatically suppressed** when `reducedMotion == true`.
- Particle counts scale down smoothly when `reducedMotion == true` (essential silhouettes & outcomes remain readable).

## Verification
```powershell
flutter test test/vfx_effect_tree_test.dart
flutter analyze --no-pub lib/core/models/vfx_effect_tree.dart lib/engine/vfx_tree_executor.dart
```

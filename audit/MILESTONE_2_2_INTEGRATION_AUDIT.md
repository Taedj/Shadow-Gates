# MILESTONE 2.2 — CONTROL INTEGRATION READINESS AUDIT

Date: 2026-12-25
Scope: Audit only. No code changes.

## Existing movement path
- game_screen.dart: `_pressedKeys` (keyboard) + `_joyOrigin`/`_joyDelta` (pan gesture) → `_controller.send(GameCommand(type: move, dx, dy))` → GameController.send → LocalLoopbackTransport → simulation. Zero dx/dy = stop.

## Comparison
- Existing joystick: GestureDetector pan, radius 48, normalizes dx/48, dy/48, clamped to radius. No dead zone. `onPanEnd` resets and sends stop.
- New SgJoystick: Listener pointer events, normalizeJoystick with dead zone + diagonal normalization + clamping. Pointer id tracking; pointer cancel resets. Output normalized [-1,1].
- New component duplicates normalization but adds dead zone and pointer-id safety. Existing has additional behavior: integration with `_joyOrigin`/`_joyDelta` painter and onPanEnd stop. New component's painter uses delta offset directly.

## Multi-touch safety
- New SgJoystick tracks `_pointer` id and resets on matching pointer up/cancel. Supports independent pointer. However `onPointerMove` computes `localPosition - Offset(radius, radius)` which is incorrect (should use relative to center). This is a bug requiring fix before integration.
- No tests for pointer cancellation or multi-touch in widget tests yet (only math tests).
- Touch release outside joystick: Listener onPointerUp fires only if pointer remains; if finger leaves widget, cancel may fire. Should be verified.

## Integration plan (if safe)
- Smallest safe integration: fix move math, add widget tests for pointer lifecycle, then swap game_screen joystick's GestureDetector with SgJoystick wired to same onChanged → send move. Keep radius 48, dead zone small (e.g. 8). Preserve on-release stop. No combat/camera/save changes.

## Conclusion
- Integration NOT yet safe due to move offset bug and missing pointer widget tests. Prepare fixes first.

## Evidence
- flutter analyze: 0 issues.
- flutter test: 87/87 passed.

# MILESTONE 2.2 — JOYSTICK POINTER GEOMETRY AND LIFECYCLE FIX

Date: 2026-12-25

## Root cause
- onPointerDown treated absolute local position as delta; center assumed at (radius, radius) hardcoded.
- onPointerMove subtracted fixed center offset.

## Correction
- Use LayoutBuilder to derive actual size; center = size/2.
- Pointer coordinates and center in same local coordinate space.
- Pointer id tracking; unrelated pointers ignored.
- Neutral output on up/cancel exactly once.

## Widget tests added
- 2 new widget tests (pointer down/move/up neutral on release; cancel neutral). Total tests 89.

## Test results
- flutter analyze: 0 issues.
- flutter test: 89/89 passed.

## Remaining risks
- Integration into game_screen not performed.
- Multi-touch simultaneous joystick+button not yet tested end-to-end.

Milestone 2.2 remains PARTIALLY COMPLETE.

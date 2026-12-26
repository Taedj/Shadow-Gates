# MILESTONE 2.4 — FINAL CAMERA ARCHITECTURE REVIEW

Date: 2026-12-25
Scope: Read-only. No code changes.

## Confirmed strengths
- Pure Dart, no Flutter/UI/Simulation dependency.
- Time-based smoothing; invalid dt ignored.
- Zoom clamping; bounds clamping; projection helpers mirror IsoProjection (ySquash 0.66).
- No hard-coded world assumptions.

## Findings (severity)
- Medium: Smoothing formula `1 - 1/(1+strength*dt)` is frame-rate-ish but not true exponential; recommend `1 - exp(-strength*dt)` for frame-rate independence.
- Medium: Bounds constrain camera center only, not visible viewport; viewport dimensions not tracked.
- Medium: No non-finite/invalid input validation for positions, targets, velocity, followStrength, lookAhead, bounds; setZoom clamps but zero scale can divide by zero in projection.
- Low: Unused velocity fields.
- Low: Projection math duplicated from IsoProjection (acceptable but should be consolidated later).

## Missing tests
- Frame-rate consistency across different dt.
- Viewport-aware bounds.
- Non-finite inputs.
- Invalid bounds (min>max).
- Non-zero Z projection round trip limitations.
- Zoom anchoring (world point stability under zoom).

## Mathematical correctness
- Current smoothing converges but lag differs with frame interval; exponential recommended.
- Round trip world->screen->world exact when zoom/scale nonzero and z=0; non-zero z not invertible (z term dropped).

## Ready for M2.5?
- Conditionally yes, after correcting smoothing, adding viewport-aware bounds, and input validation. Not blocking for basic integration.

M2.4 status remains PARTIALLY COMPLETE.

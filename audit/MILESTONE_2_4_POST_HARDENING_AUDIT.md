# MILESTONE 2.4 — POST-HARDENING VERIFICATION AUDIT

Date: 2026-12-25
Scope: Read-only audit. No code changes.

## Verified implementation findings
- Exponential smoothing implemented: k = 1 - exp(-followStrength*dt).
- Viewport-aware bounds present, use zoom; but viewport is treated as world units, NOT screen px scaled by projection/scale. Defect.
- Oversized viewport centers camera (documented in code comment; not in tests).
- Input validation: non-finite position/target/scale handled; bounds null if non-finite; reversed bounds normalized locally in _clampBounds; but no test for reversed bounds or invalid bounds (min>max).
- Zero/invalid projection scale safe (falls back to 1.0).
- Inverse Y assumes z=0; non-zero Z not documented in code/tests.
- No velocity fields remain.
- Pure Dart; no Flutter/Simulation dependency.

## Test coverage matrix
| Requirement | Dedicated? |
|---|---|
| Exponential smoothing | Frame-rate consistency (indirect) |
| Frame-rate consistency | Yes (frame rate consistency) |
| Viewport-aware bounds | Yes (viewport-aware bounds) |
| Oversized viewport | Yes |
| Non-finite inputs | Partial (non-finite scale; positions/targets not directly tested) |
| Invalid bounds | No |
| Reversed bounds | No |
| Zero projection scale | Partial (screenToWorldX with 0) |
| Non-zero Z inverse limitation | No |
| Zoom anchoring | No |

## Test count reconciliation
- Report says +3; actual camera file has 10 tests (was 6 before hardening). Delta +4.
- Current total 112. Prior baseline 109. 112-109=+3. Discrepancy due to counting; exact file has 10 tests. Documented honestly.

## Remaining defects/risks
- Viewport treated as world units, not screen px; needs correction for real projection.
- No tests for reversed bounds, invalid bounds, non-finite position/target, non-zero Z inverse, zoom anchoring.
- Bounds only constrain center/extents using zoom but ignore projection scale.

## Recommendation
NOT READY FOR M2.5 until viewport semantics and missing tests are corrected. M2.4 remains PARTIALLY COMPLETE.

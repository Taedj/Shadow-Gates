# Shadow Gates — Project Memory & Agent Directives

> Persistent project-level instructions. Read and follow these before planning or changing the project.
> **Start every session by reading [`gdd/COMPASS.md`](gdd/COMPASS.md)** for the full rulebook, current progress, risks, and open decisions.

## Platform Focus (Updated 2026-12-24)
- **Active target: Mobile only.** Focus all development, verification, builds, and documentation on the mobile version (Android first; iOS only if/when its host shell exists and is requested).
- **Desktop and Web/Chrome are out of scope for now.** Do not spend time building, verifying, fixing, or proposing Windows/Linux/macOS desktop or Web/Chrome work unless the user explicitly changes this directive.
- Existing `windows/`, `web/`, and other non-mobile platform files may remain in the repository. Leave them intact, but treat them as inactive future targets rather than current deliverables.
- Mobile-first verification means Android APK builds and real Android device/emulator checks when an authorized device is available. If no device is available, report the build result and mark on-device checks explicitly `Pending`.
- Never claim `Device-Verified` or `Production-Ready` without real mobile-device evidence.

## Standing Scope Notes
- Public/cloud multiplayer remains out of scope and `Blocked`; the Co-op server stays a LAN/local prototype only.
- Existing working-tree changes and historical milestone reports belong to the user; do not discard, reset, overwrite, or delete them.
- Update affected `gdd/` and `audit/` docs after code modifications, using the project's standardized evidence labels: `Implemented`, `Source-Verified`, `Unit-Tested`, `Build-Verified`, `Device-Verified`, `Browser-Verified`, `Production-Ready`, `Blocked`, `Pending`.

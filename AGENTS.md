# Shadow Gates — Project Memory & Agent Directives

> Persistent project-level instructions. Read and follow these before planning or changing the project.
> **Start every session by reading [`gdd/COMPASS.md`](gdd/COMPASS.md)** for the full rulebook, current progress, risks, and open decisions.

## Engine-first rule for every contributor and coding assistant

Applies to manual changes and all models and clients, including GPT/Codex, Gemini, Antigravity and DeepSeek. Follow the [assistant workflow](gdd/GAME_ENGINE_MASTER_PLAN.md#assistant-workflow).

For engine implementation, resume from [task.md](task.md). Update the task status, evidence and handoff before switching models.

Work on `main` for all game, Builder and publishing updates. Use the [hosted Game Builder](https://taedj.github.io/Shadow-Gates/) for authoring and the latest GitHub `Taedj/Shadow-Gates` `main` revision for published content. Edit Builder source in `tool/world_editor/`. The publisher generates the Pages copy in `docs/`. Preserve live `content/`, `channels/` and `bundles/` during Builder and APK updates unless the user explicitly requests content changes.

**User-run releases.** After game or Builder changes, complete the relevant local checks and end with “Run `publish_github.bat` when ready to publish.” The user double-clicks the [publisher](publish_github.bat) to version, commit and push source, deploy the Builder and build and publish the Android APK. Leave that release workflow to the user unless they explicitly ask you to perform it. The [release guide](gdd/GITHUB_CONTENT_DELIVERY_PLAN.md#publish-the-apk-and-builder-together) covers retries.

1. Check the [current Builder controls](gdd/GAME_ENGINE_MASTER_PLAN.md#current-controls-and-limits), the capability registry when available, and the matching runtime consumer for the target build. If supported, give the shortest exact editor path and verification step. For an explicit edit request, make the change through the existing content workflow. Avoid duplicate code and routine APK builds.
2. Prefer a reusable definition or extension of an existing behavior. For a new designer-facing feature, deliver the stable ID, typed data and defaults, compatible runtime handler, Builder controls for applicable create/edit/duplicate/delete operations, preview, short localized help, compatibility and migration rules, tests and docs together. Record a reason for internal-only changes.
3. Keep Builder and code tools on the same authored definitions. Preserve other authors' drafts and unknown fields. Compare against the revision originally loaded, resolve conflicts explicitly and verify a round trip plus an observable game result. Record any missing integration and the minimum compatible build.
4. Treat the hosted Builder and `tool/world_editor/` as authoring tools for the Android game. Keep public publishing, phone installation and changes to the user's live map within their explicit authorization.
5. For wiring reviews, trace the control through export, validation, sync and the Android consumer. Record local source, delivery checkout and observed Android revision separately in [task.md](task.md#handoff-between-models). Label preview-only features in AR/EN. Keep experimental map IDs and links outside the published world until Android supports them.
6. For affected paths, run `node --test test/studio_publish_test.cjs` for simulated Builder operations, `dart tool/generate_capabilities.dart --check` for Inspector drift and `dart tool/validate_content.dart <checkout>` for content. Exercise optional feeds with isolated fixtures when absent from the checkout. Verify gameplay with the corresponding Flutter tests.
7. After changing a shared parser or validator, check the delivery diff first. Regenerate the allowlisted Dart package and workflow with `dart tool/sync_delivery_validator.dart`, then run it with `--check` and run `dart test/delivery_validation_check.dart`. Keep local parity and an observed GitHub Actions run separate in the handoff.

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

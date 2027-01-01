# Shadow Gates · Android campaign and World Builder handoff

## Start here

Read [COMPASS.md](COMPASS.md), [AGENTS.md](../AGENTS.md), and the [implementation tracker](../task.md). Continue from the current working tree on `main`. Check the current commit, local changes, verified GitHub release, and active Android revisions separately. Preserve existing drafts, saves, and unrelated changes.

- **Solo campaign** · P0–P5 passed local checks. P6 is Android acceptance and balance. The private pilot includes five overworld regions, seven walkable Gate dungeons, and one Abyss Tower arena. Private APKs 18 and 19 are `Build-Verified`. Real-device acceptance is `Pending`. [Pilot roadmap](SOLO_CAMPAIGN_ROADMAP.md#delivery-sequence)
- **Public release** · v1.0.19 (Android debug build 20) is published from source `07a73f9` and delivery commit `2e151c7`. The public updater matches the staged index, and GitHub's APK digest matches the staged file. Use private APKs 18 and 19 for the P6 upgrade test. Test the public APK separately on its own profile. [GitHub release](https://github.com/Taedj/Shadow-Gates/releases/tag/v1.0.19)
- **Builder** · The hosted entry page and all 20 chapters of the bilingual manual matched the deployed files. The editable presets and named monster and boss selectors are included. Use these controls for guided authoring and check interaction, layout, and print preview as part of that work. [Hosted Builder](https://taedj.github.io/Shadow-Gates/) · [Hosted manual](https://taedj.github.io/Shadow-Gates/manual.html) · [Builder evidence](../audit/BUILDER_PIPELINE_REVIEW.md#builder-manual-and-encounter-examples)

**First action** · Check for an authorized Android device and confirm the private APKs are available. Start the Webbed Cellar upgrade rehearsal below. If device access is pending, record the blocker and proceed with guided encounter authoring. Use the P6 results to tune new regions.

The user runs [publish_github.bat](../publish_github.bat) for public releases unless they explicitly authorize the agent to publish. The hosted Builder is the authoring surface. Edit its source under `tool/world_editor/` and let the publisher generate `docs/`. Keep pilot content in isolated fixtures or a private development package. Use an authorized Android device and a test profile for installs and save exercises. [Project release and editing rules](../AGENTS.md)

## 1. Finish P6 on Android

| Action | Acceptance evidence |
| --- | --- |
| Confirm the APKs and test device | Check the version, package, and signer of `build/campaign/shadow-gates-campaign-18.apk` and `build/campaign/shadow-gates-campaign.apk`. Use the private campaign package `com.shadowgates.shadow_gates.campaign`. Record device model, Android version, APK and content revisions. |
| Establish the build 18 baseline offline | In airplane mode, open the campaign, walk from Main City through Bell Camp and Ridge Hollow, and save at the D-rank Webbed Cellar hearth. Record room and checkpoint progress, objective, equipment, inventory, Gold, keys, and receipts. Force-stop and reopen offline. Check Arabic RTL and English LTR. |
| Upgrade in place to private build 19 | Install over build 18 with the same signer and retain the test profile. In **Settings → Copy active revisions for Game Builder**, confirm app build and bundle 19, world 7, and manifest 1. Compare the same checkpoint, resources, equipment, and receipts. Finish the dungeon and verify the physical exit and a single reward. |
| Rehearse interruption and rollback | Use the networked dev reader with an isolated channel for an actual interrupted download. Confirm that the last complete revision stays active after an offline cold restart. Separately test a higher private revision with a changed route, then restore the original route in a still higher revision. Verify safe return, one key refund, and retained receipts. Test the standard APK upgrade independently on its own test profile. |
| Play and measure the campaign | Play from Bell Camp through Red on Android. Check Gate relocation, city guide fare, both memorial outcomes on separate test profiles, and one Scene-based Tower floor. Record travel and combat times, deaths and retries, XP, key use, gear and currency drops, touch usability, and performance on populated maps. Use observed results to prioritize tuning. |

Close P6 only after the required device checks pass. If hardware or install authorization is unavailable, mark the device checks `Pending`, prepare the test inputs and record the exact resume point. Continue the independent Builder work. [Device sequence](SOLO_CAMPAIGN_ROADMAP.md#offline-android-campaign) · [APK and test evidence](../audit/BUILDER_PIPELINE_REVIEW.md#offline-campaign-acceptance) · [Pacing baseline](SOLO_CAMPAIGNS_AND_PROGRESSION.md#pilot-measurements)

## 2. Add guided encounter authoring

Implement the first workflow for one overworld camp and one walkable Gate dungeon. Keep advanced editing in the existing panels. Reuse the same draft, IDs, selectors, validation, exports, and runtime definitions.

1. **Choose encounter.** Start with Camp or Walkable dungeon. Offer the existing presets and a blank starting option. Show the selected map, Gate rank where applicable, and whether the draft is enabled.
2. **Place positions.** Guide the designer to the Scene spawn tools. For a camp, explain the captain position and optional pack, patrol, and alarm positions. For a dungeon, link an outdoor entrance and distinct room, checkpoint, boss, and exit positions. Keep the selected draft visible when returning from Scene.
3. **Choose enemies and boss.** Reuse the existing monster and boss selectors and pack or wave editor. Show the next required action beside the relevant controls. Keep shuffle as a preview and make copying a preset an explicit action.
4. **Preview and validate.** Use the existing route preview and validators. Show actionable errors for missing or blocked positions, broken references, and incompatible delivery targets. Preserve draft edits while the user resolves errors. Keep publication an explicit action.

**Acceptance.** Complete both workflows using disposable drafts. Reopen the exports in the normal editors and compare the author’s selections, stable IDs, and unrelated fields. Confirm that reopening or changing the language preserves the draft. Check contextual help and controls in English and Arabic, including 844×390 and 1280×720 layouts. For the dungeon, validate matching world and engine exports as a compatible development bundle. Exercise the corresponding Android behavior when authorized.

**Checks.** Run `node --test test/studio_publish_test.cjs`, `dart tool/generate_capabilities.dart --check`, and `dart tool/validate_content.dart <checkout>` against the main checkout and the isolated content being tested. Run the affected Flutter gameplay tests. If shared parsing changes, follow the validator parity workflow in AGENTS.md. Update the bilingual manual and record the checks in the tracker. [Existing controls](GAME_ENGINE_MASTER_PLAN.md#current-controls-and-limits) · [Delivery workflow](GITHUB_CONTENT_DELIVERY_PLAN.md#development-bundle-mode)

## 3. Expand one region at a time

Use P6 findings to set the first region’s difficulty, travel, XP, and loot targets. Follow the existing campaign order unless playtest evidence points to a different priority. Deliver one complete region in the private campaign before moving to the next.

- Give the region a safe arrival and return, a readable road, a landmark, and a reason to revisit. Connect a local story arc and optional contracts to camps, NPCs, and a walkable dungeon. Give the dungeon a distinct route, encounters along the path, a boss, and a physical exit.
- Provide a route through the region for players with zero quest claims. Verify that exploration, field trials, and loot can support rank progression. Keep Tower progression optional for the campaign.
- Reuse established encounter, quest, travel, and reward definitions. Test fresh and existing profiles, progression prerequisites, repeat visits, and one-time rewards. Record actual timing and loot before multiplying the content.
- Treat the 12 central and 24 regional campaigns as long-term targets. Track each region’s Builder authoring, export validation, and Android playthrough separately. [Opening chapters](SOLO_CAMPAIGN_ROADMAP.md#campaign-outline) · [Long-form campaign plan](SOLO_CAMPAIGNS_AND_PROGRESSION.md)

## Handoff back to the project

Update [task.md](../task.md#handoff-between-models), [COMPASS.md](COMPASS.md), and affected design and audit notes. Record the changed files, exact checks and outcomes, any blocking issue, and the next action. Keep local source, the verified delivery revision, and the observed Android report separate. Use `Device-Verified` only for behavior observed on real Android hardware. After an authorized user-run release, verify Pages and the public APK against their published revision. [Publisher guide](GITHUB_CONTENT_DELIVERY_PLAN.md#publish-the-apk-and-builder-together)

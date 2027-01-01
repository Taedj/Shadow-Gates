# Skill: Android Campaign Acceptance (P6)

Use only with an **authorized** Android device (`adb devices -l`) and a dedicated test profile.

## Sequence
1. Confirm package `com.shadowgates.shadow_gates.campaign`, version, and signer for:
   - `build/campaign/shadow-gates-campaign-18.apk`
   - `build/campaign/shadow-gates-campaign.apk` (build 19)
2. Offline baseline on build 18 (airplane mode): City → Bell Camp → Ridge Hollow → D-rank Webbed Cellar hearth; force-stop & reopen offline; verify AR RTL & EN LTR.
3. Upgrade in place to build 19; in **Settings → Copy active revisions for Game Builder** confirm build/bundle `19`, world `7`, manifest `1`; finish dungeon and verify single reward.
4. Rehearse interrupted download + offline restart + route rollback on an isolated dev channel.
5. Play Bell Camp → Red (Gate relocation, guide fare, both memorial choices, Scene Tower floor) and record metrics in [P6_ACCEPTANCE_RUBRIC.md](../audit/P6_ACCEPTANCE_RUBRIC.md).

## Evidence Rule
Never mark an item `Device-Verified` without real hardware observation. If no device is attached, keep it `Pending`.

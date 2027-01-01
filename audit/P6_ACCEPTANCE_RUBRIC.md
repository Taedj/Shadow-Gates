# P6 Android Acceptance Rubric (GameBench-Style 3-Stage)

> Inspired by `3AGameFactory-GameBench` (`arXiv:2612.01413`). Evidence labels: `Unit-Tested`, `Build-Verified`, `Device-Verified`, `Pending`, `Blocked`.

## Environment Metadata (Fill During Device Run)
- **Device Model / Android Version:** `Pending`
- **Test Profile:** `com.shadowgates.shadow_gates.campaign` (isolated from standard app)
- **Baseline APK:** `build/campaign/shadow-gates-campaign-18.apk` (`Build-Verified`, 158,078,647 bytes)
- **Upgrade APK:** `build/campaign/shadow-gates-campaign.apk` (`Build-Verified`, 158,081,583 bytes)
- **Active Revisions Observed:** `Pending` (expect app/bundle `19`, world `7`, manifest `1`)

---

## Stage 1 — Whitebox Mechanics & Save Integrity
| # | Check | Status | Notes / Evidence |
| --- | --- | :---: | --- |
| 1.1 | Offline cold launch (airplane mode) on build 18 | `Pending` | `adb devices -l` returned 0 devices |
| 1.2 | Walk City → Bell Camp → Ridge Hollow → D-rank Webbed Cellar hearth | `Pending` | — |
| 1.3 | Force-stop & reopen offline restores room, checkpoint, gear, Gold, keys, receipts | `Pending` | Covered by `campaign_acceptance_test.dart` (`Unit-Tested`) |
| 1.4 | In-place upgrade `18 → 19` keeps profile & matching signer | `Pending` | — |
| 1.5 | Finish dungeon → physical exit & single reward (no double claim) | `Pending` | Covered by `R-23` (`Unit-Tested`) |

## Stage 2 — Assets, Audio & Bilingual UX
| # | Check | Status | Notes / Evidence |
| --- | --- | :---: | --- |
| 2.1 | Arabic RTL layout clean on `844×390` & tablet `1280×720` | `Pending` | Widget-audited (`Unit-Tested`) |
| 2.2 | English LTR toggle updates labels without losing draft/state | `Pending` | — |
| 2.3 | All 6 `SoundPool` `.wav` cues play cleanly with low latency (`R-11`) | `Pending` | Local staging `Unit-Tested` |
| 2.4 | Props, gates, and 4-way actors align with collision hitboxes | `Pending` | — |

## Stage 3 — Integration, Recovery & Playtest Metrics
| # | Check | Status | Notes / Evidence |
| --- | --- | :---: | --- |
| 3.1 | Interrupted dev-bundle download retains last complete snapshot offline | `Pending` | Simulated `Unit-Tested` (`M2.2`) |
| 3.2 | Higher revision route change → rollback restores route, 1 key refund, receipts | `Pending` | — |
| 3.3 | Bell Camp → Red playthrough (zero Tower floors required) | `Pending` | 6 automated journeys `Unit-Tested` |
| 3.4 | Gate relocation & City guide fare deduct accurately | `Pending` | — |
| 3.5 | Both memorial endings verified on separate test profiles | `Pending` | — |
| 3.6 | Scene-based Abyss Tower floor entry, clear, and return | `Pending` | — |
| 3.7 | Frame pacing / touch responsiveness on populated maps (`R-13`) | `Pending` | Record avg/p95 frame time |

## Measured Playtest Log (Fill on Device)
- **Total Bell Camp → Red time:** `Pending`
- **Deaths / retries:** `Pending`
- **XP / Gold / Key deltas:** `Pending`
- **Touch / readability issues:** `Pending`

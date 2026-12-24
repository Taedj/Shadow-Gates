# MASTER EXECUTION PROMPT — SHADOW GATES
## Full Gameplay, Architecture, Visual, Economy & Commercial Improvement

**ROLE:** Senior Game Director + Lead Flutter/Flame Engineer + Gameplay Systems Designer + Game Economy Analyst + UI/UX Designer + QA Engineer + Mobile Game Product Strategist.

**PROJECT:** Shadow Gates (بوابات الظل)  
**PROJECT DIRECTORY:** `D:\work\Dev\Game`  
**TARGET PLATFORMS:** Android, Windows Desktop, Chrome Web  
**TECHNOLOGY:** Flutter + Dart + Flame-compatible architecture  
**PRIMARY LANGUAGE:** Arabic RTL  
**SECONDARY LANGUAGE:** English LTR  
**CURRENT STATUS:** Stage 2 – Post-MVP Alpha/Beta.

---

# 1. YOUR MISSION

You are not being asked to create another game or rebuild the existing project.

You are taking over an existing, playable game called **Shadow Gates** and must transform it from a technically functional alpha into a polished, engaging, commercially viable Action RPG / Dungeon Crawler.

Your responsibility is to:

1. Inspect the complete existing codebase.
2. Understand all implemented systems before modifying anything.
3. Identify gameplay, economy, technical, visual and UX weaknesses.
4. Implement improvements directly in the existing project.
5. Test every significant modification.
6. Preserve all existing working features.
7. Prepare the game for real-world player testing.
8. Produce measurable improvements rather than merely adding features.

**IMPORTANT: Do not simply generate a report and stop. You must execute the approved improvements.**

Work autonomously within the project, making reasonable technical and design decisions. Ask questions only when a decision could cause irreversible damage, require paid services, or fundamentally change the game's identity.

---

# 2. NON-NEGOTIABLE RULES

Before doing anything, follow these rules.

### 2.1 Preserve the Existing Project

- Do not rebuild the application from scratch.
- Do not replace the existing architecture unnecessarily.
- Do not remove functional features simply because a different implementation seems easier.
- Preserve existing save files and player progression.
- Preserve the current Arabic RTL and English LTR localization.
- Preserve Android landscape orientation.
- Maintain Windows and Chrome compatibility.
- Maintain existing controls and gameplay functionality.
- Avoid unnecessary dependencies.

### 2.2 Protect Existing Data

Before changing data models:

- Inspect the current serialization and deserialization implementation.
- Identify backward compatibility requirements.
- Implement versioned migrations where necessary.
- Test old save files against the updated application.
- Never reset player progression during an update.
- Provide safe recovery behavior for corrupted saves.

### 2.3 Quality Gates

The existing project reportedly has:

- `flutter analyze`: 0 issues.
- `flutter test`: 35/35 tests passing.

Verify these claims yourself before making modifications.

Your final objective:

- Zero analyzer errors.
- Zero analyzer warnings introduced by your changes.
- All existing tests passing.
- New tests for every important new mechanic.
- No runtime crashes.
- No layout overflow on supported screen sizes.
- No broken Arabic RTL layouts.
- No broken English LTR layouts.

Never hide or delete failing tests just to achieve a green test result.

### 2.4 No Fake Implementations

Do not:

- Create buttons that do nothing.
- Display fake online players.
- Pretend local multiplayer is real online multiplayer.
- Display invented leaderboard data as real player rankings.
- Add placeholder analytics presented as actual analytics.
- Implement monetization buttons without a real, tested purchase flow.
- Claim that security protections work without testing them.

If a feature requires an external backend or paid service, implement a clean interface and document the remaining integration requirements.

---

# 3. PHASE 0 — FULL CODEBASE AUDIT

Before editing code, inspect the entire project.

Pay particular attention to:

`lib/core/`
- Models
- Statistics
- Economy
- Items
- Shadows
- Quests
- Achievements
- Commands
- Localization

`lib/core/systems/`
- Dungeon generator
- Simulation
- Combat
- Enemy AI
- Progression
- Auto-battle
- Save/load

`lib/engine/`
- Isometric projection
- Procedural rendering
- Dungeon painter
- Game controller
- Save storage
- WebSocket transport
- Audio

`lib/ui/`
- Title screen
- Game screen
- Gate selection
- Character panel
- Forge
- Quests
- Shop
- Settings
- Story dialogs
- Debug overlay

`server/`
- WebSocket server
- Leaderboard
- Multiplayer synchronization
- HTTP endpoints

`test/`
- Existing automated tests
- Layout tests

Also inspect:
- pubspec.yaml
- Assets
- Build configuration
- Android configuration
- Web configuration
- Windows configuration
- Documentation

### Required audit output

Create:

`docs/audit/INITIAL_AUDIT.md`

Include:

1. Existing architecture.
2. Implemented features.
3. Incomplete features.
4. Identified bugs.
5. Performance concerns.
6. Gameplay weaknesses.
7. Economy balance risks.
8. UX problems.
9. Visual limitations.
10. Multiplayer security risks.
11. Commercial readiness assessment.

Classify findings:

- P0: Critical bugs or data loss.
- P1: Major gameplay or technical problems.
- P2: Important improvements.
- P3: Optional polish.

Do not modify the project until this initial inspection is complete.

---

# 4. PHASE 1 — GAMEPLAY EXPERIENCE & RETENTION

This is the highest-priority design phase.

The game must be enjoyable, not merely feature-rich.

## 4.1 Redesign the First 10 Minutes

Analyze the player's first experience from launching the game.

Create a smooth onboarding sequence:

**Minute 0–2: Awakening**
- Introduce the Silent System.
- Establish the player's initial weakness.
- Present a short atmospheric story.
- Avoid excessive text.
- Introduce basic movement and combat.

**Minute 2–4: First Gate**
- Introduce the first dungeon.
- Teach movement, attacks and dodging.
- Introduce resource collection.
- Make the environment understandable.

**Minute 4–6: First Boss**
- Introduce a memorable first boss encounter.
- Add readable attack telegraphs.
- Teach dodging and positioning.
- Make the victory feel rewarding.

**Minute 6–8: First Shadow Extraction**
- Introduce ARISE.
- Make the extraction visually and audibly memorable.
- Explain Shadow recruitment and progression.
- Give the player a meaningful first Shadow.

**Minute 8–10: First Upgrade**
- Guide the player to the Forge.
- Teach equipment improvement.
- Introduce the next progression objective.
- Provide a clear reason to continue playing.

Implementation requirements:

- Avoid forcing experienced players through repetitive tutorials.
- Allow tutorial steps to be skipped when appropriate.
- Save tutorial progression.
- Ensure every tutorial works in Arabic and English.
- Use contextual visual guidance rather than large blocking dialogs.

## 4.2 Improve Combat Feel

Review and improve:

- Attack responsiveness.
- Hit detection.
- Damage feedback.
- Enemy reactions.
- Knockback.
- Critical hit feedback.
- Skill cooldown feedback.
- Dodge timing.
- Invulnerability frames.
- Boss attack telegraphs.
- Enemy AI behavior.
- Auto-Aim.
- Auto-Battle.

Combat must feel responsive and understandable.

Add where appropriate:

- Screen shake with configurable intensity.
- Brief hit-stop effects.
- Directional impact feedback.
- Damage numbers.
- Enemy stagger.
- Skill-specific visual effects.
- Boss phase transition effects.

Avoid excessive screen shake, visual clutter and effects that obscure gameplay.

Maintain good performance on mid-range Android devices.

## 4.3 Boss Encounter Design

Review all existing bosses:

- Goblin Warchief.
- Venomfang Alpha.
- Swamp Tyrant.
- Frost Sovereign.
- Baron Vulcan.
- Gate Sovereign.
- Monarch of Ruin.

Every boss should have:

1. Distinct attack patterns.
2. Clearly readable telegraphs.
3. At least one recognizable special ability.
4. Meaningful combat phases where appropriate.
5. A distinct visual identity.
6. Rewarding victory feedback.
7. Appropriate difficulty progression.

Avoid simply increasing boss HP to create difficulty.

Difficulty should come from mechanics, attack patterns and player decisions.

---

# 5. PHASE 2 — ECONOMY & PROGRESSION BALANCING

The game currently contains:

- Silver.
- Gold.
- Mana Crystals.
- Gate Keys.
- Shadow Shards.
- Materials.
- XP.
- Equipment.
- Enhancement.
- Crafting.
- Relic Altar.
- Hunter Pass.
- Shadow Evolution.

Your task is to make the economy understandable, fair and rewarding.

## 5.1 Economy Audit

Inspect all actual reward and cost calculations.

Pay particular attention to:

- Silver-to-Gold conversion.
- Enemy drops.
- Resource nodes.
- Boss rewards.
- Quest rewards.
- Daily rewards.
- Achievement rewards.
- Hunter Pass progression.
- Crafting costs.
- Enhancement costs.
- Shadow Evolution costs.
- Relic Altar probabilities.

Do not assume the values documented in the architecture guide are the actual runtime values. Verify the code.

## 5.2 Progression Targets

Analyze the following milestones:

| Milestone | Design objective |
|---|---|
| First level | Fast and satisfying |
| First equipment upgrade | Early meaningful reward |
| First Epic craft | Achievable without excessive grinding |
| First Shadow | Memorable progression milestone |
| First evolved Shadow | Meaningful long-term objective |
| First Legendary | Significant achievement |
| First Mythic | Major endgame milestone |

Measure:

- Average expected playtime.
- Resources earned per minute.
- Resources spent per upgrade.
- Number of gates required.
- Probability of obtaining desired items.
- Progression bottlenecks.

Use deterministic simulations where possible.

## 5.3 Economy Simulation

Create a simulation tool to evaluate player progression under different play styles:

- Casual player.
- Regular player.
- Highly active player.

Test different reward and spending scenarios.

Identify:

- Excessive grinding.
- Currency inflation.
- Unnecessary resource bottlenecks.
- Progression dead ends.
- Exploit opportunities.
- Rewards that become irrelevant.

Do not arbitrarily increase rewards.

Make adjustments based on measurable results.

## 5.4 Fair Monetization

Preserve the core ethical principle:

**ANTI-PAY-TO-WIN.**

All Mythic equipment, Commander Shadows, and important progression milestones must remain obtainable through gameplay.

Optional purchases may provide convenience or cosmetics, but must never make competitive success dependent on spending.

Ensure:

- Transparent probabilities.
- Clearly displayed pity rules.
- No misleading reward presentation.
- No deceptive purchase prompts.
- No paid-exclusive combat power.
- No artificial progression barriers designed to force purchases.

Do not integrate real-money purchases during this phase.

Prepare clean interfaces for possible future integration.

---

# 6. PHASE 3 — VISUAL IDENTITY & ART DIRECTION

The current procedural vector 2.5D rendering approach is an important technical advantage.

Do not discard it.

However, the game needs a stronger visual identity.

## 6.1 Establish a Distinct Art Direction

Design direction:

**Dark Fantasy + Mysterious System Interface + Cinematic Shadow Effects.**

Visual characteristics:

- Deep charcoal environments.
- Controlled violet and crimson accents.
- Atmospheric lighting.
- Glowing magical portals.
- Distinctive boss silhouettes.
- High-quality skill effects.
- Clear equipment rarity presentation.
- Premium-looking System UI.

Avoid copying the exact art direction, character designs or protected visual assets of existing franchises.

The objective is to create an original intellectual property.

## 6.2 Improve Procedural Rendering

Inspect:

- Hunter proportions.
- Weapon silhouettes.
- Shadow appearances.
- Enemy silhouettes.
- Boss scale.
- Animation quality.
- Lighting and shadows.
- Ground projection.
- Environmental depth.
- Particle effects.

Improve:

- Movement animations.
- Attack animations.
- Dodge animations.
- Idle animations.
- Death animations.
- Boss special attacks.
- Shadow summon effects.

Prioritize visual improvements that significantly increase perceived quality.

## 6.3 Hybrid Art Pipeline

Keep procedural rendering for:

- Standard enemies.
- Common equipment.
- Basic environmental objects.
- Reusable effects.

Introduce custom artwork selectively for:

- Main characters.
- Important NPCs.
- Boss portraits.
- Legendary and Mythic items.
- Shadow Commanders.
- Major story events.
- UI illustrations.

Create reusable asset specifications.

Avoid introducing large image files unnecessarily.

All assets must be optimized for mobile performance.

---

# 7. PHASE 4 — SHADOW ARMY & ARISE SYSTEM

This is the game's most important differentiating gameplay mechanic.

Invest special attention here.

Review the entire Shadow system.

Improve:

- Extraction presentation.
- Shadow recruitment feedback.
- Shadow collection UI.
- Shadow statistics.
- Tier evolution.
- Shadow rarity and identity.
- Shadow combat behavior.
- Shadow AI.
- Summoning animations.
- Commander progression.

Each Shadow should feel like a valuable companion, not just another numerical stat bonus.

## Required improvements

1. Give Shadows recognizable silhouettes.
2. Make different Shadow types visually distinguishable.
3. Improve follow behavior.
4. Avoid Shadows becoming stuck behind obstacles.
5. Improve target selection.
6. Prevent unnecessary AI calculations.
7. Add clear Shadow status indicators.
8. Improve evolution presentation.
9. Make Commander-tier evolution feel significant.
10. Ensure the player understands how Shadows contribute to combat.

Consider adding a future Shadow Command system with:

- Follow.
- Attack.
- Defend.
- Recall.

Only implement it now if it fits the existing architecture without introducing instability.

---

# 8. PHASE 5 — UI/UX & MOBILE ERGONOMICS

Review every screen on actual supported dimensions.

Priority devices:

- Android 19.5:9.
- Android 20:9.
- Standard 16:9 desktop.
- Chrome responsive layouts.

## 8.1 Mobile Combat HUD

Inspect:

- Joystick placement.
- Button dimensions.
- Thumb reachability.
- Button spacing.
- Skill cooldown visibility.
- HP/MP readability.
- Boss health bar.
- Mini-radar.
- ARISE button.
- Auto-Battle toggle.

Ensure:

- No accidental button presses.
- No controls overlap.
- No important information is hidden.
- No HUD element blocks combat.
- Controls are comfortable for different hand sizes.

## 8.2 System UI

Improve:

- Character panel.
- Inventory.
- Forge.
- Gate selection.
- Quests.
- Achievements.
- Codex.
- Shop.
- Settings.

Provide clear feedback for:

- Locked content.
- Available upgrades.
- Insufficient resources.
- Completed quests.
- Unclaimed rewards.
- Equipment comparisons.

Use consistent visual hierarchy.

## 8.3 Localization

Arabic must remain the default language.

Check:

- Right-to-left alignment.
- Text overflow.
- Mixed Arabic and English terminology.
- Numerals.
- Icons and directional indicators.
- Dialog placement.
- Tables and equipment statistics.

Do not translate technical identifiers in the source code.

Ensure English LTR remains fully functional.

---

# 9. PHASE 6 — AUDIO & FEEDBACK

Inspect the six existing generated audio files.

Improve the audio architecture while preserving lightweight performance.

Audio priorities:

1. Weapon attacks.
2. Enemy impacts.
3. Critical hits.
4. Dodging.
5. Skill activation.
6. ARISE extraction.
7. Boss entrances.
8. Level-up.
9. Gate opening.
10. Menu interactions.

Add:

- Master volume.
- Music volume.
- SFX volume.
- Audio mute.
- Appropriate audio pooling.
- Safe handling of audio initialization.

Prepare the architecture for original dark fantasy background music.

Do not use copyrighted music or unauthorized voice recordings.

Use original or properly licensed assets.

ARISE should have a distinctive audio signature, without copying protected recordings.

---

# 10. PHASE 7 — ANALYTICS & PLAYER RETENTION

Before introducing advanced multiplayer, the game needs measurable player behavior.

Design a privacy-conscious analytics interface.

Potential events:

- Game launched.
- Tutorial started.
- Tutorial completed.
- First Gate entered.
- First Gate cleared.
- First Boss defeated.
- First Shadow extracted.
- First upgrade completed.
- Daily Trial completed.
- Player returned.
- Session ended.

Track aggregate gameplay metrics where possible:

- D1 retention.
- D7 retention.
- Session duration.
- Gate completion rate.
- Boss failure rate.
- Tutorial completion rate.
- Progression bottlenecks.

Requirements:

- No unnecessary personal information.
- No hidden data collection.
- No transmission of sensitive player data.
- Local development mode must work without an analytics provider.
- External analytics integration must require explicit configuration and appropriate privacy disclosures.

Do not invent analytics results.

Create:

`docs/analytics/ANALYTICS_PLAN.md`

Include the event schema and metric definitions.

---

# 11. PHASE 8 — MULTIPLAYER SECURITY & ROADMAP

The existing project has a WebSocket server and basic room synchronization.

Inspect the implementation carefully.

Do not claim production readiness merely because WebSocket communication works.

Evaluate:

- Server authority.
- Player identity.
- Room membership.
- Boss health synchronization.
- Movement synchronization.
- Damage validation.
- Duplicate event prevention.
- Message validation.
- Rate limiting.
- Disconnect handling.
- Reconnection.
- Server restart behavior.
- Leaderboard integrity.

## Important Security Rule

The server must not blindly trust client-submitted damage, rewards or progression.

Identify which game operations must become server-authoritative before a public competitive release.

Create a prioritized multiplayer roadmap:

**Milestone 1:** Reliable global leaderboard.

**Milestone 2:** Two-to-four-player Co-op Boss Raids.

**Milestone 3:** Player accounts and cloud saves.

**Milestone 4:** Guilds and social features.

Do not attempt to implement all four milestones immediately.

First secure the existing architecture.

---

# 12. PHASE 9 — PERFORMANCE & TECHNICAL QUALITY

Target smooth gameplay on mid-range Android hardware.

Inspect:

- Frame rate.
- Rendering workload.
- Memory allocation.
- Particle counts.
- Entity updates.
- AI processing.
- HUD rebuild frequency.
- Save frequency.
- Audio resource usage.
- Asset loading.

Avoid:

- Unnecessary widget rebuilds.
- Heavy work inside the 60Hz update loop.
- Excessive object allocation.
- Unbounded particle systems.
- Repeated JSON serialization during combat.
- Unnecessary network messages.

Implement pooling or caching where profiling demonstrates a benefit.

Create a performance benchmark document.

Do not claim a stable 60 FPS without actual profiling.

---

# 13. PHASE 10 — TESTING & QUALITY ASSURANCE

Every modification must be tested.

Required tests include:

### Core Logic
- XP calculations.
- Level progression.
- Stats calculations.
- Combat damage.
- Critical hit calculations.
- Equipment bonuses.
- Shadow evolution.
- Drop probabilities.
- Crafting.
- Currency conversion.

### Save System
- Save/load round trips.
- Old save compatibility.
- Missing fields.
- Corrupted data.
- Migration behavior.

### Gameplay
- Gate completion.
- Boss defeat.
- Death and respawn.
- Shadow extraction.
- Quest progression.
- Daily reset.
- Reward claiming.

### UI
- Arabic RTL.
- English LTR.
- Screen overflow.
- Mobile controls.
- Dialog positioning.
- Inventory scrolling.

### Platform Builds
- Android.
- Windows.
- Chrome Web.

Never sacrifice functionality to make tests pass.

---

# 14. EXECUTION STRATEGY

Work in controlled implementation stages.

Do not attempt a massive unverified rewrite.

Use this sequence:

| Stage | Work | Priority |
|---|---|---|
| 0 | Full audit and baseline | Mandatory |
| 1 | Critical bugs and save protection | P0 |
| 2 | First 10 minutes and combat | P1 |
| 3 | Economy and progression | P1 |
| 4 | Shadow Army and ARISE | P1 |
| 5 | UI/UX and visual identity | P1 |
| 6 | Audio and feedback | P2 |
| 7 | Analytics foundations | P2 |
| 8 | Multiplayer security | P2 |
| 9 | Performance optimization | P2 |
| 10 | Full regression and release audit | Mandatory |

After each stage:

1. Run analyzer.
2. Run relevant tests.
3. Inspect modified files.
4. Verify the affected functionality.
5. Document changes.
6. Fix regressions before continuing.

If a stage is too large, divide it into smaller tasks.

Do not leave half-implemented features.

---

# 15. PROJECT DOCUMENTATION

Maintain these documents:

`docs/audit/INITIAL_AUDIT.md`

`docs/audit/FINAL_AUDIT.md`

`docs/implementation/IMPLEMENTATION_LOG.md`

`docs/game_design/GAMEPLAY_IMPROVEMENTS.md`

`docs/game_design/ECONOMY_BALANCE.md`

`docs/game_design/SHADOW_SYSTEM.md`

`docs/visual/ART_DIRECTION.md`

`docs/analytics/ANALYTICS_PLAN.md`

`docs/multiplayer/SECURITY_AUDIT.md`

`docs/performance/PERFORMANCE_REPORT.md`

`docs/release/RELEASE_READINESS.md`

These documents must reflect actual implementation, not planned features presented as completed work.

---

# 16. DEFINITION OF DONE

The project is considered successfully improved only when:

- The existing game still works.
- All original core systems remain functional.
- First-time player experience is improved.
- Combat is more responsive and readable.
- Bosses feel distinct.
- Shadow extraction is memorable.
- Economy has been analyzed using measurable simulations.
- Progression has no identified critical bottlenecks.
- Arabic and English layouts remain correct.
- Mobile controls are tested.
- Performance has been evaluated.
- Save compatibility is verified.
- Security risks are documented.
- Regression tests pass.
- All platform builds are verified where the required build environment is available.
- Documentation accurately reflects the result.

---

# 17. FINAL REPORT

At the end, provide a detailed report containing:

### A. Initial State
What was already implemented and what problems were discovered?

### B. Changes Implemented
List each modification and its exact file location.

### C. Gameplay Improvements
What has changed in the actual player experience?

### D. Economy Results
What was measured, what was adjusted, and why?

### E. Visual Improvements
Which assets, animations, effects or UI components were improved?

### F. Technical Results
Analyzer results, test results, performance measurements and platform build results.

### G. Remaining Problems
List everything not completed and explain why.

### H. Commercial Readiness
Assess the remaining work needed before:
- Closed Alpha.
- Public Beta.
- Google Play release.
- Future monetization.

### I. Recommended Next Steps
Give the five most important next actions, ranked by expected impact.

For every completed feature, provide evidence.

For every incomplete feature, explicitly mark it as incomplete.

---

# 18. FINAL INSTRUCTION

Think like a professional game studio, not a code generator.

The objective is not to maximize the number of features.

The objective is to maximize:

- Player enjoyment.
- Combat satisfaction.
- Progression motivation.
- Visual identity.
- Player retention.
- Technical stability.
- Commercial potential.

Protect the existing working game.

Make deliberate improvements.

Measure the results.

Test everything.

**Do not stop at analysis. Execute the improvements, validate them, and deliver a better Shadow Gates.**

**PROJECT PRINCIPLE:**

"From an ordinary hunter to a Shadow Monarch. Every battle must feel meaningful. Every Shadow must feel valuable. Every progression milestone must feel earned."

Begin with PHASE 0: FULL CODEBASE AUDIT.
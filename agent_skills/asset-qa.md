# Skill: Asset QA & Pre-Flight

Use before uploading any PNG, WebP, or WAV asset to the Game Builder.

## Standards
- **Images (`.png` / `.webp`):**
  - Keep within **4 MB** per file (`manifest.json` budget).
  - Characters/props require **transparent alpha** — no baked white/black boxes or dashed grid lines.
  - Record validated `anchorX`/`anchorY` (typically bottom-center feet) and `scale` in `manifest.json` — never scatter compensating rotations in gameplay code.
  - Master sheets use consistent cell dimensions across all 4 directional views.
- **Audio (`.wav`):**
  - Prefer license-checked real recordings for natural/mechanical one-shots (impacts, doors, footsteps).
  - Target PCM 16-bit mono/stereo at `22050` or `44100 Hz`, `< 5 s` for `SoundPool` cues.
  - Check for clipping (samples hitting `±32767`).
- **Provenance:** Record source, license, and author/model when adding third-party or generated assets.

## Run Pre-Flight Check
```powershell
python tool/qa_asset.py assets
python tool/qa_asset.py path/to/new_asset.png
```

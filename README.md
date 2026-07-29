# RandomSlicer for DaVinci Resolve

[![Platform](https://img.shields.io/badge/platform-Windows-blue.svg)](#)
[![Resolve](https://img.shields.io/badge/DaVinci%20Resolve-Script-orange.svg)](#)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
[![Version](https://img.shields.io/badge/version-1.0.0-informational.svg)](VERSION)

**RandomSlicer** cuts timeline clips into many short random-length pieces — in place — without wrecking your soundtrack track.

Built for jump-cut montages (beard growth, B-roll chaos, music-video pacing). Select clips → set min/max seconds → **Slice**.

---

## Features

- **In-place** on the current timeline (optional: new timeline)
- **Many segments** per source (you set min / max length)
- **Clip checklist** — real multi-select (Resolve scripts can’t read timeline multi-select)
- **Video Only** option so source audio isn’t re-added over your music
- **Delete N of every M segments** to make the cut shorter (e.g. 1 of every 2)
- **Gap-free** placement + track compact (no 1-frame black flashes)
- **Remembers settings** across runs

---

## Install (Windows)

1. Double-click **`install.bat`**  
   *or* copy `RandomSlicer.py` to:

   `%APPDATA%\Blackmagic Design\DaVinci Resolve\Support\Fusion\Scripts\Utility\`

2. Restart DaVinci Resolve (or re-open if Scripts menu is empty).

3. **Preferences → System → General → External scripting** = **Local**

---

## Usage

1. Open your project + timeline (clips on V1, music on an audio track is fine).
2. **Workspace → Scripts → RandomSlicer**
3. Check the clips to slice (or **All**).
4. Set **Min / Max length** (seconds).
5. Optional:
   - **Shuffle segment order**
   - **Video Only (Won't cut Audio)**
   - **Delete N of every M segments** (e.g. `1` of every `2`)
6. Click **Slice**.

Settings are saved to:

`%APPDATA%\Blackmagic Design\DaVinci Resolve\Support\Fusion\Scripts\Utility\RandomSlicer_settings.json`

---

## Tips

- **Undo** works if a run looks wrong (`Ctrl+Z`).
- **Delete 1 of every 1** is blocked (that would delete everything).
- Keep **Video Only** on when you have a separate soundtrack (e.g. `gok.mp3`).
- Free Resolve is fine; no Studio-only UIManager required (uses system tkinter).

---

## Requirements

- Windows
- DaVinci Resolve (Free or Studio) with scripting enabled
- Python available to Resolve’s script host (normal Resolve install)

---

## Credits

**Luckisugar** / Luckysugar  

MIT License — see [LICENSE](LICENSE).

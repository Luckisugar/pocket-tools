# WinEQ

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Platform](https://img.shields.io/badge/platform-Windows%2011-0078D6)](#)
[![PowerShell](https://img.shields.io/badge/PowerShell-5.1%2B-5391FE)](#)
[![Version](https://img.shields.io/badge/version-0.1.0-informational)](VERSION)

**System-wide graphic equalizer for Windows 11** — 10 sliders, presets, preamp, live apply.

Windows itself has no real system EQ. WinEQ is the GUI. The engine is **[Equalizer APO](https://sourceforge.net/projects/equalizerapo/)** (free, open source). After a one-time hook, sliders hit **every app**: Spotify, games, browser, Discord, the lot.

Dark Win11 aesthetic. Portable folder: **delete the folder = uninstall WinEQ**. Equalizer APO is a separate install (Remove hook first if you want EQ gone).

---

## Table of contents

- [Why](#why)
- [Features](#features)
- [Run](#run)
- [First-time setup](#first-time-setup)
- [Requirements](#requirements)
- [Safety](#safety)
- [Language](#language)
- [Por que / como usar (PT-BR)](#por-que--como-usar-pt-br)
- [License](#license)

## Why

Windows 11 volume mixer is not an equalizer. Manufacturer “enhancements” come and go with driver updates. WinEQ gives you a normal 10-band EQ that survives as long as Equalizer APO is installed.

## Features

| | |
|---|---|
| 10-band EQ | 31 Hz – 16 kHz sliders, −12 to +12 dB |
| Presets | Flat, Bass/Treble Boost, V-Shape, Vocal, Podcast, Rock, Pop, Electronic, Movie, Night, Laptop Speakers, Headphones + your own |
| Preamp | Manual or auto headroom (stops clipping when you boost) |
| Live apply | Drag a slider, sound changes (after the engine is hooked) |
| Device | All playback devices, or one by name |
| Volume | Default-device volume + mute |
| Preflight + Log | Collapsed activity log; Pass / Warn / Fail on the engine, hook, audio service |
| Portable | State, backups, log stay in the tool folder |

## Run

```bat
run.bat
```

or:

```bat
powershell -NoProfile -ExecutionPolicy Bypass -File WinEQ.ps1
```

## First-time setup

1. Open WinEQ (`run.bat`).
2. Click **Install engine...** (official Equalizer APO from SourceForge) **or** install it yourself.
3. In **Device Selector**, tick the speakers / headphones you actually use → OK. Audio may blip.
4. In WinEQ, **Run as Administrator** once → **Apply**. That writes an include into Equalizer APO `config.txt` (backup under `backups\`).
5. After that, sliders work **without** admin. **Live apply** is on by default.

If a Windows update kills the EQ, run Device Selector again and Apply.

## Requirements

- Windows 10 / 11
- PowerShell 5.1+ (built-in)
- Equalizer APO for system-wide EQ (WinEQ offers the official installer)
- Admin **once** to hook `config.txt`

## Safety

- First Apply asks before touching Equalizer APO
- `config.txt` backup under `backups\`
- **Bypass** writes a flat file (EQ off, engine still there)
- **Remove hook** takes WinEQ out of `config.txt`
- No startup entry, no Guard, no scheduled task
- Deleting this folder uninstalls WinEQ; uninstall Equalizer APO from Windows if you want the engine gone too

## Language

First run picks **en-US** or **pt-BR** (`ui-language.txt` in the tool folder).

## Por que / como usar (PT-BR)

Windows 11 nao tem equalizer de sistema de verdade. O **WinEQ** e a interface; o motor e o **Equalizer APO** (gratis).

1. `run.bat`
2. **Instalar motor...** (ou instale o Equalizer APO na mao)
3. No Device Selector, marque o fone / caixa
4. **Executar como Administrador** uma vez → **Aplicar**
5. Depois os sliders valem para todos os apps, sem admin

Desinstalar o WinEQ = apagar a pasta. Use **Remover hook** antes se quiser parar o EQ.

## License

MIT — [Luckisugar](https://github.com/Luckisugar)

Equalizer APO is a separate project (GPL) by Jonas Thedering. WinEQ only writes a config include; it does not bundle that engine in git.

[![Star History Chart](https://api.star-history.com/svg?repos=Luckisugar/WinEQ&type=Date)](https://star-history.com/#Luckisugar/WinEQ&Date)

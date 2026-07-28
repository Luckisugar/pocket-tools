> **UNTESTED.** This program has **not** been fully tested. Use at your own risk. Prefer a fresh/format-day machine and a restore point.

<div align="center">

# WinFormat

### Post-format Windows setup — your apps, your tweaks, one guided Apply

Inspired by Chris Titus **WinUtil**, built for a **PERSONAL format-day preset**: install what i want right after a clean computer format, strip what you hate, confirm before anything runs.

[![Windows](https://img.shields.io/badge/Windows-10%2F11-0078D6?style=for-the-badge&logo=windows&logoColor=white)](https://www.microsoft.com/windows)
[![PowerShell](https://img.shields.io/badge/PowerShell-5.1%2B-5391FE?style=for-the-badge&logo=powershell&logoColor=white)](https://learn.microsoft.com/powershell/)
[![License: MIT](https://img.shields.io/badge/License-MIT-22c55e?style=for-the-badge)](./LICENSE)
[![UI](https://img.shields.io/badge/UI-EN%20%7C%20PT--BR-f59e0b?style=for-the-badge)](#-interface-language--idioma)
[![GitHub stars](https://img.shields.io/github/stars/Luckisugar/WinFormat?style=for-the-badge)](https://github.com/Luckisugar/WinFormat/stargazers)

**Author:** [Luckisugar](https://github.com/Luckisugar) · **Repo:** [Luckisugar/WinFormat](https://github.com/Luckisugar/WinFormat)

[Features](#-features) · [Install](#-install) · [Usage](#-usage) · [Apps](#-default-apps) · [Tweaks](#-tweaks-overview) · [PT-BR](#-português-brasil) · [Disclaimer](#-disclaimer)

</div>

---

## Why this exists

After a clean Windows install you want the same stack every time: Brave, Discord, Git, VS Code, Steam, OBS, ffmpeg… plus privacy/performance tweaks — **without** hunting through a 500-option utility.

**WinFormat** is a portable PowerShell WinForms tool:

1. **Preflight** (admin, winget, disk, network…)
2. **System scan** — tags what’s already installed / already applied
3. **Review & Apply** — confirm once, then log every step

Already-OK items are **auto-unchecked** and **skipped** on Apply.

---

## Features

| | |
|:--|:--|
| **Default preset** | Luckysugar format-day apps + tweaks, editable checklists |
| **winget installs** | Brave, Discord, Git, Python, **VS Code**, Steam, Epic, PS7, OBS, 7-Zip, ffmpeg, Grok Build, and more |
| **Tweaks** | Telemetry, classic context menu, dark mode, Ultimate Performance, DNS AdGuard, keyboard lock (en-US + pt-BR), MS bloat strip (keeps Store + Calculator), … |
| **Preflight** | Gates before work; **Restart as Admin** when needed |
| **Status scan** | `[OK]` / `[NEED]` tags on apps and tweaks |
| **Skip already done** | Re-run safe-ish on a machine that’s partly set up |
| **Restore point** | Preferred first step when selected |
| **Log dock** | Side log, collapsed by default |
| **EN + PT-BR** | First-run language picker |
| **Portable** | Delete the folder = uninstall the tool (system changes stay) |

---

## Install

### Option A — `git clone`

```powershell
git clone https://github.com/Luckisugar/WinFormat.git
cd WinFormat
.\run.bat
```

Or double-click **`run.bat`** / run **`WinFormat.ps1`** elevated when Apply needs admin.

### Option B — Download ZIP

1. **Code → Download ZIP** (or a Release when published)
2. Extract anywhere
3. Run **`run.bat`**

**Requirements:** Windows 10/11, **winget** (App Installer), admin for full Apply.

---

## Usage

1. Accept UAC if Windows asks (admin = installs + most tweaks)
2. Pick **English** or **Portugues (Brasil)** on first run
3. Wait for Preflight + system scan
4. Uncheck anything you don’t want (or load **default preset**)
5. **Review and Apply** → confirm
6. Watch the **Log** / progress bar

**Rescan system** refreshes `[OK]` / `[NEED]` tags without applying.

---

## Default apps

Brave · Discord · Git · Python · **VS Code** · Epic · Steam · PowerShell 7 · .NET 8 · VC++ redists · Paint.NET · HandBrake · Notepad++ · WMP Legacy · OBS · LocalSend · 7-Zip · Parsec · Mouse Without Borders · qBittorrent · Revo · LosslessCut · ffmpeg · NVIDIA App · Grok Build

Edit `presets\default.json` or uncheck in the UI.

---

## Tweaks overview

High level (not every registry line):

- Privacy / ads / telemetry / Cortana / Widgets / Start Bing & recs  
- AdGuard DNS on all adapters · Brave debloat · Adobe hosts blocks  
- Explorer: This PC, compact, extensions, Home/Gallery off, classic right-click  
- Taskbar: Task View off, Copilot off, search icon only  
- Input: Sticky Keys off, mouse accel off, keyboard lock en-US + pt-BR  
- Gaming: Game Mode / DVR / overlay off, HAGS on, Ultimate Performance  
- Remove: Edge (best-effort), OneDrive, Xbox stack, preinstalled games, MS bloat (keep Store + Calculator)  
- After updates: optional Windows Update scan + re-strip bloat  

Dangerous items are labeled in the list (`dangerous` risk).

---

## Interface language / Idioma

First run picks **en-US** or **pt-BR**. Choice is saved in `ui-language.txt` next to the tool (delete the file to pick again).

---

## Português (Brasil)

**WinFormat** configura o Windows depois de formatar: instala seus apps (via **winget**) e aplica tweaks com **Preflight**, scan do sistema e **confirmar antes de aplicar**.

1. `git clone` ou baixe o ZIP  
2. Rode `run.bat` **como administrador**  
3. Escolha o idioma · revise a lista · **Revisar e Aplicar**

Itens ja instalados/aplicados aparecem como **OK** e sao pulados.

---

## Uninstall

Delete the **WinFormat** folder.  
That removes the tool only — apps and Windows tweaks already applied stay on the PC.

---

## Disclaimer

- **UNTESTED** — this program has not been fully tested end-to-end on a clean format.
- **You** are responsible for changes to your system.  
- Create a restore point (included when selected) on machines you care about.  
- Removing Edge / BitLocker / “all Microsoft except Store” can break workflows — leave those unchecked if unsure.  
- Not affiliated with Microsoft or Chris Titus Tech.  
- MIT licensed — use at your own risk.

---

## Credits

- Idea inspiration: [Chris Titus Tech WinUtil](https://github.com/ChrisTitusTech/winutil)  
- Built by [Luckisugar](https://github.com/Luckisugar)

---

<div align="center">

**Star the repo if it saves you an afternoon after format day.**

[![Star History Chart](https://api.star-history.com/svg?repos=Luckisugar/WinFormat&type=Date)](https://star-history.com/#Luckisugar/WinFormat&Date)

</div>

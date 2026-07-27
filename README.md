<div align="center">

# WinKBLang

### Windows 11 keyboard & language layout tool

Lock layouts. Kill phantom tray switchers. Soft-reset to Windows defaults.  
Built for real machines — not one-click magic that lies to you.

[![Windows 11](https://img.shields.io/badge/Windows-11-0078D6?style=for-the-badge&logo=windows&logoColor=white)](https://www.microsoft.com/windows)
[![PowerShell](https://img.shields.io/badge/PowerShell-5.1%2B-5391FE?style=for-the-badge&logo=powershell&logoColor=white)](https://learn.microsoft.com/powershell/)
[![License: MIT](https://img.shields.io/badge/License-MIT-22c55e?style=for-the-badge)](./LICENSE)
[![UI](https://img.shields.io/badge/UI-EN%20%7C%20PT--BR-f59e0b?style=for-the-badge)](#-interface-language--idioma)
[![GitHub stars](https://img.shields.io/github/stars/Luckisugar/WinKBLangTool?style=for-the-badge)](https://github.com/Luckisugar/WinKBLangTool/stargazers)
[![GitHub release](https://img.shields.io/github/v/release/Luckisugar/WinKBLangTool?style=for-the-badge&include_prereleases&label=release)](https://github.com/Luckisugar/WinKBLangTool/releases)

**Author:** [Luckisugar](https://github.com/Luckisugar) · **Repo:** [Luckisugar/WinKBLangTool](https://github.com/Luckisugar/WinKBLangTool)

[Features](#-features) · [Install](#-install) · [Usage](#-usage) · [Presets](#-presets) · [How it works](#-how-it-works) · [PT-BR](#-português-brasil) · [Uninstall](#-uninstall)

</div>

---

## Why this exists

Windows 11 loves to **re-add a second keyboard** (classic: **ENG + US** under English while you only want **Portuguese Brazil**).

Settings can show **one** keyboard. The tray still shows **two**.  
`Get-WinUserLanguageList` can look clean. The badge still multi-switches.

The fix people already know:

> Re-add the default layout → remove it again → ghost dies.

**WinKBLang automates that** (and more) with a real GUI, Preflight, Terminal log, presets, and a soft “Windows defaults” reset.

---

## Features

| | |
|:--|:--|
| **Preflight** | Startup readiness gate — OS, PowerShell, write access, admin, multi-layout, login ghosts, and more |
| **Lock layouts** | One language + one keyboard, or multi allowlist |
| **Purge tray ghost** | Language-default add/remove cycle (generic: not US-only) |
| **Windows defaults** | Auto-detect UI/system language + default keyboard — soft reset, no blind force |
| **Login preload** | Optional `.DEFAULT` fix (Admin); heavy force only with confirmation |
| **Terminal** | Snapshot + timestamped log; collapse to slim window; defaults **docked** |
| **Presets** | Load / save JSON presets next to the tool |
| **EN + PT-BR UI** | First-run language picker; preference in `ui-language.txt` |
| **Clean uninstall** | Delete the folder. No AppData junk. No Guard. No auto-start. |

---

## Demo

> Drop a short screen recording here as `docs/demo.gif` (optional).

```text
  ┌─ Goal ─────────────┐  ┌─ Terminal ─────────────────────┐
  │ ○ Lock one…        │  │ Snapshot                       │
  │ ○ Multi…           │  │   Keyboards: PT-BR + US        │
  │ ● Windows defaults │  │   Tray: SWITCHER ON            │
  └────────────────────┘  │ ────────── Log ────────────── │
  ┌─ Options ──────────┐  │ [05:10] Preflight: 0 fail…     │
  │ ☑ Purge tray [? ]  │  │ [05:10] Ghost cycle 1/2…       │
  │ ☐ Hide badge [? ]  │  │ [05:10] Health: OK             │
  └────────────────────┘  └────────────────────────────────┘
         [ Apply ]  [ Verify ]     >> Show Terminal (docked)
```

**Live badges** (update as the repo grows):

<p align="center">
  <a href="https://star-history.com/#Luckisugar/WinKBLangTool&Date">
    <img src="https://api.star-history.com/svg?repos=Luckisugar/WinKBLangTool&type=Date" alt="Star History Chart" width="100%" />
  </a>
</p>

<p align="center">
  <a href="https://github.com/Luckisugar/WinKBLangTool/network/members">
    <img src="https://img.shields.io/github/forks/Luckisugar/WinKBLangTool?style=social" alt="Forks" />
  </a>
  &nbsp;
  <a href="https://github.com/Luckisugar/WinKBLangTool/stargazers">
    <img src="https://img.shields.io/github/stars/Luckisugar/WinKBLangTool?style=social" alt="Stars" />
  </a>
  &nbsp;
  <a href="https://github.com/Luckisugar/WinKBLangTool/issues">
    <img src="https://img.shields.io/github/issues/Luckisugar/WinKBLangTool" alt="Issues" />
  </a>
</p>

---

## Install

### Option A — clone

```bash
git clone https://github.com/Luckisugar/WinKBLangTool.git
cd WinKBLangTool
```

### Option B — ZIP

1. Open [Releases](https://github.com/Luckisugar/WinKBLangTool/releases) or **Code → Download ZIP**
2. Extract anywhere
3. Run `run.bat`

### Requirements

- **Windows 11** (build 22000+)
- **PowerShell 5.1+** (built-in)
- No extra installs. No package managers.

---

## Usage

1. Double-click **`run.bat`**
2. First run: pick **English (US)** or **Português (Brasil)**
3. Terminal starts **docked** (slim) → **Show Terminal** when you want the log show
4. Choose a **Goal** or **Preset**
5. Hit **Apply** (backup first) → read Terminal → **Verify** if needed

```powershell
# Force UI language from CLI
powershell -NoProfile -ExecutionPolicy Bypass -File .\WinKBLang.ps1 -UiLanguage pt-BR
powershell -NoProfile -ExecutionPolicy Bypass -File .\WinKBLang.ps1 -UiLanguage en-US
```

### Admin

- **[Admin] Run as Admin** elevates the **whole app** (needed for solid `.DEFAULT` / login-session fixes).
- A one-shot UAC helper does **not** elevate the open window — Preflight tells the truth.

---

## Presets

| Preset | What it does |
|--------|----------------|
| `en-us-pt-br` | English (US) + Portuguese (Brazil) keyboard, hotkeys off |
| `windows-defaults` | Soft-reset to auto-detected Windows language + default keyboard |
| `multi-en-us-us-and-pt-br` | Allowlist example |
| `hotkeys-off-only` | Hotkeys only |

Custom presets: **Save** in the app, or edit JSON — see [`presets/HOW_TO_WRITE_PRESETS.txt`](./presets/HOW_TO_WRITE_PRESETS.txt).

---

## How it works

### Ghost cycle (Purge tray)

For the **primary language**, temporarily add its **default** keyboard, then remove it again:

| Language | Default ghost cycled |
|----------|----------------------|
| `en-US` | US QWERTY `00000409` |
| `pt-PT` | Portuguese (Portugal) |
| `pt-BR` | Portuguese (Brazil) |
| … | mapped per language |

If your plan **keeps** that default layout, the cycle is skipped.

### Windows defaults

Detects (in order): UI override → UI culture → user language list → system locale → `en-US`.

Soft-applies language list, preload, substitutes, hotkeys, indicator.  
**Does not force** login `.DEFAULT` without a separate heavy confirmation.

### Known Windows 11 lie

Settings can show **1** keyboard while the tray offers **2**.  
That’s why “API clean” ≠ “tray clean” — health checks and the ghost cycle exist for that.

---

## Interface language / Idioma

| | |
|--|--|
| First run | Picker: **English (US)** / **Português (Brasil)** |
| Saved as | `ui-language.txt` in the tool folder |
| Reset picker | Delete `ui-language.txt` |

---

## Português (Brasil)

Ferramenta para **travar layouts de teclado** no Windows 11, **matar fantasmas da bandeja** (ENG/US), e **voltar aos padrões do Windows** com detecção automática.

- Interface completa em **PT-BR**
- **Preflight**, Terminal, presets, purge na bandeja
- Desinstalação limpa: apague a pasta

```text
run.bat  →  escolha "Português (Brasil)"  →  Aplicar
```

---

## Project layout

```text
WinKBLangTool/
├── run.bat                 # launcher
├── WinKBLang.ps1           # entry (script-scope load)
├── VERSION
├── LICENSE                 # MIT
├── README.md
├── CHANGELOG.md
├── presets/                # JSON + HOW_TO
├── src/
│   ├── core/               # Preflight, Apply, Ghost, Defaults, Health…
│   ├── ui/                 # WinForms + language picker
│   └── i18n/               # en-US.psd1 · pt-BR.psd1
└── backups/                # created at runtime (gitignored)
```

Runtime-only (not committed): `last-apply.txt`, `ui-language.txt`, `backups/`, `last-error.txt`.

---

## Uninstall

Delete the folder.  

Windows keeps whatever keyboard settings you applied.  
No services, no scheduled tasks, no AppData parasites.

---

## Disclaimer

Changing input settings can affect typing until fixed.  
A backup is written under `backups/` before Apply.  
Admin is recommended for login-session (`.DEFAULT`) work.

---

## Star History

[![Star History Chart](https://api.star-history.com/svg?repos=Luckisugar/WinKBLangTool&type=Date)](https://star-history.com/#Luckisugar/WinKBLangTool&Date)

---

## License

[MIT](./LICENSE) © [Luckisugar](https://github.com/Luckisugar)

---

<div align="center">

**If this fixed your tray, drop a star** ⭐  

[![Star](https://img.shields.io/github/stars/Luckisugar/WinKBLangTool?style=social)](https://github.com/Luckisugar/WinKBLangTool)

Made with spite toward phantom US layouts · Powered by Preflight + Terminal honesty

</div>

<div align="center">

# WinKBLang

### Windows 11 keyboard & language layout tool

Why won't my language settings stay like i told them to????
Lock keyboard settings. Kill phantom tray switchers. Optional reset to Windows defaults.

[![Windows 11](https://img.shields.io/badge/Windows-11-0078D6?style=for-the-badge&logo=windows&logoColor=white)](https://www.microsoft.com/windows)
[![PowerShell](https://img.shields.io/badge/PowerShell-5.1%2B-5391FE?style=for-the-badge&logo=powershell&logoColor=white)](https://learn.microsoft.com/powershell/)
[![License: MIT](https://img.shields.io/badge/License-MIT-22c55e?style=for-the-badge)](./LICENSE)
[![UI](https://img.shields.io/badge/UI-EN%20%7C%20PT--BR-f59e0b?style=for-the-badge)](#-interface-language--idioma)
[![GitHub stars](https://img.shields.io/github/stars/Luckisugar/WinKBLangTool?style=for-the-badge)](https://github.com/Luckisugar/WinKBLangTool/stargazers)

**Windows 11 only.** Built and tested for **Windows 11** (build 22000+). Other Windows versions are **not supported** and may fail or behave incorrectly.

**Author:** [Luckisugar](https://github.com/Luckisugar) · **Repo:** [Luckisugar/WinKBLangTool](https://github.com/Luckisugar/WinKBLangTool)

[Features](#-features) · [Install](#-install) · [Usage](#-usage) · [Presets](#-presets) · [How it works](#-how-it-works) · [PT-BR](#-português-brasil) · [Uninstall](#-uninstall) · [Releases / EXE](#-releases--one-click-exe)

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

## Screenshots

<p align="center">
  <img src="docs/demo-expanded.png" alt="WinKBLang expanded — full UI + Terminal" width="90%" />
  <br />
  <em>Expanded — controls + Terminal (snapshot + log)</em>
</p>

<p align="center">
  <img src="docs/demo-docked.png" alt="WinKBLang docked — slim PT-BR UI" width="42%" />
  <br />
  <em>Docked by default — slim window, PT-BR UI, Show Terminal bar</em>
</p>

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

## Platform

| Supported | Not supported |
|-----------|----------------|
| **Windows 11** (build **22000+**) | Windows 10 / 8 / 7, Server (untested), other OS |

This tool was **developed for Windows 11**. APIs, the modern language bar, and Preflight assume Win11. It **might not work** elsewhere — don’t expect it to.

---

## Install

### Option A — clone

```bash
git clone https://github.com/Luckisugar/WinKBLangTool.git
cd WinKBLangTool
```

### Option B — ZIP / Release

1. Open **[Releases](https://github.com/Luckisugar/WinKBLangTool/releases)** or **Code → Download ZIP**
2. Extract anywhere
3. Run `run.bat` (or the release `.exe` when published)

### Requirements

- **Windows 11**
- **PowerShell 5.1+** (built-in)
- No extra installs. No package managers.

---

## Usage

1. Double-click **`run.bat`**
2. First run: pick **English (US)** or **Português (Brasil)**
3. Terminal starts **docked** (slim) → **Show Terminal** for the full log
4. Choose a **Goal** or **Preset**
5. **Apply** (backup first) → read Terminal → **Verify** if needed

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

Ferramenta para **travar layouts de teclado** no **Windows 11**, **matar fantasmas da bandeja** (ENG/US), e **voltar aos padrões do Windows** com detecção automática.

- Interface completa em **PT-BR**
- **Preflight**, Terminal, presets, purge na bandeja
- Desenvolvido para **Windows 11** — outros sistemas **não são suportados**
- Desinstalação limpa: apague a pasta

```text
run.bat  →  escolha "Português (Brasil)"  →  Aplicar
```

---

## Releases / one-click EXE

Yes — a **double-click EXE launcher** is supported.

| File | What it does |
|------|----------------|
| **`WinKBLang.exe`** | Tiny native launcher → starts `WinKBLang.ps1` with Bypass (no console required) |
| **`run.bat`** | Same idea, always works if EXE is blocked |

**Important:** keep the EXE **inside the tool folder** (next to `WinKBLang.ps1` + `src/` + `presets/`). It is **not** a single-file blob that embeds the whole app — it just starts PowerShell cleanly for end users.

Build a portable pack locally:

```text
dist/WinKBLang-v0.3.0/     ← full tool + WinKBLang.exe
dist/WinKBLang-v0.3.0.zip  ← ready for GitHub Release upload
```

Publish: [Releases](https://github.com/Luckisugar/WinKBLangTool/releases) → upload the ZIP.

---

## Uninstall

Delete the folder.  

Windows keeps whatever keyboard settings you applied.  
No services, no scheduled tasks, no AppData parasites.

Runtime-only files (safe to delete with the folder): `last-apply.txt`, `ui-language.txt`, `backups/`, `last-error.txt`.

---

## Disclaimer

Changing input settings can affect typing until fixed.  
A backup is written under `backups/` before Apply.  
Admin is recommended for login-session (`.DEFAULT`) work.

---

## Star History

[![Star History Chart](https://api.star-history.com/svg?repos=Luckisugar/WinKBLangTool&type=Date)](https://star-history.com/#Luckisugar/WinKBLangTool&Date)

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

## License

[MIT](./LICENSE) © [Luckisugar](https://github.com/Luckisugar)

---

<div align="center">

**If this fixed your tray, drop a star** ⭐  

[![Star](https://img.shields.io/github/stars/Luckisugar/WinKBLangTool?style=social)](https://github.com/Luckisugar/WinKBLangTool)

Made with spite toward phantom US layouts · Powered by Preflight + Terminal honesty

</div>

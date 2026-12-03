# WinBootTruth

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Platform](https://img.shields.io/badge/platform-Windows%2010%2F11-0078D6)](#)
[![PowerShell](https://img.shields.io/badge/PowerShell-5.1%2B-5391FE)](#)
[![Version](https://img.shields.io/badge/version-0.1.1-informational)](VERSION)

**See what really starts with Windows** — beyond Task Manager’s Startup apps list.

Dark Win11 Task Manager aesthetic. Portable folder: **delete the folder = uninstall**.

---

## Table of contents

- [Why](#why)
- [Features](#features)
- [Run](#run)
- [Requirements](#requirements)
- [Safety](#safety)
- [Language](#language)
- [License](#license)

## Why

Task Manager → Startup only shows part of the picture. Apps still launch via:

- Registry Run / RunOnce / policy keys  
- Startup folders  
- Scheduled tasks (logon/boot)  
- Automatic services  
- Winlogon, IFEO, WMI, UWP startup, and more  

WinBootTruth scans those sources and lets you **disable / enable** (with backup), **learn how**, **add** a startup, and **end** a process that is running right now.

## Features

| | |
|---|---|
| Deep scan | Run keys, Startup folders, tasks, services, Winlogon, IFEO, WMI, UWP… |
| Disable / Enable | Confirm + backup under `backups\` + `disabled-state.json` |
| How to disable | Teach dialog when one-click is unsafe |
| Add startup | HKCU Run key or Startup folder `.lnk` |
| Running + End task | Status + kill process (does not alone stop next boot) |
| Filter / group | Hide Windows/Microsoft noise by default; group by type / publisher / running |
| Preflight + Log | Collapsed activity log; elevation button when needed |

## Run

```bat
run.bat
```

or:

```bat
powershell -NoProfile -ExecutionPolicy Bypass -File WinBootTruth.ps1
```

Use **Run as Administrator** in the toolbar for HKLM / many services / system tasks.

## Requirements

- Windows 10 / 11  
- PowerShell 5.1+ (built-in)  
- No extra installs  

## Safety

- Confirmations before disable / end task  
- Extra warning for services  
- Winlogon core values are view / teach-only  
- Backups stay inside the tool folder  

## Language

First run picks **en-US** or **pt-BR** (`ui-language.txt` in the tool folder).

## License

MIT — [Luckisugar](https://github.com/Luckisugar)

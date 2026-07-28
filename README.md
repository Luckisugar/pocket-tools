<div align="center">

# YTtoFile

### YouTube / Shorts / Music → MP3 or MP4

Paste a link. Pick a format. Download.  
No shady websites. No ads. Runs on **your** PC.

[![Windows](https://img.shields.io/badge/Windows-10%2F11-0078D6?style=for-the-badge&logo=windows&logoColor=white)](https://www.microsoft.com/windows)
[![PowerShell](https://img.shields.io/badge/PowerShell-5.1%2B-5391FE?style=for-the-badge&logo=powershell&logoColor=white)](https://learn.microsoft.com/powershell/)
[![License: MIT](https://img.shields.io/badge/License-MIT-22c55e?style=for-the-badge)](./LICENSE)
[![UI](https://img.shields.io/badge/UI-EN%20%7C%20PT--BR-f59e0b?style=for-the-badge)](#-interface-language--idioma)
[![GitHub stars](https://img.shields.io/github/stars/Luckisugar/YTtoFile?style=for-the-badge)](https://github.com/Luckisugar/YTtoFile/stargazers)

**Author:** [Luckisugar](https://github.com/Luckisugar) · **Repo:** [Luckisugar/YTtoFile](https://github.com/Luckisugar/YTtoFile)

[Features](#-features) · [Install](#-install) · [Usage](#-usage) · [Dependencies](#-dependencies) · [PT-BR](#-português-brasil) · [Uninstall](#-uninstall) · [Disclaimer](#-disclaimer)

</div>

---

## Why this exists

Online “YouTube to MP3” sites are slow, ad-infested, and sketchy.

**YTtoFile** is a small portable Windows GUI on top of **yt-dlp** + **ffmpeg** (+ **Deno** for modern YouTube extraction).  
Downloads stay on your machine. Delete the folder = uninstall.

---

## Features

| | |
|:--|:--|
| **MP3 / MP4** | Audio extract or video download |
| **Quality presets** | High / medium audio; best / 1080 / 720 / 480 video |
| **Windows-friendly MP4** | Prefers **H.264 + AAC** so Movies & TV actually opens the file |
| **Preflight** | Checks OS, PowerShell, write access, network, yt-dlp, ffmpeg, Deno |
| **Log dock** | Side log, **collapsed by default** — only opens when you press **Show Log** |
| **EN + PT-BR** | First-run language picker; saved in `ui-language.txt` |
| **No console spam** | `run.bat` / `launch.vbs` start the GUI **hidden** (no black terminal) |
| **Portable** | Everything under one folder; deps install into `vendor\` |
| **Clean uninstall** | Delete the folder. No AppData. No services. |

---

## Install

### Supported way — `git clone` (recommended)

Windows **Smart App Control / SmartScreen** treats **ZIP / Release downloads from the internet** as untrusted (scripts, VBS, unsigned EXEs). That is a Microsoft rule — not something this tool can “turn off” for free.

**Clone avoids that mark**, so the normal user path is:

```powershell
git clone https://github.com/Luckisugar/YTtoFile.git
cd YTtoFile
.\run.bat
```

Need Git? [git-scm.com](https://git-scm.com/download/win) (or `winget install Git.Git`).

First run:

1. Pick **English** or **Portugues (Brasil)**
2. If deps are missing, accept **Install deps** (yt-dlp + ffmpeg + Deno into `vendor\` — no admin, ~100MB+)

### Not recommended — Download ZIP / Releases

Zip/Release files from GitHub are flagged as **from the internet**. Windows may **block** `run.bat` / `launch.vbs` / scripts before the app even starts. There is **no free Authenticode certificate** that makes SmartScreen show a trusted publisher name (e.g. “drigotine”) for random GitHub tools — that requires a **paid** code-signing cert from a CA. This project does **not** ship a paid-signed binary.

Use **`git clone`** instead.

---

## Usage

1. Paste a YouTube / Shorts / Music URL  
2. Choose **mp3** or **mp4** + quality  
3. (Optional) change **Save to** folder  
4. **Download**  
5. Open the log only if you want it: **Show Log**

Files default to the tool’s `output\` folder.

### Tools menu

- Update yt-dlp  
- Install Deno  
- Install / repair all deps  
- Re-check readiness  
- Change language (restart to apply)

---

## Dependencies

Bundled **on first install** into `vendor\` (not committed to git):

| Tool | Role |
|------|------|
| [yt-dlp](https://github.com/yt-dlp/yt-dlp) | Fetches streams |
| [ffmpeg](https://ffmpeg.org/) | MP3 encode / MP4 merge |
| [Deno](https://deno.com/) | JS runtime for YouTube extraction (kills the “no JS runtime” warning) |

You need **Windows**, **PowerShell 5.1+**, and **network** for the first dep install and downloads.

---

## Interface language / Idioma

First launch asks for UI language. Preference is stored next to the tool as `ui-language.txt` (deleted with the folder).

Change later: **Tools → Change language…** then reopen the app.

---

## Português (Brasil)

**YTtoFile** baixa videos e audio do YouTube (incluindo Shorts / Music) para **MP3** ou **MP4**, no seu PC, sem site suspeito.

### Como instalar (certo)

```powershell
git clone https://github.com/Luckisugar/YTtoFile.git
cd YTtoFile
.\run.bat
```

**Nao use ZIP/Release do GitHub** se o Windows bloquear — isso e o Smart App Control / SmartScreen em arquivos “da internet”. Nao existe assinatura gratuita confiavel que coloque um nome de publisher (ex.: drigotine) nesses avisos. Caminho suportado = **git clone**.

1. Clone o repositorio  
2. Rode **`run.bat`**  
3. Escolha o idioma na primeira abertura  
4. Se pedir, instale as dependencias em `vendor\` (sem admin)  
5. Cole o link → **Baixar**

O **Log** fica **recolhido** por padrao. Use **Mostrar Log** so se quiser ver o detalhe.

Desinstalar = **apagar a pasta**.

---

## Uninstall

Delete the project folder.

That removes:

- the app  
- `vendor\` deps  
- `output\` downloads (if you left them there)  
- `ui-language.txt`  

Nothing is installed system-wide.

---

## Disclaimer

This tool is for **personal / legitimate** use. Respect YouTube’s Terms of Service and copyright law in your country.  
You are responsible for what you download.

YTtoFile is **not** affiliated with YouTube or Google.

---

## Credit

**Luckisugar** — [github.com/Luckisugar](https://github.com/Luckisugar)

Powered by the open-source projects **yt-dlp**, **ffmpeg**, and **Deno**.

---

## License

[MIT](./LICENSE) — free to use, modify, and share. Keep the copyright notice.

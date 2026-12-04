<div align="center">

# video-to-audio

### Pull audio out of huge videos for FL Studio / cleanup — offline

Interactive wizard. Nested folders. EN + PT-BR. WAV-friendly for Edison denoise.

[![Windows 11](https://img.shields.io/badge/Windows-11-0078D6?style=for-the-badge&logo=windows&logoColor=white)](https://www.microsoft.com/windows)
[![Python](https://img.shields.io/badge/Python-3.10%2B-3776AB?style=for-the-badge&logo=python&logoColor=white)](https://www.python.org/)
[![UI](https://img.shields.io/badge/UI-EN%20%7C%20PT--BR-f59e0b?style=for-the-badge)](#-usage)
[![GitHub stars](https://img.shields.io/github/stars/Luckisugar/video-to-audio?style=for-the-badge)](https://github.com/Luckisugar/video-to-audio/stargazers)

**Author:** [Luckisugar](https://github.com/Luckisugar) / ttv drigotine  
**Repo:** [video-to-audio](https://github.com/Luckisugar/video-to-audio)

[Features](#-features) · [Install](#-install) · [Usage](#-usage) · [Formats](#-supported-video-formats)

</div>

---

## Why this exists

Some recordings are **hundreds of GB**. Online converters choke.  
This tool extracts audio **locally** so you can clean noise in **FL Studio** without uploading your life to a random website.

---

## Features

| | |
|:--|:--|
| Interactive menus | Step-by-step with validation |
| Nested folders | Finds videos inside subfolders |
| Bulk or single | Per source folder |
| Safe naming | Fixed output patterns + overwrite protection |
| WAV default | Best for FL / Edison denoise |
| EN + PT-BR | Language on start |

---

## Install

- **Windows 11** (intended platform)  
- **Python 3.10+** from [python.org](https://www.python.org/downloads/)  

Optional:

```bash
pip install -r requirements.txt
```

On first run the tool can auto-install **imageio-ffmpeg** (bundled ffmpeg).

---

## Usage

1. Double-click **`START TOOL.bat`** (or `python -m video_to_audio`)  
2. Choose language: **English** or **Português (Brasil)**  
3. Put videos (or folders) in **`VIDEO IN`**  
4. Grab audio from **`AUDIO OUT`**  

---

## Supported video formats

`mp4` `mkv` `mov` `avi` `webm` `m4v` `wmv` `flv` `ts` `mpeg` `mpg` `3gp`

---

## Star History

[![Star History Chart](https://api.star-history.com/svg?repos=Luckisugar/video-to-audio&type=Date)](https://star-history.com/#Luckisugar/video-to-audio&Date)

---

<div align="center">

Offline extract · FL Studio friendly · [Luckisugar](https://github.com/Luckisugar)

</div>
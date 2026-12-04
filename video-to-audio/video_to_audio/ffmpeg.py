"""FFmpeg discovery, codec selection, and audio extraction."""

from __future__ import annotations

import shutil
import subprocess
import sys
from pathlib import Path

from .localization import LANG_EN, t
from .ui import stylize, C


def ensure_imageio_ffmpeg(lang: str = LANG_EN) -> str:
    try:
        import imageio_ffmpeg
    except ImportError:
        print(stylize(t("first_time_setup", lang), C.YELLOW))
        print(stylize(t("please_wait_setup", lang), C.DIM))
        subprocess.check_call(
            [sys.executable, "-m", "pip", "install", "imageio-ffmpeg", "-q"],
            stdout=subprocess.DEVNULL,
        )
        import imageio_ffmpeg

    return imageio_ffmpeg.get_ffmpeg_exe()


def find_ffmpeg(lang: str = LANG_EN) -> str:
    system = shutil.which("ffmpeg")
    if system:
        return system
    return ensure_imageio_ffmpeg(lang)


def codec_args(fmt: str) -> list[str]:
    if fmt == "wav":
        return ["-acodec", "pcm_s16le"]
    if fmt == "mp3":
        return ["-acodec", "libmp3lame", "-q:a", "2"]
    if fmt == "flac":
        return ["-acodec", "flac"]
    if fmt == "aac":
        return ["-acodec", "aac", "-b:a", "192k"]
    if fmt == "ogg":
        return ["-acodec", "libvorbis", "-q:a", "5"]
    raise ValueError(f"Unsupported format: {fmt}")


def extract_audio(video_path: Path, output_path: Path, fmt: str, overwrite: bool, lang: str = LANG_EN) -> None:
    output_path.parent.mkdir(parents=True, exist_ok=True)
    ffmpeg = find_ffmpeg(lang)
    cmd = [
        ffmpeg,
        "-hide_banner",
        "-loglevel",
        "error",
        "-y" if overwrite else "-n",
        "-i",
        str(video_path),
        "-vn",
        *codec_args(fmt),
        str(output_path),
    ]
    subprocess.run(cmd, check=True)
    if not output_path.exists():
        raise RuntimeError("ffmpeg finished but the output file was not created.")

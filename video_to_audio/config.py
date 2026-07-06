"""Configuration, constants, and runtime tool directory helpers."""

from __future__ import annotations

from pathlib import Path
from typing import Final

# Folder and naming constants
VIDEO_IN_NAME: Final[str] = "VIDEO IN"
AUDIO_OUT_NAME: Final[str] = "AUDIO OUT"
AUDIO_SUFFIX: Final[str] = "-audios-extracted"
VERSION: Final[str] = "1.1.0"

# Supported video extensions (case-insensitive match on suffix)
VIDEO_EXTENSIONS: Final[set[str]] = {
    ".mp4", ".mkv", ".mov", ".avi", ".webm", ".m4v",
    ".wmv", ".flv", ".ts", ".mpeg", ".mpg", ".3gp",
}

# Output format choices: (extension, user-friendly label)
FORMAT_OPTIONS: Final[list[tuple[str, str]]] = [
    ("wav", "(recommended — lossless)"),
    ("mp3", "(smaller file, good quality)"),
    ("flac", "(lossless, smaller than WAV)"),
    ("aac", "(compact, modern)"),
    ("ogg", "(open format)"),
]

# Simple banner used on welcome and done screens
ASCII_BANNER: Final[str] = """
  >>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>
  >                                                        >
  >               V I D E O  -->  A U D I O                >
  >                                                        >
  >>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>"""


class C:
    """ANSI color / style codes (best-effort on Windows)."""
    RESET = "\033[0m"
    BOLD = "\033[1m"
    DIM = "\033[2m"
    CYAN = "\033[36m"
    GREEN = "\033[32m"
    YELLOW = "\033[33m"
    RED = "\033[31m"
    MAGENTA = "\033[35m"
    BLUE = "\033[34m"
    WHITE = "\033[97m"


# Runtime project root (sibling to VIDEO IN / AUDIO OUT).
# Must be set early by the entry script for correct defaults.
_TOOL_DIR: Path | None = None


def set_tool_dir(path: Path) -> None:
    """Set the tool's base directory (where VIDEO IN lives)."""
    global _TOOL_DIR
    _TOOL_DIR = path.resolve()


def get_tool_dir() -> Path:
    """Return the resolved tool directory. Falls back to cwd()."""
    if _TOOL_DIR is None:
        return Path.cwd()
    return _TOOL_DIR

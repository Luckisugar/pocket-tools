#!/usr/bin/env python3
"""Interactive video-to-audio extractor — by ttv drigotine.

Thin entry point for the modular package.
Run via: python video-to-audio.py   or   double-click START TOOL.bat
Also supports: python -m video_to_audio
"""

from __future__ import annotations

import sys
from pathlib import Path

# Compute the real tool directory (parent of this script) before importing the package.
# This ensures VIDEO IN / AUDIO OUT resolve correctly even when run directly.
TOOL_DIR = Path(__file__).resolve().parent

# Make the sibling package importable when executing this script directly
# (important for double-click / bat launcher without pip install).
if str(TOOL_DIR) not in sys.path:
    sys.path.insert(0, str(TOOL_DIR))

from video_to_audio.config import set_tool_dir
from video_to_audio.localization import LANG_EN, t
from video_to_audio.wizard import main as run_wizard

# Set the project root early so Session defaults and paths are correct.
set_tool_dir(TOOL_DIR)


def main() -> int:
    if len(sys.argv) > 1 and sys.argv[1] in {"-h", "--help"}:
        print(t("double_click_help", LANG_EN))
        print(t("tool_folder_label", LANG_EN) + str(TOOL_DIR))
        return 0
    return run_wizard()


if __name__ == "__main__":
    raise SystemExit(main())

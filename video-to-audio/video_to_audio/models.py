"""Dataclasses for the Video to Audio tool."""

from __future__ import annotations

from dataclasses import dataclass, field
from pathlib import Path

from .config import get_tool_dir, VIDEO_IN_NAME, AUDIO_OUT_NAME


@dataclass
class SourceFolder:
    path: Path
    label: str
    video_count: int


@dataclass
class ExtractionJob:
    video: Path
    output: Path
    display_name: str


@dataclass
class Session:
    video_in: Path = field(default_factory=lambda: get_tool_dir() / VIDEO_IN_NAME)
    audio_out: Path = field(default_factory=lambda: get_tool_dir() / AUDIO_OUT_NAME)
    history: list[str] = field(default_factory=list)
    selected_source: SourceFolder | None = None
    mode: str = ""
    selected_videos: list[Path] = field(default_factory=list)
    jobs: list[ExtractionJob] = field(default_factory=list)
    selected_format: str = "wav"
    overwrite_existing: bool = False
    skip_existing: bool = False
    language: str = "en"  # "en" or "pt"

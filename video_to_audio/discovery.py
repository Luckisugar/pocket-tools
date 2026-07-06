"""Video discovery, source folder grouping, and output path helpers."""

from __future__ import annotations

from pathlib import Path

from .config import AUDIO_SUFFIX, VIDEO_EXTENSIONS, VIDEO_IN_NAME
from .models import ExtractionJob, Session, SourceFolder


def is_video(path: Path) -> bool:
    return path.is_file() and path.suffix.lower() in VIDEO_EXTENSIONS


def find_videos_recursive(folder: Path) -> list[Path]:
    if not folder.is_dir():
        return []
    videos = [path for path in folder.rglob("*") if is_video(path)]
    return sorted(videos, key=lambda p: str(p.relative_to(folder)).lower())


def discover_source_folders(video_in: Path) -> list[SourceFolder]:
    sources: list[SourceFolder] = []

    loose = [p for p in video_in.iterdir() if is_video(p)]
    if loose:
        sources.append(SourceFolder(video_in, f"{VIDEO_IN_NAME} (root files)", len(loose)))

    for child in sorted(video_in.iterdir(), key=lambda p: p.name.lower()):
        if not child.is_dir():
            continue
        videos = find_videos_recursive(child)
        if videos:
            sources.append(SourceFolder(child, child.name, len(videos)))

    return sources


def relative_video_label(video: Path, source_root: Path) -> str:
    if video.parent == source_root:
        return video.name
    rel = video.relative_to(source_root)
    return str(rel)


def output_folder_name(source: SourceFolder) -> str:
    if source.path == source.path.parent / VIDEO_IN_NAME and source.label.endswith("(root files)"):
        return f"{VIDEO_IN_NAME}{AUDIO_SUFFIX}"
    return f"{source.path.name}{AUDIO_SUFFIX}"


def build_output_path(video: Path, source: SourceFolder, fmt: str, audio_out: Path) -> Path:
    out_dir = audio_out / output_folder_name(source)
    return out_dir / f"{video.stem}{AUDIO_SUFFIX}.{fmt}"


def build_jobs(session: Session) -> list[ExtractionJob]:
    source = session.selected_source
    assert source is not None

    jobs: list[ExtractionJob] = []
    for video in session.selected_videos:
        output = build_output_path(video, source, session.selected_format, session.audio_out)
        jobs.append(
            ExtractionJob(
                video=video,
                output=output,
                display_name=relative_video_label(video, source.path),
            )
        )
    return jobs

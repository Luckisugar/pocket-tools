#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""
RandomSlicer — DaVinci Resolve script
-------------------------------------
In-place random slice of clips on the current timeline.

Settings are remembered in a FIXED AppData path (Resolve often runs scripts
without a reliable __file__, so "next to script" was forgetting everything):

  %APPDATA%\\Blackmagic Design\\DaVinci Resolve\\Support\\Fusion\\Scripts\\Utility\\RandomSlicer_settings.json

Install:
  %APPDATA%\\Blackmagic Design\\DaVinci Resolve\\Support\\Fusion\\Scripts\\Utility\\
Run: Workspace → Scripts → RandomSlicer
"""

from __future__ import print_function

import os
import sys
import json
import random
import datetime

# ---------------------------------------------------------------------------
# Paths / settings persistence
# ---------------------------------------------------------------------------

def settings_path():
    """
    Always the same location — do NOT depend on __file__ (Resolve script host
    often has no usable __file__, which is why settings looked "forgotten").
    """
    appdata = os.environ.get("APPDATA")
    if not appdata:
        appdata = os.path.join(os.path.expanduser("~"), "AppData", "Roaming")
    folder = os.path.join(
        appdata,
        "Blackmagic Design",
        "DaVinci Resolve",
        "Support",
        "Fusion",
        "Scripts",
        "Utility",
    )
    try:
        if not os.path.isdir(folder):
            os.makedirs(folder)
    except Exception as ex:
        print("RandomSlicer: mkdir settings folder failed:", ex)
        folder = appdata
    return os.path.join(folder, "RandomSlicer_settings.json")


DEFAULTS = {
    "min_sec": 2.0,
    "max_sec": 4.0,
    "video_track": 1,
    "shuffle": False,
    "scope": "timeline_selected",  # timeline_selected | all_on_track
    "video_only": False,
    "new_timeline": False,
    "thin_enable": False,
    "thin_delete": 1,   # delete N ...
    "thin_every": 2,    # ... every M segments (must have delete < every)
    "seed": "",
}

def load_settings():
    path = settings_path()
    data = dict(DEFAULTS)
    try:
        if os.path.isfile(path):
            with open(path, "r", encoding="utf-8") as f:
                saved = json.load(f)
            if isinstance(saved, dict):
                for k, v in saved.items():
                    if k in DEFAULTS:
                        data[k] = v
            print("RandomSlicer: loaded settings ←", path)
        else:
            print("RandomSlicer: no settings file yet →", path)
    except Exception as ex:
        print("RandomSlicer: could not load settings:", ex)
    return data


def save_settings(settings):
    path = settings_path()
    out = dict(DEFAULTS)
    for k in DEFAULTS:
        if k in settings:
            out[k] = settings[k]
    try:
        with open(path, "w", encoding="utf-8") as f:
            json.dump(out, f, indent=2, sort_keys=True)
        # verify
        with open(path, "r", encoding="utf-8") as f:
            json.load(f)
        print("RandomSlicer: saved settings →", path)
        return True, path
    except Exception as ex:
        print("RandomSlicer: could not save settings:", ex)
        return False, path

# ---------------------------------------------------------------------------
# Resolve connection
# ---------------------------------------------------------------------------

_BMD = None


def _load_bmd():
    global _BMD
    if _BMD is not None:
        return _BMD
    try:
        if "bmd" in globals() and globals()["bmd"] is not None:
            _BMD = globals()["bmd"]
            return _BMD
    except Exception:
        pass
    try:
        import DaVinciResolveScript as dvr

        _BMD = dvr
        return _BMD
    except Exception:
        pass
    try:
        programdata = os.environ.get("PROGRAMDATA", r"C:\ProgramData")
        module_dir = os.path.join(
            programdata,
            "Blackmagic Design",
            "DaVinci Resolve",
            "Support",
            "Developer",
            "Scripting",
            "Modules",
        )
        if module_dir not in sys.path:
            sys.path.insert(0, module_dir)
        import DaVinciResolveScript as dvr

        _BMD = dvr
        return _BMD
    except Exception as ex:
        print("RandomSlicer: cannot load scripting module:", ex)
        return None


def get_resolve():
    bmd = _load_bmd()
    if not bmd:
        return None
    try:
        return bmd.scriptapp("Resolve")
    except Exception as ex:
        print("RandomSlicer: cannot connect to Resolve:", ex)
        return None


# ---------------------------------------------------------------------------
# Numbers / segments
# ---------------------------------------------------------------------------

def _to_float(val, default=0.0):
    try:
        if val is None or val == "":
            return default
        return float(val)
    except Exception:
        return default


def _to_int(val, default=0):
    try:
        if val is None or val == "":
            return default
        return int(float(val))
    except Exception:
        return default


def get_project_fps(project, timeline=None):
    fps = 0.0
    if timeline is not None:
        try:
            fps = _to_float(timeline.GetSetting("timelineFrameRate"), 0.0)
        except Exception:
            pass
    if fps <= 0:
        try:
            fps = _to_float(project.GetSetting("timelineFrameRate"), 0.0)
        except Exception:
            pass
    return fps if fps > 0 else 24.0


def get_mpi_fps(mpi, fallback_fps):
    try:
        props = mpi.GetClipProperty() or {}
        fps = _to_float(props.get("FPS") or props.get("Frame Rate"), 0.0)
        if fps > 0:
            return fps
    except Exception:
        pass
    return fallback_fps


def random_segments(total_frames, min_frames, max_frames, rng):
    """
    Split total_frames into contiguous random-length pieces.
    Returns list of (rel_start, rel_end_exclusive) half-open ranges.
    Sum of lengths == total_frames always.
    """
    if total_frames <= 0:
        return []

    min_frames = max(1, int(min_frames))
    max_frames = max(min_frames, int(max_frames))

    if total_frames <= min_frames:
        return [(0, total_frames)]

    segs = []
    pos = 0
    while pos < total_frames:
        remaining = total_frames - pos
        if remaining <= max_frames:
            segs.append((pos, total_frames))
            break

        length = rng.randint(min_frames, max_frames)
        leftover = remaining - length
        if 0 < leftover < min_frames:
            length = remaining - min_frames
            if length < 1:
                segs.append((pos, total_frames))
                break

        segs.append((pos, pos + length))
        pos += length

    return segs


# ---------------------------------------------------------------------------
# Timeline helpers
# ---------------------------------------------------------------------------

def mpi_key(mpi):
    if mpi is None:
        return None
    for meth in ("GetMediaId", "GetUniqueId"):
        try:
            fn = getattr(mpi, meth, None)
            if callable(fn):
                v = fn()
                if v:
                    return ("id", str(v))
        except Exception:
            pass
    try:
        props = mpi.GetClipProperty() or {}
        path = props.get("File Path") or ""
        name = mpi.GetName() if hasattr(mpi, "GetName") else ""
        return ("path", str(path), str(name))
    except Exception:
        return ("obj", id(mpi))


def item_key(item):
    try:
        track = None
        try:
            track = tuple(item.GetTrackTypeAndIndex() or [])
        except Exception:
            track = None
        return (track, item.GetStart(), item.GetEnd(), item.GetName())
    except Exception:
        return ("obj", id(item))


def get_item_video_track(item, fallback=1):
    try:
        info = item.GetTrackTypeAndIndex()
        if info and len(info) >= 2 and str(info[0]).lower() == "video":
            return int(info[1])
    except Exception:
        pass
    return fallback


def get_timeline_video_items(timeline, track_index):
    try:
        items = timeline.GetItemListInTrack("video", int(track_index)) or []
    except Exception:
        items = []
    decorated = []
    for it in items:
        try:
            start = it.GetStart()
        except Exception:
            start = 0
        decorated.append((start, it))
    decorated.sort(key=lambda x: x[0])
    return [it for _, it in decorated]


def get_all_video_items(timeline):
    out = []
    try:
        n = int(timeline.GetTrackCount("video") or 0)
    except Exception:
        n = 0
    for t in range(1, n + 1):
        out.extend(get_timeline_video_items(timeline, t))
    out.sort(key=lambda it: it.GetStart() if it else 0)
    return out


def timeline_item_source_range(item):
    """
    Returns (src_start_incl, src_end_incl, rec_start, dur_frames)
    Duration is always taken from the timeline item so A2 stays aligned.
    """
    src_start = int(item.GetSourceStartFrame())
    src_end = int(item.GetSourceEndFrame())
    rec_start = int(item.GetStart())
    try:
        dur = int(item.GetDuration())
    except Exception:
        dur = int(item.GetEnd()) - rec_start

    if dur <= 0:
        dur = max(1, src_end - src_start)

    # Normalize source end to inclusive spanning `dur` frames from src_start
    # Prefer src_start + dur - 1 so we always cover the on-timeline length
    src_end_incl = src_start + dur - 1

    # If reported range is clearly inclusive and matches duration, keep it
    if (src_end - src_start + 1) == dur:
        src_end_incl = src_end
    elif (src_end - src_start) == dur:
        src_end_incl = src_end - 1

    return src_start, src_end_incl, rec_start, dur


def describe_item(item, fps):
    name = "?"
    try:
        name = item.GetName() or "?"
    except Exception:
        pass
    try:
        dur = int(item.GetDuration())
    except Exception:
        dur = 0
    sec = dur / float(fps) if fps > 0 else 0
    track = get_item_video_track(item, 1)
    try:
        start = int(item.GetStart())
    except Exception:
        start = 0
    return "%s  |  V%d  |  %.1fs  |  frame %d" % (name, track, sec, start)


def item_fingerprint(item):
    """Stable identity for a timeline clip (survives refresh)."""
    if item is None:
        return None
    try:
        st = int(item.GetStart())
        try:
            dur = int(item.GetDuration())
        except Exception:
            dur = max(1, int(item.GetEnd()) - st)
        name = item.GetName() or ""
        track = get_item_video_track(item, 1)
        mid = None
        try:
            mpi = item.GetMediaPoolItem()
            mid = mpi_key(mpi)
        except Exception:
            pass
        return {
            "start": st,
            "dur": dur,
            "end": st + dur,
            "name": name,
            "track": track,
            "media": mid,
        }
    except Exception:
        return None


def find_item_by_fingerprint(timeline, fp):
    """Re-locate a timeline item by start frame + track (+ name/media)."""
    if not fp or timeline is None:
        return None
    track = int(fp.get("track") or 1)
    start = int(fp.get("start") or -1)
    name = fp.get("name") or ""
    media = fp.get("media")

    candidates = get_timeline_video_items(timeline, track)
    # 1) exact start match
    exact = []
    for it in candidates:
        try:
            if int(it.GetStart()) == start:
                exact.append(it)
        except Exception:
            pass
    if len(exact) == 1:
        return exact[0]
    if len(exact) > 1:
        for it in exact:
            try:
                if (it.GetName() or "") == name:
                    return it
            except Exception:
                pass
        return exact[0]

    # 2) media + nearest start
    if media is not None:
        best = None
        best_dist = None
        for it in candidates:
            try:
                if mpi_key(it.GetMediaPoolItem()) != media:
                    continue
                dist = abs(int(it.GetStart()) - start)
                if best is None or dist < best_dist:
                    best = it
                    best_dist = dist
            except Exception:
                pass
        if best is not None and best_dist is not None and best_dist < 5:
            return best

    # 3) name + nearest start
    if name:
        best = None
        best_dist = None
        for it in candidates:
            try:
                if (it.GetName() or "") != name:
                    continue
                dist = abs(int(it.GetStart()) - start)
                if best is None or dist < best_dist:
                    best = it
                    best_dist = dist
            except Exception:
                pass
        if best is not None and best_dist is not None and best_dist < 5:
            return best

    return None


def get_selected_timeline_clip(timeline):
    """
    Active clip under playhead / last clicked (GetCurrentVideoItem).
    Prefer this only when playhead is actually ON that clip.
    """
    if timeline is None:
        return None
    try:
        item = timeline.GetCurrentVideoItem()
        if item is None:
            return None
        # Sanity: playhead should fall inside the clip's record range
        try:
            tc = timeline.GetCurrentTimecode()
            # If we can't parse timecode, still trust the item
            start = int(item.GetStart())
            try:
                dur = int(item.GetDuration())
            except Exception:
                dur = max(1, int(item.GetEnd()) - start)
            # GetCurrentVideoItem is still the best official signal
            _ = (tc, start, dur)
        except Exception:
            pass
        return item
    except Exception as ex:
        print("RandomSlicer: GetCurrentVideoItem failed:", ex)
    return None


def resolve_items_for_scope(timeline, media_pool, scope, track_index, pinned_fp=None):
    """
    Return list of TimelineItems to slice.
    Default: ONE clip — the pinned fingerprint (from Refresh) or active clip.
    Never returns the whole track unless scope is all_on_track.
    """
    scope = scope or "timeline_selected"
    track_index = int(track_index or 1)

    if scope == "all_on_track":
        items = get_timeline_video_items(timeline, track_index)
        return items, None

    # Prefer pinned selection (what user confirmed in the UI)
    if pinned_fp:
        found = find_item_by_fingerprint(timeline, pinned_fp)
        if found is not None:
            return [found], None
        return (
            [],
            "Pinned clip not found on the timeline anymore "
            "(it may have been moved/deleted).\n"
            "Click the clip again and press Refresh.",
        )

    cur = get_selected_timeline_clip(timeline)
    if cur is not None:
        return [cur], None

    return (
        [],
        "No timeline clip is selected.\n\n"
        "1. Click ONE clip on the timeline (highlight it)\n"
        "2. Put the playhead on that clip\n"
        "3. Press Refresh\n"
        "4. Press Slice",
    )
def build_segments_for_item(item, min_sec, max_sec, fps, rng):
    mpi = item.GetMediaPoolItem()
    if mpi is None:
        return [], "no media pool item"

    src_start, src_end_incl, rec_start, dur = timeline_item_source_range(item)
    if dur <= 0:
        return [], "zero duration"

    clip_fps = get_mpi_fps(mpi, fps)
    min_f = max(1, int(round(min_sec * clip_fps)))
    max_f = max(min_f, int(round(max_sec * clip_fps)))

    rel = random_segments(dur, min_f, max_f, rng)
    infos = []
    for a, b in rel:  # half-open
        length = b - a
        if length <= 0:
            continue
        infos.append(
            {
                "mediaPoolItem": mpi,
                "startFrame": int(src_start + a),
                "endFrame": int(src_start + a + length - 1),  # inclusive
                "length": int(length),
            }
        )

    # Safety: force total length == dur
    total = sum(s["length"] for s in infos)
    if infos and total != dur:
        # stretch last segment
        diff = dur - total
        infos[-1]["endFrame"] += diff
        infos[-1]["length"] += diff

    return infos, None


def thin_segments(segs, delete_n, every_m):
    """
    Delete `delete_n` segments out of every `every_m` segments (keep the rest).

    Examples (delete first N of each window of M):
      delete 1 every 2: [0,1,2,3,4,5] → [1,3,5]     (half kept)
      delete 1 every 3: [0,1,2,3,4,5] → [1,2,4,5]
      delete 2 every 3: [0,1,2,3,4,5] → [2,5]

    Requires delete_n < every_m so each window keeps at least 1 piece.
    delete 1 every 1 is invalid (would delete everything).
    """
    if not segs:
        return list(segs)
    try:
        delete_n = int(delete_n)
        every_m = int(every_m)
    except Exception:
        return list(segs)
    if every_m < 2 or delete_n < 1 or delete_n >= every_m:
        # Invalid ratio — leave all segments alone (caller should validate UI)
        print(
            "RandomSlicer: thin ignored (need 1 ≤ delete < every, every ≥ 2); got delete=%s every=%s"
            % (delete_n, every_m)
        )
        return list(segs)

    out = []
    for i in range(0, len(segs), every_m):
        window = segs[i : i + every_m]
        # drop the first delete_n of each full/partial window
        kept = window[delete_n:]
        # short tail window: if delete would wipe it, keep the last piece
        if not kept and window:
            kept = [window[-1]]
        out.extend(kept)
    return out


def append_one(media_pool, info):
    """Append a single clipInfo; return list of TimelineItems or []."""
    try:
        result = media_pool.AppendToTimeline([info])
        if result:
            return list(result)
        return []
    except Exception as ex:
        print("RandomSlicer: AppendToTimeline exception:", ex)
        return []


def timeline_item_record_end(item):
    """
    Next free record frame after this timeline item (no gap).
    Prefer Start+Duration (authoritative). Fall back to GetEnd().
    """
    try:
        start = int(item.GetStart())
        dur = int(item.GetDuration())
        if dur > 0:
            return start + dur
    except Exception:
        pass
    try:
        return int(item.GetEnd())
    except Exception:
        return None


def place_segments(media_pool, segments, record_start, track_index, video_only):
    """
    Place segments back-to-back with ZERO frame gaps.
    Advances using Resolve's actual placed duration (not our estimate),
    which fixes micro-gaps from inclusive/exclusive endFrame mismatches.
    """
    if not segments:
        return 0, int(record_start)

    pos = int(record_start)
    placed = 0

    for seg in segments:
        length = max(1, int(seg["length"]))
        # Resolve example uses inclusive endFrame (0..23 = 24 frames)
        info = {
            "mediaPoolItem": seg["mediaPoolItem"],
            "startFrame": int(seg["startFrame"]),
            "endFrame": int(seg["endFrame"]),
            "recordFrame": int(pos),
            "trackIndex": int(track_index),
            "mediaType": 1,
        }

        result_items = append_one(media_pool, info)

        if not result_items and not video_only:
            info.pop("mediaType", None)
            result_items = append_one(media_pool, info)

        # If inclusive end failed oddly, retry with exclusive-style end
        if not result_items:
            info2 = {
                "mediaPoolItem": seg["mediaPoolItem"],
                "startFrame": int(seg["startFrame"]),
                "endFrame": int(seg["startFrame"]) + length,  # exclusive attempt
                "recordFrame": int(pos),
                "trackIndex": int(track_index),
                "mediaType": 1,
            }
            result_items = append_one(media_pool, info2)

        if not result_items:
            print(
                "RandomSlicer: PLACE FAILED @ record=%s start=%s end=%s track=V%s"
                % (pos, seg["startFrame"], seg["endFrame"], track_index)
            )
            return placed, pos

        item = result_items[0]
        next_pos = timeline_item_record_end(item)
        if next_pos is None or next_pos <= pos:
            # last resort: our length
            next_pos = pos + length
        pos = int(next_pos)
        placed += 1

    return placed, pos


def compact_items_in_range(media_pool, timeline, track_index, range_start, range_end):
    """
    Re-pack ONLY timeline items whose start falls in [range_start, range_end).
    Never touches clips outside that window (protects already-finished work
    earlier/later on the same track).
    """
    range_start = int(range_start)
    range_end = int(range_end)
    if range_end <= range_start:
        return 0

    items = get_timeline_video_items(timeline, track_index)
    targets = []
    for it in items:
        try:
            st = int(it.GetStart())
        except Exception:
            continue
        # only items that begin inside our slice window
        if st >= range_start and st < range_end:
            targets.append(it)

    if len(targets) < 2:
        return 0

    origin = int(targets[0].GetStart())
    plan = []
    gaps_found = 0
    prev_end = None

    for it in targets:
        try:
            mpi = it.GetMediaPoolItem()
            if mpi is None:
                continue
            ss = int(it.GetSourceStartFrame())
            se = int(it.GetSourceEndFrame())
            st = int(it.GetStart())
            try:
                dur = int(it.GetDuration())
            except Exception:
                dur = max(1, int(it.GetEnd()) - st)

            if prev_end is not None and st > prev_end:
                gaps_found += st - prev_end

            if (se - ss + 1) == dur:
                se_incl = se
            elif (se - ss) == dur:
                se_incl = se - 1
            else:
                se_incl = ss + max(1, dur) - 1

            plan.append(
                {
                    "mpi": mpi,
                    "startFrame": ss,
                    "endFrame": se_incl,
                    "length": max(1, dur),
                }
            )
            prev_end = st + dur
        except Exception as ex:
            print("RandomSlicer: compact-range skip:", ex)

    if not plan or gaps_found <= 0:
        if gaps_found <= 0:
            print(
                "RandomSlicer: compact range [%s,%s) V%s — no gaps"
                % (range_start, range_end, track_index)
            )
        return 0

    print(
        "RandomSlicer: compact range [%s,%s) V%s — closing %d frame gap(s), %d clips"
        % (range_start, range_end, track_index, gaps_found, len(plan))
    )

    try:
        timeline.DeleteClips(targets, False)
    except TypeError:
        timeline.DeleteClips(targets)
    except Exception as ex:
        print("RandomSlicer: compact-range delete failed:", ex)
        return 0

    pos = origin
    for seg in plan:
        info = {
            "mediaPoolItem": seg["mpi"],
            "startFrame": int(seg["startFrame"]),
            "endFrame": int(seg["endFrame"]),
            "recordFrame": int(pos),
            "trackIndex": int(track_index),
            "mediaType": 1,
        }
        result_items = append_one(media_pool, info)
        if not result_items:
            info["endFrame"] = int(seg["startFrame"]) + int(seg["length"])
            result_items = append_one(media_pool, info)
        if result_items:
            next_pos = timeline_item_record_end(result_items[0])
            pos = int(next_pos) if next_pos else pos + int(seg["length"])
        else:
            print("RandomSlicer: compact-range place failed @", pos)
            pos += int(seg["length"])

    return gaps_found


def restore_original_clip(media_pool, job):
    """Put the full original clip back if a slice partially failed."""
    info = {
        "mediaPoolItem": job["mpi"],
        "startFrame": int(job["src_start"]),
        "endFrame": int(job["src_end"]),
        "recordFrame": int(job["rec_start"]),
        "trackIndex": int(job["track"]),
        "mediaType": 1,
    }
    ok = bool(append_one(media_pool, info))
    print(
        "RandomSlicer: restore original @%s → %s"
        % (job["rec_start"], "OK" if ok else "FAILED")
    )
    return ok


def unlink_item(timeline, item):
    """Unlink video from any linked audio so DeleteClips won't eat gok/music."""
    try:
        linked = item.GetLinkedItems()
        if linked:
            # Unlink this item from its linked group
            group = [item] + list(linked)
            timeline.SetClipsLinked(group, False)
            print("RandomSlicer: unlinked %d related items" % len(group))
    except Exception as ex:
        print("RandomSlicer: unlink skipped:", ex)


def delete_item_safe(timeline, item):
    unlink_item(timeline, item)
    try:
        return bool(timeline.DeleteClips([item], False))
    except TypeError:
        try:
            return bool(timeline.DeleteClips([item]))
        except Exception as ex:
            print("RandomSlicer: DeleteClips failed:", ex)
            return False
    except Exception as ex:
        print("RandomSlicer: DeleteClips failed:", ex)
        return False


def slice_items(media_pool, timeline, items, settings, rng, fps):
    """
    In-place replace each timeline item with many short VIDEO segments.
    Plan all jobs first, then edit right→left. On place failure, restore
    the original clip so nothing silently vanishes.
    """
    fallback_track = int(settings["video_track"])
    video_only = bool(settings.get("video_only", False))
    # When checked: never touch audio tracks. When off: still try video-first.
    force_video_only = video_only

    # --- plan ---
    jobs = []
    for item in items:
        segs, err = build_segments_for_item(
            item, settings["min_sec"], settings["max_sec"], fps, rng
        )
        if err or not segs:
            print("RandomSlicer: skip plan:", err)
            continue

        if settings.get("shuffle"):
            rng.shuffle(segs)

        if settings.get("thin_enable"):
            before = len(segs)
            segs = thin_segments(
                segs,
                settings.get("thin_delete", 1),
                settings.get("thin_every", 2),
            )
            print(
                "RandomSlicer: thin %d→%d (delete %s every %s)"
                % (
                    before,
                    len(segs),
                    settings.get("thin_delete", 1),
                    settings.get("thin_every", 2),
                )
            )

        src_start, src_end, rec_start, dur = timeline_item_source_range(item)
        mpi = item.GetMediaPoolItem()
        track = get_item_video_track(item, fallback_track)

        jobs.append(
            {
                "item": item,
                "mpi": mpi,
                "segs": segs,
                "rec_start": int(rec_start),
                "track": int(track),
                "src_start": int(src_start),
                "src_end": int(src_end),
                "dur": int(dur),
                "name": item.GetName() if item else "?",
            }
        )
    total_segments = 0
    clips_processed = 0
    failed = []

    # When thinning, pack video left so the result is actually shorter
    pack_left = bool(settings.get("thin_enable"))

    if pack_left:
        # Delete all first (right→left), then place packed left→right
        jobs_by_start = sorted(jobs, key=lambda j: j["rec_start"])
        for job in sorted(jobs, key=lambda j: j["rec_start"], reverse=True):
            if not delete_item_safe(timeline, job["item"]):
                print("RandomSlicer: delete failed for", job["name"])
                failed.append(job["name"])
                job["segs"] = None  # skip place

        cursor = jobs_by_start[0]["rec_start"] if jobs_by_start else 0
        for job in jobs_by_start:
            if not job.get("segs"):
                continue
            print(
                "RandomSlicer: packing '%s' @%s V%s → %d pieces"
                % (job["name"], cursor, job["track"], len(job["segs"]))
            )
            placed, end = place_segments(
                media_pool,
                job["segs"],
                cursor,
                job["track"],
                force_video_only or video_only,
            )
            if placed < len(job["segs"]):
                print(
                    "RandomSlicer: only placed %d/%d for '%s'"
                    % (placed, len(job["segs"]), job["name"])
                )
                failed.append(job["name"])
                # still advance by what we got
            total_segments += placed
            clips_processed += 1
            cursor = end
            print(
                "RandomSlicer: OK '%s' → %d segments (packed)"
                % (job["name"], placed)
            )
    else:
        # Keep original timeline positions (right→left edits)
        for job in sorted(jobs, key=lambda j: j["rec_start"], reverse=True):
            print(
                "RandomSlicer: slicing '%s' @%s V%s → %d pieces"
                % (job["name"], job["rec_start"], job["track"], len(job["segs"]))
            )

            if not delete_item_safe(timeline, job["item"]):
                print("RandomSlicer: delete failed for", job["name"])
                failed.append(job["name"])
                continue

            placed, _end = place_segments(
                media_pool,
                job["segs"],
                job["rec_start"],
                job["track"],
                force_video_only or video_only,
            )

            if placed < len(job["segs"]):
                print(
                    "RandomSlicer: only placed %d/%d for '%s' — restoring original"
                    % (placed, len(job["segs"]), job["name"])
                )
                restore_original_clip(media_pool, job)
                failed.append(job["name"])
                continue

            total_segments += placed
            clips_processed += 1
            print(
                "RandomSlicer: OK '%s' → %d segments (%d frames)"
                % (job["name"], placed, job["dur"])
            )

    if failed:
        print("RandomSlicer: failed clips:", ", ".join(failed))

    # Close micro-gaps ONLY inside each sliced job's original window.
    # NEVER re-pack the whole track (that was rewriting earlier finished work).
    for job in jobs:
        if not job.get("segs"):
            continue
        try:
            # window: from original start through max(original end, placed end)
            r0 = int(job["rec_start"])
            r1 = r0 + max(int(job["dur"]), 1)
            # allow a little slack past original end for placement drift
            r1 = r1 + 2
            compact_items_in_range(
                media_pool, timeline, int(job["track"]), r0, r1
            )
        except Exception as ex:
            print("RandomSlicer: range compact failed for", job.get("name"), ex)

    return clips_processed, total_segments, failed

def slice_new_timeline(project, media_pool, items, settings, rng, fps):
    all_segs = []
    for item in items:
        segs, err = build_segments_for_item(
            item, settings["min_sec"], settings["max_sec"], fps, rng
        )
        if err or not segs:
            continue
        all_segs.extend(segs)

    if settings.get("shuffle"):
        rng.shuffle(all_segs)

    if settings.get("thin_enable"):
        all_segs = thin_segments(
            all_segs,
            settings.get("thin_delete", 1),
            settings.get("thin_every", 2),
        )

    if not all_segs:
        return 0, 0, "No segments generated."
    name = "RandomSlicer_%s" % datetime.datetime.now().strftime("%H%M%S")
    new_tl = None
    for attempt in range(1, 30):
        trial = name if attempt == 1 else "%s_%02d" % (name, attempt)
        new_tl = media_pool.CreateEmptyTimeline(trial)
        if new_tl:
            name = trial
            break
    if not new_tl:
        return 0, 0, "Could not create new timeline."

    project.SetCurrentTimeline(new_tl)
    start = 0
    try:
        start = int(new_tl.GetStartFrame())
    except Exception:
        start = 0

    placed = place_segments(
        media_pool,
        all_segs,
        start,
        1,
        bool(settings.get("video_only")),
    )
    return len(items), placed, None


# ---------------------------------------------------------------------------
# UI
# ---------------------------------------------------------------------------

def show_message(title, text):
    print("[%s] %s" % (title, text))
    try:
        import tkinter as tk
        from tkinter import messagebox

        root = tk.Tk()
        root.withdraw()
        try:
            root.attributes("-topmost", True)
        except Exception:
            pass
        messagebox.showinfo(title, text)
        root.destroy()
    except Exception:
        pass


def prompt_and_run(project, media_pool, timeline, fps, saved):
    """
    Main UI. Targets the active timeline clip (GetCurrentVideoItem).
    Returns settings with '_items', or None if cancelled.
    """
    try:
        import tkinter as tk
        from tkinter import ttk, messagebox
    except Exception as ex:
        print("tkinter unavailable:", ex)
        return None

    result = {"ok": False}
    # Pinned target from Refresh — Slice re-finds THIS clip only (not whole track)
    live = {"items": [], "fp": None}

    root = tk.Tk()
    root.title("RandomSlicer")
    root.resizable(False, False)
    try:
        root.attributes("-topmost", True)
    except Exception:
        pass

    frm = ttk.Frame(root, padding=12)
    frm.grid(row=0, column=0, sticky="nsew")

    ttk.Label(
        frm,
        text="Tool to auto cut one or more clips into even more clips.",
    ).grid(row=0, column=0, columnspan=2, sticky="w", pady=(0, 8))

    # --- target clip panel (primary UX) ---
    target_frame = ttk.LabelFrame(frm, text="Target clip (only this gets sliced)", padding=8)
    target_frame.grid(row=1, column=0, columnspan=2, sticky="ew", pady=(0, 8))

    target_var = tk.StringVar(value="(none)")
    target_lbl = ttk.Label(
        target_frame,
        textvariable=target_var,
        font=("Segoe UI", 10, "bold"),
        wraplength=420,
        justify="left",
    )
    target_lbl.grid(row=0, column=0, columnspan=2, sticky="w")

    hint_var = tk.StringVar(
        value="Click the clip on the timeline, press Refresh, then Slice."
    )
    ttk.Label(target_frame, textvariable=hint_var, foreground="#555").grid(
        row=1, column=0, columnspan=2, sticky="w", pady=(4, 0)
    )

    scope_var = tk.StringVar(value=str(saved.get("scope") or "timeline_selected"))
    track_var = tk.StringVar(value=str(saved.get("video_track", 1)))

    def refresh_target():
        try:
            tr = int(float(track_var.get().replace(",", ".")))
        except Exception:
            tr = 1

        if scope_var.get() == "all_on_track":
            live["fp"] = None
            items, err = resolve_items_for_scope(
                timeline, media_pool, "all_on_track", tr, None
            )
            live["items"] = items or []
            if items:
                target_var.set("%d clip(s) on V%d" % (len(items), tr))
                hint_var.set(
                    "WARNING: will slice EVERY clip on V%d (left side too)." % tr
                )
            else:
                target_var.set("(no clips on that track)")
                hint_var.set(err.replace("\n", " ") if err else "")
            return

        # Selected mode: read active clip and PIN its identity
        items, err = resolve_items_for_scope(
            timeline, media_pool, "timeline_selected", tr, None
        )
        if not items:
            live["items"] = []
            live["fp"] = None
            target_var.set("(no clip selected)")
            hint_var.set(
                (err or "Click a clip, put playhead on it, then Refresh.").replace(
                    "\n", " "
                )
            )
            return

        item = items[0]
        fp = item_fingerprint(item)
        live["fp"] = fp
        live["items"] = [item]
        target_var.set(describe_item(item, fps))
        hint_var.set(
            "Pinned @ frame %s on V%s — only this clip will be sliced."
            % (fp["start"], fp["track"])
        )
    scope_row = ttk.Frame(target_frame)
    scope_row.grid(row=2, column=0, columnspan=2, sticky="w", pady=(8, 0))
    ttk.Radiobutton(
        scope_row,
        text="Selected timeline clip",
        variable=scope_var,
        value="timeline_selected",
        command=refresh_target,
    ).pack(anchor="w")
    ttk.Radiobutton(
        scope_row,
        text="All clips on video track",
        variable=scope_var,
        value="all_on_track",
        command=refresh_target,
    ).pack(anchor="w")

    tr_row = ttk.Frame(target_frame)
    tr_row.grid(row=3, column=0, columnspan=2, sticky="w", pady=(4, 0))
    ttk.Label(tr_row, text="Video track (for 'All clips'):").pack(side="left")
    ttk.Entry(tr_row, textvariable=track_var, width=5).pack(side="left", padx=6)
    ttk.Button(tr_row, text="Refresh", command=refresh_target).pack(side="left")

    refresh_target()

    # --- options ---
    opts = ttk.Frame(frm)
    opts.grid(row=2, column=0, columnspan=2, sticky="ew")

    ttk.Label(opts, text="Min length (seconds)").grid(row=0, column=0, sticky="w")
    min_var = tk.StringVar(value=str(saved.get("min_sec", 2.0)))
    ttk.Entry(opts, textvariable=min_var, width=10).grid(
        row=0, column=1, sticky="e", padx=4, pady=2
    )

    ttk.Label(opts, text="Max length (seconds)").grid(row=1, column=0, sticky="w")
    max_var = tk.StringVar(value=str(saved.get("max_sec", 4.0)))
    ttk.Entry(opts, textvariable=max_var, width=10).grid(
        row=1, column=1, sticky="e", padx=4, pady=2
    )

    shuffle_var = tk.BooleanVar(value=bool(saved.get("shuffle", False)))
    ttk.Checkbutton(opts, text="Shuffle segment order", variable=shuffle_var).grid(
        row=2, column=0, columnspan=2, sticky="w", pady=4
    )

    video_only_var = tk.BooleanVar(value=bool(saved.get("video_only", False)))
    ttk.Checkbutton(
        opts,
        text="Video Only (Won't cut Audio)",
        variable=video_only_var,
    ).grid(row=3, column=0, columnspan=2, sticky="w", pady=2)

    new_tl_var = tk.BooleanVar(value=bool(saved.get("new_timeline", False)))
    ttk.Checkbutton(
        opts, text="Create a new timeline upon slice.", variable=new_tl_var
    ).grid(row=4, column=0, columnspan=2, sticky="w", pady=2)

    thin_enable_var = tk.BooleanVar(value=bool(saved.get("thin_enable", False)))
    thin_delete_var = tk.StringVar(value=str(saved.get("thin_delete", 1)))
    thin_every_var = tk.StringVar(value=str(saved.get("thin_every", 2)))

    thin_row = ttk.Frame(opts)
    thin_row.grid(row=5, column=0, columnspan=2, sticky="w", pady=4)
    ttk.Checkbutton(thin_row, text="Delete", variable=thin_enable_var).pack(
        side="left"
    )
    ttk.Entry(thin_row, textvariable=thin_delete_var, width=4).pack(
        side="left", padx=4
    )
    ttk.Label(thin_row, text="of every").pack(side="left")
    ttk.Entry(thin_row, textvariable=thin_every_var, width=4).pack(
        side="left", padx=4
    )
    ttk.Label(thin_row, text="segments  (e.g. 1 of every 2 = half)").pack(
        side="left"
    )

    ttk.Label(opts, text="Random seed (blank = new each run)").grid(
        row=6, column=0, sticky="w"
    )
    seed_var = tk.StringVar(value=str(saved.get("seed") or ""))
    ttk.Entry(opts, textvariable=seed_var, width=10).grid(
        row=6, column=1, sticky="e", padx=4, pady=2
    )

    def collect_settings_from_ui():
        try:
            min_sec = float(min_var.get().replace(",", "."))
            max_sec = float(max_var.get().replace(",", "."))
            tr = int(float(track_var.get().replace(",", ".")))
        except Exception:
            messagebox.showerror("RandomSlicer", "Min/Max/Track must be numbers.")
            return None
        if min_sec <= 0 or max_sec <= 0 or max_sec < min_sec:
            messagebox.showerror("RandomSlicer", "Need 0 < min ≤ max.")
            return None
        if tr < 1:
            messagebox.showerror("RandomSlicer", "Video track must be ≥ 1.")
            return None

        thin_on = bool(thin_enable_var.get())
        try:
            thin_del = int(float(thin_delete_var.get().replace(",", ".")))
            thin_ev = int(float(thin_every_var.get().replace(",", ".")))
        except Exception:
            messagebox.showerror(
                "RandomSlicer", "Delete N of every M must be whole numbers."
            )
            return None
        if thin_on and (thin_del < 1 or thin_ev < 2 or thin_del >= thin_ev):
            messagebox.showerror(
                "RandomSlicer",
                "Delete ratio invalid.\n\n"
                "Need: delete ≥ 1, every ≥ 2, and delete < every.\n"
                "Example: 1 of every 2 keeps half.\n"
                "1 of every 1 is not allowed.",
            )
            return None

        seed_txt = seed_var.get().strip()
        seed_val = seed_txt
        seed_int = None
        if seed_txt:
            try:
                seed_int = int(seed_txt)
            except Exception:
                messagebox.showerror("RandomSlicer", "Seed must be an integer.")
                return None

        scope = scope_var.get()
        if scope == "all_on_track":
            chosen, err = resolve_items_for_scope(
                timeline, media_pool, scope, tr, None
            )
        else:
            # Re-locate the PINNED clip only — never fall back to whole track
            if not live.get("fp"):
                # try one refresh to pin
                refresh_target()
            fp = live.get("fp")
            chosen, err = resolve_items_for_scope(
                timeline, media_pool, "timeline_selected", tr, fp
            )

        if not chosen:
            messagebox.showerror(
                "RandomSlicer",
                err
                or (
                    "No timeline clip selected.\n\n"
                    "Click the clip on the right, press Refresh,\n"
                    "confirm Target shows that clip, then Slice."
                ),
            )
            return None

        # Hard guard: selected mode must be exactly one item
        if scope != "all_on_track" and len(chosen) != 1:
            messagebox.showerror(
                "RandomSlicer",
                "Internal error: selected mode returned %d clips.\n"
                "Aborting so we don't touch the rest of the timeline."
                % len(chosen),
            )
            return None

        live["items"] = chosen
        if scope != "all_on_track" and chosen:
            live["fp"] = item_fingerprint(chosen[0])
            target_var.set(describe_item(chosen[0], fps))

        return {
            "min_sec": min_sec,
            "max_sec": max_sec,
            "video_track": tr,
            "shuffle": bool(shuffle_var.get()),
            "scope": scope,
            "video_only": bool(video_only_var.get()),
            "new_timeline": bool(new_tl_var.get()),
            "thin_enable": thin_on,
            "thin_delete": thin_del,
            "thin_every": thin_ev,
            "seed": seed_val,
            "_seed_int": seed_int,
            "_items": chosen,
        }

    def on_slice():
        settings = collect_settings_from_ui()
        if not settings:
            return
        result["ok"] = True
        result["settings"] = settings
        root.destroy()

    def on_cancel():
        result["ok"] = False
        root.destroy()

    btn = ttk.Frame(frm)
    btn.grid(row=3, column=0, columnspan=2, sticky="e", pady=(12, 0))
    ttk.Button(btn, text="Cancel", command=on_cancel).pack(side="right", padx=4)
    ttk.Button(btn, text="Slice", command=on_slice).pack(side="right")

    root.protocol("WM_DELETE_WINDOW", on_cancel)
    root.focus_force()
    root.mainloop()

    if not result.get("ok"):
        return None
    return result["settings"]

# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------

def run():
    resolve = get_resolve()
    if not resolve:
        show_message(
            "RandomSlicer",
            "Cannot talk to Resolve.\n"
            "Preferences → System → General → External scripting = Local",
        )
        return

    project = resolve.GetProjectManager().GetCurrentProject()
    if not project:
        show_message("RandomSlicer", "Open a project first.")
        return

    media_pool = project.GetMediaPool()
    timeline = project.GetCurrentTimeline()
    if not timeline:
        show_message("RandomSlicer", "Open a timeline with clips first.")
        return

    fps = get_project_fps(project, timeline)
    saved = load_settings()

    settings = prompt_and_run(project, media_pool, timeline, fps, saved)
    if not settings:
        print("RandomSlicer: cancelled.")
        return

    # Persist everything except runtime-only keys
    to_save = {k: settings[k] for k in DEFAULTS if k in settings}
    saved_ok, saved_path = save_settings(to_save)

    seed_int = settings.get("_seed_int")
    rng = random.Random(seed_int if seed_int is not None else None)

    items = settings.get("_items") or []
    print(
        "RandomSlicer: timeline=%r clips=%d shuffle=%s video_only=%s min=%s max=%s"
        % (
            timeline.GetName(),
            len(items),
            settings.get("shuffle"),
            settings.get("video_only"),
            settings["min_sec"],
            settings["max_sec"],
        )
    )

    failed = []
    if settings.get("new_timeline"):
        clips_n, segs_n, err = slice_new_timeline(
            project, media_pool, items, settings, rng, fps
        )
    else:
        clips_n, segs_n, failed = slice_items(
            media_pool, timeline, items, settings, rng, fps
        )
        err = None

    if err:
        show_message("RandomSlicer", err)
        return

    mode = "new timeline" if settings.get("new_timeline") else "in-place"
    fail_txt = ""
    if failed:
        fail_txt = "\n\nWARNING — failed/restored:\n- " + "\n- ".join(failed)

    save_txt = (
        "Settings saved:\n%s" % saved_path
        if saved_ok
        else "WARNING: settings did NOT save:\n%s" % saved_path
    )

    show_message(
        "RandomSlicer",
        "Done (%s).\n\n"
        "Clips processed: %d\n"
        "Segments created: %d\n"
        "Length range: %.2fs – %.2fs\n"
        "Video only: %s\n"
        "Shuffle: %s\n\n"
        "%s%s"
        % (
            mode,
            clips_n,
            segs_n,
            settings["min_sec"],
            settings["max_sec"],
            "yes" if settings.get("video_only") else "no",
            "yes" if settings.get("shuffle") else "no",
            save_txt,
            fail_txt,
        ),
    )

if __name__ == "__main__":
    run()

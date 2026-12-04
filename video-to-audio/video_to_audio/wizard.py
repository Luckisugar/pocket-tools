"""Interactive wizard screens and main flow control."""

from __future__ import annotations

import sys
import subprocess

from .config import (
    AUDIO_OUT_NAME,
    AUDIO_SUFFIX,
    FORMAT_OPTIONS,
    VERSION,
    VIDEO_IN_NAME,
    get_tool_dir,
)
from .discovery import (
    build_jobs,
    discover_source_folders,
    find_videos_recursive,
    output_folder_name,
    relative_video_label,
)
from .ffmpeg import extract_audio
from .localization import LANG_EN, LANG_PT, get_format_label, t
from .models import Session
from .ui import (
    C,
    clear_screen,
    draw_header,
    draw_paths,
    draw_reminders,
    enable_ansi_colors,
    format_size,
    pause,
    pop_history_prefix,
    prompt_menu_choice,
    prompt_yes_no,
    stylize,
)


def screen_choose_language() -> str:
    """First screen: bilingual language selector. Returns 'en' or 'pt'."""
    enable_ansi_colors()  # early so colors work on the lang screen
    while True:
        clear_screen()
        draw_header(show_banner=True)  # banner always EN style for first screen
        print(stylize("  " + t("lang_prompt", LANG_EN), C.CYAN, C.BOLD))
        print()
        print(stylize("    1. " + t("lang_english", LANG_EN), C.WHITE))
        print(stylize("    2. " + t("lang_brazilian_pt", LANG_EN), C.WHITE))
        print()
        print(stylize("    0. " + t("quit_option", LANG_EN), C.DIM))
        print()

        choice = prompt_menu_choice(
            "  1 = English / 2 = Português (Brasil): ",
            min_value=1,
            max_value=2,
            allow_zero=True,
            lang=LANG_EN,
        )
        if choice is None or choice == 0:
            clear_screen()
            print(stylize("  " + t("goodbye", LANG_EN), C.CYAN, C.BOLD))
            raise SystemExit(0)

        if choice == 1:
            return LANG_EN
        if choice == 2:
            return LANG_PT


def screen_welcome(session: Session) -> None:
    lang = session.language
    clear_screen()
    draw_header(show_banner=True, lang=lang)
    draw_reminders(session)
    print(stylize(t("welcome_extracts", lang), C.WHITE, C.BOLD))
    print()
    print(stylize(t("how_it_works", lang), C.CYAN, C.BOLD))
    print(stylize(t("step1_drop", lang).format(name=VIDEO_IN_NAME), C.WHITE))
    print(stylize(t("step2_pick_source", lang), C.WHITE))
    print(stylize(t("step3_convert", lang), C.WHITE))
    print(stylize(t("step4_pick_format", lang), C.WHITE))
    print(stylize(t("step5_grab_audio", lang).format(name=AUDIO_OUT_NAME), C.WHITE))
    print()
    print(stylize(t("tip_nested", lang), C.DIM))
    print()
    draw_paths(session)
    print(stylize(t("support_author", lang), C.YELLOW))
    pause(lang=lang)


def screen_setup(session: Session) -> None:
    lang = session.language
    clear_screen()
    draw_header(t("step1_header", lang), lang=lang)
    draw_reminders(session)
    print(stylize(t("checking_folders", lang), C.CYAN))
    ensure_folders(session)
    print(stylize(t("folders_ready", lang), C.GREEN, C.BOLD))
    print()
    draw_paths(session)
    pause(lang=lang)


def ensure_folders(session: Session) -> None:
    """Create VIDEO IN and AUDIO OUT if missing. Records in history (idempotent-ish)."""
    created: list[str] = []
    for folder, label in (
        (session.video_in, VIDEO_IN_NAME),
        (session.audio_out, AUDIO_OUT_NAME),
    ):
        if not folder.exists():
            folder.mkdir(parents=True)
            created.append(label)

    if created:
        session.history.append(f"{t('hist_created', session.language)}: {', '.join(created)}")


def screen_pick_source_folder(session: Session) -> bool:
    lang = session.language
    while True:
        clear_screen()
        draw_header(t("step2_header", lang), lang=lang)
        draw_reminders(session)
        draw_paths(session)

        sources = discover_source_folders(session.video_in)
        if not sources:
            print(stylize(t("no_videos_found", lang).format(name=VIDEO_IN_NAME), C.RED, C.BOLD))
            print()
            print(stylize(t("add_videos_refresh", lang), C.WHITE))
            print(stylize(t("example_path", lang), C.DIM))
            print(stylize(t("supported_list", lang), C.DIM))
            print()
            again = prompt_yes_no(
                stylize(t("refresh_question", lang), C.YELLOW),
                default=True,
                lang=lang,
            )
            if again is None:
                return False
            if again:
                continue
            return False

        count = len(sources)
        print(stylize(t("found_sources", lang).format(count=count), C.GREEN, C.BOLD))
        for index, source in enumerate(sources, start=1):
            vcount = source.video_count
            suffix = t("hist_videos_suffix", lang) if vcount != 1 else t("hist_video_suffix", lang)
            print(
                stylize(
                    f"    {index}. {source.label}  ({vcount} {suffix})",
                    C.WHITE,
                )
            )
        print()
        print(stylize(f"    0. {t('quit_option', lang)}", C.DIM))
        print()

        choice = prompt_menu_choice(
            t("enter_folder_number", lang),
            min_value=1,
            max_value=len(sources),
            allow_zero=True,
            lang=lang,
        )
        if choice is None or choice == 0:
            return False

        picked = sources[choice - 1]
        session.selected_source = picked
        hist_prefix = t("hist_folder", lang)
        session.history.append(f"{hist_prefix}: {picked.label} ({picked.video_count} {t('hist_videos_suffix', lang)})")
        return True


def screen_pick_mode(session: Session) -> bool:
    lang = session.language
    source = session.selected_source
    assert source is not None

    clear_screen()
    draw_header(t("step3_header", lang), lang=lang)
    draw_reminders(session)
    print(stylize(t("source_label", lang) + source.label, C.CYAN, C.BOLD))
    print()
    print(stylize(t("mode_bulk", lang), C.GREEN))
    print(stylize(t("mode_single", lang), C.WHITE))
    print()
    print(stylize(f"    0. {t('go_back_option', lang)}", C.DIM))
    print()

    choice = prompt_menu_choice(
        t("enter_choice", lang),
        min_value=1,
        max_value=2,
        allow_zero=True,
        lang=lang,
    )
    if choice is None:
        return False
    if choice == 0:
        pop_history_prefix(session, t("hist_folder", lang) + ":")
        session.selected_source = None
        return False

    if choice == 1:
        session.mode = "bulk"
        session.selected_videos = find_videos_recursive(source.path)
        n = len(session.selected_videos)
        suffix = t("hist_videos_suffix", lang)
        session.history.append(f"{t('hist_mode_bulk', lang)} ({n} {suffix})")
        return True

    session.mode = "single"
    session.history.append(t("hist_mode_single", lang))
    return screen_pick_single_video(session)


def screen_pick_single_video(session: Session) -> bool:
    lang = session.language
    source = session.selected_source
    assert source is not None

    while True:
        clear_screen()
        draw_header(t("step3b_header", lang), lang=lang)
        draw_reminders(session)
        print(stylize(t("browsing_label", lang) + source.label, C.CYAN, C.BOLD))
        print(stylize(t("includes_nested", lang), C.DIM))

        videos = find_videos_recursive(source.path)
        for index, video in enumerate(videos, start=1):
            label = relative_video_label(video, source.path)
            size = format_size(video.stat().st_size)
            print(stylize(f"    {index}. {label}  ({size})", C.WHITE))

        print()
        print(stylize(f"    0. {t('go_back_option', lang)}", C.DIM))
        print()

        choice = prompt_menu_choice(
            t("enter_video_number", lang),
            min_value=1,
            max_value=len(videos),
            allow_zero=True,
            lang=lang,
        )
        if choice is None:
            return False
        if choice == 0:
            pop_history_prefix(session, t("hist_mode_single", lang))
            session.mode = ""
            return False

        picked = videos[choice - 1]
        session.selected_videos = [picked]
        hist_vid = t("hist_video", lang)
        session.history.append(f"{hist_vid}: {relative_video_label(picked, source.path)}")
        return True


def screen_pick_format(session: Session) -> bool:
    lang = session.language
    while True:
        clear_screen()
        draw_header(t("step4_header", lang), lang=lang)
        draw_reminders(session)
        print(stylize(t("pick_format", lang), C.CYAN, C.BOLD))
        for index, (fmt_code, _) in enumerate(FORMAT_OPTIONS, start=1):
            color = C.GREEN if index == 1 else C.WHITE
            label = get_format_label(fmt_code, lang)
            print(stylize(f"    {index}. {label}", color))
        print()
        print(stylize(f"    0. {t('go_back_option', lang)}", C.DIM))
        print()

        choice = prompt_menu_choice(
            t("enter_format_number", lang),
            min_value=1,
            max_value=len(FORMAT_OPTIONS),
            allow_zero=True,
            lang=lang,
        )
        if choice is None:
            return False
        if choice == 0:
            if session.mode == "single":
                pop_history_prefix(session, t("hist_video", lang) + ":")
            pop_history_prefix(session, t("hist_mode_bulk", lang))  # covers bulk case too
            pop_history_prefix(session, t("hist_mode_single", lang))
            session.mode = ""
            session.selected_videos.clear()
            return False

        fmt_code, _ = FORMAT_OPTIONS[choice - 1]
        session.selected_format = fmt_code
        hist_fmt = t("hist_format", lang)
        label = get_format_label(fmt_code, lang)
        session.history.append(f"{hist_fmt}: {label}")
        return True


def resolve_overwrite_policy(session: Session) -> str:
    """Return 'run', 'back', or 'quit'."""
    lang = session.language
    session.jobs = build_jobs(session)
    existing = [job for job in session.jobs if job.output.exists()]

    clear_screen()
    draw_header(t("step5_header", lang), lang=lang)
    draw_reminders(session)

    source = session.selected_source
    assert source is not None
    out_folder = session.audio_out / output_folder_name(source)

    print(stylize(t("extraction_plan", lang), C.CYAN, C.BOLD))
    print(stylize(t("plan_source", lang) + source.label, C.WHITE))
    print(stylize(t("plan_output", lang) + str(out_folder), C.GREEN))
    print(stylize(t("plan_video_count", lang) + str(len(session.jobs)), C.WHITE))
    print(stylize(t("plan_format", lang) + session.selected_format.upper(), C.WHITE))
    print()

    total_size = sum(job.video.stat().st_size for job in session.jobs)
    print(stylize(t("total_input_size", lang) + format_size(total_size), C.DIM))
    print()

    preview_count = min(5, len(session.jobs))
    print(stylize(t("sample_names", lang), C.YELLOW))
    for job in session.jobs[:preview_count]:
        print(stylize(f"    - {job.output.name}", C.DIM))
    if len(session.jobs) > preview_count:
        print(stylize(t("and_more", lang).format(count=len(session.jobs) - preview_count), C.DIM))
    print()

    session.overwrite_existing = False
    session.skip_existing = False

    if existing:
        print(
            stylize(
                t("warning_exists", lang).format(count=len(existing)),
                C.YELLOW,
                C.BOLD,
            )
        )
        print()
        print(stylize(t("overwrite_all", lang), C.RED))
        print(stylize(t("skip_existing", lang), C.WHITE))
        print(stylize(t("cancel_back", lang), C.DIM))
        print()

        choice = prompt_menu_choice(
            t("what_do_existing", lang),
            min_value=1,
            max_value=3,
            lang=lang,
        )
        if choice is None:
            return "quit"
        if choice == 3:
            return "back"
        if choice == 1:
            session.overwrite_existing = True
            hist_ow = t("hist_overwrite_yes", lang)
            session.history.append(f"{hist_ow} ({len(existing)} files)")
        else:
            session.skip_existing = True
            hist_ow = t("hist_overwrite_skip", lang)
            session.history.append(f"{hist_ow} ({len(existing)} files)")

    go = prompt_yes_no(
        stylize(t("start_now", lang), C.GREEN, C.BOLD),
        default=True,
        lang=lang,
    )
    if go is None:
        return "quit"
    if go:
        return "run"

    return "back"


def screen_extract(session: Session) -> bool:
    lang = session.language
    clear_screen()
    draw_header(t("step6_header", lang), lang=lang)
    draw_reminders(session)
    print()

    total = len(session.jobs)
    ok_count = 0
    skip_count = 0
    fail_count = 0
    failed: list[str] = []

    for index, job in enumerate(session.jobs, start=1):
        prefix = stylize(f"  [{index:>{len(str(total))}}/{total}]", C.CYAN, C.BOLD)
        line = f"{prefix} {job.display_name}"

        if job.output.exists() and session.skip_existing:
            print(f"{line} {stylize(t('skipped_exists', lang), C.YELLOW)}")
            skip_count += 1
            continue

        overwrite = job.output.exists() and session.overwrite_existing
        try:
            print(f"{line} {stylize(t('dots', lang), C.DIM)}", end="", flush=True)
            extract_audio(job.video, job.output, session.selected_format, overwrite, lang=lang)
            print(f"\r{line} {stylize(t('status_ok', lang), C.GREEN, C.BOLD)}")
            ok_count += 1
        except subprocess.CalledProcessError:
            print(f"\r{line} {stylize(t('status_failed', lang), C.RED, C.BOLD)}")
            fail_count += 1
            failed.append(job.display_name)
        except Exception as exc:
            print(f"\r{line} {stylize(t('status_failed', lang), C.RED, C.BOLD)}")
            fail_count += 1
            failed.append(f"{job.display_name} ({exc})")

    clear_screen()
    draw_header(t("done_header", lang), show_banner=True, lang=lang)
    draw_reminders(session)

    print(stylize(t("extraction_summary", lang), C.GREEN, C.BOLD))
    print(stylize(t("successful_count", lang) + str(ok_count), C.GREEN))
    print(stylize(t("skipped_count", lang) + str(skip_count), C.YELLOW))
    print(stylize(t("failed_count", lang) + str(fail_count), C.RED if fail_count else C.DIM))
    print()

    if session.selected_source:
        out_folder = session.audio_out / output_folder_name(session.selected_source)
        print(stylize(t("output_folder_label", lang) + str(out_folder), C.CYAN, C.BOLD))

    if failed:
        print()
        print(stylize(t("failed_files_header", lang), C.RED))
        for name in failed:
            print(stylize(f"    - {name}", C.RED))

    print()
    pause(lang=lang)
    return fail_count == 0


def reset_session(session: Session, *, keep_folders: bool = True) -> None:
    # Keep language across "another" runs
    lang = session.language
    created = [h for h in session.history if t('hist_created', 'en') in h or t('hist_created', 'pt') in h]
    session.history.clear()
    if keep_folders and created:
        session.history.extend(created)
    session.selected_source = None
    session.mode = ""
    session.selected_videos.clear()
    session.jobs.clear()
    session.selected_format = "wav"
    session.overwrite_existing = False
    session.skip_existing = False
    session.language = lang  # ensure kept


def run_wizard() -> int:
    # Language is chosen FIRST, before normal session flow
    try:
        lang = screen_choose_language()
    except SystemExit:
        return 0

    session = Session(language=lang)

    try:
        screen_welcome(session)
        screen_setup(session)

        while True:
            if not screen_pick_source_folder(session):
                clear_screen()
                print(stylize("  " + t("goodbye", lang), C.CYAN, C.BOLD))
                return 0

            while True:
                if not screen_pick_mode(session):
                    break

                while True:
                    if not screen_pick_format(session):
                        break

                    while True:
                        decision = resolve_overwrite_policy(session)
                        if decision == "quit":
                            clear_screen()
                            print(stylize("  " + t("goodbye", lang), C.CYAN, C.BOLD))
                            return 0
                        if decision == "back":
                            pop_history_prefix(session, t("hist_format", lang) + ":")
                            break
                        screen_extract(session)
                        break
                    break

                another = prompt_yes_no(
                    stylize(
                        t("convert_another", lang).format(name=VIDEO_IN_NAME),
                        C.CYAN,
                    ),
                    default=True,
                    allow_quit=True,
                    lang=lang,
                )
                if another is None:
                    clear_screen()
                    print(stylize("  " + t("goodbye", lang), C.CYAN, C.BOLD))
                    return 0
                if another:
                    reset_session(session)
                    screen_setup(session)
                    break

                clear_screen()
                print(stylize("  " + t("goodbye", lang), C.CYAN, C.BOLD))
                return 0

    except KeyboardInterrupt:
        print(stylize("\n  " + t("stopped", lang), C.YELLOW))
        return 0


def main() -> int:
    """CLI entry. Supports -h/--help. Sets up tool dir from caller context if needed."""
    tool_dir = get_tool_dir()
    if len(sys.argv) > 1 and sys.argv[1] in {"-h", "--help"}:
        # Help is shown before language choice; keep simple bilingual-ish
        print(t("double_click_help", LANG_EN))
        print(t("tool_folder_label", LANG_EN) + str(tool_dir))
        return 0
    return run_wizard()


if __name__ == "__main__":
    raise SystemExit(main())

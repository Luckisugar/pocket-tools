"""Terminal UI helpers, prompts, drawing, and colors."""

from __future__ import annotations

import os

from .config import ASCII_BANNER, C, VERSION
from .localization import (
    LANG_EN,
    accepts_no,
    accepts_quit,
    accepts_yes,
    get_yes_no_hint,
    t,
)
from .models import Session


def enable_ansi_colors() -> None:
    if os.name != "nt":
        return
    try:
        import ctypes

        kernel32 = ctypes.windll.kernel32
        handle = kernel32.GetStdHandle(-11)
        mode = ctypes.c_uint32()
        if kernel32.GetConsoleMode(handle, ctypes.byref(mode)):
            kernel32.SetConsoleMode(handle, mode.value | 0x0004)
    except Exception:
        pass


def stylize(text: str, *styles: str, reset: bool = True) -> str:
    prefix = "".join(styles)
    return f"{prefix}{text}{C.RESET if reset else ''}"


def clear_screen() -> None:
    os.system("cls" if os.name == "nt" else "clear")


def format_size(num_bytes: int) -> str:
    if num_bytes < 1024:
        return f"{num_bytes} B"
    if num_bytes < 1024 * 1024:
        return f"{num_bytes / 1024:.1f} KB"
    if num_bytes < 1024 * 1024 * 1024:
        return f"{num_bytes / (1024 * 1024):.1f} MB"
    return f"{num_bytes / (1024 * 1024 * 1024):.2f} GB"


def draw_banner(lang: str = LANG_EN) -> None:
    print(stylize(ASCII_BANNER, C.CYAN, C.BOLD))
    banner_text = t("banner_line", lang).format(VERSION=VERSION)
    print(stylize(banner_text, C.DIM))
    print()


def draw_header(title: str = "", *, show_banner: bool = False, lang: str = LANG_EN) -> None:
    line = stylize("=" * 64, C.CYAN)
    print(line)
    if show_banner:
        draw_banner(lang)
    if title:
        print(stylize(f"  {title}", C.MAGENTA, C.BOLD))
    print(line)
    print()


def draw_reminders(session: Session) -> None:
    if not session.history:
        return
    print(stylize(t("your_choices_so_far", session.language), C.YELLOW, C.BOLD))
    for item in session.history:
        print(stylize(f"    > {item}", C.DIM))
    print()


def draw_paths(session: Session) -> None:
    lang = session.language
    print(stylize(t("video_in_label", lang) + str(session.video_in), C.BLUE))
    print(stylize(t("audio_out_label", lang) + str(session.audio_out), C.BLUE))
    print()


def pause(message: str | None = None, *, lang: str = LANG_EN) -> None:
    if message is None:
        message = t("press_enter_continue", lang)
    try:
        input(stylize(f"\n{message}", C.DIM))
    except (EOFError, KeyboardInterrupt):
        print()
        raise SystemExit(0)


def prompt_yes_no(
    question: str,
    *,
    default: bool | None = None,
    allow_quit: bool = False,
    lang: str = LANG_EN,
) -> bool | None:
    hint = stylize(get_yes_no_hint(lang, default), C.DIM)

    while True:
        try:
            raw = input(f"{question} {hint}: ").strip()
        except (EOFError, KeyboardInterrupt):
            print()
            return None

        if not raw and default is not None:
            return default
        if accepts_yes(raw, lang):
            return True
        if accepts_no(raw, lang):
            return False
        if allow_quit and accepts_quit(raw):
            return None
        print(stylize(t("type_y_n_only", lang), C.RED))


def prompt_menu_choice(
    prompt: str,
    *,
    min_value: int,
    max_value: int,
    allow_zero: bool = False,
    lang: str = LANG_EN,
) -> int | None:
    while True:
        try:
            raw = input(stylize(prompt, C.WHITE)).strip()
        except (EOFError, KeyboardInterrupt):
            print()
            return None

        if not raw.isdigit():
            print(stylize(t("enter_number_only", lang), C.RED))
            continue

        value = int(raw)
        if allow_zero and value == 0:
            return 0
        if min_value <= value <= max_value:
            return value
        print(
            stylize(
                t("pick_number_between", lang).format(min=min_value, max=max_value),
                C.RED,
            )
        )


def pop_history_prefix(session: Session, prefix: str) -> None:
    while session.history and session.history[-1].startswith(prefix):
        session.history.pop()

"""Simple bilingual localization (English + Brazilian Portuguese).

Usage:
    from .localization import t, LANG_EN, LANG_PT
    text = t("welcome_extracts", session.language)
"""

from __future__ import annotations

from typing import Dict

LANG_EN = "en"
LANG_PT = "pt"

# All user-facing strings. Keys are stable identifiers.
TRANSLATIONS: Dict[str, Dict[str, str]] = {
    # Language selector (always shown bilingual)
    "lang_prompt": {
        "en": "What Language? / Qual Idioma?",
        "pt": "What Language? / Qual Idioma?",
    },
    "lang_english": {"en": "English", "pt": "English"},
    "lang_brazilian_pt": {"en": "Português (Brasil)", "pt": "Português (Brasil)"},

    # Common UI
    "press_enter_continue": {
        "en": "Press Enter to continue...",
        "pt": "Pressione Enter para continuar...",
    },
    "your_choices_so_far": {
        "en": "Your choices so far:",
        "pt": "Suas escolhas até agora:",
    },
    "video_in_label": {"en": "VIDEO IN  : ", "pt": "VIDEO IN  : "},
    "audio_out_label": {"en": "AUDIO OUT : ", "pt": "AUDIO OUT : "},
    "quit_option": {"en": "Quit", "pt": "Sair"},
    "go_back_option": {"en": "Go back", "pt": "Voltar"},
    "goodbye": {"en": "Goodbye.", "pt": "Tchau."},
    "stopped": {"en": "Stopped.", "pt": "Parado."},

    # Input validation
    "enter_number_only": {
        "en": "  Please enter a number only.",
        "pt": "  Por favor, digite apenas um número.",
    },
    "pick_number_between": {
        "en": "  Please pick a number between {min} and {max}.",
        "pt": "  Por favor, escolha um número entre {min} e {max}.",
    },
    "type_y_n_only": {
        "en": "  Please type Y or N only.",
        "pt": "  Por favor, digite apenas Y ou N (ou S para Sim).",
    },

    # Help / launcher
    "double_click_help": {
        "en": "Double-click START TOOL.bat to run the interactive tool.",
        "pt": "Clique duas vezes em START TOOL.bat para executar a ferramenta interativa.",
    },
    "tool_folder_label": {"en": "Tool folder: ", "pt": "Pasta da ferramenta: "},

    # FFmpeg setup
    "first_time_setup": {
        "en": "  First-time setup: installing ffmpeg helper...",
        "pt": "  Configuração inicial: instalando o auxiliar do ffmpeg...",
    },
    "please_wait_setup": {
        "en": "  (This only happens once. Please wait.)",
        "pt": "  (Isso só acontece uma vez. Por favor, aguarde.)",
    },

    # Welcome
    "welcome_extracts": {
        "en": "  This tool extracts audio from videos.",
        "pt": "  Esta ferramenta extrai áudio de vídeos.",
    },
    "how_it_works": {"en": "  How it works:", "pt": "  Como funciona:"},
    "step1_drop": {
        "en": "    1. Drop folders or videos into '{name}'",
        "pt": "    1. Coloque pastas ou vídeos dentro de '{name}'",
    },
    "step2_pick_source": {"en": "    2. Pick a source folder", "pt": "    2. Escolha uma pasta de origem"},
    "step3_convert": {
        "en": "    3. Convert one video or every video in that folder",
        "pt": "    3. Converta um vídeo ou todos os vídeos nessa pasta",
    },
    "step4_pick_format": {"en": "    4. Pick an audio format", "pt": "    4. Escolha um formato de áudio"},
    "step5_grab_audio": {
        "en": "    5. Grab your audio from '{name}'",
        "pt": "    5. Pegue seu áudio em '{name}'",
    },
    "tip_nested": {
        "en": "  Tip: nested folders are supported — e.g. VIDEO IN/videos/clip.MOV",
        "pt": "  Dica: pastas aninhadas são suportadas — ex: VIDEO IN/videos/clip.MOV",
    },
    "support_author": {
        "en": "  If this tool helps you, please consider supporting ttv drigotine.",
        "pt": "  Se esta ferramenta te ajuda, considere apoiar ttv drigotine.",
    },

    # Banner line
    "banner_line": {
        "en": "  v{VERSION}  |  Made by ttv drigotine |  Free to use",
        "pt": "  v{VERSION}  |  Feito por ttv drigotine  |  Uso gratuito",
    },

    # Setup
    "step1_header": {"en": "Step 1 — Folders", "pt": "Etapa 1 — Pastas"},
    "checking_folders": {"en": "  Checking folders...", "pt": "  Verificando pastas..."},
    "folders_ready": {"en": "  OK — folders are ready.", "pt": "  OK — pastas prontas."},

    # Pick source
    "step2_header": {"en": "Step 2 — Choose a source folder", "pt": "Etapa 2 — Escolha uma pasta de origem"},
    "no_videos_found": {
        "en": "  No videos found anywhere in '{name}'.",
        "pt": "  Nenhum vídeo encontrado em '{name}'.",
    },
    "add_videos_refresh": {
        "en": "  Add folders with videos inside VIDEO IN, then refresh.",
        "pt": "  Adicione pastas com vídeos dentro de VIDEO IN, depois atualize.",
    },
    "example_path": {
        "en": "  Example: VIDEO IN/videos/my-clip.MOV",
        "pt": "  Exemplo: VIDEO IN/videos/my-clip.MOV",
    },
    "supported_list": {
        "en": "  Supported: mp4, mkv, mov, avi, webm, and more.",
        "pt": "  Suportados: mp4, mkv, mov, avi, webm, e mais.",
    },
    "refresh_question": {
        "en": "  Refresh and check again?",
        "pt": "  Atualizar e verificar novamente?",
    },
    "found_sources": {
        "en": "  Found {count} source folder(s):\n",
        "pt": "  Encontradas {count} pasta(s) de origem:\n",
    },
    "enter_folder_number": {
        "en": "  Enter the folder number you want: ",
        "pt": "  Digite o número da pasta desejada: ",
    },

    # Mode
    "step3_header": {"en": "Step 3 — One video or bulk?", "pt": "Etapa 3 — Um vídeo ou todos?"},
    "source_label": {"en": "  Source: ", "pt": "  Origem: "},
    "mode_bulk": {"en": "    1. Convert EVERY video in this folder", "pt": "    1. Converter TODOS os vídeos desta pasta"},
    "mode_single": {"en": "    2. Pick just ONE video from this folder", "pt": "    2. Escolher apenas UM vídeo desta pasta"},
    "enter_choice": {"en": "  Enter your choice: ", "pt": "  Digite sua escolha: "},

    # Single video
    "step3b_header": {"en": "Step 3b — Choose one video", "pt": "Etapa 3b — Escolha um vídeo"},
    "browsing_label": {"en": "  Browsing: ", "pt": "  Navegando: "},
    "includes_nested": {"en": "  (includes nested subfolders)\n", "pt": "  (inclui subpastas aninhadas)\n"},
    "enter_video_number": {
        "en": "  Enter the video number you want: ",
        "pt": "  Digite o número do vídeo desejado: ",
    },

    # Format
    "step4_header": {"en": "Step 4 — Choose audio format", "pt": "Etapa 4 — Escolha o formato de áudio"},
    "pick_format": {"en": "  Pick an output format:\n", "pt": "  Escolha um formato de saída:\n"},
    "enter_format_number": {
        "en": "  Enter your format number: ",
        "pt": "  Digite o número do formato: ",
    },

    # Confirm / plan
    "step5_header": {"en": "Step 5 — Confirm", "pt": "Etapa 5 — Confirmar"},
    "extraction_plan": {"en": "  Extraction plan:\n", "pt": "  Plano de extração:\n"},
    "plan_source": {"en": "    Source folder : ", "pt": "    Pasta de origem : "},
    "plan_output": {"en": "    Output folder : ", "pt": "    Pasta de saída : "},
    "plan_video_count": {"en": "    Video count   : ", "pt": "    Quantidade de vídeos: "},
    "plan_format": {"en": "    Format        : ", "pt": "    Formato           : "},
    "total_input_size": {"en": "    Total input size: ", "pt": "    Tamanho total de entrada: "},
    "sample_names": {"en": "  Sample output names:", "pt": "  Exemplos de nomes de saída:"},
    "and_more": {"en": "    ... and {count} more", "pt": "    ... e mais {count}"},
    "warning_exists": {
        "en": "  WARNING: {count} output file(s) already exist.",
        "pt": "  AVISO: {count} arquivo(s) de saída já existem.",
    },
    "overwrite_all": {"en": "    1. Overwrite existing files", "pt": "    1. Sobrescrever os arquivos existentes"},
    "skip_existing": {"en": "    2. Skip existing files, convert the rest", "pt": "    2. Pular os existentes, converter o resto"},
    "cancel_back": {"en": "    3. Cancel and go back", "pt": "    3. Cancelar e voltar"},
    "what_do_existing": {
        "en": "  What should I do with existing files? ",
        "pt": "  O que devo fazer com os arquivos existentes? ",
    },
    "start_now": {"en": "  Start extraction now?", "pt": "  Iniciar a extração agora?"},

    # Extracting
    "step6_header": {"en": "Step 6 — Extracting", "pt": "Etapa 6 — Extraindo"},
    "skipped_exists": {"en": "SKIPPED (already exists)", "pt": "PULADO (já existe)"},
    "dots": {"en": "...", "pt": "..."},
    "status_ok": {"en": "OK", "pt": "OK"},
    "status_failed": {"en": "FAILED", "pt": "FALHOU"},

    # Done
    "done_header": {"en": "Done!", "pt": "Pronto!"},
    "extraction_summary": {"en": "  Extraction summary:\n", "pt": "  Resumo da extração:\n"},
    "successful_count": {"en": "    Successful : ", "pt": "    Sucesso     : "},
    "skipped_count": {"en": "    Skipped    : ", "pt": "    Pulados     : "},
    "failed_count": {"en": "    Failed     : ", "pt": "    Falhas      : "},
    "output_folder_label": {"en": "  Output folder: ", "pt": "  Pasta de saída: "},
    "failed_files_header": {"en": "  Failed files:", "pt": "  Arquivos que falharam:"},

    # Another / flow
    "convert_another": {
        "en": "  Convert another folder from '{name}'?",
        "pt": "  Converter outra pasta de '{name}'?",
    },

    # History prefixes (used when recording choices)
    "hist_folder": {"en": "Folder", "pt": "Pasta"},
    "hist_mode_bulk": {"en": "Mode: Bulk", "pt": "Modo: Tudo"},
    "hist_mode_single": {"en": "Mode: Single video", "pt": "Modo: Vídeo único"},
    "hist_video": {"en": "Video", "pt": "Vídeo"},
    "hist_format": {"en": "Format", "pt": "Formato"},
    "hist_overwrite_yes": {"en": "Overwrite: yes", "pt": "Sobrescrever: sim"},
    "hist_overwrite_skip": {"en": "Overwrite: skip", "pt": "Sobrescrever: pular"},
    "hist_videos_suffix": {"en": "videos", "pt": "vídeos"},
    "hist_video_suffix": {"en": "video", "pt": "vídeo"},
    "hist_created": {"en": "Created folder(s)", "pt": "Pastas criadas"},
}

# Format option labels (the second part of FORMAT_OPTIONS)
FORMAT_LABELS: Dict[str, Dict[str, str]] = {
    "wav": {
        "en": "WAV (recommended for FL Studio — lossless)",
        "pt": "WAV (recomendado para FL Studio — sem perdas)",
    },
    "mp3": {
        "en": "MP3 (smaller file, good quality)",
        "pt": "MP3 (arquivo menor, boa qualidade)",
    },
    "flac": {
        "en": "FLAC (lossless, smaller than WAV)",
        "pt": "FLAC (sem perdas, menor que WAV)",
    },
    "aac": {
        "en": "AAC (compact, modern)",
        "pt": "AAC (compacto, moderno)",
    },
    "ogg": {
        "en": "OGG (open format)",
        "pt": "OGG (formato aberto)",
    },
}


def t(key: str, lang: str) -> str:
    """Translate a key for the given language. Falls back to English."""
    if lang not in (LANG_EN, LANG_PT):
        lang = LANG_EN
    entry = TRANSLATIONS.get(key)
    if not entry:
        return key
    return entry.get(lang) or entry.get(LANG_EN, key)


def get_format_label(fmt: str, lang: str) -> str:
    """Get localized label for a format code (wav, mp3, etc)."""
    if lang not in (LANG_EN, LANG_PT):
        lang = LANG_EN
    labels = FORMAT_LABELS.get(fmt, {})
    return labels.get(lang) or labels.get(LANG_EN, fmt.upper())


def get_yes_no_hint(lang: str, default: bool | None = None) -> str:
    """Return localized yes/no hint for prompts."""
    if lang == LANG_PT:
        if default is True:
            return "[S/n]"
        if default is False:
            return "[s/N]"
        return "[s/n]"
    else:
        if default is True:
            return "[Y/n]"
        if default is False:
            return "[y/N]"
        return "[y/n]"


def accepts_yes(raw: str, lang: str) -> bool:
    """Check if user input means yes for the language."""
    raw = raw.strip().lower()
    if lang == LANG_PT:
        return raw in {"s", "sim", "y", "yes"}
    return raw in {"y", "yes"}


def accepts_no(raw: str, lang: str) -> bool:
    """Check if user input means no for the language."""
    raw = raw.strip().lower()
    if lang == LANG_PT:
        return raw in {"n", "nao", "não", "no"}
    return raw in {"n", "no"}


def accepts_quit(raw: str) -> bool:
    """Quit is always the same."""
    raw = raw.strip().lower()
    return raw in {"q", "quit", "exit", "sair"}

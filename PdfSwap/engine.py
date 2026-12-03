"""Swap user-specified text inside a PDF. Other glyphs stay put."""

from __future__ import annotations

import shutil
from dataclasses import dataclass, field
from datetime import datetime
from pathlib import Path

import pymupdf


@dataclass
class Hit:
    page: int
    shown: str
    shrunk: bool = False


@dataclass
class SwapReport:
    hits: list[Hit] = field(default_factory=list)
    output: Path | None = None
    warnings: list[str] = field(default_factory=list)
    pages: int = 0
    text_pages: int = 0
    encrypted: bool = False

    @property
    def count(self) -> int:
        return len(self.hits)


def _color(value) -> tuple[float, float, float]:
    if isinstance(value, (int, float)):
        n = int(value)
        return ((n >> 16) & 255) / 255, ((n >> 8) & 255) / 255, (n & 255) / 255
    if isinstance(value, (list, tuple)) and len(value) >= 3:
        return float(value[0]), float(value[1]), float(value[2])
    return 0.0, 0.0, 0.0


def _builtin(font_name: str, flags: int) -> str:
    name = (font_name or "").lower()
    if "cour" in name or "mono" in name or "consol" in name or flags & 8:
        return "cour"
    sans = ("arial", "helv", "graphik", "calibri", "segoe", "roboto", "nimbus", "sans", "gothic", "verdana")
    if any(hint in name for hint in sans):
        return "helv"
    if "times" in name or "georgia" in name or "cambria" in name or flags & 4:
        return "tiro"
    return "helv"


def _covers(font: pymupdf.Font, text: str) -> bool:
    return all(font.has_glyph(ord(ch)) for ch in text)


_WIN_FONTS: list[tuple[str, Path]] | None = None


def _windows_fonts() -> list[tuple[str, Path]]:
    global _WIN_FONTS
    if _WIN_FONTS is not None:
        return _WIN_FONTS
    found: list[tuple[str, Path]] = []
    try:
        import winreg
        key = winreg.OpenKey(
            winreg.HKEY_LOCAL_MACHINE,
            r"SOFTWARE\Microsoft\Windows NT\CurrentVersion\Fonts",
        )
        index = 0
        while True:
            try:
                name, value, _typ = winreg.EnumValue(key, index)
            except OSError:
                break
            index += 1
            path = Path(str(value))
            if not path.is_file():
                path = Path(r"C:\Windows\Fonts") / str(value)
            if path.is_file():
                found.append((name, path))
    except Exception:
        found = []
    _WIN_FONTS = found
    return found


def _system_font(span_font: str, flags: int) -> Path | None:
    bare = (span_font or "").split("+")[-1].lower()
    bare = bare.replace("mt", " ").replace("-", " ").replace(",", " ")
    tokens = {tok for tok in bare.split() if tok and tok not in {"regular", "ps"}}
    if flags & 16:
        tokens.add("bold")
    if flags & 2:
        tokens.add("italic")
    family = [tok for tok in tokens if tok not in {"bold", "italic", "oblique", "black", "light", "medium"}]
    best: Path | None = None
    best_score = 0
    for name, path in _windows_fonts():
        cleaned = name.lower().replace("(", " ").replace(")", " ").replace("-", " ")
        ntokens = set(cleaned.split())
        if family and not any(word in ntokens for word in family):
            continue
        score = len(tokens & ntokens)
        if score > best_score:
            best_score = score
            best = path
    return best


def _font_key_match(span_font: str, basefont: str, resource_name: str) -> bool:
    span = span_font or ""
    bare = span.split("+")[-1]
    base_bare = (basefont or "").split("+")[-1]
    if span and span in {basefont, resource_name, base_bare}:
        return True
    if bare and bare in {basefont, base_bare, resource_name}:
        return True
    return False


class _Fonts:
    def __init__(self, doc, page):
        self.doc = doc
        self.page = page
        self.cache: dict[str, tuple[bytes | None, str]] = {}
        self.listed = []
        try:
            self.listed = list(page.get_fonts(full=True) or [])
        except Exception:
            self.listed = []

    def resolve(self, span_font: str) -> tuple[bytes | None, str]:
        if span_font in self.cache:
            return self.cache[span_font]
        buffer = None
        label = span_font or "helv"
        for item in self.listed:
            xref = item[0]
            basefont = item[3] if len(item) > 3 else ""
            resource = item[4] if len(item) > 4 else ""
            if not _font_key_match(span_font, basefont, resource):
                continue
            try:
                _basename, _ext, _subtype, blob = self.doc.extract_font(xref)
            except Exception:
                continue
            if blob:
                buffer = blob
                label = basefont or span_font
                break
        self.cache[span_font] = (buffer, label)
        return buffer, label


def _line_chars(line) -> list[dict]:
    chars: list[dict] = []
    for span in line.get("spans") or []:
        size = float(span.get("size") or 12)
        font = span.get("font") or ""
        color = _color(span.get("color"))
        flags = int(span.get("flags") or 0)
        previous = chars[-1] if chars else None
        for ch in span.get("chars") or []:
            text = ch.get("c") or ""
            if not text:
                continue
            bbox = pymupdf.Rect(ch["bbox"])
            origin = pymupdf.Point(ch["origin"])
            if previous and previous["real"]:
                gap = bbox.x0 - previous["bbox"].x1
                if gap > size * 0.3:
                    chars.append({"real": False, "c": " ", "bbox": None, "origin": None,
                                  "font": font, "size": size, "color": color, "flags": flags})
            chars.append({
                "real": True,
                "c": text,
                "bbox": bbox,
                "origin": origin,
                "font": font,
                "size": size,
                "color": color,
                "flags": flags,
            })
            previous = chars[-1]
    return chars


def _fold_pair(text: str, needle: str) -> tuple[str, str] | None:
    folded_text = []
    for ch in text:
        low = ch.lower()
        if len(low) != 1:
            return None
        folded_text.append(low)
    folded_needle = needle.lower()
    if len(folded_needle) != len(needle):
        return None
    return "".join(folded_text), folded_needle


def _spans_of(chars: list[dict], start: int, end: int) -> list[tuple[int, int]]:
    """Slices of real chars that share one font, size, and color."""
    groups = []
    idx = start
    while idx < end:
        if not chars[idx]["real"]:
            idx += 1
            continue
        j = idx + 1
        while j < end and chars[j]["real"]:
            a, b = chars[idx], chars[j]
            if (a["font"], round(a["size"], 2), a["color"]) != (b["font"], round(b["size"], 2), b["color"]):
                break
            j += 1
        groups.append((idx, j))
        idx = j
    return groups


def collect(doc, needle: str, match_case: bool) -> tuple[list[dict], list[str], int]:
    found = []
    warnings = []
    text_pages = 0
    if not needle:
        return found, ["Find text is empty."], text_pages

    for page_index, page in enumerate(doc):
        try:
            raw = page.get_text("rawdict")
        except Exception as exc:
            warnings.append(f"Page {page_index + 1}: could not read text ({exc}).")
            continue
        page_hits = 0
        for block in raw.get("blocks") or []:
            if block.get("type") != 0:
                continue
            for line in block.get("lines") or []:
                direction = line.get("dir") or (1, 0)
                if abs(direction[0]) < 0.99:
                    continue
                chars = _line_chars(line)
                if not chars:
                    continue
                text = "".join(ch["c"] for ch in chars)
                if match_case:
                    haystack, look = text, needle
                else:
                    pair = _fold_pair(text, needle)
                    if pair is None:
                        haystack, look = text, needle
                    else:
                        haystack, look = pair
                start = 0
                while True:
                    at = haystack.find(look, start)
                    if at < 0:
                        break
                    end = at + len(needle)
                    if any(chars[i]["real"] for i in range(at, end)):
                        found.append({
                            "page": page_index,
                            "chars": chars,
                            "start": at,
                            "end": end,
                            "shown": text[at:end],
                        })
                        page_hits += 1
                    start = at + max(len(needle), 1)
        if page_hits or any(b.get("type") == 0 for b in raw.get("blocks") or []):
            if any(b.get("type") == 0 for b in raw.get("blocks") or []):
                text_pages += 1
    return found, warnings, text_pages


def _fit_size(font: pymupdf.Font, new: str, size: float, room: float) -> tuple[float, bool]:
    if not new or room <= 0:
        return size, False
    new_width = font.text_length(new, fontsize=size)
    if new_width <= room:
        return size, False
    return size * (room / new_width), True


def _average(page, rect: pymupdf.Rect) -> tuple[float, float, float] | None:
    if rect.width < 0.5 or rect.height < 0.5:
        return None
    pix = page.get_pixmap(clip=rect, alpha=False)
    if pix.width == 0 or pix.height == 0:
        return None
    red = green = blue = 0
    count = pix.width * pix.height
    for y in range(pix.height):
        for x in range(pix.width):
            pixel = pix.pixel(x, y)
            red += pixel[0]
            green += pixel[1]
            blue += pixel[2]
    return (red / count / 255, green / count / 255, blue / count / 255)


def _background(page, rect: pymupdf.Rect) -> tuple[float, float, float]:
    left = pymupdf.Rect(rect.x0 - 6, rect.y0 + 0.8, rect.x0 - 1.5, rect.y1 - 0.8)
    color = _average(page, left)
    if color is None:
        right = pymupdf.Rect(rect.x1 + 1.5, rect.y0 + 0.8, rect.x1 + 6, rect.y1 - 0.8)
        color = _average(page, right)
    return color or (1, 1, 1)


def _ink(page, rect: pymupdf.Rect, fallback: tuple[float, float, float]) -> tuple[float, float, float]:
    pix = page.get_pixmap(clip=rect, alpha=False)
    if pix.width == 0 or pix.height == 0:
        return fallback
    best = 255 * 3
    chosen = None
    for y in range(pix.height):
        for x in range(pix.width):
            pixel = pix.pixel(x, y)
            total = pixel[0] + pixel[1] + pixel[2]
            if total < best:
                best = total
                chosen = pixel
    if chosen is None or best > 680:
        return fallback
    return (chosen[0] / 255, chosen[1] / 255, chosen[2] / 255)


def _room(chars: list[dict], end: int, origin_x: float, page_width: float) -> float:
    index = end
    while index < len(chars):
        if chars[index]["real"]:
            return max(1.0, chars[index]["bbox"].x0 - origin_x - 0.8)
        index += 1
    return max(1.0, page_width - 36 - origin_x)


def _select_font(page, fonts: _Fonts, used: dict, sample: dict, text: str) -> tuple[str, pymupdf.Font, str | None]:
    span_font = sample["font"]
    flags = sample["flags"]
    blob, _label = fonts.resolve(span_font)
    note = None
    chosen_key = None
    font = None
    if blob:
        embedded = pymupdf.Font(fontbuffer=blob)
        if _covers(embedded, text):
            chosen_key = ("buf", span_font)
            font = embedded
    if font is None:
        system = _system_font(span_font, flags)
        if system is not None:
            try:
                candidate = pymupdf.Font(fontfile=str(system))
            except Exception:
                candidate = None
            if candidate is not None and _covers(candidate, text):
                chosen_key = ("file", str(system))
                font = candidate
                note = f"Embedded '{span_font}' is a subset. Drew '{text}' with {system.name}."
    if font is None:
        alias = _builtin(span_font, flags)
        chosen_key = ("builtin", alias)
        font = pymupdf.Font(alias)
        note = f"Font '{span_font}' cannot draw this text. Used built-in '{alias}'."
    if chosen_key not in used:
        alias = chosen_key[1] if chosen_key[0] == "builtin" else f"sw{len(used)}"
        if chosen_key[0] == "buf":
            page.insert_font(fontname=alias, fontbuffer=blob)
        elif chosen_key[0] == "file":
            page.insert_font(fontname=alias, fontfile=chosen_key[1])
        used[chosen_key] = alias
    return used[chosen_key], font, note


def _place(page, fonts: _Fonts, used: dict, group_chars: list[dict], text: str, room: float, color) -> tuple[bool, str | None]:
    sample = group_chars[0]
    alias, font, note = _select_font(page, fonts, used, sample, text)
    size, shrunk = _fit_size(font, text, sample["size"], room)
    page.insert_text(
        sample["origin"],
        text,
        fontname=alias,
        fontsize=size,
        color=color,
        overlay=True,
    )
    return shrunk, note


def swap(
    path: Path,
    needle: str,
    replacement: str,
    match_case: bool = True,
    output: Path | None = None,
    overwrite: bool = False,
) -> SwapReport:
    report = SwapReport()
    path = Path(path)
    if not path.is_file():
        report.warnings.append(f"File not found: {path}")
        return report

    doc = pymupdf.open(path)
    try:
        if doc.is_encrypted and not doc.authenticate(""):
            report.encrypted = True
            report.warnings.append("This PDF is password-locked. Unlock it first.")
            return report
        report.pages = doc.page_count
        hits, warnings, text_pages = collect(doc, needle, match_case)
        report.warnings.extend(warnings)
        report.text_pages = text_pages
        if not hits:
            if text_pages == 0 and report.pages:
                report.warnings.append("No text layer. A scan or photo of a page cannot be swapped this way.")
            return report

        by_page: dict[int, list[dict]] = {}
        for hit in hits:
            by_page.setdefault(hit["page"], []).append(hit)

        for page_index, page_hits in by_page.items():
            page = doc[page_index]
            fonts = _Fonts(doc, page)
            used: dict = {}
            noted = set()
            for hit in page_hits:
                chars = hit["chars"]
                groups = _spans_of(chars, hit["start"], hit["end"])
                shown = hit["shown"]
                if not groups:
                    continue
                start, end = groups[0][0], groups[-1][1]
                real = [chars[i] for i in range(start, end) if chars[i]["real"]]
                if not real:
                    continue
                cover = pymupdf.Rect(real[0]["bbox"])
                for ch in real[1:]:
                    cover.include_rect(ch["bbox"])
                ink = _ink(page, cover, real[0]["color"])
                fill = _background(page, cover)
                cover.x0 -= 0.4
                cover.x1 += 0.5
                cover.y0 -= 0.35
                cover.y1 += 0.35
                page.draw_rect(cover, color=fill, fill=fill, width=0, overlay=True)
                room = _room(chars, end, real[0]["origin"].x, page.rect.width)
                shrunk, note = _place(page, fonts, used, real, replacement, room, ink)
                if note and note not in noted:
                    noted.add(note)
                    report.warnings.append(f"Page {page_index + 1}: {note}")
                report.hits.append(Hit(page_index + 1, shown, shrunk))

        if overwrite:
            stamp = datetime.now().strftime("%Y%m%d-%H%M%S")
            backup = path.with_name(f"{path.stem}.bak-{stamp}{path.suffix}")
            shutil.copy2(path, backup)
            dest = path
            report.warnings.append(f"Backup: {backup}")
        elif output:
            dest = Path(output)
        else:
            dest = path.with_name(f"{path.stem}.swapped{path.suffix}")
            n = 2
            while dest.exists():
                dest = path.with_name(f"{path.stem}.swapped-{n}{path.suffix}")
                n += 1
        dest.parent.mkdir(parents=True, exist_ok=True)
        doc.save(dest, garbage=4, deflate=True)
        report.output = dest
    finally:
        doc.close()
    return report


def preview(path: Path, needle: str, match_case: bool = True) -> SwapReport:
    report = SwapReport()
    path = Path(path)
    if not path.is_file():
        report.warnings.append(f"File not found: {path}")
        return report
    doc = pymupdf.open(path)
    try:
        if doc.is_encrypted and not doc.authenticate(""):
            report.encrypted = True
            report.warnings.append("This PDF is password-locked. Unlock it first.")
            return report
        report.pages = doc.page_count
        hits, warnings, text_pages = collect(doc, needle, match_case)
        report.warnings.extend(warnings)
        report.text_pages = text_pages
        for hit in hits:
            report.hits.append(Hit(hit["page"] + 1, hit["shown"]))
        if not hits and text_pages == 0 and report.pages:
            report.warnings.append("No text layer. A scan or photo of a page cannot be swapped this way.")
    finally:
        doc.close()
    return report

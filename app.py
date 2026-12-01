"""PdfSwap window. Find text, swap it, leave the rest of the PDF alone."""

from __future__ import annotations

import ctypes
import json
import os
import queue
import subprocess
import sys
import threading
import tkinter as tk
from datetime import datetime
from pathlib import Path
from tkinter import filedialog, messagebox

import engine

ROOT = Path(__file__).resolve().parent
LANG_FILE = ROOT / "ui-language.txt"
I18N = ROOT / "i18n"

BG = "#f3f4f6"
CARD = "#ffffff"
INK = "#1c1f24"
MUTED = "#5e6570"
LINE = "#e3e5e8"
FIELD = "#f7f8fa"
ACCENT = "#1f6feb"
ACCENT_DK = "#1858c7"
OK = "#0d7a45"
BAD = "#b42318"
LOG_BG = "#1b1e23"
LOG_FG = "#e6e8ec"


def load_strings(code: str) -> dict:
    path = I18N / f"{code}.json"
    if not path.is_file():
        path = I18N / "en-US.json"
        code = "en-US"
    return json.loads(path.read_text(encoding="utf-8")) | {"_code": code}


def _dpi() -> None:
    try:
        ctypes.windll.shcore.SetProcessDpiAwareness(1)
    except Exception:
        try:
            ctypes.windll.user32.SetProcessDPIAware()
        except Exception:
            pass


def choose_language() -> str:
    if LANG_FILE.is_file():
        saved = LANG_FILE.read_text(encoding="utf-8").strip()
        if saved in {"en-US", "pt-BR"}:
            return saved
    picked = {"code": "en-US"}
    dialog = tk.Tk()
    dialog.title("PdfSwap")
    dialog.configure(bg=BG)
    dialog.resizable(False, False)
    tk.Label(dialog, text="PdfSwap", bg=BG, fg=INK, font=("Segoe UI", 18, "bold")).pack(padx=28, pady=(22, 4))
    tk.Label(dialog, text="Which language?    Qual idioma?", bg=BG, fg=MUTED, font=("Segoe UI", 10)).pack(padx=28)

    def take(code: str) -> None:
        picked["code"] = code
        LANG_FILE.write_text(code, encoding="utf-8")
        dialog.destroy()

    row = tk.Frame(dialog, bg=BG)
    row.pack(padx=28, pady=(16, 22))
    for text, code in (("English", "en-US"), ("Português", "pt-BR")):
        tk.Button(
            row, text=text, command=lambda c=code: take(c),
            bg=ACCENT, fg="white", activebackground=ACCENT_DK, activeforeground="white",
            relief="flat", bd=0, font=("Segoe UI", 10), padx=16, pady=8, cursor="hand2",
        ).pack(side="left", padx=6)
    dialog.mainloop()
    return picked["code"]


class App(tk.Tk):
    def __init__(self, strings: dict):
        super().__init__()
        self.s = strings
        self.title(self.s["title"])
        self.configure(bg=BG)
        self.resizable(False, False)
        self.log_open = False
        self.events: queue.Queue = queue.Queue()
        self.can_run = False
        self._build()
        self._fit()
        self.after(100, self._drain)
        self.after(150, self.run_preflight)

    def _fit(self) -> None:
        self.update_idletasks()
        self.geometry(f"{self.winfo_reqwidth()}x{self.winfo_reqheight()}")

    def _entry(self, parent, variable) -> tk.Entry:
        wrap = tk.Frame(parent, bg=CARD, highlightbackground=LINE, highlightthickness=1)
        wrap.pack(fill="x", pady=(4, 0))
        entry = tk.Entry(
            wrap, textvariable=variable, relief="flat", bd=0, bg=CARD, fg=INK,
            insertbackground=INK, font=("Segoe UI", 11),
        )
        entry.pack(fill="x", padx=10, pady=8)
        return entry

    def _build(self) -> None:
        self.columnconfigure(0, weight=0)
        self.rowconfigure(0, weight=1)

        main = tk.Frame(self, bg=BG, padx=22, pady=18)
        main.grid(row=0, column=0, sticky="nsew")

        tk.Label(main, text="PdfSwap", bg=BG, fg=INK, font=("Segoe UI", 20, "bold")).pack(anchor="w")
        tk.Label(main, text=self.s["subtitle"], bg=BG, fg=MUTED, font=("Segoe UI", 10)).pack(anchor="w", pady=(2, 14))

        card = tk.Frame(main, bg=CARD, highlightbackground=LINE, highlightthickness=1, padx=16, pady=14)
        card.pack(fill="x")

        tk.Label(card, text=self.s["file"], bg=CARD, fg=MUTED, font=("Segoe UI", 9)).pack(anchor="w")
        file_row = tk.Frame(card, bg=CARD)
        file_row.pack(fill="x", pady=(4, 10))
        self.path = tk.StringVar()
        path_wrap = tk.Frame(file_row, bg=CARD, highlightbackground=LINE, highlightthickness=1)
        path_wrap.pack(side="left", fill="x", expand=True)
        tk.Entry(
            path_wrap, textvariable=self.path, relief="flat", bd=0, bg=CARD, fg=INK,
            insertbackground=INK, font=("Segoe UI", 11),
        ).pack(fill="x", padx=10, pady=8)
        tk.Button(
            file_row, text=self.s["browse"], command=self.browse,
            bg=FIELD, fg=INK, activebackground=LINE, relief="flat", bd=0,
            font=("Segoe UI", 10), padx=12, pady=8, cursor="hand2",
        ).pack(side="left", padx=(8, 0))

        self.find = tk.StringVar()
        self.repl = tk.StringVar()
        tk.Label(card, text=self.s["find"], bg=CARD, fg=MUTED, font=("Segoe UI", 9)).pack(anchor="w")
        self._entry(card, self.find)
        tk.Label(card, text=self.s["replace"], bg=CARD, fg=MUTED, font=("Segoe UI", 9)).pack(anchor="w", pady=(10, 0))
        self._entry(card, self.repl)

        self.ignore = tk.BooleanVar(value=False)
        self.overwrite = tk.BooleanVar(value=False)
        opts = tk.Frame(card, bg=CARD)
        opts.pack(anchor="w", pady=(12, 0))
        for text, var in ((self.s["ignore_case"], self.ignore), (self.s["overwrite"], self.overwrite)):
            tk.Checkbutton(
                opts, text=text, variable=var, bg=CARD, fg=INK, activebackground=CARD,
                activeforeground=INK, selectcolor=CARD, font=("Segoe UI", 10),
            ).pack(anchor="w")

        actions = tk.Frame(main, bg=BG)
        actions.pack(fill="x", pady=(14, 0))
        self.preview_btn = tk.Button(
            actions, text=self.s["preview"], command=self.on_preview,
            bg=CARD, fg=INK, activebackground=FIELD, relief="flat", bd=0,
            highlightbackground=LINE, highlightthickness=1,
            font=("Segoe UI", 10), padx=14, pady=8, cursor="hand2",
        )
        self.preview_btn.pack(side="left")
        self.swap_btn = tk.Button(
            actions, text=self.s["swap"], command=self.on_swap,
            bg=ACCENT, fg="white", activebackground=ACCENT_DK, activeforeground="white",
            relief="flat", bd=0, font=("Segoe UI", 10, "bold"), padx=18, pady=8, cursor="hand2",
        )
        self.swap_btn.pack(side="left", padx=(8, 0))
        self.install_btn = tk.Button(
            actions, text=self.s["install"], command=self.install,
            bg=CARD, fg=INK, relief="flat", bd=0, font=("Segoe UI", 10), padx=12, pady=8, cursor="hand2",
        )

        self.status = tk.StringVar(value=self.s["ready"])
        self.status_lbl = tk.Label(main, textvariable=self.status, bg=BG, fg=MUTED, font=("Segoe UI", 9), anchor="w")
        self.status_lbl.pack(fill="x", pady=(10, 0))

        bar = tk.Frame(main, bg=BG)
        bar.pack(fill="x", pady=(8, 0))
        self.log_toggle = tk.Button(
            bar, text="▸  " + self.s["activity"], command=self.toggle_log,
            bg=BG, fg=MUTED, activebackground=BG, activeforeground=INK,
            relief="flat", bd=0, font=("Segoe UI", 9), cursor="hand2",
        )
        self.log_toggle.pack(side="left")

        self.log_frame = tk.Frame(self, bg=LOG_BG, padx=12, pady=12, width=300)
        header = tk.Frame(self.log_frame, bg=LOG_BG)
        header.pack(fill="x")
        tk.Label(header, text=self.s["activity"], bg=LOG_BG, fg=LOG_FG, font=("Segoe UI", 10, "bold")).pack(side="left")
        for text, cmd in (
            (self.s["hide_log"], self.toggle_log),
            (self.s["preflight"], self.run_preflight),
            (self.s["clear"], self.clear_log),
        ):
            tk.Button(
                header, text=text, command=cmd, bg=LOG_BG, fg="#b7bdc7",
                activebackground=LOG_BG, activeforeground="white", relief="flat", bd=0,
                font=("Segoe UI", 9), cursor="hand2",
            ).pack(side="right", padx=(8, 0))
        self.log = tk.Text(
            self.log_frame, width=36, height=18, wrap="word", state="disabled",
            bg=LOG_BG, fg=LOG_FG, insertbackground=LOG_FG, relief="flat", bd=0,
            font=("Consolas", 9),
        )
        self.log.pack(fill="both", expand=True, pady=(8, 0))

    def _set_status(self, text: str, color: str = MUTED) -> None:
        self.status.set(text)
        self.status_lbl.configure(fg=color)

    def write_log(self, message: str) -> None:
        line = f"[{datetime.now():%H:%M:%S}] {message}\n"
        self.log.configure(state="normal")
        self.log.insert("end", line)
        self.log.see("end")
        self.log.configure(state="disabled")

    def clear_log(self) -> None:
        self.log.configure(state="normal")
        self.log.delete("1.0", "end")
        self.log.configure(state="disabled")

    def toggle_log(self) -> None:
        if self.log_open:
            self.log_frame.grid_forget()
            self.log_open = False
            self.log_toggle.configure(text="▸  " + self.s["activity"])
        else:
            self.log_frame.grid(row=0, column=1, sticky="ns")
            self.log_open = True
            self.log_toggle.configure(text="▾  " + self.s["activity"])
        self._fit()

    def browse(self) -> None:
        picked = filedialog.askopenfilename(
            title=self.s["pick_pdf"],
            filetypes=[(self.s["pdf_filter"], "*.pdf"), ("All", "*.*")],
        )
        if picked:
            self.path.set(picked)

    def _buttons(self, enabled: bool) -> None:
        state = "normal" if enabled else "disabled"
        self.preview_btn.configure(state=state)
        self.swap_btn.configure(state=state, bg=ACCENT if enabled else "#9aa3b2")

    def run_preflight(self) -> None:
        checks = []
        try:
            import pymupdf
            checks.append(("Pass", f"PyMuPDF {pymupdf.version[0]}"))
        except Exception as exc:
            checks.append(("Fail", f"PyMuPDF missing ({exc})"))
        try:
            probe = ROOT / ".preflight-write"
            probe.write_text("ok", encoding="utf-8")
            probe.unlink(missing_ok=True)
            checks.append(("Pass", "Can write next to the tool"))
        except Exception as exc:
            checks.append(("Fail", f"Tool folder is not writable ({exc})"))
        checks.append(("Pass", f"UI {self.s['_code']}"))
        self.can_run = not any(state == "Fail" for state, _detail in checks)
        if self.can_run:
            self._set_status(self.s["preflight_ok"].format(n=len(checks)), OK)
            self.write_log(self.s["preflight_ok"].format(n=len(checks)))
            self.install_btn.pack_forget()
        else:
            self._set_status(self.s["preflight_bad"], BAD)
            self.write_log(self.s["preflight_bad"])
            self.install_btn.pack(side="left", padx=(8, 0))
        for state, detail in checks:
            self.write_log(f"Preflight {state}: {detail}")
        self._buttons(self.can_run)

    def install(self) -> None:
        self.write_log(self.s["installing"])
        self._set_status(self.s["installing"])

        def work() -> None:
            proc = subprocess.run(
                [sys.executable, "-m", "pip", "install", "pymupdf"],
                capture_output=True,
                text=True,
            )
            tail = (proc.stdout or "") + (proc.stderr or "")
            last = tail.strip().splitlines()[-1] if tail.strip() else f"exit {proc.returncode}"
            self.events.put(("installed", proc.returncode, last))

        threading.Thread(target=work, daemon=True).start()

    def _inputs(self):
        path = self.path.get().strip()
        needle = self.find.get()
        if not path:
            messagebox.showinfo(self.s["title"], self.s["need_file"])
            return None
        if not needle:
            messagebox.showinfo(self.s["title"], self.s["need_find"])
            return None
        return Path(path), needle, self.repl.get(), not self.ignore.get()

    def on_preview(self) -> None:
        got = self._inputs()
        if not got:
            return
        path, needle, _repl, match_case = got
        self._set_status(self.s["working"])
        self.write_log(f"Preview '{needle}' in {path.name}")

        def work() -> None:
            try:
                report = engine.preview(path, needle, match_case)
                self.events.put(("preview", report, None))
            except Exception as exc:
                self.events.put(("preview", None, exc))

        threading.Thread(target=work, daemon=True).start()

    def on_swap(self) -> None:
        if not self.can_run:
            messagebox.showinfo(self.s["title"], self.s["cannot_run"])
            return
        got = self._inputs()
        if not got:
            return
        path, needle, repl, match_case = got
        self._set_status(self.s["working"])
        self.write_log(f"Swap '{needle}' -> '{repl}' in {path.name}")

        def work() -> None:
            try:
                report = engine.swap(
                    path,
                    needle,
                    repl,
                    match_case=match_case,
                    overwrite=self.overwrite.get(),
                )
                self.events.put(("swap", report, None))
            except Exception as exc:
                self.events.put(("swap", None, exc))

        threading.Thread(target=work, daemon=True).start()

    def _drain(self) -> None:
        try:
            while True:
                kind, payload, err = self.events.get_nowait()
                self._handle(kind, payload, err)
        except queue.Empty:
            pass
        self.after(100, self._drain)

    def _handle(self, kind: str, payload, err) -> None:
        if kind == "installed":
            _code, last = payload, err
            self.write_log(last)
            self.run_preflight()
            return
        if err is not None:
            self._set_status(self.s["fail"], BAD)
            self.write_log(f"{self.s['fail']} {err}")
            messagebox.showerror(self.s["title"], str(err))
            return
        report = payload
        for warning in report.warnings:
            self.write_log(warning)
        if kind == "preview":
            pages = sorted({hit.page for hit in report.hits})
            text = self.s["preview_ok"].format(n=report.count) if report.count else self.s["none"]
            self._set_status(text, OK if report.count else MUTED)
            self.write_log(text + (f" Pages {pages}" if pages else ""))
            return
        if report.output:
            shrunk = sum(1 for hit in report.hits if hit.shrunk)
            self._set_status(self.s["saved"].format(path=report.output.name), OK)
            self.write_log(self.s["done"].format(n=report.count, pages=len({h.page for h in report.hits})))
            self.write_log(self.s["saved"].format(path=report.output))
            os.startfile(report.output)
            if shrunk:
                self.write_log(f"{shrunk} swap(s) were a bit longer, so the size was nudged down to stay in the same box.")
        else:
            self._set_status(self.s["none"], MUTED)
            self.write_log(self.s["none"])


def main() -> None:
    exe = Path(sys.executable)
    if exe.name.lower() == "python.exe":
        windowed = exe.with_name("pythonw.exe")
        if windowed.is_file():
            subprocess.Popen([str(windowed), str(Path(__file__).resolve())], cwd=str(ROOT))
            return
    _dpi()
    code = choose_language()
    App(load_strings(code)).mainloop()


if __name__ == "__main__":
    main()

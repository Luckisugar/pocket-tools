"""Double-click this. No console window."""

import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
EXE = Path(sys.executable)
if EXE.name.lower() == "python.exe":
    windowed = EXE.with_name("pythonw.exe")
    if windowed.is_file():
        subprocess.Popen([str(windowed), str(HERE / "PdfSwap.pyw")], cwd=str(HERE))
        raise SystemExit

sys.path.insert(0, str(HERE))
import app

app.main()

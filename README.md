<div align="center">

# PdfSwap

### Find a string in a PDF. Swap only that text.

Font, size, and color stay. Everything you did not name stays.

[![Windows](https://img.shields.io/badge/Windows-10%2F11-0078D6?style=for-the-badge&logo=windows&logoColor=white)](https://www.microsoft.com/windows)
[![Python](https://img.shields.io/badge/Python-3.11%2B-3776AB?style=for-the-badge&logo=python&logoColor=white)](https://www.python.org/)
[![License: AGPL-3.0](https://img.shields.io/badge/License-AGPL--3.0-blue?style=for-the-badge)](./LICENSE)
[![UI](https://img.shields.io/badge/UI-EN%20%7C%20PT--BR-f59e0b?style=for-the-badge)](#interface-language--idioma)
[![GitHub stars](https://img.shields.io/github/stars/Luckisugar/PdfSwap?style=for-the-badge)](https://github.com/Luckisugar/PdfSwap/stargazers)

**Author:** [Luckisugar](https://github.com/Luckisugar) · **Repo:** [Luckisugar/PdfSwap](https://github.com/Luckisugar/PdfSwap)

[Screenshot](#screenshot) · [Install](#install) · [Use](#use) · [Limits](#limits) · [Português](#português-brasil) · [License](#license)

</div>

---

## Screenshot

![PdfSwap](docs/screenshot.png)

---

## Install

You need Python 3 on Windows.

```bat
git clone https://github.com/Luckisugar/PdfSwap.git
cd PdfSwap
py -3 -m pip install -r requirements.txt
run.bat
```

`run.bat` opens the window with no terminal left behind. You can also double-click `PdfSwap.pyw` when Windows already opens `.pyw` files with Python.

First launch asks English or Português. The choice is saved in `ui-language.txt` next to the app. Delete that file to pick again.

Uninstall = delete the folder. Nothing is written outside it except the PDF you chose to save.

---

## Use

1. Pick a PDF.
2. Type what to find, and what to put in its place.
3. **Preview** shows how many hits, and which pages.
4. **Swap** writes `Name.swapped.pdf` beside the original. The original is not touched.
5. **Overwrite original** keeps a `Name.bak-timestamp.pdf`, then saves over the original.

The activity log starts hidden. **Activity** opens it on the side. Hide shrinks the window back. Preflight runs on startup and lands in that same log.

---

## Limits

- Search is per visual line. A phrase split across two lines is not one hit.
- Scanned pages (a photo of paper) have no text to swap.
- Password-locked files need to be unlocked first.
- If the new text would run into the next word, the size is nudged down so it stays in the gap.
- If the original font is a subset and cannot draw the new letters, PdfSwap uses the same family from Windows, then a built-in font. The log says which.
- The old letters are covered, not deleted from the file. Copy-paste on that line can still return the original string.

---

## Interface language / Idioma

First launch asks for the UI language. The choice is stored next to the tool as `ui-language.txt` and goes away when you delete the folder.

---

## Português (Brasil)

O PdfSwap acha um texto no PDF e troca só ele. Fonte, tamanho, cor e o resto ficam como estavam.

```bat
git clone https://github.com/Luckisugar/PdfSwap.git
cd PdfSwap
py -3 -m pip install -r requirements.txt
run.bat
```

A primeira abertura pergunta o idioma. A escolha fica em `ui-language.txt`.

1. Escolhe o PDF.
2. Digita o que localizar e o que colocar no lugar.
3. **Prévia** mostra a quantidade e as páginas.
4. **Trocar** grava `Nome.swapped.pdf` ao lado. O original fica quieto.
5. **Sobrescrever** guarda um `.bak` com data e hora e então grava por cima.

O log de atividade começa fechado. **Atividade** abre do lado. Ocultar encolhe a janela.

Páginas escaneadas não têm texto. Frase cortada em duas linhas não conta como uma ocorrência. Texto mais largo que o vão até a próxima palavra encolhe um pouco para caber. A palavra antiga continua no arquivo por baixo da cobertura: copiar e colar ainda pode trazer o texto antigo.

---

## Star history

[![Star History Chart](https://api.star-history.com/svg?repos=Luckisugar/PdfSwap&type=Date)](https://star-history.com/#Luckisugar/PdfSwap&Date)

---

## License

[GNU AGPL-3.0](./LICENSE), because PdfSwap calls [PyMuPDF](https://pymupdf.readthedocs.io/), which is AGPL-3.0 (Artifex).

Full text: https://www.gnu.org/licenses/agpl-3.0.txt

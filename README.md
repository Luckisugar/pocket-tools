English - US
# Video to Audio

Free interactive tool that extracts audio from videos. Built for VFX workflows and FL Studio cleanup.

**Made by ttv drigotine**

## Quick start

1. Double-click **`START TOOL.bat`**, You can also run `python -m video_to_audio`..
2. **First thing**: choose your language (English or Português do Brasil).
3. Follow the on-screen steps
3. Place folders or videos into **`VIDEO IN`** folder, if it doesn't exist, the tool will make it
4. Grab extracted audio from **`AUDIO OUT`** folder, if it doesn't exist, the tool will make it

## Features

- Interactive step-by-step menus with input validation
- Nested folder support (videos inside subfolders are found automatically)
- Single-file or bulk extraction per source folder
- Fixed output naming: `folder-audios-extracted` and `filename-audios-extracted`
- Overwrite protection with skip/overwrite/cancel options
- WAV default (best for FL Studio / Edison denoise)
- Language selection on start: English or Brazilian Portuguese (PT-BR)

## Requirements

- Windows 11
- Python 3.10+ ([python.org](https://www.python.org/downloads/))
- On first run, the tool auto-installs `imageio-ffmpeg` (bundled ffmpeg)

Optional manual install:

```bash
pip install -r requirements.txt
```

## Supported video formats

mp4, mkv, mov, avi, webm, m4v, wmv, flv, ts, mpeg, mpg, 3gp

## License

Free to use. Share it, don't sell it as your own tho.
------------------------------------------------------------------------------------------------------------
Português - BR
# Video to Audio

Ferramenta interativa gratuita que extrai áudio de vídeos. Desenvolvida para fluxos de trabalho de efeitos visuais (VFX) e limpeza no FL Studio.
**Criada por ttv drigotine**

## Introdução rápida

1. Clique duas vezes em **`START TOOL.bat`**. Você também pode executar `python -m video_to_audio`.
2. **Primeiro**: escolha o idioma (English ou Português do Brasil).
3. Siga as etapas exibidas na tela
3. Coloque pastas ou vídeos na pasta **`VIDEO IN`**; caso ela não exista, a ferramenta a criará
4. Pegue o áudio extraído na pasta **`AUDIO OUT`**; caso ela não exista, a ferramenta a criará

## Recursos

- Menus interativos passo a passo com validação de entrada
- Suporte a pastas aninhadas (vídeos dentro de subpastas são localizados automaticamente)
- Extração de um único arquivo ou em lote por pasta de origem
- Nomeação fixa da saída: `pasta-áudios-extraídos` e `nome-do-arquivo-áudios-extraídos`
- Proteção contra sobrescrita com opções para pular/sobrescrever/cancelar
- Padrão WAV (ideal para redução de ruído no FL Studio / Edison)
- Seleção de idioma no início: English ou Português (Brasil)

## Requisitos

- Windows 11
- Python 3.10+ ([python.org](https://www.python.org/downloads/))
- Na primeira execução, a ferramenta instala automaticamente `imageio-ffmpeg` (ffmpeg integrado)

Instalação manual opcional:
```bash
pip install -r requirements.txt
```

## Formatos de vídeo compatíveis

mp4, mkv, mov, avi, webm, m4v, wmv, flv, ts, mpeg, mpg, 3gp

## Licença

Uso gratuito. Pode compartilhar, mas não vende não em.
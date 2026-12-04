# SunoFile

[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
[![PowerShell](https://img.shields.io/badge/PowerShell-7-5391FE.svg)](https://github.com/PowerShell/PowerShell)
[![Platform](https://img.shields.io/badge/platform-Windows-0078D6.svg)](https://www.microsoft.com/windows)

Paste a Suno song link. SunoFile saves the audio on this PC.

No account. No ads. No website in the middle. The file stays in the folder you pick.

Suno's own download button is capped by plan. A song page still plays. SunoFile saves that audio.

![SunoFile](docs/screenshot.png)

## Contents

- [Install](#install)
- [Use](#use)
- [What you get](#what-you-get)
- [ffmpeg](#ffmpeg)
- [If it fails](#if-it-fails)
- [Uninstall](#uninstall)
- [Star history](#star-history)
- [Português](#português)

## Install

1. Install [PowerShell 7](https://aka.ms/powershell) if `pwsh` is not already on the PC. `winget install --id Microsoft.PowerShell -e` does it.
2. Double-click `SunoFile.exe`. `run.bat` does the same thing.

The exe is the window launcher. It has no console. The rest of the folder has to stay next to it. Moving only the exe does nothing useful.

Windows SmartScreen can say the publisher is unknown, because the exe is not a paid signature. **More info**, then **Run anyway**. That is the normal path for this build.

First launch asks for English or Português. The choice is `ui-language.txt` in this folder. **Language** on the window changes it without a reinstall.

## Use

1. Copy song links. Both of these work:
   - `https://suno.com/song/........`
   - `https://suno.com/s/........`
2. Paste them in **Song links**. **Enter** starts a new line, so you can stack as many as you want. A blank line is ignored. The same link twice is kept once.
3. Click **Check**. One song shows the cover and the title. Several songs show the count and the names.
4. Pick **MP3 320** or **M4A original**.
5. Click **Save**. Confirm. They download one after another, not all at the same time, so Suno is less likely to choke.

**Ctrl+Enter** in the link box runs Check.

Songs land in the `songs` folder next to this tool unless you browse to another folder.

**Show log** opens the activity pane. Preflight runs when the window opens. Warnings stay in that log. The window grows when the log is open and shrinks when you hide it.

## What you get

| Choice | File | Notes |
| --- | --- | --- |
| MP3 320 | `.mp3` | Plays in Windows, phones, players. Cover and title are tagged when the page has them. |
| M4A original | `.m4a` | The playback file as the page serves it (Opus). VLC plays it. Windows Media Player often does not. |

One finished song at a time. The link has to be a song you can open in a browser. Playlists are refused on purpose.

## ffmpeg

MP3 needs ffmpeg. M4A does not.

If ffmpeg is missing, Preflight warns and the window offers **Install ffmpeg**. That runs `winget install --id Gyan.FFmpeg -e` for the current user. No admin password when the user-scope install is enough.

## If it fails

The red banner is the short reason. The log has the detail. A failed save also writes `last-error.txt` in this folder.

Suno can change the player. When that happens, Check says the page had no playable song. Update the tool. Do not paste your Suno password into anything.

## Uninstall

Close SunoFile and delete this folder.

Move anything in `songs` first if you want to keep it. Nothing is installed outside the folder except ffmpeg, and only if you asked for that.

## Star history

[![Star History Chart](https://api.star-history.com/svg?repos=Luckisugar/SunoFile&type=Date)](https://star-history.com/#Luckisugar/SunoFile&Date)

## Português

Cola um link de música da Suno. O SunoFile salva o áudio neste PC.

Sem conta. Sem anúncio. Sem outro site no meio.

O botão de download da própria Suno tem cota do plano. A página da música continua tocando. O SunoFile salva esse áudio.

### Instalar

1. Instala o [PowerShell 7](https://aka.ms/powershell) se o `pwsh` ainda não existe. `winget install --id Microsoft.PowerShell -e`
2. Dá dois cliques em `SunoFile.exe`. O `run.bat` faz a mesma coisa.

O exe abre a janela sem console. A pasta inteira fica junto. Levar só o exe não serve.

O SmartScreen pode dizer que o editor é desconhecido, porque o exe não tem assinatura paga. **Mais informações**, depois **Executar assim mesmo**.

Na primeira abertura escolhe English ou Português. A escolha fica em `ui-language.txt`. O botão **Idioma** troca depois.

### Usar

1. Copia os links (`suno.com/song/...` ou `suno.com/s/...`).
2. Cola em **Links das musicas**. **Enter** quebra a linha. Linha em branco some. Link repetido fica uma vez.
3. Clica em **Verificar**.
4. Escolhe **MP3 320** ou **M4A original**.
5. Clica em **Salvar** e confirma. Baixa uma depois da outra.

**Ctrl+Enter** no campo de links roda Verificar.

Os arquivos vão para a pasta `songs`, ao lado da ferramenta, a menos que você escolha outra.

**Mostrar log** abre o registro. O Preflight roda quando a janela abre. A janela cresce com o log aberto e encolhe quando você oculta.

### O que sai

MP3 toca no Windows e no celular, com capa e título quando a página tem. M4A é o arquivo original do playback (Opus). O VLC toca. O player do Windows muitas vezes não toca.

Uma música pronta por vez. Playlist não entra. O link precisa ser uma música que abre no navegador.

### ffmpeg

MP3 precisa do ffmpeg. M4A não precisa.

Se faltar, o Preflight avisa e a janela oferece **Instalar ffmpeg** (`winget install --id Gyan.FFmpeg -e`, no usuário atual).

### Se falhar

A faixa vermelha é o resumo. O log tem o detalhe. Falha de gravação também deixa `last-error.txt` nesta pasta.

A Suno pode mudar o player. Aí o Verificar diz que não achou áudio. Atualiza a ferramenta. Não cola a senha da Suno em lugar nenhum.

### Desinstalar

Fecha o SunoFile e apaga esta pasta. Tira antes o que quiser guardar de `songs`. Fora da pasta, só o ffmpeg fica, e só se você pediu a instalação.

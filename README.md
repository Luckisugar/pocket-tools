# KeyPop

[![Windows](https://img.shields.io/badge/Windows-10%20%7C%2011-0078D6)](https://github.com/Luckisugar)
[![PowerShell](https://img.shields.io/badge/PowerShell-5.1%2B-5391FE)](https://github.com/Luckisugar)
[![License](https://img.shields.io/badge/license-MIT-22c55e)](LICENSE)

On-screen keys for a livestream. The bar is a fixed WASD pad plus mouse buttons. Other keys you hit show up under that pad until you turn that row off. Point OBS at the bar.

KeyPop reads keys with `GetAsyncKeyState`. It does not install a keyboard hook, does not ask for admin, and does not start with Windows. While **Save keystrokes** is on, the keys you press are written as one line in `logs\run-*.txt` (like `W A S D SPACE`). Turn that off before you type a password.

## Contents

- [Install](#install)
- [Use it on stream](#use-it-on-stream)
- [What the window does](#what-the-window-does)
- [Language](#language)
- [Uninstall](#uninstall)
- [Portugues](#portugues)

## Install

Windows 10 or 11. Windows PowerShell 5.1 is already on the PC. No extra install.

1. Download or clone this folder.
2. Double-click `run.bat`.

First launch asks for English or Portuguese. The choice is saved as `ui-language.txt` in this folder.

## Use it on stream

1. Leave **Show keys** on.
2. Drag the bar where you want it. If clicks pass through the bar, turn **Click-through** off, drag, then turn it back on.
3. In OBS, add **Window Capture** and pick the KeyPop bar, or use **Display Capture** if the bar already sits on the gameplay screen.
4. Exclusive fullscreen can cover the bar. Use borderless windowed.

The control window can be minimized. The bar stays up.

Do not type a password while the bar is live. It will show on the bar, and it will be written into `logs` if saving is on. Uncheck **Save keystrokes** first. The VOD will also show the bar if it is in the scene.

## What the window does

| Control | What it does |
| --- | --- |
| Show keys | Hides the bar. Keys are not drawn while this is off |
| Always on top | Keeps the bar over the game |
| Click-through | Clicks fall through to the game. Drag turns off while this is on |
| Mouse buttons | LMB, RMB on top, MB4, MMB, MB5 under them |
| Recent keys under the pad | Other keys (not WASD or the mouse) sit under the pad. Uncheck to hide that row |
| Recent keys | How many of those linger (about 4 seconds) |
| Save keystrokes | One line of keys in `logs\run-*.txt`, one file each time listening is on. **Open logs** shows the folder |
| Opacity / Size | How loud the bar looks |
| X / Y | Slides the bar across the screen. Dragging the bar moves the sliders too |
| Reset position | Puts the bar back at the top-left of the screen this window is on |
| Show Log | One activity pane. Preflight and actions share it. Hidden by default |

**Preflight** runs on open. Green banner means go. Yellow means it still runs, with a warning in the log. Red means listening stays off.

## Language

`en-US` and `pt-BR`. Change it from **Language**. The tool restarts. Portuguese strings are ASCII on purpose so the window does not garble them.

## Uninstall

Close KeyPop. Delete this folder. Settings, the log, and the language choice live only here. Nothing is left in AppData, Startup, or the registry.

## License

MIT. Copyright (c) 2026 Luckisugar.

## Portugues

Barra de teclas para live. O pad e WASD mais o mouse, fixo. As outras teclas aparecem embaixo, e da para desligar essa faixa. Aponte o OBS para a barra.

O KeyPop le teclas com `GetAsyncKeyState`. Nao instala hook, nao pede admin, nao inicia com o Windows. Com **Salvar teclas da run** ligado, as teclas apertadas vao numa linha so em `logs\run-*.txt`. Desligue isso antes de digitar senha.

### Instalar

Windows 10 ou 11. PowerShell 5.1 ja vem no sistema.

1. Baixe ou clone esta pasta.
2. Duplo clique em `run.bat`.

A primeira abertura pergunta o idioma. A escolha fica em `ui-language.txt`.

### Na live

1. Deixe **Mostrar teclas** ligado.
2. Arraste a barra. Se o clique atravessa, desmarque, arraste, marque de novo.
3. No OBS, **Captura de janela** na barra, ou **Captura de tela** se ela ja esta em cima do jogo.
4. Tela cheia exclusiva pode cobrir a barra. Use janela sem borda.

Pode minimizar a janela de controle. A barra continua.

Nao digite senha com a barra ligada. Ela aparece na barra e, se o save estiver ligado, entra em `logs`. Desmarque **Salvar teclas da run** antes. O VOD tambem mostra a barra se ela estiver na cena.

### Desinstalar

Feche o KeyPop. Apague a pasta. Configuracao, log e idioma ficam so aqui.

[![Star History Chart](https://api.star-history.com/svg?repos=Luckisugar/KeyPop&type=Date)](https://star-history.com/#Luckisugar/KeyPop&Date)

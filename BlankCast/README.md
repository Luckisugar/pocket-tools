<div align="center">

# BlankCast

### Still image, long song, blank title. Your YouTube account.

Pick the audio and the picture. Pick which account. Regular video or Short. Song names become chapters.

[![Windows](https://img.shields.io/badge/Windows-10%2F11-0078D6?style=for-the-badge&logo=windows&logoColor=white)](https://www.microsoft.com/windows)
[![PowerShell](https://img.shields.io/badge/PowerShell-7-5391FE?style=for-the-badge&logo=powershell&logoColor=white)](https://github.com/PowerShell/PowerShell)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue?style=for-the-badge)](./LICENSE)
[![UI](https://img.shields.io/badge/UI-EN%20%7C%20PT--BR-f59e0b?style=for-the-badge)](#interface-language--idioma)
[![GitHub stars](https://img.shields.io/github/stars/Luckisugar/BlankCast?style=for-the-badge)](https://github.com/Luckisugar/BlankCast/stargazers)

**Author:** [Luckisugar](https://github.com/Luckisugar) · **Repo:** [Luckisugar/BlankCast](https://github.com/Luckisugar/BlankCast)

[Screenshot](#screenshot) · [Install](#install) · [Use](#use) · [Accounts](#accounts) · [Chapters](#chapters) · [Shorts](#shorts) · [Limits](#limits) · [Português](#português-brasil) · [License](#license)

</div>

---

## Screenshot

![BlankCast](docs/screenshot.png)

---

## Install

Windows 10 or 11. [PowerShell 7](https://github.com/PowerShell/PowerShell) is preferred. Windows PowerShell 5.1 still opens the window.

Double-click `BlankCast.exe`. `run.bat` opens that same program.

ffmpeg is not bundled. The first preflight says if it is missing. **Activity → Install ffmpeg** installs Gyan.FFmpeg with winget.

First launch asks English or Português. The choice is saved in `ui-language.txt` next to the app. Delete that file to pick again.

Uninstall = delete the folder. Also revoke BlankCast at [myaccount.google.com/permissions](https://myaccount.google.com/permissions). Sign-in tokens live only inside this folder.

---

## Use

1. Click **Add account**. BlankCast uses the Desktop OAuth JSON already in this folder. If none is there, a file picker opens. **Open folder** only shows the folder. It does not choose the file.
2. The browser asks which Google account. Sign in once per channel you want in the list.
3. Pick **Regular video** or **Short**.
4. Pick one or more audio files, and the still image. The image should be a picture of the music you are uploading. The files start in name order, so `1`, `2`, `10` stay in that order. Move up and Move down put a song where you want it, and the chapters follow. Or pick video clips instead of the cover. Those join in the same name order, their audio is dropped, and they loop for the length of the songs.
5. The chapter box fills itself. Each file name is a song, and the time is how long the files before it are. That list is the YouTube description. Rename a line if the file name is ugly. **Load list** still replaces the box from a `.txt` file.
6. Privacy defaults to **Public**. Recommendations need Public. Unlisted and Private stay off the feed.
7. **Make preview**. Play it locally.
8. **Upload**. The confirm box names the account, the shape, the privacy, the length, the size, and the song count.

The title sent to YouTube is a blank character (U+3164), the same pattern as those thumbnail-only music cards. The description is the chapter list built from the audio files, or one blank character when you clear the song box. Tags stay empty. Several files are joined, in that name order, into one video.

**Activity** opens the log on the right. **Hide** shrinks the window. It starts closed and stays closed unless you open it. **Preflight** and **Clear** live in that header. The banner under the buttons is only the one-line result.

---

## Accounts

One Desktop OAuth client covers every channel. Each **Add account** opens Google's account chooser and stores that channel on its own. The dropdown is who receives the next upload. Signing the same channel in again replaces that saved sign-in. **Remove** deletes it from this PC only.

In Google Cloud: enable **YouTube Data API v3**, create an OAuth client of type **Desktop**, download the JSON into this folder. On the consent screen, keep the app in Testing and add each Google account as a test user. If Google shows an unverified-app page, use Advanced and continue.

**Optional: make the channel name look blank** copies U+A78F (LATIN LETTER SINOLOGICAL DOT). YouTube rejects an empty name, the hamza, and the hangul fillers. This is one real letter that draws as a dot. Paste it once in YouTube Studio → Customization → Basic info → name. If YouTube refuses it, stop. More rejected names can lock changes for 24 hours. The @handle cannot be blank, and this app does not rename the channel for you. It is not part of the upload.

While the consent screen stays in Testing, a sign-in lasts about 7 days. Add the account again after that. The free quota is about six uploads a day.

---

## Chapters

Song lines are written into the description. YouTube turns them into chapters. From YouTube Help, [Video chapters](https://support.google.com/youtube/answer/9884579):

> Make sure that the first timestamp you list starts with 00:00. Your video should have at least three timestamps listed in ascending order. The minimum length for video chapters is 10 seconds.

Picking the audio writes one line per file: `00:00` for the first, then the running length. BlankCast blocks the upload on a bad line, a first stamp that is not 00:00, a backwards stamp, a gap under 10 seconds, a stamp past the end of the audio, or a description over 5000 characters. One or two songs is a warning, and the upload still goes. An empty box uploads with a blank description. A song under 10 seconds makes the next stamp too close, and the upload stops until that line is fixed.

Accepted lines look like `00:00 Sunset Convenience` or `02:44 — Tokyo Lemonade`. The file sent to YouTube uses `00:00 — Name`, and `1:02:15 — Name` once the song is past an hour.

---

## Shorts

There is no upload flag that says "this is a Short". YouTube decides from the shape and the length. From YouTube Help, [Understand three-minute YouTube Shorts](https://support.google.com/youtube/answer/15424877):

> You can now create YouTube Shorts up to three minutes in length.

> Any videos uploaded on or after this date with a square or vertical aspect ratio up to three minutes in length will be categorized as Shorts on YouTube.

> Any Short that is over one minute in duration with an active copyright claim of any type, including manual claims, will be blocked globally on YouTube.

**Short** pads the picture to 1080×1920. It does not crop it. Wider than tall stays a normal video even when the audio is short. If the audio is longer than 2:59, tick **Cut to the first 2:59** or switch back to Normal video. Nothing is trimmed unless that box is ticked. Chapters past the cut are an error. Chapter lines are still written into the description. Shorts usually do not draw the chapter bar. After a Short upload the log also prints `https://www.youtube.com/shorts/ID`. The watch link is always `https://www.youtube.com/watch?v=ID`.

---

## Limits

YouTube draws the view count, the publish date, and the length badge. `publicStatsViewable` set to false does not remove them. The reference card people copy still has a view count and a date. The blank parts are the title and, if you paste it yourself, the channel display name.

A video over 15 minutes, and a custom thumbnail, need a phone-verified channel. The app warns and still lets a short test through. If the thumbnail call is refused, the upload itself stands. The frames are the same picture, so the automatic thumbnail matches after processing.

From YouTube's spam, deceptive practices, and scams policy:

> We do not allow content, metadata or behaviour designed to take advantage of the YouTube community, including spamming users or manipulating the platform in ways that mislead them.

A blank title on your own music is the same kind of metadata those channels use. Repeating it can limit or remove a channel. The picture has to be the music you uploaded.

---

## Interface language / Idioma

First launch asks for the UI language. The choice is stored next to the tool as `ui-language.txt` and goes away when you delete the folder. **Language** on the main bar switches and reopens the window.

---

## Português (Brasil)

O BlankCast sobe um áudio seu com uma imagem parada, ou, no lugar da capa, repete um ou mais vídeos sem o áudio deles pela duração das músicas. O título vai em branco. Os nomes das músicas viram capítulos. Dá para guardar várias contas do YouTube e escolher qual recebe o envio, e escolher vídeo normal ou Short.

Dá um duplo clique em `BlankCast.exe`. O `run.bat` abre o mesmo programa.

O ffmpeg não vem junto. Se faltar, **Atividade → Instalar ffmpeg**.

A primeira abertura pergunta o idioma. A escolha fica em `ui-language.txt`. Apaga esse arquivo para escolher de novo.

Desinstalar = apagar a pasta. Revoga o BlankCast em [myaccount.google.com/permissions](https://myaccount.google.com/permissions).

1. Clica em **Adicionar conta**. O BlankCast usa o JSON OAuth Desktop que ja estiver na pasta. Se nao estiver, abre um seletor de arquivo. **Abrir pasta** so mostra a pasta. Nao escolhe o arquivo.
2. O navegador deixa escolher a conta Google. Uma vez por canal.
3. Escolhe **vídeo normal** ou **Short**.
4. Escolhe um ou mais áudios e a imagem. A imagem tem que ser da música que você está enviando. A ordem é pelo nome do arquivo, então `1`, `2`, `10` ficam nessa ordem.
5. A caixa de capítulos se preenche sozinha. O nome do arquivo é a música, e o tempo é a soma dos arquivos anteriores. Essa lista é a descrição do YouTube. Dá para renomear uma linha. **Abrir lista** ainda troca a caixa por um `.txt`.
6. A privacidade começa em **Público**. Recomendação pede Público.
7. **Montar prévia**. Escuta no PC.
8. **Enviar**. A confirmação diz a conta, o formato, a privacidade, a duração, o tamanho e quantas músicas.

O título é o caractere em branco U+3164. A descrição é a lista de capítulos feita a partir dos áudios, ou um caractere em branco se a caixa for esvaziada. Tags ficam vazias. Vários arquivos viram um vídeo só, na ordem do nome.

**Atividade** abre o registro do lado. **Ocultar** encolhe a janela. Ele começa fechado. **Preflight** e **Limpar** ficam nesse cabeçalho.

Uma cliente OAuth Desktop serve para todos os canais. Cada **Adicionar conta** grava aquele canal. A lista escolhe quem recebe o próximo envio. Entrar de novo no mesmo canal substitui o token. **Remover** apaga só deste PC.

No Google Cloud: ativa a **YouTube Data API v3**, cria um cliente OAuth do tipo **Desktop**, baixa o JSON para esta pasta. Na tela de consentimento, deixa em Testing e adiciona cada conta Google como usuário de teste. Se o Google mostrar o aviso de app não verificado, usa Avançado e continua.

**Opcional: deixar o nome do canal em branco** copia U+A78F (LATIN LETTER SINOLOGICAL DOT). O YouTube recusa um nome vazio, o hamza e os preenchimentos hangul. É uma letra de verdade que aparece como um ponto. Cola uma vez em YouTube Studio → Personalização → Informações básicas → nome. Se o YouTube recusar, para. Mais recusas podem travar a troca por 24 horas. O @handle não pode ficar em branco, e o app não renomeia o canal. Não faz parte do envio.

Com a tela de consentimento em Testing, o login dura cerca de 7 dias. A cota grátis é cerca de seis envios por dia.

Da ajuda do YouTube, [capítulos](https://support.google.com/youtube/answer/9884579):

> Make sure that the first timestamp you list starts with 00:00. Your video should have at least three timestamps listed in ascending order. The minimum length for video chapters is 10 seconds.

Linha ruim, primeiro tempo diferente de 00:00, tempo para trás, intervalo menor que 10 segundos, tempo depois do fim do áudio, ou descrição acima de 5000 caracteres, bloqueiam o envio. Uma ou duas músicas só avisam. Caixa vazia envia com descrição em branco.

Da ajuda do YouTube, [Shorts de três minutos](https://support.google.com/youtube/answer/15424877):

> You can now create YouTube Shorts up to three minutes in length.

> Any videos uploaded on or after this date with a square or vertical aspect ratio up to three minutes in length will be categorized as Shorts on YouTube.

> Any Short that is over one minute in duration with an active copyright claim of any type, including manual claims, will be blocked globally on YouTube.

**Short** ajusta a imagem para 1080×1920 sem cortar. Mais largo que alto continua vídeo normal. Se o áudio passa de 2:59, marca **Cortar nos primeiros 2:59** ou volta para vídeo normal. Nada é cortado sem essa caixa. Capítulo depois do corte é erro. O log de um Short também mostra `https://www.youtube.com/shorts/ID`.

O YouTube desenha a contagem de views, a data e a duração. Isso não sai. Vídeo acima de 15 minutos e miniatura personalizada pedem canal verificado por telefone. O app avisa e não trava um teste curto.

Da política de spam do YouTube:

> We do not allow content, metadata or behaviour designed to take advantage of the YouTube community, including spamming users or manipulating the platform in ways that mislead them.

Título em branco na própria música é o mesmo tipo de truque. Repetir pode limitar ou derrubar o canal. A imagem tem que ser da música enviada.

---

## Star history

[![Star History Chart](https://api.star-history.com/svg?repos=Luckisugar/BlankCast&type=Date)](https://star-history.com/#Luckisugar/BlankCast&Date)

---

## License

[MIT](./LICENSE). Copyright (c) 2026 Luckisugar.

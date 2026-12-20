# Spotify Card

A Mac-style Spotify player for the Omarchy bar. The bar shows the cover and the
song; click it and a round, black card opens with everything you need. The
progress bar takes its color from the cover of the song you're playing.

![Spotify Card](preview.png)

## What you get

- **In the bar:** the cover, title and artist. It dims when you pause, and shrinks to the Spotify logo when nothing plays.
- **On the card:** cover, title, artist, album, a progress bar you can drag, play/pause, previous, next, shuffle, repeat and volume.
- **Colors from the cover:** the progress bar picks the color that stands out most. Black and white covers get a light gray.
- **A heart** to like the song without leaving what you're doing.
- **Open Spotify** starts the app, or jumps to its window.
- **A minus** beside it hides the window, like minimizing in Windows: the music plays on. It waits in the dock, the same as Super+M, and Open Spotify or the dock brings it back.

![The progress bar follows the cover](screenshots/cover-colors.png)

| In the bar | |
| --- | --- |
| Playing | ![Playing](screenshots/bar-playing.png) |
| Nothing playing | ![Nothing playing](screenshots/bar-idle.png) |

## Requirements

- Omarchy 4.6 (built and tested on 4.6.1)
- The Spotify desktop app, package `spotify` in the Omarchy repository
- `curl`, `bash` and coreutils, which every Omarchy install has

The Spotify web app is not supported: browsers don't pass on shuffle, repeat or
Spotify's own volume. There is nothing else to set up, no account keys and no
developer app.

## Install

```bash
omarchy plugin add https://github.com/invections/omarchy-spotify-card.git --enable
```

To put it somewhere else on the bar:

```bash
omarchy bar move invections.spotify-card --section centerEnd --index 0
```

## Use

| Action | What it does |
| --- | --- |
| Left click | Open or close the card |
| Right click | Play or pause |
| Middle click | Next song |
| Scroll over a slider | Seek 5 seconds, or change the volume by 5% |

Titles are cut off at 190 pixels. To give them more room:

```bash
omarchy bar set invections.spotify-card maxWidth 260 --json
```

To make the card smaller or bigger, set its size as a share of full size,
from 0.5 to 1.5 (here three quarters):

```bash
omarchy bar set invections.spotify-card cardScale 0.75 --json
```

The card speaks English and Dutch and follows your Omarchy language. Other
languages are welcome: add a file to `i18n/`.

## Good to know

- **The heart is always empty.** Spotify doesn't tell other programs whether you like a song, so the heart only fills for a moment after a click. It does the same as the heart in Spotify: clicking it on a song you already like takes the like away.
- **How liking works.** The plugin asks Hyprland to send Spotify's own shortcut, `Alt+Shift+B`, to the Spotify window. Your focus stays where it is. This needs Spotify to run under XWayland, as it does by default, and its window to be open.

## What it does on your computer

- Reads and controls Spotify over MPRIS, the standard for media players.
- Loads cover art over HTTPS, only from Spotify's image servers (`scdn.co` and `spotifycdn.com`). It fetches each cover with `curl` piped through `head -c`, which stops after 2 MB whatever the server says or sends, and only shows a JPEG or PNG of at most 2048 pixels a side. The bar and the card decode it at the size they draw it.
- Moves Spotify's window to Omarchy's minimized workspace when you click the minus, and back when you open it again, through Hyprland.
- Runs fixed commands only: for each new cover `bash -c` with `curl`, `head` and `base64`, the cover's URL passed as an argument; and only when you click, `hyprctl dispatch` for the heart and `uwsm-app -- spotify` to start Spotify.
- Writes no files, changes none of your settings and collects nothing.

## Remove

```bash
omarchy plugin remove invections.spotify-card
```

## Development

```bash
omarchy plugin validate .
node --test tests/
```

The bar may keep using the old code after you edit a file. `omarchy restart shell`
loads the new version.

## License

[MIT](LICENSE). The songs, artists and covers in the screenshots are made up.

Not made by, or connected to, Spotify. Spotify is a trademark of Spotify AB.

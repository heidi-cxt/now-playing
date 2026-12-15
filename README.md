# now-playing

A small macOS app that shows what's playing in Spotify in a floating window, with lyrics synced to the song.

## Features

- **Floating Now Playing window** that stays on top of other windows: artwork, title, artist, a draggable progress bar, and play/pause/skip controls.
- **Synced lyrics.** By default only the line being sung is shown. Drag the window taller to see the full lyrics with the current line highlighted, and click any line to jump to it. Lyrics come from [LRCLIB](https://lrclib.net), so no API key is needed.
- **Two layouts.** A tall layout, and a wide horizontal one with shuffle and repeat buttons.
- **Spinning record.** In the horizontal layout, the artwork can be shown as a vinyl record that spins while the song plays.
- **Menu bar icon.** Left-click shows or hides the window. Right-click opens a menu with playback controls, a lyrics toggle and a layout switch.
- **Touch Bar controls** on Macs that have one.

## Download

1. Download `lyrics.dmg` from the [latest release](https://github.com/heidi-cxt/now-playing/releases/latest).
2. Open it and drag **lyrics** into **Applications**.
3. Open the app. The first time, macOS blocks it because the app isn't notarized by Apple: click **Done**, then go to **System Settings › Privacy & Security**, scroll down, and click **Open Anyway** next to "lyrics". You only need to do this once per Mac.
4. When the app asks to control Spotify, click **Allow**.

Runs on Apple Silicon and Intel Macs.

## Requirements

- macOS 14 (Sonoma) or later
- The Spotify desktop app
- Xcode, only to build from source

## Building

1. Open `lyrics.xcodeproj` in Xcode.
2. Choose the `lyrics` scheme and run it.

From the command line:

```sh
xcodebuild -project lyrics.xcodeproj -scheme lyrics -configuration Release \
  -destination 'generic/platform=macOS' -derivedDataPath build CODE_SIGN_IDENTITY=- build
```

The app is written to `build/Build/Products/Release/lyrics.app`.

## Permissions

The app controls Spotify with Apple events. The first time it runs, macOS asks whether it may control Spotify; choose **Allow**. If you missed the prompt, turn it on in **System Settings › Privacy & Security › Automation**.

Because local builds are signed ad hoc, macOS may ask again after each rebuild.

## How it works

- Track info, playback position, and shuffle/repeat state are read from Spotify over AppleScript once a second. Between those reads, the app advances its own clock so lyric lines change on time.
- Lyrics are fetched from LRCLIB once per track. Time-stamped lyrics are used when available; otherwise the app falls back to plain lyrics.

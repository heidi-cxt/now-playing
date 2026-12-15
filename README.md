# now-playing

A small macOS app that shows what's playing in Spotify in a floating window, with lyrics synced to the song.

## Features

- **Floating Now Playing window** that stays on top of other windows: artwork, title, artist, a draggable progress bar, and play/pause/skip controls.
- **Synced lyrics.** By default only the line being sung is shown. Drag the window taller to see the full lyrics with the current line highlighted, and click any line to jump to it. Lyrics come from [LRCLIB](https://lrclib.net), so no API key is needed.
- **Two layouts.** A tall layout, and a wide horizontal one with shuffle and repeat buttons.
- **Spinning record.** In the horizontal layout, the artwork can be shown as a vinyl record that spins while the song plays.
- **Menu bar icon.** Left-click shows or hides the window. Right-click opens a menu with playback controls, a lyrics toggle and a layout switch.
- **Touch Bar controls** on Macs that have one.

## Requirements

- macOS 15.5 or later
- The Spotify desktop app
- Xcode, to build from source

## Building

1. Open `lyrics.xcodeproj` in Xcode.
2. Choose the `lyrics` scheme and run it.

From the command line:

```sh
xcodebuild -project lyrics.xcodeproj -scheme lyrics -configuration Release \
  -derivedDataPath build CODE_SIGN_IDENTITY=- build
```

The app is written to `build/Build/Products/Release/lyrics.app`.

## Permissions

The app controls Spotify with Apple events. The first time it runs, macOS asks whether it may control Spotify; choose **Allow**. If you missed the prompt, turn it on in **System Settings › Privacy & Security › Automation**.

Because local builds are signed ad hoc, macOS may ask again after each rebuild.

## How it works

- Track info, playback position, and shuffle/repeat state are read from Spotify over AppleScript once a second. Between those reads, the app advances its own clock so lyric lines change on time.
- Lyrics are fetched from LRCLIB once per track. Time-stamped lyrics are used when available; otherwise the app falls back to plain lyrics.

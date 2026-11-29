# Actor's Helper

A free Mac app that runs lines with you: it reads the other roles, listens for yours, and records your self-tape with a teleprompter.

Requires macOS 15 Sequoia or later.

## Download

1. Download `Actors-Helper-Installer.zip` from the [latest release](https://github.com/sizzlereal/ActorsHelper-Mac/releases/latest).
2. Unzip it and double-click **Install Actor's Helper**. It opens in Script Editor.
3. Press **▶ Run**. The app is copied into Applications and opens.

The app isn't notarized by Apple yet, so the installer also clears the download quarantine flag; otherwise macOS would block the first open.

## Features

- Imports PDF (including scans), Word (.docx), Final Draft (.fdx) and plain text scripts, and picks out characters, dialogue and stage directions.
- Reads every other role aloud with Apple voices, or with ElevenLabs voices on your own API key.
- Listens with Apple speech recognition and moves on when you finish your line, or press Space.
- Records self-tapes with a teleprompter, Voice Isolation, and a subtitle (.srt) file per take, saved in `~/Movies/Actor's Helper`.

## Build from source

Needs Xcode 26 (Swift 6). The app's code is the `ActorsHelperKit` Swift package; the Xcode project holds the app target.

```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test
```

To run the app, open `ActorsHelper.xcodeproj`, choose your own signing team and bundle ID under Signing & Capabilities, and run. `Installer/make-installer.sh` builds the installer zip.

## Privacy

Scripts, settings and takes stay on your Mac. Your spoken lines go through Apple's speech recognition, which macOS may process on Apple's servers. If you add an ElevenLabs key, only your scene partners' line text is sent to ElevenLabs.

## Support

Offered as is, without formal support. If it helps you land the part, you can [buy me a coffee](https://buymeacoffee.com/actorshelper).

© 2026 Euro Digital Partners, LLC. Created by Sean Patterson.

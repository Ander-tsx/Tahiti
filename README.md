<div align="center">
  <img src="docs/assets/icon.png" width="128" height="128" alt="Tahiti icon">
  <h1>Tahiti</h1>
  <p>An island for the top of your Mac that also keeps it awake.</p>
  <p><a href="https://tahiti.kyloo.com.mx/">Website</a> · <a href="https://github.com/Ander-tsx/Tahiti/releases">Releases</a> · <a href="README.es.md">Español</a></p>
</div>

Tahiti sits at the top edge of the screen, around the notch or as a small pill on Macs without one. Point at it, click it
or press <kbd>⌃</kbd><kbd>⌥</kbd><kbd>Space</kbd> and it opens into the features you choose. While it is closed it shows what is going
on: the song that is playing, a timer or your next event.

It is a native Swift app for macOS 14 or later, on Apple silicon and Intel, in English and Spanish.

[![Tahiti in use on a Mac](docs/assets/demo.webp)](https://tahiti.kyloo.com.mx/#demo)

![Now Playing, Clipboard, Keep Awake, Focus, Agenda and Alerts](docs/assets/modules.jpg)

## Features

Turn on only the ones you need and drag them into your order. In Settings › Appearance you can choose a floating pill or a
notch attached to the top edge, and adjust its size and corners.

| Feature | What it does |
| --- | --- |
| **Home** | The first tab: widgets of the features you use most, in up to four sizes, arranged by you. |
| **Now Playing** | Artwork, progress and playback controls for whatever is playing on your Mac. Optional lyrics that follow the song. |
| **Clipboard** | A searchable history of text, links, colors, images and files. Pin items or drag them out. |
| **Quick Actions** | Apps, files, websites, Shortcuts, shell commands and system actions, each with its own keyboard shortcut if you want one. |
| **Keep Awake** | Stops sleep until you turn it off, for a duration, until a time of day or while chosen apps run. Ends by itself on low battery. |
| **Controls** | Volume, sound output and the brightness of the built-in display. |
| **Focus** | A Pomodoro timer with breaks and a total for the day. |
| **Agenda** | The month, your events and a button to join video calls. Reminders are optional. |
| **Mirror** | Your camera before a call, including an iPhone used as a camera. Nothing is recorded. |
| **Alerts** | Brief notices for the charger, battery, sound output and network. |
| **Teleprompter** | Your script scrolling right below the camera, at the pace, size and direction you need. |
| **Converter** | Drag files onto the island, choose a format and drag the result out. Images, PDFs, documents, tables, audio and video. |
| **System** | Processor, memory, network, storage and battery, and the apps that use them most. |
| **Notes** | Notes with headings, checklists, links and #tags. Search, pin, share or save them as Markdown. |

Everything is converted on your Mac. macOS cannot create WebP, OGG, Opus, WebM or MKV files, nor read MKV or WebM; the
Converter adds them when [ffmpeg](https://ffmpeg.org) is installed (`brew install ffmpeg`).

Keep Awake can also keep a MacBook running with the lid closed. That option is off by default. It asks for an
administrator password each time it changes and disables sleep for the whole Mac until you turn it back on.

## Install

1. Download `Tahiti.dmg` from the [latest release](https://github.com/Ander-tsx/Tahiti/releases/latest).
2. Open it and drag Tahiti to Applications.
3. Open Tahiti. macOS will stop it, because the app is not notarized by Apple. You only have to allow it once:
   - **macOS 15 or later:** close the warning, go to **System Settings › Privacy & Security**, scroll down to Security and
     click **Open Anyway**.
   - **macOS 14:** Control-click Tahiti in Applications, choose **Open**, then click **Open** again.

Each release includes a checksum. To check the download, save `Tahiti.dmg.sha256` next to it and run:

```sh
cd ~/Downloads && shasum -a 256 -c Tahiti.dmg.sha256
```

Tahiti tells you in the island when there is a new version, if you let it check, and installs it for you. Because the app
is not notarized, macOS may ask again for permissions such as the calendar after an update.

## Privacy

Tahiti has no account, analytics or telemetry, and makes no network requests you have not agreed to:

- **Updates** come from this repository on GitHub. Tahiti asks before it starts looking for them once a day, and sends
  nothing about you or your Mac.
- **Lyrics** are off by default. While they are on, the title, artist, album and length of each song are sent to
  [LRCLIB](https://lrclib.net), a free lyrics library, to find them.

What stays on your Mac:

- **Permissions** are requested when you use a feature that needs one, never at launch.
- **Clipboard history** is saved unencrypted in your user folder and left out of backups. You can keep it only in memory,
  clear it when you quit or ignore certain apps. Content that apps mark as confidential, such as passwords, is never saved.
- **Calendars and reminders** are only read, and the **camera** is on only while Mirror is open.

## Build

You need Xcode 16 or later.

```sh
scripts/install-tools.sh        # SwiftLint and SwiftFormat into ~/.local/bin
scripts/check.sh                # format, lint, test, build and translations
scripts/check-localization.sh   # every string has a Spanish translation
open Tahiti.xcodeproj
```

After changing text in the app, run `scripts/check-localization.sh --sync` and translate the new entries in
`App/Localizable.xcstrings`.

To release a version, describe it in `CHANGELOG.md` in both languages and push a tag such as `v1.2.0`. The release
workflow builds the app, signs the update with the `SPARKLE_PRIVATE_KEY` secret and publishes it. Installed copies find it
within a day.

## Project structure

| Path | Contents |
| --- | --- |
| `App` | The app target: entry point, icon and translations. |
| `TahitiKit/Sources/TahitiCore` | Preferences, module order and other logic without UI. |
| `TahitiKit/Sources/TahitiUI` | Design system and what modules share: notices, keyboard shortcuts, the `IslandModule` protocol. |
| `TahitiKit/Sources/TahitiShell` | The island, menu bar item, settings and welcome window. |
| `TahitiKit/Sources/*` | One target per module. Modules never depend on each other. |
| `Vendor` | Third-party code. |
| `docs` | The website. |

To add a module:

1. Add its name to `features` in `TahitiKit/Package.swift` and create `Sources/<Name>` and `Tests/<Name>Tests`.
2. Implement `IslandModule`: a descriptor, a content view and, if needed, a settings view and a live activity. Start
   observers in `activate()` and release everything in `deactivate()`.
3. Add it to the list in `App/AppDelegate.swift`.

## Credits

Updates use [Sparkle](https://sparkle-project.org), under the MIT license.

Now Playing uses [mediaremote-adapter](https://github.com/ungive/mediaremote-adapter) by Jonas van den Berg and contributors, under the
[BSD 3-Clause license](Vendor/mediaremote-adapter/LICENSE).

The website's sand is [Aerial Beach 01](https://polyhaven.com/a/aerial_beach_01) from Poly Haven (CC0) and its lettering is [Anybody](https://github.com/Etcetera-Type-Co/Anybody) (SIL Open Font License).

## License

[MIT](LICENSE). Tahiti is an independent project, not affiliated with or endorsed by Apple Inc.

MP3 files are created with [LAME](https://lame.sourceforge.io) 3.100, included in `TahitiKit/Sources/LAME` under the
[LGPL](TahitiKit/Sources/LAME/COPYING).

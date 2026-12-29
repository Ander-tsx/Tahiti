# Tahití

A modular notch companion for macOS that also keeps your Mac awake. It works on Macs with and without a notch.

> Early development. There is no downloadable release yet.

## Roadmap

- [x] Project foundation
- [ ] Notch island and menu bar
- [ ] Keep awake
- [ ] Media controls
- [ ] Clipboard tray
- [ ] Quick actions

## Building

Requires macOS 14 or later and Xcode 16.

```sh
scripts/install-tools.sh   # SwiftLint and SwiftFormat into ~/.local/bin
scripts/check.sh           # format, lint, test and build
open Tahiti.xcodeproj
```

## License

[MIT](LICENSE)

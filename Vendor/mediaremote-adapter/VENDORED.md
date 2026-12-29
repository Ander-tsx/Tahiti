# mediaremote-adapter

Unmodified subset of <https://github.com/ungive/mediaremote-adapter> (BSD 3-Clause, see `LICENSE`).

- Commit: `9e9dcbe4f05e322a35e818c256b3e960c3a74f28`
- Included: `LICENSE`, `bin`, `include`, `src` (without the test client)

Since macOS 15.4 only entitled processes can read now playing information. `/usr/bin/perl` is one of them, so the app
runs the script with it and the script loads the framework. Tahiti's own addition lives in `Vendor/media-parent-watch`.

To update, copy the same paths from a newer commit, review the diff and change the hash above.

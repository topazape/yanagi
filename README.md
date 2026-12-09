<p align="center">
  <img src="docs/images/icon.png" width="120" height="120" alt="Yanagi icon — a sun over two calming waves">
</p>

<h1 align="center">yanagi</h1>

<p align="center">
  A modern, lightweight Japanese IME for macOS — the conversion quality you<br>
  already know, in a new SwiftUI candidate window.
</p>

<p align="center">
  <a href="README-JP.md">🇯🇵 日本語</a> ・ 🇺🇸 English
</p>

<p align="center">
  <img alt="status: alpha" src="https://img.shields.io/badge/status-alpha-lightgrey">
  <img alt="platform: macOS" src="https://img.shields.io/badge/platform-macOS-black">
  <img alt="license: Apache 2.0" src="https://img.shields.io/badge/license-Apache%202.0-blue">
</p>

---

yanagi (Yet Another Nagi) is a Japanese input method frontend for Apple Silicon Macs, forked from [nagi](https://github.com/nv-leo/nagi). It uses a native SwiftUI candidate window and delegates conversion to a separately installed [mozc-server-macos](https://github.com/topazape/mozc-server-macos).

## Features

- **A candidate window that never steals focus** — it's a non-activating
  panel, so the app you're typing into keeps input focus throughout
  conversion.

  ![Converting text in the candidate window](docs/images/candidate-window.gif)

- **`:`-triggered emoji shortcode search** — Slack/GitHub-style: type `:`
  followed by an English keyword to search emoji. Tab browses the full
  emoji list, and recently-used emoji surface first. Mozc's OSS build has
  no shortcode search of its own.

  ![Emoji shortcode search](docs/images/emoji-shortcode.gif)

## Install

1. Follow the [mozc-server-macos README](https://github.com/topazape/mozc-server-macos#readme) to install the server with Homebrew and register the service as the logged-in user.
2. Follow the [source build and installation instructions](app/README.md) to install and launch Yanagi.
3. Log out and back in, then select “ひらがな (Yanagi)” in Input Sources.

## User dictionary

Mozc uses its existing user dictionary during conversion. Editing is temporarily unavailable in Yanagi's dictionary tab because the current server removed the dictionary import IPC command.

## Uninstall

Use “Uninstall Yanagi.app” or `scripts/uninstall-ime.sh` to remove Yanagi. The external Mozc service, dictionary and learning data stay in place. See the [app README](app/README.md) for details.

## Performance targets

- Key → candidate window paint: **≤ 16 ms** (1 frame) as the goal, **≤ 50 ms**
  as the hard cap.
- Resident memory (app + external Mozc server): **≤ 150 MB** typical.
- Cold start (first key after login): **≤ 300 ms** to first paint.

These are targets, not promises. They exist so we notice when a design choice
puts them at risk.


## Development

[Architecture](docs/architecture.md) · [Roadmap](docs/roadmap.md) · [Swift IPC verification](poc/README.md)

## License

Apache License 2.0. See [LICENSE](LICENSE). Yanagi retains the copyright and credits of [nagi](https://github.com/nv-leo/nagi). Mozc-derived code remains subject to [Mozc’s BSD 3-Clause license](LICENSE-Mozc).

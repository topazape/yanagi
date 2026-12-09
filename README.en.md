# yanagi

[日本語](README.md)

yanagi (Yet Another Nagi) is a Japanese input method frontend for Apple Silicon Macs running macOS 13 or later. It is based on nagi, uses a SwiftUI candidate window, and delegates conversion to a separately installed Mozc Server. Yanagi is currently in alpha. [nagi](https://github.com/nv-leo/nagi) · [mozc-server-macos](https://github.com/topazape/mozc-server-macos)

## Features

- The candidate window keeps keyboard focus in the app you're typing into. [Demo](docs/images/candidate-window.gif)
- Type `:` followed by an English keyword to search for emoji. Press Tab to browse all emoji. Recently used emoji appear first. [Demo](docs/images/emoji-shortcode.gif)

## Install

1. Install Mozc Server with Homebrew and register the service as the logged-in user. [Server setup](https://github.com/topazape/mozc-server-macos#readme)
2. Once the cask is published, run `brew install --cask topazape/tap/yanagi`. For manual installation, extract Yanagi.zip from [Releases](https://github.com/topazape/yanagi/releases) and move Yanagi.app into `~/Library/Input Methods/`.
3. Run `open "$HOME/Library/Input Methods/Yanagi.app"` as the logged-in user to register the input source. If quarantine blocks the ad-hoc signed app, verify the download against SHA256SUMS from the release, run `xattr -dr com.apple.quarantine "$HOME/Library/Input Methods/Yanagi.app"`, then open it again. Substitute the actual path if you customized the destination.
4. Log out and back in, then select “ひらがな (Yanagi)” in the input menu.

Update with `brew upgrade --cask topazape/tap/yanagi`. Log out and back in if the previous version is still running.

## User dictionary

Mozc uses its existing user dictionary during conversion. Editing is temporarily unavailable in Yanagi's dictionary tab because the current server removed the dictionary import IPC command.

## Uninstall

For cask installations, switch to another input source and run `brew uninstall --cask topazape/tap/yanagi`. Log out and back in if Yanagi still appears in the input menu.

Use “Uninstall Yanagi.app” or `scripts/uninstall-ime.sh` to remove Yanagi. The external Mozc service, dictionary, and learning data stay in place. [Uninstall instructions](app/README.md#uninstall)

## Performance targets

- Candidate window paint after a keystroke within 16 ms, with a ceiling of 50 ms.
- Typical resident memory of 150 MB or less for Yanagi and the external Mozc Server.
- First paint within 300 ms of the first keystroke after login.

## Development

- [Architecture](docs/architecture.md)
- [Roadmap](docs/roadmap.md)
- [Swift IPC verification](poc/README.md)

## License

Apache License 2.0. Yanagi retains nagi's copyright notices and credits. Mozc-derived code is licensed under the BSD 3-Clause license. [LICENSE](LICENSE) · [LICENSE-Mozc](LICENSE-Mozc) · [nagi](https://github.com/nv-leo/nagi)

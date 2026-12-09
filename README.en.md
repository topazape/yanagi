# yanagi

[日本語](README.md)

Yanagi is a Japanese input method for Apple Silicon Macs running macOS 13 or later. It sends readings to Mozc Server and displays the conversion candidates it receives. Yanagi is currently in alpha.

## Typing and conversion

- Choose candidates while keeping keyboard focus in the app you are typing in. You can adjust the candidate font size in settings. [Candidate window demo](docs/images/candidate-window.gif)
- Type `:` followed by an English keyword to search for emoji. Press Tab immediately after `:` to browse the full list, with recently used emoji first. [Emoji demo](docs/images/emoji-shortcode.gif)

## Install

1. Install Mozc Server with Homebrew and configure it to accept connections from Yanagi. Follow the [Mozc Server setup instructions](https://github.com/topazape/mozc-server-macos/blob/main/README.en.md).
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

- [Build from source](app/README.md)

- [Architecture](docs/architecture.md)
- [Roadmap](docs/roadmap.md)
- [Swift IPC verification](poc/README.md)

## License

Apache License 2.0. Yanagi retains nagi's copyright notices and credits. Mozc-derived code is licensed under the BSD 3-Clause license. [LICENSE](LICENSE) · [LICENSE-Mozc](LICENSE-Mozc) · [nagi](https://github.com/nv-leo/nagi)

# yanagi

[日本語](README.md)

Yanagi is a Japanese input method for Apple Silicon Macs running macOS 15 or later. It sends readings to Mozc Server through dojou and displays the conversion candidates it receives.

Conversion uses the Common Conversion API and requires a dojou build that provides it. The settings window keeps the Mozc controls for conversion preferences and learning history.

## Typing and conversion

- Choose candidates while keeping keyboard focus in the app you are typing in. You can adjust the candidate font size in settings.
- Set `live_conversion = true` under `[engines.mozc]` in dojou’s `config.toml` and restart dojou to see converted text as you type without pressing Space. This setting is off by default.
- Type `:` followed by an English keyword to search for emoji. Press Tab immediately after `:` to browse the full list, with recently used emoji first.

## Install

1. Follow the [Mozc Server setup instructions](https://github.com/topazape/mozc-server-macos/blob/main/README.en.md) to install and start Mozc Server. Then run `brew install --HEAD topazape/tap/dojou` and `brew services start dojou` as your login user.
2. Once the cask is published, run `brew install --cask topazape/tap/yanagi`. For manual installation, extract Yanagi.zip from [Releases](https://github.com/topazape/yanagi/releases) and move Yanagi.app into `~/Library/Input Methods/`.
3. Run `open "$HOME/Library/Input Methods/Yanagi.app"` as the logged-in user to register the input source. If quarantine blocks the ad-hoc signed app, verify the download against SHA256SUMS from the release, run `xattr -dr com.apple.quarantine "$HOME/Library/Input Methods/Yanagi.app"`, then open it again. Substitute the actual path if you customized the destination.
4. Log out and back in, then select “Hiragana (Yanagi)” in the input menu.

Update with `brew upgrade --cask topazape/tap/yanagi`. Log out and back in if the previous version is still running.

dojou writes all default settings at startup if the file is missing. It uses `$XDG_CONFIG_HOME/dojou/config.toml` from the daemon’s environment, with `~/Library/Application Support/dojou/config.toml` as the macOS default. After editing, run `brew services restart dojou`. When upgrading from Yanagi v0.4.0, update Yanagi first, then dojou.

## User dictionary

Mozc uses its existing user dictionary during conversion. Editing is temporarily unavailable in Yanagi's dictionary tab because the current server removed the dictionary import IPC command.

## Uninstall

For cask installations, switch to another input source and run `brew uninstall --cask topazape/tap/yanagi`. Log out and back in if Yanagi still appears in the input menu.

For manual installations, use “Uninstall Yanagi.app” or `scripts/uninstall-ime.sh` to remove Yanagi. The external Mozc service, dictionary, learning data, and settings stay in place. Pass `--system` to the script for a system-wide installation.

## Performance targets

- Candidate window paint after a keystroke within 16 ms, with a ceiling of 50 ms.
- Typical resident memory of 150 MB or less for Yanagi and the external Mozc Server.
- First paint within 300 ms of the first keystroke after login.

## Build from source

With Swift 6.2 or later and Homebrew installed, run these commands from the repository root.

```sh
brew install protobuf swift-protobuf
./scripts/fetch-mozc-proto.sh
./scripts/fetch-emoji-annotations.sh
./scripts/install-ime.sh
```

Log out and back in, select “Hiragana (Yanagi)” in TextEdit, type a reading, and press Space to check conversion.
With live conversion enabled in dojou, type `watashihatoukeigaku` without pressing Space. The converted text should appear as you type.

## License

Apache License 2.0. Yanagi retains nagi's copyright notices and credits. Mozc-derived code is licensed under the BSD 3-Clause license. [LICENSE](LICENSE) · [LICENSE-Mozc](LICENSE-Mozc) · [nagi](https://github.com/nv-leo/nagi)

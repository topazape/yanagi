# Yanagi.app

[日本語](README-JP.md)

Yanagi is an InputMethodKit app for Apple Silicon Macs running macOS 13 or later. Follow the [mozc-server-macos README](https://github.com/topazape/mozc-server-macos#readme) to set up the separate conversion server, including its instructions for a conflicting OSS Mozc LaunchAgent.

## Build and install

Run these from the repository root with Homebrew and Xcode Command Line Tools that provide Swift 6.2 or newer.

```sh
brew install protobuf swift-protobuf
./scripts/fetch-mozc-proto.sh
./scripts/fetch-emoji-annotations.sh
./scripts/install-ime.sh --system
```

The build produces `.build-app/Yanagi.app`. The install script also builds the app, copies it into `/Library/Input Methods/` with `--system` or `~/Library/Input Methods/` by default, then launches it. Log out and back in and select “ひらがな (Yanagi)” in Input Sources. Use a release build for IME registration.

## Uninstall

Open `/Applications/Uninstall Yanagi.app` or run `./scripts/uninstall-ime.sh` from the repository root. Pass `--system` for a system-wide installation or `--all` to check both locations. The uninstaller removes Yanagi and its input-source registration. The external service and its profile in `~/Library/Application Support/Mozc` stay in place.

## Verify conversion

In TextEdit, select “ひらがな (Yanagi)”, type a reading and press Space to convert it. Try a known entry from your Mozc user dictionary. In Yanagi, check preedit, candidate selection, commit and cancel in TextEdit, plus emoji shortcode search and input-source switching.

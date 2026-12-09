# Yanagi.app

[English](README.md)

Apple Silicon Mac（macOS 13 以降）向けの InputMethodKit アプリです。変換には別途 [mozc-server-macos の README](https://github.com/topazape/mozc-server-macos#readme) に従ってセットアップした Mozc Server が必要です。OSS Mozc の LaunchAgent とサービス名が重複する場合の手順もそちらを参照してください。

## GitHub Actions の実機確認用ビルド

[Build Yanagi for macOS](https://github.com/topazape/yanagi/actions/workflows/build-macos.yml) の対象コミットの実行結果から `Yanagi-macos-arm64` をダウンロードし、展開したフォルダで実行します。実機確認用ビルドはアドホック署名済みです。

```sh
ditto -x -k Yanagi.zip .
xattr -dr com.apple.quarantine Yanagi.app
mkdir -p "$HOME/Library/Input Methods"
ditto Yanagi.app "$HOME/Library/Input Methods/Yanagi.app"
open "$HOME/Library/Input Methods/Yanagi.app"
```

ログアウトしてログインし直し、「ひらがな (Yanagi)」を選択します。

## ビルドとインストール

リポジトリのルートで実行します。Swift 6.2 以降を含む Xcode Command Line Tools と Homebrew が必要です。

```sh
brew install protobuf swift-protobuf
./scripts/fetch-mozc-proto.sh
./scripts/fetch-emoji-annotations.sh
./scripts/install-ime.sh --system
```

`build-app.sh` は `.build-app/Yanagi.app` を生成します。`install-ime.sh` もビルドを行い、`--system` 指定時は `/Library/Input Methods/`、指定なしでは `~/Library/Input Methods/` に配置して起動します。ログアウトしてログインし直し、「ひらがな (Yanagi)」を選択してください。アプリのインストールと Mozc Server のセットアップは独立しています。

既存の入力ソースとして登録するには release ビルドを使います。候補ウィンドウ、絵文字ショートコード、設定画面は `Sources/Yanagi/` にあります。

## アンインストール

`/Applications/Uninstall Yanagi.app` を開くか、`./scripts/uninstall-ime.sh` を使います。システム全体にインストールした場合は `--system`、両方の配置先を対象にする場合は `--all` を指定します。

アンインストールは Yanagi の入力ソースとアプリを対象とします。Mozc Server と `~/Library/Application Support/Mozc` にあるユーザー辞書・学習データ・設定は保持されます。

## 動作確認

テキストエディットで「ひらがな (Yanagi)」を選び、読みを入力してスペースキーで変換します。既存のユーザー辞書に登録済みの語が候補に出ることを確認します。Yanagi の辞書タブには、現行の Mozc Server で辞書登録用 IPC が廃止されたため編集を休止している旨が表示されます。

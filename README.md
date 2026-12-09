# yanagi

[English](README.en.md)

yanagi（Yet Another Nagi）は、nagi をベースにした Apple Silicon Mac（macOS 13 以降）向けの日本語 IME フロントエンドです。SwiftUI の候補ウィンドウを使い、変換は別途インストールした Mozc Server に委ねます。現在はアルファ版です。 [nagi](https://github.com/nv-leo/nagi) · [mozc-server-macos](https://github.com/topazape/mozc-server-macos)

## 特徴

- 候補ウィンドウを表示している間も、入力先のアプリで入力を続けられます。 [動作例](docs/images/candidate-window.gif)
- `:` に続けて英語のキーワードを入力すると絵文字を検索できます。Tab で全絵文字を一覧表示し、最近使った絵文字を候補の先頭に表示します。 [動作例](docs/images/emoji-shortcode.gif)

## インストール

1. Homebrew で Mozc Server をインストールし、ログインユーザーでサービスを登録します。 [サーバーのセットアップ手順](https://github.com/topazape/mozc-server-macos#readme)
2. Yanagi をビルドしてインストールします。 [ソースからのビルド・インストール手順](app/README-JP.md#ビルドとインストール)
3. ログアウトしてログインし直し、入力ソースから「ひらがな (Yanagi)」を選びます。

## ユーザー辞書

Mozc の既存ユーザー辞書は変換に使われます。現行のサーバーで従来の辞書登録用 IPC が廃止されたため、Yanagi の辞書タブでは編集を一時休止しています。

## アンインストール

「Uninstall Yanagi.app」または `scripts/uninstall-ime.sh` で Yanagi を削除できます。外部の Mozc Server とユーザー辞書、学習データは保持されます。 [アンインストール手順](app/README-JP.md#アンインストール)

## パフォーマンス目標

- キー入力から候補ウィンドウの描画まで、目標 16 ms 以内、上限 50 ms。
- アプリと外部 Mozc Server の常駐メモリは通常 150 MB 以下。
- ログイン後の最初のキー入力から初回描画まで 300 ms 以内。

## 開発

- [アーキテクチャ](docs/architecture.md)
- [ロードマップ](docs/roadmap.md)
- [Swift IPC の検証](poc/README.md)

## ライセンス

Apache License 2.0。nagi の著作権表示とクレジットを継承します。Mozc 由来のコードは BSD 3-Clause ライセンスに従います。 [LICENSE](LICENSE) · [LICENSE-Mozc](LICENSE-Mozc) · [nagi](https://github.com/nv-leo/nagi)

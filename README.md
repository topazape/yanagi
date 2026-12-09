# yanagi

[English](README.en.md)

yanagi（Yet Another Nagi）は、nagi をベースにした Apple Silicon Mac（macOS 13 以降）向けの日本語 IME フロントエンドです。SwiftUI の候補ウィンドウを使い、変換は別途インストールした Mozc Server に委ねます。現在はアルファ版です。 [nagi](https://github.com/nv-leo/nagi) · [mozc-server-macos](https://github.com/topazape/mozc-server-macos)

## 特徴

- 候補ウィンドウを表示している間も、入力先のアプリで入力を続けられます。 [動作例](docs/images/candidate-window.gif)
- `:` に続けて英語のキーワードを入力すると絵文字を検索できます。Tab で全絵文字を一覧表示し、最近使った絵文字を候補の先頭に表示します。 [動作例](docs/images/emoji-shortcode.gif)

## インストール

1. Homebrew で Mozc Server をインストールし、ログインユーザーでサービスを登録します。 [サーバーのセットアップ手順](https://github.com/topazape/mozc-server-macos#readme)
2. Cask 公開後は `brew install --cask topazape/tap/yanagi` でインストールします。手動の場合は [Releases](https://github.com/topazape/yanagi/releases) の Yanagi.zip を展開し、Yanagi.app を `~/Library/Input Methods/` に配置します。
3. ログイン中のユーザーで `open "$HOME/Library/Input Methods/Yanagi.app"` を実行して入力ソースを登録します。アドホック署名のため隔離属性で起動できない場合は、配布元と SHA256SUMS を確認し、`xattr -dr com.apple.quarantine "$HOME/Library/Input Methods/Yanagi.app"` を実行してから再度開きます。配置先を変更した場合はそのパスを指定してください。
4. ログアウトして再ログインし、入力メニューで「ひらがな (Yanagi)」を選びます。

Cask の更新には `brew upgrade --cask topazape/tap/yanagi` を使います。更新前のプロセスが残る場合は再ログインしてください。

## ユーザー辞書

Mozc の既存ユーザー辞書は変換に使われます。現行のサーバーで従来の辞書登録用 IPC が廃止されたため、Yanagi の辞書タブでは編集を一時休止しています。

## アンインストール

Cask 版は別の入力ソースに切り替えてから `brew uninstall --cask topazape/tap/yanagi` で削除します。入力メニューに残る場合は再ログインしてください。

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

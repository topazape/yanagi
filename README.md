# yanagi

[English](README.en.md)

Yanagi は Apple Silicon Mac（macOS 15 以降）向けの日本語入力アプリです。入力した読みを dojou 経由で Mozc Server に送り、返ってきた変換候補を表示します。

通常の変換には dojou の Common Conversion API を使います。対応する dojou を起動してください。Mozc の変換設定・学習履歴管理は設定画面の Mozc 用の項目から操作できます。

## 入力と変換

- 入力中のアプリで文章を編集しながら変換候補を選べます。候補の文字サイズは設定で変更できます。
- dojou の `config.toml` で `[engines.mozc]` の `live_conversion` を `true` にして dojou を再起動すると、Space を押さなくても入力中に変換結果が表示されます。既定はオフです。
- `:` に続けて英語のキーワードを入力すると、絵文字を検索できます。`:` の直後に Tab を押すと絵文字の一覧が開き、最近使った絵文字が先頭に並びます。

## インストール

1. [mozc-server-macos の手順](https://github.com/topazape/mozc-server-macos#readme) に従って Mozc Server をインストールし、サービスを起動します。続けて `brew install --HEAD topazape/tap/dojou` と `brew services start dojou` をログインユーザーで実行します。
2. Cask 公開後は `brew install --cask topazape/tap/yanagi` でインストールします。手動の場合は [Releases](https://github.com/topazape/yanagi/releases) の Yanagi.zip を展開し、Yanagi.app を `~/Library/Input Methods/` に配置します。
3. ログイン中のユーザーで `open "$HOME/Library/Input Methods/Yanagi.app"` を実行して入力ソースを登録します。アドホック署名のため隔離属性で起動できない場合は、配布元と SHA256SUMS を確認し、`xattr -dr com.apple.quarantine "$HOME/Library/Input Methods/Yanagi.app"` を実行してから再度開きます。配置先を変更した場合はそのパスを指定してください。
4. ログアウトして再ログインし、入力メニューで「Hiragana (Yanagi)」を選びます。

Cask の更新には `brew upgrade --cask topazape/tap/yanagi` を使います。更新前のプロセスが残る場合は再ログインしてください。

dojou は起動時に設定ファイルがなければ全項目の既定値を書き出します。保存先は dojou の起動環境の `$XDG_CONFIG_HOME/dojou/config.toml`、macOS の既定は `~/Library/Application Support/dojou/config.toml` です。編集後は `brew services restart dojou` で反映します。v0.4.0 から更新する場合は、先に Yanagi、次に dojou を更新してください。

## ユーザー辞書

Mozc の既存ユーザー辞書は変換に使われます。現行のサーバーで従来の辞書登録用 IPC が廃止されたため、Yanagi の辞書タブでは編集を一時休止しています。

## アンインストール

Cask 版は別の入力ソースに切り替えてから `brew uninstall --cask topazape/tap/yanagi` で削除します。入力メニューに残る場合は再ログインしてください。

手動インストールの場合は「Uninstall Yanagi.app」または `scripts/uninstall-ime.sh` で Yanagi を削除できます。外部の Mozc Server とユーザー辞書、学習データ、設定は保持されます。システム全体にインストールした場合は、スクリプトに `--system` を指定してください。

## パフォーマンス目標

- キー入力から候補ウィンドウの描画まで、目標 16 ms 以内、上限 50 ms。
- アプリと外部 Mozc Server の常駐メモリは通常 150 MB 以下。
- ログイン後の最初のキー入力から初回描画まで 300 ms 以内。

## ソースからのビルド

Swift 6.2 以降と Homebrew を用意し、リポジトリのルートで実行します。

```sh
brew install protobuf swift-protobuf
./scripts/fetch-mozc-proto.sh
./scripts/fetch-emoji-annotations.sh
./scripts/install-ime.sh
```

再ログイン後、テキストエディットで「Hiragana (Yanagi)」を選び、読みを入力してスペースキーで変換を確認します。
ライブ変換を確認するには、dojou でライブ変換を有効にして再起動し、Space を押さずに「わたしはとうけいがく」と入力して、変換結果が表示されることを確かめます。

## ライセンス

Apache License 2.0。nagi の著作権表示とクレジットを継承します。Mozc 由来のコードは BSD 3-Clause ライセンスに従います。 [LICENSE](LICENSE) · [LICENSE-Mozc](LICENSE-Mozc) · [nagi](https://github.com/nv-leo/nagi)

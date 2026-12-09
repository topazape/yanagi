<p align="center">
  <img src="docs/images/icon.png" width="120" height="120" alt="Yanagi のアイコン — 陽と、静まる 2 本の波">
</p>

<h1 align="center">yanagi</h1>

<p align="center">
  macOS 向けの、モダンで軽量な日本語 IME — おなじみの変換品質を、<br>
  SwiftUI 製の新しい候補ウィンドウで。
</p>

<p align="center">
  🇯🇵 日本語 ・ <a href="README.md">🇺🇸 English</a>
</p>

<p align="center">
  <img alt="status: alpha" src="https://img.shields.io/badge/status-alpha-lightgrey">
  <img alt="platform: macOS" src="https://img.shields.io/badge/platform-macOS-black">
  <img alt="license: Apache 2.0" src="https://img.shields.io/badge/license-Apache%202.0-blue">
</p>

---

yanagi（Yet Another Nagi）は [nagi](https://github.com/nv-leo/nagi) をベースにした、Apple Silicon Mac 向けの日本語 IME フロントエンドです。SwiftUI の候補ウィンドウを使い、変換は別途インストールした [mozc-server-macos](https://github.com/topazape/mozc-server-macos) に委ねます。

## 特徴

- **フォーカスを奪わない候補ウィンドウ** — 非アクティベートパネルとして
  実装されているため、変換中も入力中のアプリのフォーカスが途切れません

  ![候補ウィンドウでの変換](docs/images/candidate-window.gif)

- **`:` 絵文字ショートコード検索** — Slack や GitHub と同じ感覚で、
  `:` に続けて英語のキーワードを打つと絵文字を検索できます。Tab で
  全絵文字を一覧表示、直近使った絵文字は候補の先頭に出ます。Google
  日本語入力の OSS 版にはない機能です

  ![絵文字ショートコード検索](docs/images/emoji-shortcode.gif)

## インストール

1. [mozc-server-macos の README](https://github.com/topazape/mozc-server-macos#readme) に従って、Homebrew でサーバーをインストールし、ログインユーザーでサービスを登録します。
2. [ソースからのビルド・インストール手順](app/README-JP.md)に従って Yanagi を配置・起動します。
3. ログアウトしてログインし直し、入力ソースから「ひらがな (Yanagi)」を選びます。

## ユーザー辞書

Mozc の既存ユーザー辞書は変換に使われます。現行のサーバーで従来の辞書登録用 IPC が廃止されたため、Yanagi の辞書タブでは編集を一時休止しています。

## アンインストール

「Uninstall Yanagi.app」または `scripts/uninstall-ime.sh` で Yanagi を削除できます。外部 Mozc Server と辞書・学習データは残ります。手順は[アプリの README](app/README-JP.md)を参照してください。

## パフォーマンス目標

- キー入力 → 候補ウィンドウ描画: 目標 **16 ms 以内**（1 フレーム）、
  上限 **50 ms 以内**。
- 常駐メモリ（アプリ＋外部 Mozc Server）: 通常 **150 MB 以下**。
- コールドスタート（ログイン後の最初のキー入力）: 初回描画まで
  **300 ms 以内**。

これらは目標であって約束ではありません。設計上の選択がこの目標を
脅かしていないか気づくために存在しています。


## 開発

[アーキテクチャ](docs/architecture.md) ・ [ロードマップ](docs/roadmap.md) ・ [Swift IPC の検証](poc/README.md)

## ライセンス

Apache License 2.0（[LICENSE](LICENSE)）。[nagi](https://github.com/nv-leo/nagi) の著作権表示とクレジットを継承します。Mozc 由来のコードは [Mozc の BSD 3-Clause ライセンス](LICENSE-Mozc)に従います。

<p align="center"><img src="docs/icon.png" width="128" alt="mremoteMOS のアイコン"></p>

<p align="center">
<a href="README.md">English</a> ·
<a href="README.es.md">Español</a> ·
<a href="README.pt.md">Português</a> ·
<a href="README.fr.md">Français</a> ·
<a href="README.de.md">Deutsch</a> ·
<a href="README.ru.md">Русский</a> ·
<a href="README.zh-CN.md">简体中文</a> ·
<b>日本語</b>
</p>

# mremoteMOS：macOS 向けの mRemoteNG 代替アプリ

[![Release](https://img.shields.io/github/v/release/b0tk/mRemoteMOS?label=%E3%83%80%E3%82%A6%E3%83%B3%E3%83%AD%E3%83%BC%E3%83%89)](https://github.com/b0tk/mRemoteMOS/releases/latest)
[![macOS 14+](https://img.shields.io/badge/macOS-14%2B-2e7d8c)](https://b0tk.github.io/mRemoteMOS/)
[![ライセンス Apache 2.0](https://img.shields.io/badge/license-Apache%202.0-2e7d8c)](LICENSE)

[mRemoteNG](https://mremoteng.org) の `confCons.xml` をそのまま開ける、macOS ネイティブ（Swift/SwiftUI）のリモート接続マネージャーです。
Windows の接続ツリーを Mac に持ち込み、SSH、Telnet、シリアルコンソール、RDP、VNC、HTTP/HTTPS などで作業を続けられます。
ネットワーク・システム管理者向けに作られており、古い Cisco 機器にも設定を変えずに接続できます。

**ダウンロード：** [ダウンロードページ](https://b0tk.github.io/mRemoteMOS/) · [Releases](https://github.com/b0tk/mRemoteMOS/releases/latest)

> 現在、アプリの画面はスペイン語です。以下のメニュー名やボタン名は、アプリでの表示どおりに記載しています。

![mremoteMOS](docs/og.png)

## インストール
1. [Releases](https://github.com/b0tk/mRemoteMOS/releases/latest) から `mremoteMOS-1.0.0-macOS.zip` をダウンロードして解凍します。
2. `mremoteMOS.app` を **アプリケーション** フォルダにドラッグします。
3. このアプリは ad-hoc 署名（公証なし）です。初回は右クリック ▸ **開く** ▸ **開く** で起動するか、
   ターミナルで `xattr -dr com.apple.quarantine /Applications/mremoteMOS.app` を実行してください。

動作環境：macOS 14 以降。バージョン 1.0.0 は Intel (x86_64) 向けにビルドされており、Apple シリコン搭載の Mac では Rosetta 経由で動作します。

## ソースからビルド
```bash
scripts/bundle_app.sh             # release ビルドを行い build/mremoteMOS.app を作成
scripts/bundle_app.sh --install   # さらに /Applications にコピー
scripts/test.sh                   # テスト（Xcode 不要、Command Line Tools のみで動作）
```

## 初回起動：confCons.xml の読み込み
1. mremoteMOS を開き ▸ **Importar confCons.xml**（⌘I）。マスターパスワード付きのファイルなら入力を求められます。
2. 接続は `~/Library/Application Support/mremoteMOS/confCons.xml` にコピーされます（元のファイルは変更されません）。
   元のファイルを直接編集したい場合は **Archivo ▸ Abrir archivo de conexiones**（⌘O）。保存時に `.backup` が作成されます。
3. 接続をダブルクリック（または Enter）すると接続します。

以前のバージョン（NMRemote）を使っていた場合、初回起動時に接続と設定が自動的に引き継がれます。

## Cisco
- **Cisco Legacy Crypto**（接続またはフォルダ単位で設定でき継承可能。環境設定 ▸ 接続 で全体に適用することも可能）：
  `diffie-hellman-group1/14-sha1`、`ssh-rsa`、`aes*-cbc`、`3des-cbc`、`hmac-sha1/md5` を追加します。**お使いの `/usr/bin/ssh` が対応するものだけ**が対象です。
  機器側の設定変更は不要です。右クリック ▸ *Conectar con opciones ▸ Forzar Cisco Legacy* からも使えます。
- **Auto Login**：`Username:` / `Password:` を検出すると、ユーザー名とパスワードを一度だけ送信します（Telnet と SSH）。
- **Opening Command**：プロンプト表示時に送信するコマンド（`terminal length 0\nshow version`）。
- **シリアル**：プロトコルは `Serial`、Hostname = `/dev/cu.usbserial-…`、Port = ボーレート（既定値 9600、8N1）。

## プロトコル
| プロトコル | macOS での実装 |
|---|---|
| SSH1/SSH2 | 組み込み PTY 上の `/usr/bin/ssh`（SwiftTerm、xterm-256color） |
| Telnet / RAW / Rlogin | ネイティブ TCP（Network.framework）、IAC ネゴシエーション対応（TTYPE、NAWS、ECHO、SGA） |
| シリアル | `/dev/cu.*` 上の termios |
| HTTP/HTTPS | 組み込み WKWebView、自己署名証明書を許可（設定可能）、Basic/NTLM 認証 |
| RDP | FreeRDP（`brew install freerdp`）があれば使用。なければ一時的な `.rdp` を Windows App で開きます（パスワードは 45 秒間クリップボードにコピー） |
| VNC | `vnc://` → macOS の画面共有 |
| ICA | Citrix Workspace（インストール済みの場合） |
| PowerShell | `pwsh` + Enter-PSSession |
| Ext. App | External Tools（extApps.xml）、%HOSTNAME% %PORT% %USERNAME% %PASSWORD% %DOMAIN% などに対応 |

## ファイル互換性
- ConfVersion ≤2.5（Rijndael CBC）と 2.6 以降（AES-256-GCM + PBKDF2-SHA1）を読み込めます。マスターパスワード、`FullFileEncryption`、
  `Inherit*` による継承にも対応し、未知の属性は保持されます。
- Windows 版 mRemoteNG と互換性のある AES-256-GCM で書き込みます（独立した実装で検証済み：`scripts/verify_export.js`）。
- 非対応：Serpent/Twofish エンジンと CCM/EAX モード（含まれている場合は分かりやすいエラーを表示します）。

## キーボードショートカット
⌘N 新規接続 · ⇧⌘N フォルダ · ⌘I 読み込み · ⌘E 書き出し · ⌘O 開く · ⌘S 保存 · ⌘F 検索 · ⌘↩ 接続 ·
⇧⌘R 再接続 · ⇧⌘D 切断 · ⌘W タブを閉じる · ⇧⌘[ / ⇧⌘] タブ切り替え · F2 名前を変更。

## ライセンスと帰属表示
Apache License 2.0（[LICENSE](LICENSE) を参照）。フォーク、改変、再配布を行う場合は、[NOTICE](NOTICE) ファイルを保持し、
**mremoteMOS** をもとにしていることを https://github.com/b0tk/mRemoteMOS へのリンクとともに分かりやすく明記する必要があります。

mremoteMOS は mRemoteNG に着想を得た独立した実装であり、そのコードは含まれておらず、同プロジェクトとは関係ありません。

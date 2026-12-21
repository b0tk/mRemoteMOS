<p align="center"><img src="docs/icon.png" width="128" alt="mremoteMOS icon"></p>

<p align="center">
<b>English</b> ·
<a href="README.es.md">Español</a> ·
<a href="README.pt.md">Português</a> ·
<a href="README.fr.md">Français</a> ·
<a href="README.de.md">Deutsch</a> ·
<a href="README.ru.md">Русский</a> ·
<a href="README.zh-CN.md">简体中文</a> ·
<a href="README.ja.md">日本語</a>
</p>

# mremoteMOS: an mRemoteNG alternative for macOS

[![Release](https://img.shields.io/github/v/release/b0tk/mRemoteMOS?label=download)](https://github.com/b0tk/mRemoteMOS/releases/latest)
[![macOS 14+](https://img.shields.io/badge/macOS-14%2B-2e7d8c)](https://b0tk.github.io/mRemoteMOS/)
[![License Apache 2.0](https://img.shields.io/badge/license-Apache%202.0-2e7d8c)](LICENSE)

A native (Swift/SwiftUI) remote connections manager for macOS that opens [mRemoteNG](https://mremoteng.org) `confCons.xml` files.
Bring your Windows connection tree to the Mac and keep working over SSH, Telnet, serial console, RDP, VNC, HTTP/HTTPS and more.
Built for network and system administrators: it even talks to old Cisco gear without touching its configuration.

**Download:** [download page](https://b0tk.github.io/mRemoteMOS/) · [Releases](https://github.com/b0tk/mRemoteMOS/releases/latest)

> The app's interface is currently in Spanish. Menu and button names below are quoted as they appear in the app.

![mremoteMOS](docs/og.png)

## Install
1. Download `mremoteMOS-1.0.0-macOS.zip` from [Releases](https://github.com/b0tk/mRemoteMOS/releases/latest) and unzip it.
2. Drag `mremoteMOS.app` to **Applications**.
3. The app is ad-hoc signed (not notarized). The first time, right-click it ▸ **Open** ▸ **Open**,
   or in Terminal: `xattr -dr com.apple.quarantine /Applications/mremoteMOS.app`.

Requirements: macOS 14 or later. Version 1.0.0 is built for Intel (x86_64); on Apple Silicon Macs it runs through Rosetta.

## Build from source
```bash
scripts/bundle_app.sh             # builds release and assembles build/mremoteMOS.app
scripts/bundle_app.sh --install   # also copies it to /Applications
scripts/test.sh                   # tests (works with Command Line Tools only, no Xcode needed)
```

## First run: import your confCons.xml
1. Open mremoteMOS ▸ **Importar confCons.xml** (⌘I). If the file has a master password, you'll be asked for it.
2. Connections are copied to `~/Library/Application Support/mremoteMOS/confCons.xml` (your original file is left untouched).
   To edit the original file directly instead: **Archivo ▸ Abrir archivo de conexiones** (⌘O). A `.backup` is created on save.
3. Double-click a connection (or press Enter) to connect.

If you used the previous version (NMRemote), mremoteMOS copies your connections and preferences automatically on first launch.

## Cisco
- **Cisco Legacy Crypto** (per connection or folder, inheritable; or globally in Preferences ▸ Connections):
  adds `diffie-hellman-group1/14-sha1`, `ssh-rsa`, `aes*-cbc`, `3des-cbc`, `hmac-sha1/md5`, **only those your `/usr/bin/ssh` supports**.
  No changes are needed on the devices. Also available via right-click ▸ *Conectar con opciones ▸ Forzar Cisco Legacy*.
- **Auto Login**: sends username/password when `Username:` / `Password:` is detected (Telnet and SSH), once.
- **Opening Command**: commands sent when the prompt appears (`terminal length 0\nshow version`).
- **Serial**: protocol `Serial`, Hostname = `/dev/cu.usbserial-…`, Port = baud rate (9600 by default, 8N1).

## Protocols
| Protocol | How it works on macOS |
|---|---|
| SSH1/SSH2 | `/usr/bin/ssh` in an embedded PTY (SwiftTerm, xterm-256color) |
| Telnet / RAW / Rlogin | Native TCP (Network.framework) with IAC negotiation (TTYPE, NAWS, ECHO, SGA) |
| Serial | termios on `/dev/cu.*` |
| HTTP/HTTPS | Embedded WKWebView, accepts self-signed certificates (configurable), Basic/NTLM auth |
| RDP | FreeRDP (`brew install freerdp`) if present; otherwise a temporary `.rdp` opened in Windows App (the password is copied to the clipboard for 45 s) |
| VNC | `vnc://` → macOS Screen Sharing |
| ICA | Citrix Workspace (if installed) |
| PowerShell | `pwsh` + Enter-PSSession |
| Ext. App | External Tools (extApps.xml) with %HOSTNAME% %PORT% %USERNAME% %PASSWORD% %DOMAIN% … |

## File compatibility
- Reads ConfVersion ≤2.5 (Rijndael CBC) and 2.6+ (AES-256-GCM + PBKDF2-SHA1), with master password, `FullFileEncryption`
  and `Inherit*` inheritance. Unknown attributes are preserved.
- Writes AES-256-GCM files compatible with mRemoteNG for Windows (verified against an independent implementation: `scripts/verify_export.js`).
- Not supported: the Serpent/Twofish engines and the CCM/EAX modes (a clear error is shown if they appear).

## Shortcuts
⌘N new connection · ⇧⌘N folder · ⌘I import · ⌘E export · ⌘O open · ⌘S save · ⌘F search · ⌘↩ connect ·
⇧⌘R reconnect · ⇧⌘D disconnect · ⌘W close tab · ⇧⌘[ / ⇧⌘] switch tab · F2 rename.

## License and attribution
Apache License 2.0 (see [LICENSE](LICENSE)). Any fork, modification or redistribution must keep the [NOTICE](NOTICE) file
and state visibly that it is based on **mremoteMOS**, linking to https://github.com/b0tk/mRemoteMOS.

mremoteMOS is an independent reimplementation inspired by mRemoteNG; it contains none of its code and is not affiliated with that project.

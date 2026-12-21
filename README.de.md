<p align="center"><img src="docs/icon.png" width="128" alt="mremoteMOS-Symbol"></p>

<p align="center">
<a href="README.md">English</a> ·
<a href="README.es.md">Español</a> ·
<a href="README.pt.md">Português</a> ·
<a href="README.fr.md">Français</a> ·
<b>Deutsch</b> ·
<a href="README.ru.md">Русский</a> ·
<a href="README.zh-CN.md">简体中文</a> ·
<a href="README.ja.md">日本語</a>
</p>

# mremoteMOS: eine mRemoteNG-Alternative für macOS

[![Release](https://img.shields.io/github/v/release/b0tk/mRemoteMOS?label=download)](https://github.com/b0tk/mRemoteMOS/releases/latest)
[![macOS 14+](https://img.shields.io/badge/macOS-14%2B-2e7d8c)](https://b0tk.github.io/mRemoteMOS/)
[![Lizenz Apache 2.0](https://img.shields.io/badge/lizenz-Apache%202.0-2e7d8c)](LICENSE)

Ein nativer (Swift/SwiftUI) Verbindungsmanager für macOS, der `confCons.xml`-Dateien von [mRemoteNG](https://mremoteng.org) öffnet.
Übernimm deinen Verbindungsbaum von Windows auf den Mac und arbeite weiter per SSH, Telnet, serieller Konsole, RDP, VNC, HTTP/HTTPS und mehr.
Gemacht für Netzwerk- und Systemadministratoren: Es spricht sogar mit alten Cisco-Geräten, ohne deren Konfiguration zu ändern.

**Download:** [Download-Seite](https://b0tk.github.io/mRemoteMOS/) · [Releases](https://github.com/b0tk/mRemoteMOS/releases/latest)

> Die Oberfläche der App ist derzeit auf Spanisch. Menü- und Schaltflächennamen werden unten so zitiert, wie sie in der App erscheinen.

![mremoteMOS](docs/og.png)

## Installation
1. Lade `mremoteMOS-1.0.0-macOS.zip` unter [Releases](https://github.com/b0tk/mRemoteMOS/releases/latest) herunter und entpacke die Datei.
2. Ziehe `mremoteMOS.app` in den Ordner **Programme**.
3. Die App ist ad-hoc signiert (nicht notarisiert). Beim ersten Start: Rechtsklick ▸ **Öffnen** ▸ **Öffnen**,
   oder im Terminal: `xattr -dr com.apple.quarantine /Applications/mremoteMOS.app`.

Voraussetzungen: macOS 14 oder neuer. Version 1.0.0 ist für Intel (x86_64) kompiliert; auf Macs mit Apple Silicon läuft sie über Rosetta.

## Aus dem Quellcode bauen
```bash
scripts/bundle_app.sh             # baut Release und erstellt build/mremoteMOS.app
scripts/bundle_app.sh --install   # kopiert sie zusätzlich nach /Applications
scripts/test.sh                   # Tests (funktioniert nur mit den Command Line Tools, ohne Xcode)
```

## Erster Start: confCons.xml importieren
1. Öffne mremoteMOS ▸ **Importar confCons.xml** (⌘I). Hat die Datei ein Master-Passwort, wird es abgefragt.
2. Die Verbindungen werden nach `~/Library/Application Support/mremoteMOS/confCons.xml` kopiert (deine Originaldatei bleibt unverändert).
   Um die Originaldatei direkt zu bearbeiten: **Archivo ▸ Abrir archivo de conexiones** (⌘O). Beim Speichern wird ein `.backup` angelegt.
3. Doppelklicke auf eine Verbindung (oder drücke Enter), um dich zu verbinden.

Wenn du die Vorgängerversion (NMRemote) genutzt hast, übernimmt mremoteMOS deine Verbindungen und Einstellungen beim ersten Start automatisch.

## Cisco
- **Cisco Legacy Crypto** (pro Verbindung oder Ordner, vererbbar; oder global unter Einstellungen ▸ Verbindungen):
  fügt `diffie-hellman-group1/14-sha1`, `ssh-rsa`, `aes*-cbc`, `3des-cbc`, `hmac-sha1/md5` hinzu, **nur soweit dein `/usr/bin/ssh` sie unterstützt**.
  An den Geräten muss nichts geändert werden. Auch per Rechtsklick ▸ *Conectar con opciones ▸ Forzar Cisco Legacy*.
- **Auto Login**: sendet Benutzername/Passwort, sobald `Username:` / `Password:` erkannt wird (Telnet und SSH), einmalig.
- **Opening Command**: Befehle, die beim Erscheinen des Prompts gesendet werden (`terminal length 0\nshow version`).
- **Seriell**: Protokoll `Serial`, Hostname = `/dev/cu.usbserial-…`, Port = Baudrate (standardmäßig 9600, 8N1).

## Protokolle
| Protokoll | Umsetzung unter macOS |
|---|---|
| SSH1/SSH2 | `/usr/bin/ssh` in einem eingebetteten PTY (SwiftTerm, xterm-256color) |
| Telnet / RAW / Rlogin | Natives TCP (Network.framework) mit IAC-Aushandlung (TTYPE, NAWS, ECHO, SGA) |
| Seriell | termios auf `/dev/cu.*` |
| HTTP/HTTPS | Eingebettetes WKWebView, akzeptiert selbstsignierte Zertifikate (einstellbar), Basic/NTLM-Authentifizierung |
| RDP | FreeRDP (`brew install freerdp`), falls vorhanden; sonst eine temporäre `.rdp` in Windows App (das Passwort liegt 45 s in der Zwischenablage) |
| VNC | `vnc://` → Bildschirmfreigabe von macOS |
| ICA | Citrix Workspace (falls installiert) |
| PowerShell | `pwsh` + Enter-PSSession |
| Ext. App | External Tools (extApps.xml) mit %HOSTNAME% %PORT% %USERNAME% %PASSWORD% %DOMAIN% … |

## Dateikompatibilität
- Liest ConfVersion ≤2.5 (Rijndael CBC) und 2.6+ (AES-256-GCM + PBKDF2-SHA1), mit Master-Passwort, `FullFileEncryption`
  und `Inherit*`-Vererbung. Unbekannte Attribute bleiben erhalten.
- Schreibt AES-256-GCM, kompatibel mit mRemoteNG für Windows (geprüft mit einer unabhängigen Implementierung: `scripts/verify_export.js`).
- Nicht unterstützt: die Serpent/Twofish-Engines und die Modi CCM/EAX (in diesem Fall erscheint eine klare Fehlermeldung).

## Tastenkürzel
⌘N neue Verbindung · ⇧⌘N Ordner · ⌘I importieren · ⌘E exportieren · ⌘O öffnen · ⌘S sichern · ⌘F suchen · ⌘↩ verbinden ·
⇧⌘R neu verbinden · ⇧⌘D trennen · ⌘W Tab schließen · ⇧⌘[ / ⇧⌘] Tab wechseln · F2 umbenennen.

## Lizenz und Namensnennung
Apache License 2.0 (siehe [LICENSE](LICENSE)). Jeder Fork, jede Änderung und jede Weiterverbreitung muss die Datei
[NOTICE](NOTICE) beibehalten und sichtbar angeben, dass sie auf **mremoteMOS** basiert, mit Link zu https://github.com/b0tk/mRemoteMOS.

mremoteMOS ist eine unabhängige, von mRemoteNG inspirierte Neuimplementierung; es enthält keinen Code von mRemoteNG und ist nicht mit diesem Projekt verbunden.

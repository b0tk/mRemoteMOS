<p align="center"><img src="docs/icon.png" width="128" alt="Icône de mremoteMOS"></p>

<p align="center">
<a href="README.md">English</a> ·
<a href="README.es.md">Español</a> ·
<a href="README.pt.md">Português</a> ·
<b>Français</b> ·
<a href="README.de.md">Deutsch</a> ·
<a href="README.ru.md">Русский</a> ·
<a href="README.zh-CN.md">简体中文</a> ·
<a href="README.ja.md">日本語</a>
</p>

# mremoteMOS : une alternative à mRemoteNG pour macOS

[![Release](https://img.shields.io/github/v/release/b0tk/mRemoteMOS?label=t%C3%A9l%C3%A9charger)](https://github.com/b0tk/mRemoteMOS/releases/latest)
[![macOS 14+](https://img.shields.io/badge/macOS-14%2B-2e7d8c)](https://b0tk.github.io/mRemoteMOS/)
[![Licence Apache 2.0](https://img.shields.io/badge/licence-Apache%202.0-2e7d8c)](LICENSE)

Gestionnaire de connexions à distance natif (Swift/SwiftUI) pour macOS, compatible avec les fichiers `confCons.xml` de [mRemoteNG](https://mremoteng.org).
Importez votre arborescence de connexions Windows et continuez à travailler sur Mac en SSH, Telnet, console série, RDP, VNC, HTTP/HTTPS et plus.
Conçu pour les administrateurs réseau et système : il dialogue même avec les anciens équipements Cisco sans modifier leur configuration.

**Téléchargement :** [page de téléchargement](https://b0tk.github.io/mRemoteMOS/) · [Releases](https://github.com/b0tk/mRemoteMOS/releases/latest)

> L'interface de l'application est actuellement en espagnol. Les noms de menus et de boutons ci-dessous sont cités tels qu'ils apparaissent dans l'application.

![mremoteMOS](docs/og.png)

## Installation
1. Téléchargez `mremoteMOS-1.0.0-macOS.zip` depuis les [Releases](https://github.com/b0tk/mRemoteMOS/releases/latest) et décompressez-le.
2. Glissez `mremoteMOS.app` dans **Applications**.
3. L'application est signée ad hoc (non notarisée). La première fois : clic droit ▸ **Ouvrir** ▸ **Ouvrir**,
   ou dans le Terminal : `xattr -dr com.apple.quarantine /Applications/mremoteMOS.app`.

Configuration requise : macOS 14 ou ultérieur. La version 1.0.0 est compilée pour Intel (x86_64) ; sur les Mac Apple Silicon, elle fonctionne via Rosetta.

## Compiler depuis les sources
```bash
scripts/bundle_app.sh             # compile en release et assemble build/mremoteMOS.app
scripts/bundle_app.sh --install   # la copie aussi dans /Applications
scripts/test.sh                   # tests (fonctionne avec les Command Line Tools seuls, sans Xcode)
```

## Premier lancement : importer votre confCons.xml
1. Ouvrez mremoteMOS ▸ **Importar confCons.xml** (⌘I). Si le fichier a un mot de passe maître, il vous sera demandé.
2. Les connexions sont copiées dans `~/Library/Application Support/mremoteMOS/confCons.xml` (votre fichier d'origine n'est pas modifié).
   Pour modifier directement le fichier d'origine : **Archivo ▸ Abrir archivo de conexiones** (⌘O). Un `.backup` est créé à l'enregistrement.
3. Double-cliquez sur une connexion (ou appuyez sur Entrée) pour vous connecter.

Si vous utilisiez la version précédente (NMRemote), mremoteMOS copie automatiquement vos connexions et préférences au premier lancement.

## Cisco
- **Cisco Legacy Crypto** (par connexion ou dossier, héritable ; ou global dans Préférences ▸ Connexions) :
  ajoute `diffie-hellman-group1/14-sha1`, `ssh-rsa`, `aes*-cbc`, `3des-cbc`, `hmac-sha1/md5`, **uniquement ceux pris en charge par votre `/usr/bin/ssh`**.
  Aucune modification n'est nécessaire sur les équipements. Aussi via clic droit ▸ *Conectar con opciones ▸ Forzar Cisco Legacy*.
- **Auto Login** : envoie l'identifiant et le mot de passe en détectant `Username:` / `Password:` (Telnet et SSH), une seule fois.
- **Opening Command** : commandes envoyées à l'apparition de l'invite (`terminal length 0\nshow version`).
- **Série** : protocole `Serial`, Hostname = `/dev/cu.usbserial-…`, Port = débit en bauds (9600 par défaut, 8N1).

## Protocoles
| Protocole | Fonctionnement sur macOS |
|---|---|
| SSH1/SSH2 | `/usr/bin/ssh` dans un PTY intégré (SwiftTerm, xterm-256color) |
| Telnet / RAW / Rlogin | TCP natif (Network.framework) avec négociation IAC (TTYPE, NAWS, ECHO, SGA) |
| Série | termios sur `/dev/cu.*` |
| HTTP/HTTPS | WKWebView intégré, accepte les certificats auto-signés (configurable), authentification Basic/NTLM |
| RDP | FreeRDP (`brew install freerdp`) s'il est présent ; sinon un `.rdp` temporaire ouvert dans Windows App (le mot de passe reste 45 s dans le presse-papiers) |
| VNC | `vnc://` → Partage d'écran de macOS |
| ICA | Citrix Workspace (s'il est installé) |
| PowerShell | `pwsh` + Enter-PSSession |
| Ext. App | External Tools (extApps.xml) avec %HOSTNAME% %PORT% %USERNAME% %PASSWORD% %DOMAIN% … |

## Compatibilité des fichiers
- Lit ConfVersion ≤2.5 (Rijndael CBC) et 2.6+ (AES-256-GCM + PBKDF2-SHA1), avec mot de passe maître, `FullFileEncryption`
  et l'héritage `Inherit*`. Les attributs inconnus sont conservés.
- Écrit en AES-256-GCM, compatible avec mRemoteNG pour Windows (vérifié avec une implémentation indépendante : `scripts/verify_export.js`).
- Non pris en charge : les moteurs Serpent/Twofish et les modes CCM/EAX (une erreur claire s'affiche s'ils apparaissent).

## Raccourcis
⌘N nouvelle connexion · ⇧⌘N dossier · ⌘I importer · ⌘E exporter · ⌘O ouvrir · ⌘S enregistrer · ⌘F rechercher · ⌘↩ se connecter ·
⇧⌘R reconnecter · ⇧⌘D déconnecter · ⌘W fermer l'onglet · ⇧⌘[ / ⇧⌘] changer d'onglet · F2 renommer.

## Licence et attribution
Apache License 2.0 (voir [LICENSE](LICENSE)). Tout fork, modification ou redistribution doit conserver le fichier
[NOTICE](NOTICE) et indiquer de façon visible qu'il est basé sur **mremoteMOS**, avec un lien vers https://github.com/b0tk/mRemoteMOS.

mremoteMOS est une réimplémentation indépendante inspirée de mRemoteNG ; il ne contient aucun code de ce projet et n'y est pas affilié.

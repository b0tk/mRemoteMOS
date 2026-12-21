<p align="center"><img src="docs/icon.png" width="128" alt="Icono de mremoteMOS"></p>

# mremoteMOS: alternativa a mRemoteNG para macOS

[![Release](https://img.shields.io/github/v/release/b0tk/mRemoteMOS?label=descargar)](https://github.com/b0tk/mRemoteMOS/releases/latest)
[![macOS 14+](https://img.shields.io/badge/macOS-14%2B-2e7d8c)](https://b0tk.github.io/mRemoteMOS/)
[![Licencia Apache 2.0](https://img.shields.io/badge/licencia-Apache%202.0-2e7d8c)](LICENSE)

Gestor de conexiones remotas para macOS, nativo (Swift/SwiftUI) y compatible con los archivos `confCons.xml` de [mRemoteNG](https://mremoteng.org).
Importa tu árbol de conexiones de Windows y sigue trabajando en el Mac con SSH, Telnet, consola serie, RDP, VNC, HTTP/HTTPS y más.
Pensado para administradores de redes y sistemas: soporta equipos Cisco antiguos sin tocar su configuración.

> **English:** mremoteMOS is a free, native **mRemoteNG alternative for Mac**. It opens your mRemoteNG `confCons.xml`
> (including master-password encrypted files) and connects over SSH, Telnet, serial console, RDP, VNC and HTTP/HTTPS,
> with tabs, split views, inherited folder settings and a Cisco legacy crypto mode.

**Descarga:** [página de descarga](https://b0tk.github.io/mRemoteMOS/) · [Releases](https://github.com/b0tk/mRemoteMOS/releases/latest)

![mremoteMOS](docs/og.png)

## Instalar
1. Descarga `mremoteMOS-1.0.0-macOS.zip` desde [Releases](https://github.com/b0tk/mRemoteMOS/releases/latest) y descomprímelo.
2. Arrastra `mremoteMOS.app` a **Aplicaciones**.
3. La app está firmada ad-hoc (sin notarizar). La primera vez: clic derecho ▸ **Abrir** ▸ **Abrir**,
   o en Terminal: `xattr -dr com.apple.quarantine /Applications/mremoteMOS.app`.

Requisitos: macOS 14 o posterior. La versión 1.0.0 está compilada para Intel (x86_64); en Mac con Apple Silicon funciona mediante Rosetta.

## Compilar desde el código
```bash
scripts/bundle_app.sh             # compila release y arma build/mremoteMOS.app
scripts/bundle_app.sh --install   # además la copia a /Applications
scripts/test.sh                   # tests (funciona solo con Command Line Tools, sin Xcode)
```

## Primer uso: importar tu confCons.xml
1. Abre mremoteMOS ▸ **Importar confCons.xml** (⌘I). Si tiene contraseña maestra, la pide.
2. Las conexiones se copian a `~/Library/Application Support/mremoteMOS/confCons.xml` (tu original no se toca).
   Si prefieres editar el archivo original directamente: **Archivo ▸ Abrir archivo de conexiones** (⌘O). Al guardar se crea un `.backup`.
3. Doble clic (o Enter) en una conexión para conectarte.

Si usabas la versión anterior (NMRemote), mremoteMOS copia tus conexiones y preferencias automáticamente en el primer arranque.

## Cisco
- **Cisco Legacy Crypto** (propiedad por conexión o carpeta, heredable; o global en Preferencias ▸ Conexiones):
  añade `diffie-hellman-group1/14-sha1`, `ssh-rsa`, `aes*-cbc`, `3des-cbc`, `hmac-sha1/md5`, **solo los que soporta tu `/usr/bin/ssh`**.
  No requiere cambios en los equipos. También en clic derecho ▸ *Conectar con opciones ▸ Forzar Cisco Legacy*.
- **Auto Login**: envía usuario/contraseña al detectar `Username:` / `Password:` (Telnet y SSH), una sola vez.
- **Opening Command**: comandos al llegar al prompt (`terminal length 0\nshow version`).
- **Serial**: protocolo `Serial`, Hostname = `/dev/cu.usbserial-…`, Port = baudios (9600 por defecto, 8N1).

## Protocolos
| Protocolo | Implementación en macOS |
|---|---|
| SSH1/SSH2 | `/usr/bin/ssh` en PTY embebido (SwiftTerm, xterm-256color) |
| Telnet / RAW / Rlogin | TCP nativo (Network.framework) con negociación IAC (TTYPE, NAWS, ECHO, SGA) |
| Serial | termios sobre `/dev/cu.*` |
| HTTP/HTTPS | WKWebView embebido, ignora certificados autofirmados (configurable), Basic/NTLM auth |
| RDP | FreeRDP (`brew install freerdp`) si está; si no, `.rdp` temporal en Windows App (la contraseña se copia 45 s al portapapeles) |
| VNC | `vnc://` → Compartir Pantalla de macOS |
| ICA | Citrix Workspace (si está instalado) |
| PowerShell | `pwsh` + Enter-PSSession |
| Ext. App | External Tools (extApps.xml) con %HOSTNAME% %PORT% %USERNAME% %PASSWORD% %DOMAIN% … |

## Compatibilidad del archivo
- Lee ConfVersion ≤2.5 (Rijndael CBC) y 2.6+ (AES-256-GCM + PBKDF2-SHA1), con contraseña maestra, `FullFileEncryption`
  y herencia `Inherit*`. Conserva los atributos desconocidos.
- Escribe AES-256-GCM compatible con mRemoteNG para Windows (verificado con una implementación independiente: `scripts/verify_export.js`).
- No soportado: los motores Serpent/Twofish y los modos CCM/EAX (si aparecen, se muestra un error claro).

## Atajos
⌘N nueva conexión · ⇧⌘N carpeta · ⌘I importar · ⌘E exportar · ⌘O abrir · ⌘S guardar · ⌘F buscar · ⌘↩ conectar ·
⇧⌘R reconectar · ⇧⌘D desconectar · ⌘W cerrar pestaña · ⇧⌘[ / ⇧⌘] cambiar de pestaña · F2 renombrar.

## Licencia y atribución
Apache License 2.0 (ver [LICENSE](LICENSE)). Cualquier fork, modificación o redistribución debe conservar el archivo
[NOTICE](NOTICE) y mencionar de forma visible que se basa en **mremoteMOS**, enlazando a https://github.com/b0tk/mRemoteMOS.

mremoteMOS es una reimplementación independiente inspirada en mRemoteNG; no contiene su código y no está afiliado a ese proyecto.

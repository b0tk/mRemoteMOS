<p align="center"><img src="docs/icon.png" width="128" alt="Ícone do mremoteMOS"></p>

<p align="center">
<a href="README.md">English</a> ·
<a href="README.es.md">Español</a> ·
<b>Português</b> ·
<a href="README.fr.md">Français</a> ·
<a href="README.de.md">Deutsch</a> ·
<a href="README.ru.md">Русский</a> ·
<a href="README.zh-CN.md">简体中文</a> ·
<a href="README.ja.md">日本語</a>
</p>

# mremoteMOS: alternativa ao mRemoteNG para macOS

[![Release](https://img.shields.io/github/v/release/b0tk/mRemoteMOS?label=baixar)](https://github.com/b0tk/mRemoteMOS/releases/latest)
[![macOS 14+](https://img.shields.io/badge/macOS-14%2B-2e7d8c)](https://b0tk.github.io/mRemoteMOS/)
[![Licença Apache 2.0](https://img.shields.io/badge/licen%C3%A7a-Apache%202.0-2e7d8c)](LICENSE)

Gerenciador de conexões remotas nativo (Swift/SwiftUI) para macOS, compatível com os arquivos `confCons.xml` do [mRemoteNG](https://mremoteng.org).
Traga sua árvore de conexões do Windows para o Mac e continue trabalhando com SSH, Telnet, console serial, RDP, VNC, HTTP/HTTPS e mais.
Feito para administradores de redes e sistemas: funciona até com equipamentos Cisco antigos sem alterar a configuração deles.

**Download:** [página de download](https://b0tk.github.io/mRemoteMOS/) · [Releases](https://github.com/b0tk/mRemoteMOS/releases/latest)

> A interface do aplicativo está atualmente em espanhol. Os nomes de menus e botões abaixo aparecem como no aplicativo.

![mremoteMOS](docs/og.png)

## Instalação
1. Baixe `mremoteMOS-1.0.0-macOS.zip` em [Releases](https://github.com/b0tk/mRemoteMOS/releases/latest) e descompacte.
2. Arraste `mremoteMOS.app` para **Aplicativos**.
3. O app tem assinatura ad-hoc (não notarizado). Na primeira vez: clique com o botão direito ▸ **Abrir** ▸ **Abrir**,
   ou no Terminal: `xattr -dr com.apple.quarantine /Applications/mremoteMOS.app`.

Requisitos: macOS 14 ou posterior. A versão 1.0.0 é compilada para Intel (x86_64); em Macs com Apple Silicon roda via Rosetta.

## Compilar a partir do código
```bash
scripts/bundle_app.sh             # compila em release e monta build/mremoteMOS.app
scripts/bundle_app.sh --install   # também copia para /Applications
scripts/test.sh                   # testes (funciona só com Command Line Tools, sem Xcode)
```

## Primeiro uso: importar seu confCons.xml
1. Abra o mremoteMOS ▸ **Importar confCons.xml** (⌘I). Se o arquivo tiver senha mestra, ela será solicitada.
2. As conexões são copiadas para `~/Library/Application Support/mremoteMOS/confCons.xml` (seu arquivo original não é alterado).
   Para editar o original diretamente: **Archivo ▸ Abrir archivo de conexiones** (⌘O). Ao salvar, é criado um `.backup`.
3. Clique duas vezes (ou Enter) em uma conexão para conectar.

Se você usava a versão anterior (NMRemote), o mremoteMOS copia suas conexões e preferências automaticamente na primeira execução.

## Cisco
- **Cisco Legacy Crypto** (por conexão ou pasta, herdável; ou global em Preferências ▸ Conexões):
  adiciona `diffie-hellman-group1/14-sha1`, `ssh-rsa`, `aes*-cbc`, `3des-cbc`, `hmac-sha1/md5`, **apenas os suportados pelo seu `/usr/bin/ssh`**.
  Não exige mudanças nos equipamentos. Também em clique direito ▸ *Conectar con opciones ▸ Forzar Cisco Legacy*.
- **Auto Login**: envia usuário/senha ao detectar `Username:` / `Password:` (Telnet e SSH), uma única vez.
- **Opening Command**: comandos enviados quando o prompt aparece (`terminal length 0\nshow version`).
- **Serial**: protocolo `Serial`, Hostname = `/dev/cu.usbserial-…`, Port = baud rate (9600 por padrão, 8N1).

## Protocolos
| Protocolo | Implementação no macOS |
|---|---|
| SSH1/SSH2 | `/usr/bin/ssh` em PTY embutido (SwiftTerm, xterm-256color) |
| Telnet / RAW / Rlogin | TCP nativo (Network.framework) com negociação IAC (TTYPE, NAWS, ECHO, SGA) |
| Serial | termios sobre `/dev/cu.*` |
| HTTP/HTTPS | WKWebView embutido, aceita certificados autoassinados (configurável), autenticação Basic/NTLM |
| RDP | FreeRDP (`brew install freerdp`) se instalado; senão, `.rdp` temporário no Windows App (a senha fica 45 s na área de transferência) |
| VNC | `vnc://` → Compartilhamento de Tela do macOS |
| ICA | Citrix Workspace (se instalado) |
| PowerShell | `pwsh` + Enter-PSSession |
| Ext. App | External Tools (extApps.xml) com %HOSTNAME% %PORT% %USERNAME% %PASSWORD% %DOMAIN% … |

## Compatibilidade de arquivos
- Lê ConfVersion ≤2.5 (Rijndael CBC) e 2.6+ (AES-256-GCM + PBKDF2-SHA1), com senha mestra, `FullFileEncryption`
  e herança `Inherit*`. Preserva atributos desconhecidos.
- Grava AES-256-GCM compatível com o mRemoteNG para Windows (verificado com uma implementação independente: `scripts/verify_export.js`).
- Não suportado: os motores Serpent/Twofish e os modos CCM/EAX (se aparecerem, é exibido um erro claro).

## Atalhos
⌘N nova conexão · ⇧⌘N pasta · ⌘I importar · ⌘E exportar · ⌘O abrir · ⌘S salvar · ⌘F buscar · ⌘↩ conectar ·
⇧⌘R reconectar · ⇧⌘D desconectar · ⌘W fechar aba · ⇧⌘[ / ⇧⌘] trocar de aba · F2 renomear.

## Licença e atribuição
Apache License 2.0 (veja [LICENSE](LICENSE)). Qualquer fork, modificação ou redistribuição deve manter o arquivo
[NOTICE](NOTICE) e mencionar de forma visível que é baseado no **mremoteMOS**, com link para https://github.com/b0tk/mRemoteMOS.

O mremoteMOS é uma reimplementação independente inspirada no mRemoteNG; não contém código dele e não é afiliado a esse projeto.

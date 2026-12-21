<p align="center"><img src="docs/icon.png" width="128" alt="Значок mremoteMOS"></p>

<p align="center">
<a href="README.md">English</a> ·
<a href="README.es.md">Español</a> ·
<a href="README.pt.md">Português</a> ·
<a href="README.fr.md">Français</a> ·
<a href="README.de.md">Deutsch</a> ·
<b>Русский</b> ·
<a href="README.zh-CN.md">简体中文</a> ·
<a href="README.ja.md">日本語</a>
</p>

# mremoteMOS: альтернатива mRemoteNG для macOS

[![Release](https://img.shields.io/github/v/release/b0tk/mRemoteMOS?label=%D1%81%D0%BA%D0%B0%D1%87%D0%B0%D1%82%D1%8C)](https://github.com/b0tk/mRemoteMOS/releases/latest)
[![macOS 14+](https://img.shields.io/badge/macOS-14%2B-2e7d8c)](https://b0tk.github.io/mRemoteMOS/)
[![Лицензия Apache 2.0](https://img.shields.io/badge/license-Apache%202.0-2e7d8c)](LICENSE)

Нативный (Swift/SwiftUI) менеджер удалённых подключений для macOS, который открывает файлы `confCons.xml` из [mRemoteNG](https://mremoteng.org).
Перенесите дерево подключений из Windows на Mac и продолжайте работать по SSH, Telnet, через последовательную консоль, RDP, VNC, HTTP/HTTPS и не только.
Создан для сетевых и системных администраторов: работает даже со старым оборудованием Cisco без изменения его конфигурации.

**Скачать:** [страница загрузки](https://b0tk.github.io/mRemoteMOS/) · [Releases](https://github.com/b0tk/mRemoteMOS/releases/latest)

> Интерфейс приложения пока на испанском. Названия меню и кнопок ниже приведены так, как они выглядят в приложении.

![mremoteMOS](docs/og.png)

## Установка
1. Скачайте `mremoteMOS-1.0.0-macOS.zip` со страницы [Releases](https://github.com/b0tk/mRemoteMOS/releases/latest) и распакуйте.
2. Перетащите `mremoteMOS.app` в папку **Программы**.
3. Приложение подписано ad-hoc (без нотаризации). При первом запуске: правый клик ▸ **Открыть** ▸ **Открыть**,
   или в Терминале: `xattr -dr com.apple.quarantine /Applications/mremoteMOS.app`.

Требования: macOS 14 или новее. Версия 1.0.0 собрана для Intel (x86_64); на Mac с Apple Silicon работает через Rosetta.

## Сборка из исходного кода
```bash
scripts/bundle_app.sh             # собирает release и создаёт build/mremoteMOS.app
scripts/bundle_app.sh --install   # дополнительно копирует в /Applications
scripts/test.sh                   # тесты (работают только с Command Line Tools, без Xcode)
```

## Первый запуск: импорт confCons.xml
1. Откройте mremoteMOS ▸ **Importar confCons.xml** (⌘I). Если у файла есть мастер-пароль, приложение его запросит.
2. Подключения копируются в `~/Library/Application Support/mremoteMOS/confCons.xml` (исходный файл не изменяется).
   Чтобы редактировать исходный файл напрямую: **Archivo ▸ Abrir archivo de conexiones** (⌘O). При сохранении создаётся `.backup`.
3. Дважды щёлкните по подключению (или нажмите Enter), чтобы подключиться.

Если вы пользовались предыдущей версией (NMRemote), mremoteMOS при первом запуске автоматически перенесёт ваши подключения и настройки.

## Cisco
- **Cisco Legacy Crypto** (для подключения или папки, наследуется; либо глобально в Настройки ▸ Подключения):
  добавляет `diffie-hellman-group1/14-sha1`, `ssh-rsa`, `aes*-cbc`, `3des-cbc`, `hmac-sha1/md5`, **только те, что поддерживает ваш `/usr/bin/ssh`**.
  Менять что-либо на оборудовании не нужно. Также через правый клик ▸ *Conectar con opciones ▸ Forzar Cisco Legacy*.
- **Auto Login**: один раз отправляет логин/пароль при появлении `Username:` / `Password:` (Telnet и SSH).
- **Opening Command**: команды, отправляемые при появлении приглашения (`terminal length 0\nshow version`).
- **Последовательный порт**: протокол `Serial`, Hostname = `/dev/cu.usbserial-…`, Port = скорость в бодах (по умолчанию 9600, 8N1).

## Протоколы
| Протокол | Реализация в macOS |
|---|---|
| SSH1/SSH2 | `/usr/bin/ssh` во встроенном PTY (SwiftTerm, xterm-256color) |
| Telnet / RAW / Rlogin | Нативный TCP (Network.framework) с согласованием IAC (TTYPE, NAWS, ECHO, SGA) |
| Serial | termios на `/dev/cu.*` |
| HTTP/HTTPS | Встроенный WKWebView, принимает самоподписанные сертификаты (настраивается), аутентификация Basic/NTLM |
| RDP | FreeRDP (`brew install freerdp`), если установлен; иначе временный `.rdp` в Windows App (пароль на 45 с копируется в буфер обмена) |
| VNC | `vnc://` → «Общий экран» macOS |
| ICA | Citrix Workspace (если установлен) |
| PowerShell | `pwsh` + Enter-PSSession |
| Ext. App | External Tools (extApps.xml) с %HOSTNAME% %PORT% %USERNAME% %PASSWORD% %DOMAIN% … |

## Совместимость файлов
- Читает ConfVersion ≤2.5 (Rijndael CBC) и 2.6+ (AES-256-GCM + PBKDF2-SHA1), с мастер-паролем, `FullFileEncryption`
  и наследованием `Inherit*`. Неизвестные атрибуты сохраняются.
- Записывает AES-256-GCM, совместимый с mRemoteNG для Windows (проверено независимой реализацией: `scripts/verify_export.js`).
- Не поддерживаются: движки Serpent/Twofish и режимы CCM/EAX (в этом случае выводится понятная ошибка).

## Сочетания клавиш
⌘N новое подключение · ⇧⌘N папка · ⌘I импорт · ⌘E экспорт · ⌘O открыть · ⌘S сохранить · ⌘F поиск · ⌘↩ подключиться ·
⇧⌘R переподключиться · ⇧⌘D отключиться · ⌘W закрыть вкладку · ⇧⌘[ / ⇧⌘] переключить вкладку · F2 переименовать.

## Лицензия и указание авторства
Apache License 2.0 (см. [LICENSE](LICENSE)). Любой форк, изменённая версия или повторное распространение должны сохранять файл
[NOTICE](NOTICE) и явно указывать, что они основаны на **mremoteMOS**, со ссылкой на https://github.com/b0tk/mRemoteMOS.

mremoteMOS — независимая реализация, вдохновлённая mRemoteNG; она не содержит его кода и не связана с этим проектом.

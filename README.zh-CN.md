<p align="center"><img src="docs/icon.png" width="128" alt="mremoteMOS 图标"></p>

<p align="center">
<a href="README.md">English</a> ·
<a href="README.es.md">Español</a> ·
<a href="README.pt.md">Português</a> ·
<a href="README.fr.md">Français</a> ·
<a href="README.de.md">Deutsch</a> ·
<a href="README.ru.md">Русский</a> ·
<b>简体中文</b> ·
<a href="README.ja.md">日本語</a>
</p>

# mremoteMOS：macOS 上的 mRemoteNG 替代品

[![Release](https://img.shields.io/github/v/release/b0tk/mRemoteMOS?label=%E4%B8%8B%E8%BD%BD)](https://github.com/b0tk/mRemoteMOS/releases/latest)
[![macOS 14+](https://img.shields.io/badge/macOS-14%2B-2e7d8c)](https://b0tk.github.io/mRemoteMOS/)
[![许可证 Apache 2.0](https://img.shields.io/badge/license-Apache%202.0-2e7d8c)](LICENSE)

一款原生（Swift/SwiftUI）的 macOS 远程连接管理器，可直接打开 [mRemoteNG](https://mremoteng.org) 的 `confCons.xml` 文件。
把你在 Windows 上的连接树带到 Mac，继续通过 SSH、Telnet、串口控制台、RDP、VNC、HTTP/HTTPS 等方式工作。
专为网络和系统管理员打造：无需修改配置，也能连接老旧的 Cisco 设备。

**下载：** [下载页面](https://b0tk.github.io/mRemoteMOS/) · [Releases](https://github.com/b0tk/mRemoteMOS/releases/latest)

> 目前应用界面为西班牙语。下文中的菜单和按钮名称按应用中显示的原文引用。

![mremoteMOS](docs/og.png)

## 安装
1. 从 [Releases](https://github.com/b0tk/mRemoteMOS/releases/latest) 下载 `mremoteMOS-1.0.0-macOS.zip` 并解压。
2. 将 `mremoteMOS.app` 拖入 **应用程序** 文件夹。
3. 该应用为 ad-hoc 签名（未经 Apple 公证）。首次打开时：右键点击 ▸ **打开** ▸ **打开**，
   或在终端中运行：`xattr -dr com.apple.quarantine /Applications/mremoteMOS.app`。

系统要求：macOS 14 或更高版本。1.0.0 版本为 Intel (x86_64) 编译；在 Apple 芯片的 Mac 上通过 Rosetta 运行。

## 从源码构建
```bash
scripts/bundle_app.sh             # 以 release 模式编译并生成 build/mremoteMOS.app
scripts/bundle_app.sh --install   # 同时复制到 /Applications
scripts/test.sh                   # 运行测试（仅需 Command Line Tools，无需 Xcode）
```

## 首次使用：导入 confCons.xml
1. 打开 mremoteMOS ▸ **Importar confCons.xml**（⌘I）。如果文件设有主密码，会提示你输入。
2. 连接会被复制到 `~/Library/Application Support/mremoteMOS/confCons.xml`（不会改动你的原始文件）。
   如需直接编辑原始文件：**Archivo ▸ Abrir archivo de conexiones**（⌘O）。保存时会生成 `.backup` 备份。
3. 双击某个连接（或按 Enter）即可连接。

如果你之前使用过旧版本（NMRemote），mremoteMOS 会在首次启动时自动迁移你的连接和偏好设置。

## Cisco
- **Cisco Legacy Crypto**（可按连接或文件夹设置并可继承；也可在 偏好设置 ▸ 连接 中全局开启）：
  添加 `diffie-hellman-group1/14-sha1`、`ssh-rsa`、`aes*-cbc`、`3des-cbc`、`hmac-sha1/md5`，**仅限本机 `/usr/bin/ssh` 支持的算法**。
  无需修改设备配置。也可通过右键 ▸ *Conectar con opciones ▸ Forzar Cisco Legacy* 使用。
- **Auto Login**：检测到 `Username:` / `Password:` 时自动发送用户名和密码（Telnet 与 SSH），仅一次。
- **Opening Command**：出现提示符时自动发送的命令（`terminal length 0\nshow version`）。
- **串口**：协议选 `Serial`，Hostname = `/dev/cu.usbserial-…`，Port = 波特率（默认 9600，8N1）。

## 协议
| 协议 | 在 macOS 上的实现方式 |
|---|---|
| SSH1/SSH2 | 内嵌 PTY 中运行 `/usr/bin/ssh`（SwiftTerm，xterm-256color） |
| Telnet / RAW / Rlogin | 原生 TCP（Network.framework），支持 IAC 协商（TTYPE、NAWS、ECHO、SGA） |
| 串口 | 基于 `/dev/cu.*` 的 termios |
| HTTP/HTTPS | 内嵌 WKWebView，可接受自签名证书（可配置），支持 Basic/NTLM 认证 |
| RDP | 如已安装则使用 FreeRDP（`brew install freerdp`）；否则在 Windows App 中打开临时 `.rdp` 文件（密码会在剪贴板中保留 45 秒） |
| VNC | `vnc://` → macOS 屏幕共享 |
| ICA | Citrix Workspace（如已安装） |
| PowerShell | `pwsh` + Enter-PSSession |
| Ext. App | External Tools（extApps.xml），支持 %HOSTNAME% %PORT% %USERNAME% %PASSWORD% %DOMAIN% 等变量 |

## 文件兼容性
- 可读取 ConfVersion ≤2.5（Rijndael CBC）和 2.6+（AES-256-GCM + PBKDF2-SHA1），支持主密码、`FullFileEncryption`
  以及 `Inherit*` 继承。会保留未知属性。
- 以 AES-256-GCM 写入，与 Windows 版 mRemoteNG 兼容（已用独立实现验证：`scripts/verify_export.js`）。
- 不支持：Serpent/Twofish 加密引擎及 CCM/EAX 模式（遇到时会给出明确的错误提示）。

## 快捷键
⌘N 新建连接 · ⇧⌘N 新建文件夹 · ⌘I 导入 · ⌘E 导出 · ⌘O 打开 · ⌘S 保存 · ⌘F 搜索 · ⌘↩ 连接 ·
⇧⌘R 重新连接 · ⇧⌘D 断开 · ⌘W 关闭标签页 · ⇧⌘[ / ⇧⌘] 切换标签页 · F2 重命名。

## 许可证与署名
Apache License 2.0（见 [LICENSE](LICENSE)）。任何分支、修改或再分发都必须保留
[NOTICE](NOTICE) 文件，并醒目注明其基于 **mremoteMOS**，同时链接到 https://github.com/b0tk/mRemoteMOS。

mremoteMOS 是受 mRemoteNG 启发的独立实现，不包含其任何代码，也与该项目无关联。

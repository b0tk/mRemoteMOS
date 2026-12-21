#!/usr/bin/env python3
"""Genera la página de descarga multilingüe en docs/ (GitHub Pages).

Inglés (EE. UU.) en docs/index.html; el resto en docs/<código>/index.html.
Uso: python3 scripts/build_site.py
"""
import html, json, os

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "docs")
BASE = "https://b0tk.github.io/mRemoteMOS/"
REPO = "https://github.com/b0tk/mRemoteMOS"
RELEASES = REPO + "/releases/latest"
VERSION = "1.0.0"

# código, carpeta, hreflang, og:locale, nombre en su idioma
LANGS = [
    ("en", "", "en-US", "en_US", "English (US)"),
    ("es", "es/", "es", "es_ES", "Español"),
    ("pt", "pt/", "pt", "pt_BR", "Português"),
    ("fr", "fr/", "fr", "fr_FR", "Français"),
    ("de", "de/", "de", "de_DE", "Deutsch"),
    ("ru", "ru/", "ru", "ru_RU", "Русский"),
    ("zh-CN", "zh-CN/", "zh-CN", "zh_CN", "简体中文"),
    ("ja", "ja/", "ja", "ja_JP", "日本語"),
]

XATTR = "<code>xattr -dr com.apple.quarantine /Applications/mremoteMOS.app</code>"
ZIP = f"<code>mremoteMOS-{VERSION}-macOS.zip</code>"

T = {
"en": dict(
    title="mremoteMOS: mRemoteNG alternative for Mac (SSH, RDP, VNC, Telnet)",
    desc="mremoteMOS is a free, native remote connections manager for macOS. Open your mRemoteNG confCons.xml and connect over SSH, Telnet, serial, RDP, VNC and HTTP.",
    og_title="mremoteMOS: your mRemoteNG connections on a Mac",
    og_desc="Free, native remote connections manager for macOS. SSH, Telnet, serial, RDP, VNC. Opens your confCons.xml.",
    lang_label="Language",
    lede="Your mRemoteNG connections, on a Mac. Import your confCons.xml and open SSH, Telnet, serial, RDP and VNC from one native window.",
    dl="Download for macOS", gh="View the code on GitHub",
    meta=f"Version {VERSION} · macOS 14 or later · free and open source (Apache 2.0)",
    aria="mremoteMOS window with a connections sidebar and an open SSH session (sample data)",
    f1="Head office", f2="Lab", serial="serial-console",
    what="What it does",
    feats=[("Opens your confCons.xml as is", "Reads mRemoteNG files with or without a master password, folder inheritance included, and saves them in a format the Windows version still understands."),
           ("Built-in terminal", "SSH, Telnet, RAW, Rlogin and serial ports in tabs or side by side, with automatic login and opening commands."),
           ("Old Cisco gear", "Cisco Legacy mode accepts the old encryption of switches and routers without touching their configuration."),
           ("Desktops and web", "RDP through FreeRDP or Windows App, VNC through Screen Sharing, and HTTP/HTTPS panels right inside the window.")],
    install="Install",
    steps=[f"<strong>Download</strong> {ZIP} from the <a href=\"{RELEASES}\">releases page</a> and unzip it.",
           "<strong>Drag</strong> mremoteMOS to your Applications folder.",
           f"<strong>The first time, open it with right-click ▸ Open.</strong> The app isn't notarized by Apple, so macOS asks for this confirmation once. You can also run {XATTR}.",
           "<strong>Import</strong> your confCons.xml with ⌘I and double-click a connection."],
    notes=["Version 1.0.0 is built for Intel Macs. On Apple Silicon Macs it runs through Rosetta.",
           "The app's interface is currently in Spanish."],
    foot1=f"mremoteMOS is free software under the Apache 2.0 license. Forks and modified versions must keep the NOTICE file and credit the original project, <a href=\"{REPO}\">github.com/b0tk/mRemoteMOS</a>.",
    foot2="Inspired by mRemoteNG and compatible with its file format. It is an independent reimplementation, not affiliated with that project."),
"es": dict(
    title="mremoteMOS: alternativa a mRemoteNG para Mac (SSH, RDP, VNC, Telnet)",
    desc="mremoteMOS es un gestor de conexiones remotas gratuito y nativo para macOS. Abre tu confCons.xml de mRemoteNG y conéctate por SSH, Telnet, serie, RDP, VNC y HTTP.",
    og_title="mremoteMOS: tus conexiones de mRemoteNG en un Mac",
    og_desc="Gestor de conexiones remotas nativo y gratuito para macOS. SSH, Telnet, serie, RDP, VNC. Abre tu confCons.xml.",
    lang_label="Idioma",
    lede="Tus conexiones de mRemoteNG, en un Mac. Importa tu confCons.xml y abre SSH, Telnet, serial, RDP y VNC desde una sola ventana nativa.",
    dl="Descargar para macOS", gh="Ver el código en GitHub",
    meta=f"Versión {VERSION} · macOS 14 o posterior · gratis y de código abierto (Apache 2.0)",
    aria="Ventana de mremoteMOS con una barra lateral de conexiones y una sesión SSH abierta (datos de ejemplo)",
    f1="Oficina central", f2="Laboratorio", serial="consola-serial",
    what="Lo que hace",
    feats=[("Abre tu confCons.xml tal cual", "Lee archivos de mRemoteNG con o sin contraseña maestra, incluida la herencia de carpetas, y los guarda en un formato que la versión de Windows sigue entendiendo."),
           ("Terminal integrado", "SSH, Telnet, RAW, Rlogin y puertos serie en pestañas o lado a lado, con inicio de sesión automático y comandos de apertura."),
           ("Equipos Cisco antiguos", "El modo Cisco Legacy acepta el cifrado viejo de switches y routers sin tocar su configuración."),
           ("Escritorios y web", "RDP con FreeRDP o Windows App, VNC con Compartir Pantalla y paneles HTTP/HTTPS dentro de la propia ventana.")],
    install="Instalar",
    steps=[f"<strong>Descarga</strong> {ZIP} desde la <a href=\"{RELEASES}\">página de releases</a> y descomprímelo.",
           "<strong>Arrastra</strong> mremoteMOS a la carpeta Aplicaciones.",
           f"<strong>Ábrela la primera vez con clic derecho ▸ Abrir.</strong> La app no está notarizada por Apple, así que macOS pide esta confirmación una sola vez. También puedes ejecutar {XATTR}.",
           "<strong>Importa</strong> tu confCons.xml con ⌘I y haz doble clic en una conexión."],
    notes=["La versión 1.0.0 está compilada para Mac con Intel. En Mac con Apple Silicon funciona mediante Rosetta."],
    foot1=f"mremoteMOS es software libre bajo la licencia Apache 2.0. Los forks y versiones modificadas deben conservar el archivo NOTICE y mencionar el proyecto original, <a href=\"{REPO}\">github.com/b0tk/mRemoteMOS</a>.",
    foot2="Inspirado en mRemoteNG y compatible con su formato de archivo. Es una reimplementación independiente, sin afiliación con ese proyecto."),
"pt": dict(
    title="mremoteMOS: alternativa ao mRemoteNG para Mac (SSH, RDP, VNC, Telnet)",
    desc="O mremoteMOS é um gerenciador de conexões remotas gratuito e nativo para macOS. Abra seu confCons.xml do mRemoteNG e conecte via SSH, Telnet, serial, RDP, VNC e HTTP.",
    og_title="mremoteMOS: suas conexões do mRemoteNG no Mac",
    og_desc="Gerenciador de conexões remotas nativo e gratuito para macOS. SSH, Telnet, serial, RDP, VNC. Abre seu confCons.xml.",
    lang_label="Idioma",
    lede="Suas conexões do mRemoteNG, no Mac. Importe seu confCons.xml e abra SSH, Telnet, serial, RDP e VNC em uma única janela nativa.",
    dl="Baixar para macOS", gh="Ver o código no GitHub",
    meta=f"Versão {VERSION} · macOS 14 ou posterior · gratuito e de código aberto (Apache 2.0)",
    aria="Janela do mremoteMOS com uma barra lateral de conexões e uma sessão SSH aberta (dados de exemplo)",
    f1="Escritório central", f2="Laboratório", serial="console-serial",
    what="O que ele faz",
    feats=[("Abre seu confCons.xml como está", "Lê arquivos do mRemoteNG com ou sem senha mestra, incluindo a herança de pastas, e salva em um formato que a versão para Windows continua entendendo."),
           ("Terminal integrado", "SSH, Telnet, RAW, Rlogin e portas seriais em abas ou lado a lado, com login automático e comandos de abertura."),
           ("Equipamentos Cisco antigos", "O modo Cisco Legacy aceita a criptografia antiga de switches e roteadores sem alterar a configuração deles."),
           ("Áreas de trabalho e web", "RDP com FreeRDP ou Windows App, VNC com o Compartilhamento de Tela e painéis HTTP/HTTPS dentro da própria janela.")],
    install="Instalação",
    steps=[f"<strong>Baixe</strong> {ZIP} na <a href=\"{RELEASES}\">página de releases</a> e descompacte.",
           "<strong>Arraste</strong> o mremoteMOS para a pasta Aplicativos.",
           f"<strong>Na primeira vez, abra com clique direito ▸ Abrir.</strong> O app não é notarizado pela Apple, então o macOS pede essa confirmação uma única vez. Você também pode executar {XATTR}.",
           "<strong>Importe</strong> seu confCons.xml com ⌘I e clique duas vezes em uma conexão."],
    notes=["A versão 1.0.0 é compilada para Macs com Intel. Em Macs com Apple Silicon, roda via Rosetta.",
           "A interface do aplicativo está atualmente em espanhol."],
    foot1=f"O mremoteMOS é software livre sob a licença Apache 2.0. Forks e versões modificadas devem manter o arquivo NOTICE e citar o projeto original, <a href=\"{REPO}\">github.com/b0tk/mRemoteMOS</a>.",
    foot2="Inspirado no mRemoteNG e compatível com seu formato de arquivo. É uma reimplementação independente, sem afiliação com esse projeto."),
"fr": dict(
    title="mremoteMOS : alternative à mRemoteNG pour Mac (SSH, RDP, VNC, Telnet)",
    desc="mremoteMOS est un gestionnaire de connexions à distance gratuit et natif pour macOS. Ouvrez votre confCons.xml de mRemoteNG et connectez-vous en SSH, Telnet, série, RDP, VNC et HTTP.",
    og_title="mremoteMOS : vos connexions mRemoteNG sur Mac",
    og_desc="Gestionnaire de connexions à distance natif et gratuit pour macOS. SSH, Telnet, série, RDP, VNC. Ouvre votre confCons.xml.",
    lang_label="Langue",
    lede="Vos connexions mRemoteNG, sur Mac. Importez votre confCons.xml et ouvrez SSH, Telnet, série, RDP et VNC depuis une seule fenêtre native.",
    dl="Télécharger pour macOS", gh="Voir le code sur GitHub",
    meta=f"Version {VERSION} · macOS 14 ou ultérieur · gratuit et open source (Apache 2.0)",
    aria="Fenêtre de mremoteMOS avec une barre latérale de connexions et une session SSH ouverte (données d'exemple)",
    f1="Siège", f2="Laboratoire", serial="console-serie",
    what="Ce qu'il fait",
    feats=[("Ouvre votre confCons.xml tel quel", "Lit les fichiers mRemoteNG avec ou sans mot de passe maître, héritage des dossiers compris, et les enregistre dans un format que la version Windows comprend toujours."),
           ("Terminal intégré", "SSH, Telnet, RAW, Rlogin et ports série en onglets ou côte à côte, avec connexion automatique et commandes d'ouverture."),
           ("Anciens équipements Cisco", "Le mode Cisco Legacy accepte l'ancien chiffrement des switches et routeurs sans toucher à leur configuration."),
           ("Bureaux et web", "RDP via FreeRDP ou Windows App, VNC via le Partage d'écran et panneaux HTTP/HTTPS directement dans la fenêtre.")],
    install="Installation",
    steps=[f"<strong>Téléchargez</strong> {ZIP} depuis la <a href=\"{RELEASES}\">page des releases</a> et décompressez-le.",
           "<strong>Glissez</strong> mremoteMOS dans le dossier Applications.",
           f"<strong>La première fois, ouvrez-la avec clic droit ▸ Ouvrir.</strong> L'application n'est pas notarisée par Apple, macOS demande donc cette confirmation une seule fois. Vous pouvez aussi exécuter {XATTR}.",
           "<strong>Importez</strong> votre confCons.xml avec ⌘I et double-cliquez sur une connexion."],
    notes=["La version 1.0.0 est compilée pour les Mac Intel. Sur les Mac Apple Silicon, elle fonctionne via Rosetta.",
           "L'interface de l'application est actuellement en espagnol."],
    foot1=f"mremoteMOS est un logiciel libre sous licence Apache 2.0. Les forks et versions modifiées doivent conserver le fichier NOTICE et citer le projet d'origine, <a href=\"{REPO}\">github.com/b0tk/mRemoteMOS</a>.",
    foot2="Inspiré de mRemoteNG et compatible avec son format de fichier. C'est une réimplémentation indépendante, sans affiliation avec ce projet."),
"de": dict(
    title="mremoteMOS: mRemoteNG-Alternative für den Mac (SSH, RDP, VNC, Telnet)",
    desc="mremoteMOS ist ein kostenloser, nativer Verbindungsmanager für macOS. Öffne deine mRemoteNG-confCons.xml und verbinde dich per SSH, Telnet, seriell, RDP, VNC und HTTP.",
    og_title="mremoteMOS: deine mRemoteNG-Verbindungen auf dem Mac",
    og_desc="Kostenloser, nativer Verbindungsmanager für macOS. SSH, Telnet, seriell, RDP, VNC. Öffnet deine confCons.xml.",
    lang_label="Sprache",
    lede="Deine mRemoteNG-Verbindungen, auf dem Mac. Importiere deine confCons.xml und öffne SSH, Telnet, seriell, RDP und VNC in einem einzigen nativen Fenster.",
    dl="Für macOS herunterladen", gh="Code auf GitHub ansehen",
    meta=f"Version {VERSION} · macOS 14 oder neuer · kostenlos und Open Source (Apache 2.0)",
    aria="mremoteMOS-Fenster mit einer Seitenleiste für Verbindungen und einer offenen SSH-Sitzung (Beispieldaten)",
    f1="Zentrale", f2="Labor", serial="serielle-konsole",
    what="Was es kann",
    feats=[("Öffnet deine confCons.xml unverändert", "Liest mRemoteNG-Dateien mit oder ohne Master-Passwort, einschließlich Ordnervererbung, und speichert sie in einem Format, das die Windows-Version weiterhin versteht."),
           ("Integriertes Terminal", "SSH, Telnet, RAW, Rlogin und serielle Ports in Tabs oder nebeneinander, mit automatischer Anmeldung und Startbefehlen."),
           ("Alte Cisco-Geräte", "Der Cisco-Legacy-Modus akzeptiert die alte Verschlüsselung von Switches und Routern, ohne deren Konfiguration anzufassen."),
           ("Desktops und Web", "RDP über FreeRDP oder Windows App, VNC über die Bildschirmfreigabe und HTTP/HTTPS-Oberflächen direkt im Fenster.")],
    install="Installation",
    steps=[f"<strong>Lade</strong> {ZIP} von der <a href=\"{RELEASES}\">Release-Seite</a> herunter und entpacke die Datei.",
           "<strong>Ziehe</strong> mremoteMOS in den Ordner Programme.",
           f"<strong>Öffne die App beim ersten Mal per Rechtsklick ▸ Öffnen.</strong> Die App ist nicht von Apple notarisiert, daher fragt macOS einmalig nach. Alternativ kannst du {XATTR} ausführen.",
           "<strong>Importiere</strong> deine confCons.xml mit ⌘I und doppelklicke auf eine Verbindung."],
    notes=["Version 1.0.0 ist für Intel-Macs kompiliert. Auf Macs mit Apple Silicon läuft sie über Rosetta.",
           "Die Oberfläche der App ist derzeit auf Spanisch."],
    foot1=f"mremoteMOS ist freie Software unter der Apache-2.0-Lizenz. Forks und geänderte Versionen müssen die Datei NOTICE beibehalten und das Originalprojekt nennen: <a href=\"{REPO}\">github.com/b0tk/mRemoteMOS</a>.",
    foot2="Inspiriert von mRemoteNG und kompatibel mit dessen Dateiformat. Es ist eine unabhängige Neuimplementierung ohne Verbindung zu diesem Projekt."),
"ru": dict(
    title="mremoteMOS — альтернатива mRemoteNG для Mac (SSH, RDP, VNC, Telnet)",
    desc="mremoteMOS — бесплатный нативный менеджер удалённых подключений для macOS. Откройте свой confCons.xml из mRemoteNG и подключайтесь по SSH, Telnet, через последовательный порт, RDP, VNC и HTTP.",
    og_title="mremoteMOS: ваши подключения mRemoteNG на Mac",
    og_desc="Бесплатный нативный менеджер удалённых подключений для macOS. SSH, Telnet, последовательный порт, RDP, VNC. Открывает ваш confCons.xml.",
    lang_label="Язык",
    lede="Ваши подключения mRemoteNG — на Mac. Импортируйте confCons.xml и открывайте SSH, Telnet, последовательный порт, RDP и VNC в одном нативном окне.",
    dl="Скачать для macOS", gh="Исходный код на GitHub",
    meta=f"Версия {VERSION} · macOS 14 или новее · бесплатно, открытый исходный код (Apache 2.0)",
    aria="Окно mremoteMOS с боковой панелью подключений и открытой SSH-сессией (пример данных)",
    f1="Главный офис", f2="Лаборатория", serial="serial-konsol",
    what="Возможности",
    feats=[("Открывает confCons.xml как есть", "Читает файлы mRemoteNG с мастер-паролем и без него, включая наследование папок, и сохраняет их в формате, который по-прежнему понимает версия для Windows."),
           ("Встроенный терминал", "SSH, Telnet, RAW, Rlogin и последовательные порты во вкладках или рядом, с автоматическим входом и стартовыми командами."),
           ("Старое оборудование Cisco", "Режим Cisco Legacy принимает устаревшее шифрование коммутаторов и маршрутизаторов, не меняя их конфигурацию."),
           ("Рабочие столы и веб", "RDP через FreeRDP или Windows App, VNC через «Общий экран» и веб-панели HTTP/HTTPS прямо в окне.")],
    install="Установка",
    steps=[f"<strong>Скачайте</strong> {ZIP} со <a href=\"{RELEASES}\">страницы релизов</a> и распакуйте.",
           "<strong>Перетащите</strong> mremoteMOS в папку «Программы».",
           f"<strong>При первом запуске откройте через правый клик ▸ Открыть.</strong> Приложение не нотаризовано Apple, поэтому macOS один раз попросит подтверждение. Также можно выполнить {XATTR}.",
           "<strong>Импортируйте</strong> confCons.xml сочетанием ⌘I и дважды щёлкните по подключению."],
    notes=["Версия 1.0.0 собрана для Mac с Intel. На Mac с Apple Silicon работает через Rosetta.",
           "Интерфейс приложения пока на испанском."],
    foot1=f"mremoteMOS — свободное ПО под лицензией Apache 2.0. Форки и изменённые версии должны сохранять файл NOTICE и указывать исходный проект: <a href=\"{REPO}\">github.com/b0tk/mRemoteMOS</a>.",
    foot2="Вдохновлено mRemoteNG и совместимо с его форматом файлов. Это независимая реализация, не связанная с этим проектом."),
"zh-CN": dict(
    title="mremoteMOS：Mac 上的 mRemoteNG 替代品（SSH、RDP、VNC、Telnet）",
    desc="mremoteMOS 是一款免费的 macOS 原生远程连接管理器。打开你的 mRemoteNG confCons.xml，通过 SSH、Telnet、串口、RDP、VNC 和 HTTP 进行连接。",
    og_title="mremoteMOS：在 Mac 上使用你的 mRemoteNG 连接",
    og_desc="免费的 macOS 原生远程连接管理器。支持 SSH、Telnet、串口、RDP、VNC，可直接打开 confCons.xml。",
    lang_label="语言",
    lede="把你的 mRemoteNG 连接带到 Mac 上。导入 confCons.xml，在一个原生窗口里打开 SSH、Telnet、串口、RDP 和 VNC。",
    dl="下载 macOS 版", gh="在 GitHub 上查看代码",
    meta=f"版本 {VERSION} · macOS 14 或更高版本 · 免费开源（Apache 2.0）",
    aria="mremoteMOS 窗口：左侧为连接列表，右侧为已打开的 SSH 会话（示例数据）",
    f1="总部", f2="实验室", serial="串口控制台",
    what="功能",
    feats=[("直接打开 confCons.xml", "可读取带或不带主密码的 mRemoteNG 文件（包括文件夹继承），并以 Windows 版仍能识别的格式保存。"),
           ("内置终端", "SSH、Telnet、RAW、Rlogin 和串口，可用标签页或并排显示，支持自动登录和开场命令。"),
           ("老旧 Cisco 设备", "Cisco Legacy 模式可接受交换机和路由器的旧式加密，无需修改设备配置。"),
           ("远程桌面与网页", "通过 FreeRDP 或 Windows App 使用 RDP，通过屏幕共享使用 VNC，HTTP/HTTPS 管理页面直接在窗口内打开。")],
    install="安装",
    steps=[f"从 <a href=\"{RELEASES}\">Releases 页面</a><strong>下载</strong> {ZIP} 并解压。",
           "将 mremoteMOS <strong>拖入</strong>“应用程序”文件夹。",
           f"<strong>首次打开请右键点击 ▸ 打开。</strong>该应用未经 Apple 公证，macOS 只会要求确认一次。也可以运行 {XATTR}。",
           "按 ⌘I <strong>导入</strong> confCons.xml，然后双击某个连接。"],
    notes=["1.0.0 版本为 Intel Mac 编译；在 Apple 芯片的 Mac 上通过 Rosetta 运行。",
           "目前应用界面为西班牙语。"],
    foot1=f"mremoteMOS 是采用 Apache 2.0 许可证的自由软件。分支和修改版本必须保留 NOTICE 文件，并注明原项目：<a href=\"{REPO}\">github.com/b0tk/mRemoteMOS</a>。",
    foot2="受 mRemoteNG 启发并兼容其文件格式。这是一个独立实现，与该项目无关联。"),
"ja": dict(
    title="mremoteMOS：Mac 向け mRemoteNG 代替アプリ（SSH・RDP・VNC・Telnet）",
    desc="mremoteMOS は macOS 向けの無料ネイティブ・リモート接続マネージャーです。mRemoteNG の confCons.xml を開いて、SSH、Telnet、シリアル、RDP、VNC、HTTP で接続できます。",
    og_title="mremoteMOS：mRemoteNG の接続を Mac で",
    og_desc="macOS 向けの無料ネイティブ・リモート接続マネージャー。SSH、Telnet、シリアル、RDP、VNC。confCons.xml をそのまま開けます。",
    lang_label="言語",
    lede="mRemoteNG の接続を、Mac で。confCons.xml を読み込めば、SSH、Telnet、シリアル、RDP、VNC をひとつのネイティブウインドウで開けます。",
    dl="macOS 版をダウンロード", gh="GitHub でコードを見る",
    meta=f"バージョン {VERSION} · macOS 14 以降 · 無料・オープンソース（Apache 2.0）",
    aria="接続のサイドバーと SSH セッションを表示した mremoteMOS のウインドウ（サンプルデータ）",
    f1="本社", f2="ラボ", serial="シリアルコンソール",
    what="できること",
    feats=[("confCons.xml をそのまま開く", "マスターパスワードの有無にかかわらず mRemoteNG のファイルを読み込み（フォルダの継承も含む）、Windows 版でも読める形式で保存します。"),
           ("ターミナル内蔵", "SSH、Telnet、RAW、Rlogin、シリアルポートをタブまたは横並びで。自動ログインや起動時コマンドにも対応。"),
           ("古い Cisco 機器", "Cisco Legacy モードで、スイッチやルーターの古い暗号方式を設定変更なしで受け入れます。"),
           ("デスクトップと Web", "RDP は FreeRDP または Windows App、VNC は画面共有、HTTP/HTTPS の管理画面はウインドウ内で開けます。")],
    install="インストール",
    steps=[f"<a href=\"{RELEASES}\">リリースページ</a>から {ZIP} を<strong>ダウンロード</strong>して解凍します。",
           "mremoteMOS を「アプリケーション」フォルダに<strong>ドラッグ</strong>します。",
           f"<strong>初回は右クリック ▸ 開く で起動します。</strong>このアプリは Apple の公証を受けていないため、macOS が一度だけ確認を求めます。{XATTR} を実行しても構いません。",
           "⌘I で confCons.xml を<strong>読み込み</strong>、接続をダブルクリックします。"],
    notes=["バージョン 1.0.0 は Intel Mac 向けにビルドされています。Apple シリコン搭載の Mac では Rosetta 経由で動作します。",
           "現在、アプリの画面はスペイン語です。"],
    foot1=f"mremoteMOS は Apache 2.0 ライセンスのフリーソフトウェアです。フォークや改変版では NOTICE ファイルを残し、元のプロジェクト <a href=\"{REPO}\">github.com/b0tk/mRemoteMOS</a> を明記してください。",
    foot2="mRemoteNG に着想を得ており、そのファイル形式と互換性があります。独立した実装であり、同プロジェクトとは関係ありません。"),
}

GH_SVG = '<svg viewBox="0 0 16 16" fill="currentColor" aria-hidden="true"><path d="M8 0C3.58 0 0 3.58 0 8c0 3.54 2.29 6.53 5.47 7.59.4.07.55-.17.55-.38 0-.19-.01-.82-.01-1.49-2.01.37-2.53-.49-2.69-.94-.09-.23-.48-.94-.82-1.13-.28-.15-.68-.52-.01-.53.63-.01 1.08.58 1.23.82.72 1.21 1.87.87 2.33.66.07-.52.28-.87.51-1.07-1.78-.2-3.64-.89-3.64-3.95 0-.87.31-1.59.82-2.15-.08-.2-.36-1.02.08-2.12 0 0 .67-.21 2.2.82.64-.18 1.32-.27 2-.27.68 0 1.36.09 2 .27 1.53-1.04 2.2-.82 2.2-.82.44 1.1.16 1.92.08 2.12.51.56.82 1.27.82 2.15 0 3.07-1.87 3.75-3.65 3.95.29.25.54.73.54 1.48 0 1.07-.01 1.93-.01 2.2 0 .21.15.46.55.38A8.013 8.013 0 0016 8c0-4.42-3.58-8-8-8z"/></svg>'
DL_SVG = '<svg viewBox="0 0 20 20" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M10 3v10M5.5 8.5 10 13l4.5-4.5M4 17h12"/></svg>'
GLOBE = '<svg viewBox="0 0 20 20" fill="none" stroke="currentColor" stroke-width="1.6" aria-hidden="true"><circle cx="10" cy="10" r="7.5"/><path d="M2.5 10h15M10 2.5c2.2 2.3 2.2 12.7 0 15M10 2.5c-2.2 2.3-2.2 12.7 0 15"/></svg>'

e = html.escape


def page(code):
    t = T[code]
    _, folder, hreflang, locale, name = next(l for l in LANGS if l[0] == code)
    root = "../" if folder else ""
    url = BASE + folder
    alternates = "\n".join(f'<link rel="alternate" hreflang="{h}" href="{BASE}{f}">' for _, f, h, _, _ in LANGS)
    alternates += f'\n<link rel="alternate" hreflang="x-default" href="{BASE}">'
    menu = "\n".join(
        f'        <li><a href="{root}{f}" hreflang="{h}" lang="{h}"' + (' aria-current="true"' if c == code else "") + f'>{n}</a></li>'
        for c, f, h, _, n in LANGS)
    ld = json.dumps({
        "@context": "https://schema.org", "@type": "SoftwareApplication", "name": "mremoteMOS",
        "description": t["desc"], "inLanguage": hreflang, "applicationCategory": "UtilitiesApplication",
        "operatingSystem": "macOS 14+", "softwareVersion": VERSION,
        "license": "https://www.apache.org/licenses/LICENSE-2.0", "url": url, "downloadUrl": RELEASES,
        "codeRepository": REPO, "image": BASE + "og.png",
        "author": {"@type": "Person", "name": "b0tk", "url": "https://github.com/b0tk"},
        "offers": {"@type": "Offer", "price": "0", "priceCurrency": "USD"}}, ensure_ascii=False, indent=2)
    feats = "\n".join(f'      <div><h3>{e(a)}</h3><p>{e(b)}</p></div>' for a, b in t["feats"])
    steps = "\n".join(f"      <li>{s}</li>" for s in t["steps"])
    notes = "\n".join(f'    <p class="meta" style="margin-top:16px">{e(n)}</p>' for n in t["notes"])
    return f"""<!DOCTYPE html>
<html lang="{hreflang}">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{e(t["title"])}</title>
<meta name="description" content="{e(t["desc"])}">
<link rel="canonical" href="{url}">
{alternates}
<link rel="icon" href="{root}icon.png">
<link rel="apple-touch-icon" href="{root}icon.png">
<meta name="theme-color" content="#2e7d8c">
<meta property="og:type" content="website">
<meta property="og:site_name" content="mremoteMOS">
<meta property="og:title" content="{e(t["og_title"])}">
<meta property="og:description" content="{e(t["og_desc"])}">
<meta property="og:url" content="{url}">
<meta property="og:image" content="{BASE}og.png">
<meta property="og:image:width" content="1280">
<meta property="og:image:height" content="640">
<meta property="og:locale" content="{locale}">
<meta name="twitter:card" content="summary_large_image">
<meta name="twitter:title" content="{e(t["og_title"])}">
<meta name="twitter:description" content="{e(t["og_desc"])}">
<meta name="twitter:image" content="{BASE}og.png">
<script type="application/ld+json">
{ld}
</script>
<link rel="stylesheet" href="{root}site.css">
</head>
<body>
<div class="wrap">
  <nav class="topbar" aria-label="{e(t["lang_label"])}">
    <details class="lang">
      <summary>{GLOBE}<span>{e(name)}</span></summary>
      <ul>
{menu}
      </ul>
    </details>
  </nav>
  <header>
    <div class="brand">
      <img src="{root}icon.png" alt="" width="72" height="72">
      <h1>mremoteMOS</h1>
    </div>
    <p class="lede">{e(t["lede"])}</p>
    <div class="actions">
      <a class="btn primary" href="{RELEASES}">
        {DL_SVG}
        {e(t["dl"])}
      </a>
      <a class="btn" href="{REPO}">
        {GH_SVG}
        {e(t["gh"])}
      </a>
    </div>
    <p class="meta">{e(t["meta"])}</p>

    <div class="window" role="img" aria-label="{e(t["aria"])}">
      <div class="titlebar">
        <div class="lights"><i></i><i></i><i></i></div>
        <span class="tname">mremoteMOS</span>
        <div class="qc"><b>SSH2</b><span>Conexión rápida: usuario@host:puerto</span></div>
      </div>
      <div class="body">
        <div class="side">
          <div class="h">Conexiones</div>
          <div class="row"><span class="ico"></span>{e(t["f1"])}</div>
          <div class="row in"><span class="ico"></span>core-sw-01</div>
          <div class="row in sel"><span class="ico"></span>access-sw-02</div>
          <div class="row in"><span class="ico"></span>edge-router</div>
          <div class="row"><span class="ico"></span>{e(t["f2"])}</div>
          <div class="row in"><span class="ico"></span>{e(t["serial"])}</div>
          <div class="row in"><span class="ico"></span>jump-rdp</div>
        </div>
        <div class="main">
          <div class="tabs">
            <span class="tab on"><span class="dot"></span>access-sw-02</span>
            <span class="tab"><span class="dot ring"></span>edge-router</span>
          </div>
<div class="term"><span class="p">access-sw-02#</span> show interfaces status | include connected
Gi1/0/1   uplink-core      connected   trunk   a-full a-1000
Gi1/0/7   ap-floor-1       connected   20      a-full a-1000
Gi1/0/12  printer-2        connected   30      a-full  a-100
<span class="p">access-sw-02#</span> █</div>
        </div>
      </div>
    </div>
  </header>

  <section aria-labelledby="what">
    <h2 id="what">{e(t["what"])}</h2>
    <div class="grid">
{feats}
    </div>
  </section>

  <section aria-labelledby="install">
    <h2 id="install">{e(t["install"])}</h2>
    <ol class="steps">
{steps}
    </ol>
{notes}
  </section>

  <footer>
    <p>{t["foot1"]}</p>
    <p>{e(t["foot2"])}</p>
  </footer>
</div>
<script>
  // Cierra el menú de idioma al pulsar fuera o Escape (funciona igual sin JavaScript).
  const d = document.querySelector('.lang');
  document.addEventListener('click', ev => {{ if (d.open && !d.contains(ev.target)) d.open = false; }});
  document.addEventListener('keydown', ev => {{ if (ev.key === 'Escape' && d.open) {{ d.open = false; d.querySelector('summary').focus(); }} }});
</script>
</body>
</html>
"""


def sitemap():
    links = "".join(f'\n    <xhtml:link rel="alternate" hreflang="{h}" href="{BASE}{f}"/>' for _, f, h, _, _ in LANGS)
    urls = "".join(f"\n  <url>\n    <loc>{BASE}{f}</loc>{links}\n  </url>" for _, f, _, _, _ in LANGS)
    return ('<?xml version="1.0" encoding="UTF-8"?>\n'
            '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9" xmlns:xhtml="http://www.w3.org/1999/xhtml">'
            f"{urls}\n</urlset>\n")


if __name__ == "__main__":
    for code, folder, *_ in LANGS:
        d = os.path.join(ROOT, folder)
        os.makedirs(d, exist_ok=True)
        with open(os.path.join(d, "index.html"), "w", encoding="utf-8") as f:
            f.write(page(code))
    with open(os.path.join(ROOT, "sitemap.xml"), "w", encoding="utf-8") as f:
        f.write(sitemap())
    print("OK:", ", ".join(c for c, *_ in LANGS))

import Foundation
import AppKit
import WebKit
import MremoteMOSCore

/// HTTP/HTTPS embebido (WKWebView) con barra de navegación y aceptación opcional de certificados autofirmados
/// (ASDM, IOS-XE WebUI, firewalls). Rellena Basic/Digest/NTLM auth con las credenciales del nodo.
final class WebSession: SessionController, WKNavigationDelegate, WKUIDelegate, NSTextFieldDelegate {
    private var webView: WKWebView!
    private let urlField = NSTextField()
    private var authAttempts = 0

    var initialURL: URL? {
        var host = node.hostname.trimmingCharacters(in: .whitespaces)
        if host.lowercased().hasPrefix("http://") || host.lowercased().hasPrefix("https://") { return URL(string: host) }
        let scheme = node.protocolType == .http ? "http" : "https"
        let def = node.protocolType == .http ? 80 : 443
        var path = ""
        if let slash = host.firstIndex(of: "/") { path = String(host[slash...]); host = String(host[..<slash]) }
        let portPart = node.port == def ? "" : ":\(node.port)"
        let h = host.contains(":") && !host.hasPrefix("[") ? "[\(host)]" : host
        return URL(string: "\(scheme)://\(h)\(portPart)\(path)")
    }

    override func makeView() -> NSView {
        let cfg = WKWebViewConfiguration()
        cfg.websiteDataStore = .nonPersistent()
        cfg.preferences.javaScriptCanOpenWindowsAutomatically = true
        webView = WKWebView(frame: .zero, configuration: cfg)
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = true

        func btn(_ sym: String, _ sel: Selector, _ tip: String) -> NSButton {
            let b = NSButton(image: NSImage(systemSymbolName: sym, accessibilityDescription: tip)!, target: self, action: sel)
            b.bezelStyle = .texturedRounded; b.toolTip = tip
            return b
        }
        urlField.placeholderString = "URL"
        urlField.delegate = self
        urlField.target = self
        urlField.action = #selector(go)
        let bar = NSStackView(views: [btn("chevron.left", #selector(back), "Atrás"), btn("chevron.right", #selector(fwd), "Adelante"),
                                      btn("arrow.clockwise", #selector(reload), "Recargar"), urlField,
                                      btn("safari", #selector(openExternal), "Abrir en navegador")])
        bar.orientation = .horizontal
        bar.edgeInsets = NSEdgeInsets(top: 4, left: 6, bottom: 4, right: 6)
        urlField.setContentHuggingPriority(.defaultLow, for: .horizontal)

        let root = NSStackView(views: [bar, webView])
        root.orientation = .vertical
        root.spacing = 0
        root.alignment = .leading
        bar.widthAnchor.constraint(equalTo: root.widthAnchor).isActive = true
        webView.widthAnchor.constraint(equalTo: root.widthAnchor).isActive = true
        return root
    }

    override func connect() {
        _ = view
        guard let u = initialURL else { state = .failed("URL inválida"); log("URL inválida", .error); return }
        authAttempts = 0
        state = .connecting
        urlField.stringValue = u.absoluteString
        runExtApp("PreExtApp")
        webView.load(URLRequest(url: u))
    }

    override func disconnect() {
        webView?.stopLoading()
        webView?.loadHTMLString("<html><body style='font-family:-apple-system;color:#888;padding:40px'>Desconectado.</body></html>", baseURL: nil)
        state = .disconnected(nil)
    }

    override func focus() { DispatchQueue.main.async { self.webView?.window?.makeFirstResponder(self.webView) } }

    @objc private func back() { webView.goBack() }
    @objc private func fwd() { webView.goForward() }
    @objc private func reload() { webView.reload() }
    @objc private func openExternal() { if let u = webView.url ?? initialURL { NSWorkspace.shared.open(u) } }
    @objc private func go() {
        var s = urlField.stringValue.trimmingCharacters(in: .whitespaces)
        if !s.contains("://") { s = "https://" + s }
        if let u = URL(string: s) { webView.load(URLRequest(url: u)) }
    }

    // MARK: WKNavigationDelegate
    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        urlField.stringValue = webView.url?.absoluteString ?? ""
    }
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        state = .connected
        if let t = webView.title, !t.isEmpty { log("Cargado: \(t)") }
    }
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        state = .failed(error.localizedDescription); log(error.localizedDescription, .error)
    }
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        log(error.localizedDescription, .warning)
    }

    func webView(_ webView: WKWebView, didReceive challenge: URLAuthenticationChallenge,
                 completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        let method = challenge.protectionSpace.authenticationMethod
        if method == NSURLAuthenticationMethodServerTrust, let trust = challenge.protectionSpace.serverTrust {
            if node.bool("NMIgnoreCertErrors") {
                completionHandler(.useCredential, URLCredential(trust: trust))
            } else {
                completionHandler(.performDefaultHandling, nil)
            }
            return
        }
        if [NSURLAuthenticationMethodHTTPBasic, NSURLAuthenticationMethodHTTPDigest, NSURLAuthenticationMethodNTLM].contains(method),
           !username.isEmpty, authAttempts < 1 {
            authAttempts += 1
            let user = method == NSURLAuthenticationMethodNTLM && !node.domain.isEmpty ? "\(node.domain)\\\(username)" : username
            completionHandler(.useCredential, URLCredential(user: user, password: password, persistence: .forSession))
            return
        }
        completionHandler(.performDefaultHandling, nil)
    }

    // Abre ventanas emergentes en la misma vista (ASDM/WebUI).
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if navigationAction.targetFrame == nil { webView.load(navigationAction.request) }
        return nil
    }

    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
        let a = NSAlert(); a.messageText = message; a.runModal(); completionHandler()
    }
    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
        let a = NSAlert(); a.messageText = message; a.addButton(withTitle: "OK"); a.addButton(withTitle: "Cancelar")
        completionHandler(a.runModal() == .alertFirstButtonReturn)
    }
}

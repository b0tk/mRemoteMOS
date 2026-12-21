import Foundation

/// Genera archivos `.rdp` (Windows App / Microsoft Remote Desktop) y argumentos de FreeRDP 3 a partir de las
/// propiedades RDP de mRemoteNG. La contraseña nunca se escribe en el archivo.
public enum RDPFileBuilder {
    public static func size(_ resolution: String) -> (Int, Int)? {
        guard resolution.hasPrefix("Res") else { return nil }
        let p = resolution.dropFirst(3).split(separator: "x")
        guard p.count == 2, let w = Int(p[0]), let h = Int(p[1]) else { return nil }
        return (w, h)
    }

    public static func bpp(_ colors: String) -> Int {
        switch colors {
        case "Colors256": return 8
        case "Colors15Bit": return 15
        case "Colors24Bit": return 24
        case "Colors32Bit": return 32
        default: return 16
        }
    }

    public static func rdpFile(for n: ConnectionNode) -> String {
        var l: [String] = []
        func i(_ k: String, _ v: Int) { l.append("\(k):i:\(v)") }
        func s(_ k: String, _ v: String) { l.append("\(k):s:\(v)") }
        func b(_ key: String) -> Int { n.bool(key) ? 1 : 0 }

        s("full address", "\(n.hostname):\(n.port)")
        let user = n.username
        if !user.isEmpty { s("username", n.domain.isEmpty ? user : "\(n.domain)\\\(user)") }
        let res = n.value("Resolution")
        if res == "Fullscreen" { i("screen mode id", 2) } else { i("screen mode id", 1) }
        if let (w, h) = size(res) { i("desktopwidth", w); i("desktopheight", h) }
        i("smart sizing", res == "SmartSize" ? 1 : 0)
        i("dynamic resolution", (res == "FitToWindow" && n.bool("AutomaticResize")) ? 1 : 0)
        i("session bpp", bpp(n.value("Colors")))
        i("administrative session", b("UseConsoleSession"))
        i("enablecredsspsupport", b("UseCredSsp"))
        i("authentication level", ["NoAuth": 0, "AuthRequired": 1, "WarnOnFailedAuth": 2][n.value("RDPAuthenticationLevel")] ?? 2)
        i("redirectclipboard", b("RedirectClipboard"))
        i("redirectprinters", b("RedirectPrinters"))
        i("redirectcomports", b("RedirectPorts"))
        i("redirectsmartcards", b("RedirectSmartCards"))
        let drives = n.value("RedirectDiskDrives").lowercased()
        if ["true", "all", "local"].contains(drives) { s("drivestoredirect", "*") }
        else if drives == "custom" { s("drivestoredirect", n.value("RedirectDiskDrivesCustom")) }
        i("keyboardhook", n.bool("RedirectKeys") ? 1 : 2)
        i("audiomode", ["BringToThisComputer": 0, "LeaveAtRemoteComputer": 1, "DoNotPlay": 2][n.value("RedirectSound")] ?? 2)
        i("audiocapturemode", b("RedirectAudioCapture"))
        i("allow font smoothing", b("EnableFontSmoothing"))
        i("allow desktop composition", b("EnableDesktopComposition"))
        i("disable wallpaper", n.bool("DisplayWallpaper") ? 0 : 1)
        i("disable themes", n.bool("DisplayThemes") ? 0 : 1)
        i("disable full window drag", b("DisableFullWindowDrag"))
        i("disable menu anims", b("DisableMenuAnimations"))
        i("disable cursor setting", b("DisableCursorShadow"))
        i("bitmapcachepersistenable", b("CacheBitmaps"))
        let gw = n.value("RDGatewayUsageMethod")
        i("gatewayusagemethod", ["Never": 0, "Always": 1, "Detect": 2][gw] ?? 0)
        if gw != "Never" {
            s("gatewayhostname", n.value("RDGatewayHostname"))
            i("gatewayprofileusagemethod", 1)
            i("gatewaycredentialssource", 0)
            i("promptcredentialonce", n.value("RDGatewayUseConnectionCredentials") == "Yes" ? 1 : 0)
        }
        let start = n.value("RDPStartProgram")
        if !start.isEmpty { s("alternate shell", start); s("shell working directory", n.value("RDPStartProgramWorkDir")) }
        let lb = n.value("LoadBalanceInfo")
        if !lb.isEmpty { s("loadbalanceinfo", lb) }
        i("prompt for credentials", 0)
        return l.joined(separator: "\r\n") + "\r\n"
    }

    /// Argumentos de `xfreerdp3` (sin contraseña).
    public static func freeRDPArguments(for n: ConnectionNode) -> [String] {
        var a = ["/v:\(n.hostname):\(n.port)", "/t:\(n.name)"]
        if !n.username.isEmpty { a.append("/u:\(n.username)") }
        if !n.domain.isEmpty { a.append("/d:\(n.domain)") }
        let res = n.value("Resolution")
        if res == "Fullscreen" { a.append("/f") }
        else if res == "SmartSize" { a.append("/smart-sizing") }
        else if let (w, h) = size(res) { a.append("/size:\(w)x\(h)") }
        else { a.append("/dynamic-resolution") }
        a.append("/bpp:\(bpp(n.value("Colors")))")
        a.append(n.bool("RedirectClipboard") ? "+clipboard" : "-clipboard")
        if ["true", "all", "local"].contains(n.value("RedirectDiskDrives").lowercased()) { a.append("/drive:home,\(NSHomeDirectory())") }
        if n.value("RedirectSound") == "BringToThisComputer" { a.append("/sound") }
        if n.bool("RedirectAudioCapture") { a.append("/microphone") }
        if n.bool("RedirectSmartCards") { a.append("/smartcard") }
        if n.bool("UseConsoleSession") { a.append("/admin") }
        if !n.bool("UseCredSsp") { a.append("/sec:tls") }
        if n.bool("UseRestrictedAdmin") { a.append("/restricted-admin") }
        if n.value("RDGatewayUsageMethod") != "Never" {
            var g = "/gateway:g:\(n.value("RDGatewayHostname"))"
            if n.value("RDGatewayUseConnectionCredentials") == "No" {
                if !n.value("RDGatewayUsername").isEmpty { g += ",u:\(n.value("RDGatewayUsername"))" }
                if !n.value("RDGatewayDomain").isEmpty { g += ",d:\(n.value("RDGatewayDomain"))" }
            }
            g += ",usage-method:\(n.value("RDGatewayUsageMethod") == "Detect" ? "detect" : "direct")"
            a.append(g)
        }
        let start = n.value("RDPStartProgram")
        if !start.isEmpty { a.append("/shell:\(start)") }
        a.append("/cert:tofu")
        return a
    }
}

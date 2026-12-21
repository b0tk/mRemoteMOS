import Foundation
import AppKit
import MremoteMOSCore

/// Ejecuta herramientas externas (Tools ▸ External Tools) con sustitución de variables
/// %NAME% %HOSTNAME% %PORT% %USERNAME% %PASSWORD% %DOMAIN% %DESCRIPTION% %MACADDRESS% %USERFIELD% %PROTOCOL%.
enum ExternalToolRunner {
    /// Línea de comando final (para /bin/zsh -lc).
    static func commandLine(_ tool: ExternalTool, node: ConnectionNode?) -> String {
        let p = ExternalToolArgumentParser(node: node)
        var cmd = ShellWords.quote(p.parse(tool.fileName))
        let args = p.parse(tool.arguments)
        if !args.isEmpty { cmd += " " + args }
        if !tool.workingDir.isEmpty { cmd = "cd \(ShellWords.quote(p.parse(tool.workingDir))) && " + cmd }
        return cmd
    }

    /// Lanza la herramienta fuera de la app. Si `fileName` es una .app se abre con `open -a`.
    @discardableResult
    static func run(_ tool: ExternalTool, node: ConnectionNode?, completion: ((Int32, String) -> Void)? = nil) -> Bool {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/zsh")
        var cmd = commandLine(tool, node: node)
        if tool.fileName.hasSuffix(".app") {
            let parser = ExternalToolArgumentParser(node: node)
            cmd = "/usr/bin/open -a \(ShellWords.quote(parser.parse(tool.fileName)))" + (tool.arguments.isEmpty ? "" : " --args " + parser.parse(tool.arguments))
        }
        p.arguments = ["-lc", cmd]
        let out = Pipe()
        p.standardOutput = out; p.standardError = out
        p.terminationHandler = { proc in
            let data = out.fileHandleForReading.readDataToEndOfFile()
            let text = String(decoding: data.prefix(8000), as: UTF8.self)
            DispatchQueue.main.async { completion?(proc.terminationStatus, text) }
        }
        do { try p.run(); return true } catch { completion?(-1, error.localizedDescription); return false }
    }
}

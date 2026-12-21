// Genera el icono de mremoteMOS (PNG 1024) con AppKit. Uso: swift scripts/make_icon.swift out.png
// Paleta: un solo acento petróleo sobre base grafito, glifo blanco.
import AppKit
let size = 1024.0
let img = NSImage(size: NSSize(width: size, height: size))
img.lockFocus()
let rect = NSRect(x: 100, y: 100, width: size - 200, height: size - 200)
let path = NSBezierPath(roundedRect: rect, xRadius: 185, yRadius: 185)
NSGradient(colors: [NSColor(srgbRed: 0.12, green: 0.15, blue: 0.17, alpha: 1), NSColor(srgbRed: 0.20, green: 0.24, blue: 0.27, alpha: 1)])!.draw(in: path, angle: 90)
// Tres nodos conectados (red), el central en acento.
let accent = NSColor(srgbRed: 0.384, green: 0.714, blue: 0.773, alpha: 1)
let pts = [NSPoint(x: 330, y: 360), NSPoint(x: 694, y: 360), NSPoint(x: 512, y: 675)]
let line = NSBezierPath(); line.lineWidth = 34; line.lineCapStyle = .round
line.move(to: pts[0]); line.line(to: pts[1]); line.line(to: pts[2]); line.close()
NSColor(white: 1, alpha: 0.85).setStroke(); line.stroke()
for (i, p) in pts.enumerated() {
    let r = i == 2 ? 92.0 : 70.0
    (i == 2 ? accent : NSColor.white).setFill()
    NSBezierPath(ovalIn: NSRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)).fill()
}
img.unlockFocus()
let rep = NSBitmapImageRep(data: img.tiffRepresentation!)!
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))

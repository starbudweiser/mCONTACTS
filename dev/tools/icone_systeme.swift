import AppKit
// Icône telle que macOS l'affiche : icone_systeme.swift <sortie.png> <App.app>…
let a = Array(CommandLine.arguments.dropFirst(2)), w = a.count * 280
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: 280, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep); NSColor(white: 0.3, alpha: 1).setFill(); NSRect(x: 0, y: 0, width: w, height: 280).fill()
for (i, p) in a.enumerated() { NSWorkspace.shared.icon(forFile: p).draw(in: NSRect(x: i * 280 + 12, y: 12, width: 256, height: 256)) }
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))

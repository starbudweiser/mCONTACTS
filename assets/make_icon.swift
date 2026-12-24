import AppKit
// Icône plate : aplat cyan pastel, silhouette à l'encre, comme dans la barre de menus.
let S: CGFloat = 1024
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1024, pixelsHigh: 1024, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState(); NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
NSColor(srgbRed: 0.596, green: 0.847, blue: 0.890, alpha: 1).setFill()
NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 186, yRadius: 186).fill()
NSColor(srgbRed: 0.086, green: 0.310, blue: 0.353, alpha: 1).setFill()
NSBezierPath(ovalIn: NSRect(x: S / 2 - 120, y: 520, width: 240, height: 240)).fill()
let p = NSBezierPath(); p.move(to: NSPoint(x: 272, y: 264)); p.curve(to: NSPoint(x: 512, y: 470), controlPoint1: NSPoint(x: 272, y: 396), controlPoint2: NSPoint(x: 376, y: 470)); p.curve(to: NSPoint(x: 752, y: 264), controlPoint1: NSPoint(x: 648, y: 470), controlPoint2: NSPoint(x: 752, y: 396)); p.close(); p.fill()
NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))

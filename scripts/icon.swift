import AppKit
let size = 512.0
let img = NSImage(size: NSSize(width: size, height: size), flipped: false) { r in
    NSColor(calibratedRed: 0.12, green: 0.62, blue: 0.45, alpha: 1).setFill()
    NSBezierPath(roundedRect: r, xRadius: 110, yRadius: 110).fill()
    let cfg = NSImage.SymbolConfiguration(pointSize: 300, weight: .semibold)
        .applying(.init(paletteColors: [.white]))
    let sym = NSImage(systemSymbolName: "figure.walk", accessibilityDescription: nil)!.withSymbolConfiguration(cfg)!
    let s = sym.size
    sym.draw(in: NSRect(x: (size - s.width) / 2, y: (size - s.height) / 2, width: s.width, height: s.height))
    return true
}
let rep = NSBitmapImageRep(data: img.tiffRepresentation!)!
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))

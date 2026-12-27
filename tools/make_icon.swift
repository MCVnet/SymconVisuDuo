// Zeichnet das App-Icon und schreibt Resources/AppIcon.icns.
// Aufruf: swift tools/make_icon.swift
// Motiv: ein Haus, von einer Trennlinie geteilt. Links eine freie Fläche (IPSView,
// WebFront), rechts Kacheln: zwei Visualisierungen nebeneinander.
import AppKit

let space = CGColorSpace(name: CGColorSpace.sRGB)!
func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(colorSpace: space, components: [CGFloat(hex >> 16 & 255) / 255, CGFloat(hex >> 8 & 255) / 255, CGFloat(hex & 255) / 255, alpha])!
}

func rounded(_ points: [CGPoint], _ radii: [CGFloat]) -> CGPath {
    let path = CGMutablePath()
    let n = points.count
    path.move(to: CGPoint(x: (points[n - 1].x + points[0].x) / 2, y: (points[n - 1].y + points[0].y) / 2))
    for i in 0..<n { path.addArc(tangent1End: points[i], tangent2End: points[(i + 1) % n], radius: radii[i]) }
    path.closeSubpath()
    return path
}

func draw(_ px: Int) -> CGImage {
    let c = CGContext(data: nil, width: px, height: px, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    c.scaleBy(x: CGFloat(px) / 1024, y: CGFloat(px) / 1024)
    let small = px <= 32

    // Grundform nach Apples Raster: 824 pt auf 1024 pt.
    let body = CGPath(roundedRect: CGRect(x: 100, y: 100, width: 824, height: 824), cornerWidth: 186, cornerHeight: 186, transform: nil)
    c.saveGState()
    c.setShadow(offset: CGSize(width: 0, height: -10 * CGFloat(px) / 1024), blur: 24 * CGFloat(px) / 1024, color: color(0, 0.3))
    c.addPath(body); c.setFillColor(color(0x123A5C)); c.fillPath()
    c.restoreGState()
    c.saveGState()
    c.addPath(body); c.clip()
    c.drawLinearGradient(CGGradient(colorsSpace: space, colors: [color(0x1D5C86), color(0x0C2A47)] as CFArray, locations: [0, 1])!,
                         start: CGPoint(x: 512, y: 924), end: CGPoint(x: 512, y: 100), options: [])
    c.restoreGState()

    // Haus aus zwei Hälften.
    let gap: CGFloat = small ? 52 : 36
    let l = 512 - gap / 2, r = 512 + gap / 2
    let base: CGFloat = 262, eave: CGFloat = 548, ridge: CGFloat = 786
    let left = rounded([CGPoint(x: 236, y: base), CGPoint(x: 236, y: eave), CGPoint(x: l, y: ridge), CGPoint(x: l, y: base)], [52, 44, 26, 26])
    let right = rounded([CGPoint(x: r, y: base), CGPoint(x: r, y: ridge), CGPoint(x: 788, y: eave), CGPoint(x: 788, y: base)], [26, 26, 44, 52])
    c.addPath(left); c.setFillColor(color(0xFFFFFF)); c.fillPath()

    if small {
        c.addPath(right); c.setFillColor(color(0x2FD6B5)); c.fillPath()
    } else {
        c.saveGState()
        c.addPath(right); c.clip()
        // Fugen teilen die rechte Hälfte in Dachstück und vier Kacheln.
        let mid = (r + 788) / 2, joint: CGFloat = 24
        func tile(_ x0: CGFloat, _ x1: CGFloat, _ y0: CGFloat, _ y1: CGFloat, _ hex: UInt32) {
            c.addPath(CGPath(roundedRect: CGRect(x: x0, y: y0, width: x1 - x0, height: y1 - y0), cornerWidth: 22, cornerHeight: 22, transform: nil))
            c.setFillColor(color(hex)); c.fillPath()
        }
        let row = (eave - 10 - base - joint) / 2
        tile(r, mid - joint / 2, base, base + row, 0x2FD6B5)
        tile(mid + joint / 2, 788, base, base + row, 0x8CEBD6)
        tile(r, mid - joint / 2, base + row + joint, eave - 10, 0x8CEBD6)
        tile(mid + joint / 2, 788, base + row + joint, eave - 10, 0x2FD6B5)
        tile(r, 800, eave - 10 + joint, 900, 0x2FD6B5)
        c.restoreGState()
    }
    return c.makeImage()!
}

let root = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent().deletingLastPathComponent()
let set = FileManager.default.temporaryDirectory.appendingPathComponent("SymconVisuDuo-\(getpid()).iconset")
try FileManager.default.createDirectory(at: set, withIntermediateDirectories: true)
for size in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let data = NSBitmapImageRep(cgImage: draw(size * scale)).representation(using: .png, properties: [:])!
        try data.write(to: set.appendingPathComponent("icon_\(size)x\(size)\(scale == 2 ? "@2x" : "").png"))
    }
}
let util = Process()
util.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
util.arguments = ["-c", "icns", set.path, "-o", root.appendingPathComponent("Resources/AppIcon.icns").path]
try util.run(); util.waitUntilExit()
// Vorschau für die Durchsicht: groß und die kleinen Größen vergrößert.
if CommandLine.arguments.count > 1 {
    let c = CGContext(data: nil, width: 1200, height: 560, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    c.setFillColor(color(0xE8EAED)); c.fill(CGRect(x: 0, y: 0, width: 1200, height: 560))
    c.draw(draw(512), in: CGRect(x: 24, y: 24, width: 512, height: 512))
    c.draw(draw(128), in: CGRect(x: 600, y: 300, width: 128, height: 128))
    c.draw(draw(32), in: CGRect(x: 780, y: 340, width: 32, height: 32))
    c.draw(draw(16), in: CGRect(x: 860, y: 348, width: 16, height: 16))
    c.interpolationQuality = .none
    c.draw(draw(32), in: CGRect(x: 600, y: 40, width: 224, height: 224))
    c.draw(draw(16), in: CGRect(x: 860, y: 40, width: 224, height: 224))
    try NSBitmapImageRep(cgImage: c.makeImage()!).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
}
exit(util.terminationStatus)

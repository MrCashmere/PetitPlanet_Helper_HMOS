import AppKit

let size = 768
let output = URL(fileURLWithPath: "AppScope/resources/base/media")
func color(_ rgb: Int, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat(rgb >> 16) / 255, green: CGFloat(rgb >> 8 & 255) / 255,
            blue: CGFloat(rgb & 255) / 255, alpha: alpha)
}
func path(_ start: NSPoint, _ curves: [[CGFloat]]) -> NSBezierPath {
    let p = NSBezierPath()
    p.move(to: start)
    for c in curves {
        p.curve(to: NSPoint(x: c[4], y: c[5]), controlPoint1: NSPoint(x: c[0], y: c[1]),
                controlPoint2: NSPoint(x: c[2], y: c[3]))
    }
    return p
}
func hill(_ start: CGFloat, _ curves: [[CGFloat]], _ top: Int, _ bottom: Int) {
    let p = path(NSPoint(x: 0, y: start), curves)
    p.line(to: .init(x: 256, y: 0)); p.line(to: .zero); p.close()
    NSGradient(starting: color(bottom), ending: color(top))!.draw(in: p, angle: 90)
}
func star(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat, _ ink: Int) {
    NSGraphicsContext.saveGraphicsState()
    let t = NSAffineTransform(); t.translateX(by: x, yBy: y); t.scale(by: radius); t.concat()
    let p = path(NSPoint(x: 0, y: 1), [[0.12,0.28,0.25,0.12,0.84,0],
        [0.25,-0.12,0.12,-0.28,0,-1],[-0.12,-0.28,-0.25,-0.12,-0.84,0],[-0.25,0.12,-0.12,0.28,0,1]])
    color(ink).setFill(); p.fill(); NSGraphicsContext.restoreGraphicsState()
}
for name in ["icon_background", "icon_foreground", "app_icon"] {
    let image = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8,
        samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: size * 4, bitsPerPixel: 32)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: image)
    let scale = NSAffineTransform(); scale.scale(by: CGFloat(size)/256); scale.concat()
    let bounds = NSRect(x: 0, y: 0, width: 256, height: 256)
    if name == "app_icon" { NSBezierPath(roundedRect: bounds, xRadius: 56, yRadius: 56).addClip() }
    if name != "icon_foreground" {
        NSGradient(starting: color(0xE5F8CD), ending: color(0x8ACEE3))!.draw(in: bounds, angle: 82)
        hill(93, [[70,158,105,138,158,110],[192,94,219,116,256,126]], 0xACDDCA, 0x84C7B8)
        hill(111, [[60,131,108,60,170,79],[204,86,238,114,256,96]], 0x78BFA8, 0x549F98)
        hill(61, [[76,40,116,96,167,90],[206,90,235,68,256,63]], 0x4AA891, 0x26847E)
    }
    if name != "icon_background" {
        let stem = path(.init(x: 111, y: 74), [[116,111,138,117,132,153]])
        color(0x28756B).setStroke(); stem.lineWidth = 6; stem.lineCapStyle = .round; stem.stroke()
        let leaf = path(.init(x: 125, y: 107), [[137,130,154,136,171,134],[164,115,149,103,125,107]])
        color(0x459C80).setFill(); leaf.fill()
        let left = path(.init(x: 122, y: 99), [[101,98,88,111,85,124],[102,126,120,117,122,99]])
        color(0x68AD74).setFill(); left.fill()
        star(132,158,41,0xFFFFEB); star(132,158,15,0xF5C767)
        star(176,179,8,0xFFFFEE); star(90,151,5,0xFFFDE6)
    }
    NSGraphicsContext.restoreGraphicsState()
    try image.representation(using: .png, properties: [:])!.write(to: output.appendingPathComponent(name + ".png"))
}

import AppKit
let folder = CommandLine.arguments[1]
try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
for size in [16,32,128,256,512] {
    for scale in [1,2] {
        let pixels = size * scale
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        let factor = CGFloat(pixels) / 1024
        let transform = NSAffineTransform(); transform.scale(by: factor); transform.concat()
        NSColor(calibratedWhite: 0.13, alpha: 1).setFill()
        NSBezierPath(roundedRect: NSRect(x: 70,y: 70,width: 884,height: 884), xRadius: 200,yRadius: 200).fill()
        NSColor(calibratedWhite: 0.24, alpha: 1).setFill()
        NSBezierPath(roundedRect: NSRect(x: 186,y: 620,width: 652,height: 180), xRadius: 36,yRadius: 36).fill()
        for row in 0..<2 {
            for col in 0..<3 {
                (col == 2 ? NSColor.systemOrange : NSColor(calibratedWhite: 0.84, alpha: 1)).setFill()
                NSBezierPath(roundedRect: NSRect(x: 186+col*230,y: 200+row*200,width: 192,height: 160), xRadius: 40,yRadius: 40).fill()
            }
        }
        NSColor.white.setFill()
        NSBezierPath(rect: NSRect(x: 690,y: 255,width: 100,height: 15)).fill()
        NSBezierPath(rect: NSRect(x: 690,y: 290,width: 100,height: 15)).fill()
        NSGraphicsContext.restoreGraphicsState()
        let suffix = scale == 2 ? "@2x" : ""
        let data = rep.representation(using: .png, properties: [:])!
        try data.write(to: URL(fileURLWithPath: "\(folder)/icon_\(size)x\(size)\(suffix).png"))
    }
}

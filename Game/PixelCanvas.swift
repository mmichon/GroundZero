import CoreGraphics
import SpriteKit
import UIKit

/// The two "colours" of the Avigo's 1-bit LCD, plus transparency.
enum LCD {
    static let width = 160
    static let height = 240

    static let ink = RGBA(0x1E, 0x24, 0x16, 0xFF)
    static let paper = RGBA(0xB8, 0xC4, 0xA0, 0xFF)
    static let clear = RGBA(0, 0, 0, 0)

    static let paperColor = UIColor(red: 0xB8 / 255, green: 0xC4 / 255, blue: 0xA0 / 255, alpha: 1)
    static let inkColor = UIColor(red: 0x1E / 255, green: 0x24 / 255, blue: 0x16 / 255, alpha: 1)
    static let bezelColor = UIColor(red: 0x23 / 255, green: 0x26 / 255, blue: 0x22 / 255, alpha: 1)
}

struct RGBA: Equatable {
    var r, g, b, a: UInt8
    init(_ r: UInt8, _ g: UInt8, _ b: UInt8, _ a: UInt8) {
        self.r = r; self.g = g; self.b = b; self.a = a
    }
}

/// A small RGBA bitmap addressed like the Avigo LCD: origin top-left, y down.
/// Stands in for the virtual LCD the original drew into with gfx_blit,
/// ClearLCDArea, FillCircle and WriteString.
final class PixelCanvas {
    let width: Int
    let height: Int
    private(set) var bytes: [UInt8]

    init(width: Int, height: Int, fill: RGBA = LCD.clear) {
        self.width = width
        self.height = height
        bytes = [UInt8](repeating: 0, count: width * height * 4)
        if fill != LCD.clear { self.fill(x: 0, y: 0, w: width, h: height, fill) }
    }

    convenience init(image: CGImage) {
        self.init(width: image.width, height: image.height)
        bytes.withUnsafeMutableBytes { buf in
            let ctx = CGContext(data: buf.baseAddress, width: width, height: height, bitsPerComponent: 8,
                                bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        }
    }

    /// Loads a bundled PNG (Resources/).
    convenience init(named name: String) {
        guard let url = Bundle.main.url(forResource: name, withExtension: "png"),
              let src = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(src, 0, nil) else {
            fatalError("missing resource \(name).png")
        }
        self.init(image: image)
    }

    @inline(__always) func pixel(_ x: Int, _ y: Int) -> RGBA {
        let i = (y * width + x) * 4
        return RGBA(bytes[i], bytes[i + 1], bytes[i + 2], bytes[i + 3])
    }

    @inline(__always) func isInk(_ x: Int, _ y: Int) -> Bool {
        guard x >= 0, y >= 0, x < width, y < height else { return false }
        return bytes[(y * width + x) * 4 + 3] != 0 && pixel(x, y) == LCD.ink
    }

    @inline(__always) func set(_ x: Int, _ y: Int, _ c: RGBA) {
        guard x >= 0, y >= 0, x < width, y < height else { return }
        let i = (y * width + x) * 4
        bytes[i] = c.r; bytes[i + 1] = c.g; bytes[i + 2] = c.b; bytes[i + 3] = c.a
    }

    func fill(x: Int, y: Int, w: Int, h: Int, _ c: RGBA) {
        let x0 = max(0, x), x1 = min(width, x + w), y0 = max(0, y), y1 = min(height, y + h)
        guard x0 < x1, y0 < y1 else { return }
        for yy in y0..<y1 {
            for xx in x0..<x1 { set(xx, yy, c) }
        }
    }

    func fillCircle(cx: Int, cy: Int, r: Int, _ c: RGBA) {
        for yy in (cy - r)...(cy + r) {
            for xx in (cx - r)...(cx + r) {
                let dx = xx - cx, dy = yy - cy
                if dx * dx + dy * dy <= r * r { set(xx, yy, c) }
            }
        }
    }

    /// OR-blit: copies the opaque pixels of a region of `src`, like GFX_BLIT_OR.
    func blit(_ src: PixelCanvas, sx: Int, sy: Int, w: Int, h: Int, dx: Int, dy: Int) {
        for y in 0..<h {
            for x in 0..<w {
                let sxx = sx + x, syy = sy + y
                guard sxx < src.width, syy < src.height else { continue }
                let p = src.pixel(sxx, syy)
                if p.a != 0 { set(dx + x, dy + y, p) }
            }
        }
    }

    /// Swaps ink and paper in a region (InverseLCDArea). Transparent counts as paper.
    func invert(x: Int, y: Int, w: Int, h: Int) {
        let x0 = max(0, x), x1 = min(width, x + w), y0 = max(0, y), y1 = min(height, y + h)
        guard x0 < x1, y0 < y1 else { return }
        for yy in y0..<y1 {
            for xx in x0..<x1 { set(xx, yy, isInk(xx, yy) ? LCD.paper : LCD.ink) }
        }
    }

    func crop(x: Int, y: Int, w: Int, h: Int) -> PixelCanvas {
        let out = PixelCanvas(width: w, height: h)
        out.blit(self, sx: x, sy: y, w: w, h: h, dx: 0, dy: 0)
        return out
    }

    func makeImage() -> CGImage {
        let data = Data(bytes) as CFData
        return CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
                       bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                       provider: CGDataProvider(data: data)!, decode: nil,
                       shouldInterpolate: false, intent: .defaultIntent)!
    }

    func texture() -> SKTexture {
        let t = SKTexture(cgImage: makeImage())
        t.filteringMode = .nearest
        return t
    }
}

extension SKSpriteNode {
    /// A sprite whose position is set in LCD coordinates (top-left origin).
    convenience init(lcdTexture: SKTexture) {
        self.init(texture: lcdTexture)
        anchorPoint = .zero
    }

    /// Places the node's top-left corner at an LCD coordinate.
    func place(x: CGFloat, y: CGFloat) {
        position = CGPoint(x: x, y: CGFloat(LCD.height) - y - size.height)
    }
}

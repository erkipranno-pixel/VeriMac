// Draws the VeriMac logo. Run scripts/make-icons.sh rather than this file directly.
// Usage: make-icons <out.png> <mac|ios> [size]
import AppKit

let args = CommandLine.arguments
let out = URL(fileURLWithPath: args[1])
let style = args.count > 2 ? args[2] : "ios"
let size = args.count > 3 ? Int(args[3])! : 1024
let s = CGFloat(size) / 1024
let space = CGColorSpace(name: CGColorSpace.sRGB)!
let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                    bitmapInfo: style == "mac" ? CGImageAlphaInfo.premultipliedLast.rawValue
                                               : CGImageAlphaInfo.noneSkipLast.rawValue)!
ctx.scaleBy(x: s, y: s)
func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: a)
}

// Body: full bleed for iOS (it rounds the corners itself); Apple's 824-point rounded square for macOS.
let body: CGRect
if style == "mac" {
    body = CGRect(x: 100, y: 100, width: 824, height: 824)
    ctx.clear(CGRect(x: 0, y: 0, width: 1024, height: 1024))
    let shape = CGPath(roundedRect: body, cornerWidth: 185, cornerHeight: 185, transform: nil)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 28, color: rgb(0x000000, 0.35))
    ctx.addPath(shape); ctx.setFillColor(rgb(0x0B1B3F)); ctx.fillPath()
    ctx.restoreGState()
    ctx.addPath(shape); ctx.clip()
} else {
    body = CGRect(x: 0, y: 0, width: 1024, height: 1024)
}

// Background: deep navy to teal, with a soft light from the top.
let gradient = CGGradient(colorsSpace: space, colors: [rgb(0x0A1838), rgb(0x0C3D66), rgb(0x0E7C86)] as CFArray,
                          locations: [0, 0.55, 1])!
ctx.drawLinearGradient(gradient, start: CGPoint(x: body.minX, y: body.maxY), end: CGPoint(x: body.maxX, y: body.minY),
                       options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
let glow = CGGradient(colorsSpace: space, colors: [rgb(0xFFFFFF, 0.16), rgb(0xFFFFFF, 0)] as CFArray, locations: [0, 1])!
ctx.drawRadialGradient(glow, startCenter: CGPoint(x: body.midX, y: body.maxY), startRadius: 0,
                       endCenter: CGPoint(x: body.midX, y: body.maxY), endRadius: body.width * 0.75, options: [])

// Artwork, designed on the 1024 grid and scaled into the body.
let k = body.width / 1024
ctx.translateBy(x: body.minX, y: body.minY); ctx.scaleBy(x: k, y: k)

let check = CGMutablePath()
check.move(to: CGPoint(x: 362, y: 548))
check.addLine(to: CGPoint(x: 462, y: 448))
check.addLine(to: CGPoint(x: 726, y: 760))

// A plain laptop: screen outline and base. The check breaks out of the screen.
ctx.beginTransparencyLayer(auxiliaryInfo: nil)
let screen = CGPath(roundedRect: CGRect(x: 246, y: 356, width: 532, height: 348), cornerWidth: 44, cornerHeight: 44, transform: nil)
ctx.addPath(screen); ctx.setStrokeColor(rgb(0xFFFFFF, 0.94)); ctx.setLineWidth(38); ctx.strokePath()
let base = CGPath(roundedRect: CGRect(x: 172, y: 282, width: 680, height: 40), cornerWidth: 20, cornerHeight: 20, transform: nil)
ctx.addPath(base); ctx.setFillColor(rgb(0xFFFFFF, 0.94)); ctx.fillPath()
ctx.setBlendMode(.clear)
ctx.addPath(check); ctx.setLineWidth(76 + 2 * 26); ctx.setLineCap(.round); ctx.setLineJoin(.round); ctx.strokePath()
ctx.setBlendMode(.normal)
ctx.endTransparencyLayer()

let stroked = check.copy(strokingWithWidth: 76, lineCap: .round, lineJoin: .round, miterLimit: 10)
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -8), blur: 22, color: rgb(0x001A14, 0.45))
ctx.addPath(stroked); ctx.setFillColor(rgb(0x2FD39A)); ctx.fillPath()
ctx.restoreGState()
ctx.saveGState()
let mint = CGGradient(colorsSpace: space, colors: [rgb(0x86F7CB), rgb(0x2CCF95)] as CFArray, locations: [0, 1])!
ctx.addPath(stroked); ctx.clip()
ctx.drawLinearGradient(mint, start: CGPoint(x: 0, y: 800), end: CGPoint(x: 0, y: 410),
                       options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
ctx.restoreGState()

let dest = CGImageDestinationCreateWithURL(out as CFURL, "public.png" as CFString, 1, nil)!
CGImageDestinationAddImage(dest, ctx.makeImage()!, nil)
CGImageDestinationFinalize(dest)

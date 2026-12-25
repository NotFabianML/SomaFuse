import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

struct Variant {
    let name: String
    let field: CGColor?
    let mark: CGColor
}

func rgb(_ hex: UInt32) -> CGColor {
    CGColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
        green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255,
        alpha: 1
    )
}

let variants = [
    Variant(name: "AppIcon", field: rgb(0x206D54), mark: rgb(0xF4F1EA)),
    Variant(name: "AppIcon-Dark", field: rgb(0x10241D), mark: rgb(0x72D4AD)),
    Variant(name: "AppIcon-Tinted", field: nil, mark: CGColor(gray: 1, alpha: 1)),
]

let size = 1024
let center = CGPoint(x: 512, y: 425)
let gaugeRadius: CGFloat = 345
let strokeWidth: CGFloat = 92
let hubRadius: CGFloat = 64
let needleAngle: CGFloat = .pi / 3
let needleLength: CGFloat = 250

func drawMark(in context: CGContext, color: CGColor) {
    context.setStrokeColor(color)
    context.setFillColor(color)
    context.setLineCap(.round)
    context.setLineJoin(.round)
    context.setLineWidth(strokeWidth)

    context.addArc(
        center: center,
        radius: gaugeRadius,
        startAngle: .pi * 7 / 6,
        endAngle: -.pi / 6,
        clockwise: true
    )
    context.strokePath()

    context.setLineWidth(strokeWidth * 0.62)
    context.move(to: center)
    context.addLine(to: CGPoint(
        x: center.x + cos(needleAngle) * needleLength,
        y: center.y + sin(needleAngle) * needleLength
    ))
    context.strokePath()

    context.fillEllipse(in: CGRect(
        x: center.x - hubRadius,
        y: center.y - hubRadius,
        width: hubRadius * 2,
        height: hubRadius * 2
    ))
}

func render(_ variant: Variant, to url: URL) throws {
    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    let context = CGContext(
        data: nil,
        width: size,
        height: size,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: space,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    if let field = variant.field {
        context.setFillColor(field)
        context.fill(CGRect(x: 0, y: 0, width: size, height: size))
    }
    drawMark(in: context, color: variant.mark)
    let image = context.makeImage()!
    let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(destination, image, nil)
    guard CGImageDestinationFinalize(destination) else {
        throw CocoaError(.fileWriteUnknown)
    }
}

let outputDirectory = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? ".")
try FileManager.default.createDirectory(at: outputDirectory, withIntermediateDirectories: true)
for variant in variants {
    try render(variant, to: outputDirectory.appendingPathComponent("\(variant.name).png"))
}

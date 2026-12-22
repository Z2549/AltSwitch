#!/usr/bin/env swift
// Generates Resources/AppIcon.icns and Resources/AppIcon-1024.png for AltSwitch.
// Run from the repository root: swift script/generate_icon.swift

import AppKit
import CoreGraphics
import Foundation

let fileManager = FileManager.default
let root = URL(fileURLWithPath: fileManager.currentDirectoryPath)
let outputDir = root.appendingPathComponent("Resources")
let iconsetURL = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("AltSwitch.iconset")

try fileManager.createDirectory(at: outputDir, withIntermediateDirectories: true)
if fileManager.fileExists(atPath: iconsetURL.path) {
    try fileManager.removeItem(at: iconsetURL)
}
try fileManager.createDirectory(at: iconsetURL, withIntermediateDirectories: true)

func color(_ hex: UInt32, _ alpha: CGFloat = 1.0) -> CGColor {
    let r = CGFloat((hex >> 16) & 0xFF) / 255.0
    let g = CGFloat((hex >> 8) & 0xFF) / 255.0
    let b = CGFloat(hex & 0xFF) / 255.0
    return CGColor(colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!, components: [r, g, b, alpha])!
}

func roundedPath(_ rect: CGRect, radius: CGFloat) -> CGPath {
    CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
}

func fillRounded(_ ctx: CGContext, rect: CGRect, radius: CGFloat, color fillColor: CGColor) {
    ctx.addPath(roundedPath(rect, radius: radius))
    ctx.setFillColor(fillColor)
    ctx.fillPath()
}

func strokeRounded(_ ctx: CGContext, rect: CGRect, radius: CGFloat, color strokeColor: CGColor, width: CGFloat) {
    ctx.addPath(roundedPath(rect, radius: radius))
    ctx.setStrokeColor(strokeColor)
    ctx.setLineWidth(width)
    ctx.strokePath()
}

func linearGradient(_ ctx: CGContext, path: CGPath, colors: [CGColor], locations: [CGFloat], start: CGPoint, end: CGPoint) {
    ctx.saveGState()
    ctx.addPath(path)
    ctx.clip()
    let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB)!, colors: colors as CFArray, locations: locations)!
    ctx.drawLinearGradient(gradient, start: start, end: end, options: [])
    ctx.restoreGState()
}

func radialGlow(_ ctx: CGContext, path: CGPath, center: CGPoint, radius: CGFloat, color glowColor: CGColor) {
    ctx.saveGState()
    ctx.addPath(path)
    ctx.clip()
    let clear = CGColor(colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!, components: [0, 0, 0, 0])!
    let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB)!, colors: [glowColor, clear] as CFArray, locations: [0, 1])!
    ctx.drawRadialGradient(gradient, startCenter: center, startRadius: 0, endCenter: center, endRadius: radius, options: [])
    ctx.restoreGState()
}

func drawCard(
    _ ctx: CGContext,
    center: CGPoint,
    size: CGSize,
    cornerRadius: CGFloat,
    rotation: CGFloat,
    fillColors: [CGColor],
    fillLocations: [CGFloat],
    strokeColor: CGColor,
    detail: Bool
) {
    ctx.saveGState()
    ctx.translateBy(x: center.x, y: center.y)
    ctx.rotate(by: rotation)
    let rect = CGRect(x: -size.width / 2, y: -size.height / 2, width: size.width, height: size.height)

    // Soft shadow under each card.
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: 18), blur: 30, color: color(0x120A45, 0.35))
    fillRounded(ctx, rect: rect, radius: cornerRadius, color: fillColors[0])
    ctx.restoreGState()

    let cardPath = roundedPath(rect, radius: cornerRadius)
    linearGradient(
        ctx,
        path: cardPath,
        colors: fillColors,
        locations: fillLocations,
        start: CGPoint(x: rect.minX, y: rect.minY),
        end: CGPoint(x: rect.maxX, y: rect.maxY)
    )
    strokeRounded(ctx, rect: rect, radius: cornerRadius, color: strokeColor, width: 4)

    if detail {
        let barY = rect.minY + 28
        let dotRadius: CGFloat = 8
        let dotSpacing: CGFloat = 24
        let dotColors = [color(0xFF5F57), color(0xFEBC2E), color(0x28C840)]
        for (index, dotColor) in dotColors.enumerated() {
            let cx = rect.minX + 32 + CGFloat(index) * dotSpacing
            ctx.setFillColor(dotColor)
            ctx.fillEllipse(in: CGRect(x: cx - dotRadius, y: barY - dotRadius, width: dotRadius * 2, height: dotRadius * 2))
        }
    }
    ctx.restoreGState()
}

func drawChevron(_ ctx: CGContext, center: CGPoint, direction: CGFloat) {
    // direction: -1 points left, +1 points right.
    let halfHeight: CGFloat = 12
    let halfWidth: CGFloat = 8
    ctx.saveGState()
    ctx.setStrokeColor(color(0xFFFFFF, 0.96))
    ctx.setLineWidth(8)
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)
    ctx.move(to: CGPoint(x: center.x - direction * halfWidth, y: center.y - halfHeight))
    ctx.addLine(to: CGPoint(x: center.x + direction * halfWidth, y: center.y))
    ctx.addLine(to: CGPoint(x: center.x - direction * halfWidth, y: center.y + halfHeight))
    ctx.strokePath()
    ctx.restoreGState()
}

func drawIcon(ctx: CGContext) {
    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)
    ctx.interpolationQuality = .high

    let baseRect = CGRect(x: 100, y: 100, width: 824, height: 824)
    let basePath = roundedPath(baseRect, radius: 184)

    // Outer soft shadow.
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: 16), blur: 34, color: color(0x0B0A2E, 0.26))
    fillRounded(ctx, rect: baseRect, radius: 184, color: color(0x4F46F5))
    ctx.restoreGState()

    // Main gradient body.
    linearGradient(
        ctx,
        path: basePath,
        colors: [color(0x3C8CFF), color(0x5A4BF5), color(0x8B2FE0)],
        locations: [0, 0.52, 1],
        start: CGPoint(x: 180, y: 150),
        end: CGPoint(x: 850, y: 880)
    )
    radialGlow(ctx, path: basePath, center: CGPoint(x: 270, y: 170), radius: 430, color: color(0xFFFFFF, 0.30))
    radialGlow(ctx, path: basePath, center: CGPoint(x: 815, y: 850), radius: 470, color: color(0xFF5FA8, 0.42))

    // Glassy rim.
    strokeRounded(ctx, rect: baseRect.insetBy(dx: 7, dy: 7), radius: 177, color: color(0xFFFFFF, 0.32), width: 6)
    strokeRounded(ctx, rect: baseRect, radius: 184, color: color(0x1A1052, 0.20), width: 2)

    // Back windows fan out behind the main card.
    drawCard(
        ctx,
        center: CGPoint(x: 352, y: 434),
        size: CGSize(width: 352, height: 272),
        cornerRadius: 42,
        rotation: -10 * .pi / 180,
        fillColors: [color(0xFFFFFF, 0.31), color(0xFFFFFF, 0.14)],
        fillLocations: [0, 1],
        strokeColor: color(0xFFFFFF, 0.38),
        detail: true
    )
    drawCard(
        ctx,
        center: CGPoint(x: 672, y: 430),
        size: CGSize(width: 352, height: 272),
        cornerRadius: 42,
        rotation: 10 * .pi / 180,
        fillColors: [color(0xFFFFFF, 0.34), color(0xFFFFFF, 0.16)],
        fillLocations: [0, 1],
        strokeColor: color(0xFFFFFF, 0.42),
        detail: true
    )

    // Front window card.
    let frontRect = CGRect(x: 287, y: 286, width: 450, height: 352)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: 26), blur: 40, color: color(0x150C55, 0.45))
    fillRounded(ctx, rect: frontRect, radius: 44, color: color(0xF7F8FF))
    ctx.restoreGState()

    let frontPath = roundedPath(frontRect, radius: 44)
    linearGradient(
        ctx,
        path: frontPath,
        colors: [color(0xFFFFFF), color(0xF0F2FF), color(0xE4E8FF)],
        locations: [0, 0.6, 1],
        start: CGPoint(x: frontRect.minX, y: frontRect.minY),
        end: CGPoint(x: frontRect.maxX, y: frontRect.maxY)
    )
    strokeRounded(ctx, rect: frontRect, radius: 44, color: color(0xFFFFFF, 0.92), width: 4)

    // Title bar.
    let dotY = frontRect.minY + 30
    let frontDots = [color(0xFF5F57), color(0xFEBC2E), color(0x28C840)]
    for (index, dotColor) in frontDots.enumerated() {
        let cx = frontRect.minX + 36 + CGFloat(index) * 26
        ctx.setFillColor(dotColor)
        ctx.fillEllipse(in: CGRect(x: cx - 9, y: dotY - 9, width: 18, height: 18))
    }
    ctx.setFillColor(color(0xC9CEEA, 0.85))
    ctx.fill(CGRect(x: frontRect.minX + 1, y: frontRect.minY + 56, width: frontRect.width - 2, height: 2))

    // Window content: a vivid mini preview (sky, sun, layered hills).
    let previewRect = CGRect(x: frontRect.minX + 28, y: frontRect.minY + 76, width: frontRect.width - 56, height: 168)
    let previewPath = roundedPath(previewRect, radius: 20)
    linearGradient(
        ctx,
        path: previewPath,
        colors: [color(0x5AB8FF), color(0x7F8CFF), color(0xB58CFF)],
        locations: [0, 0.55, 1],
        start: CGPoint(x: previewRect.minX, y: previewRect.minY),
        end: CGPoint(x: previewRect.maxX, y: previewRect.maxY)
    )
    ctx.saveGState()
    ctx.addPath(previewPath)
    ctx.clip()
    // Sun.
    ctx.setFillColor(color(0xFFE08A))
    ctx.fillEllipse(in: CGRect(x: previewRect.maxX - 88, y: previewRect.minY + 26, width: 46, height: 46))
    // Back hill.
    ctx.beginPath()
    ctx.move(to: CGPoint(x: previewRect.minX - 10, y: previewRect.maxY + 4))
    ctx.addLine(to: CGPoint(x: previewRect.minX + 72, y: previewRect.maxY - 74))
    ctx.addQuadCurve(to: CGPoint(x: previewRect.minX + 158, y: previewRect.maxY - 48), control: CGPoint(x: previewRect.minX + 118, y: previewRect.maxY - 78))
    ctx.addLine(to: CGPoint(x: previewRect.minX + 262, y: previewRect.maxY - 96))
    ctx.addLine(to: CGPoint(x: previewRect.maxX + 14, y: previewRect.maxY - 20))
    ctx.addLine(to: CGPoint(x: previewRect.maxX + 10, y: previewRect.maxY + 8))
    ctx.closePath()
    ctx.setFillColor(color(0x4F55D8, 0.70))
    ctx.fillPath()
    // Front hill.
    ctx.beginPath()
    ctx.move(to: CGPoint(x: previewRect.minX - 10, y: previewRect.maxY + 4))
    ctx.addLine(to: CGPoint(x: previewRect.minX + 140, y: previewRect.maxY - 54))
    ctx.addQuadCurve(to: CGPoint(x: previewRect.minX + 248, y: previewRect.maxY - 34), control: CGPoint(x: previewRect.minX + 196, y: previewRect.maxY - 70))
    ctx.addLine(to: CGPoint(x: previewRect.maxX + 10, y: previewRect.maxY - 66))
    ctx.addLine(to: CGPoint(x: previewRect.maxX + 10, y: previewRect.maxY + 8))
    ctx.closePath()
    ctx.setFillColor(color(0x34309F, 0.86))
    ctx.fillPath()
    // Tiny window-glare stripe.
    ctx.setFillColor(color(0xFFFFFF, 0.16))
    ctx.saveGState()
    ctx.translateBy(x: previewRect.minX, y: previewRect.minY)
    ctx.rotate(by: -18 * .pi / 180)
    ctx.fill(CGRect(x: 40, y: -40, width: 42, height: 300))
    ctx.restoreGState()
    ctx.restoreGState()
    strokeRounded(ctx, rect: previewRect, radius: 20, color: color(0xFFFFFF, 0.32), width: 2)

    // Placeholder title lines under the preview.
    fillRounded(ctx, rect: CGRect(x: frontRect.minX + 30, y: frontRect.minY + 266, width: 232, height: 16), radius: 8, color: color(0x3E4468, 0.86))
    fillRounded(ctx, rect: CGRect(x: frontRect.minX + 30, y: frontRect.minY + 296, width: 148, height: 12), radius: 6, color: color(0x9AA0C6, 0.72))
    fillRounded(ctx, rect: CGRect(x: frontRect.maxX - 108, y: frontRect.minY + 266, width: 78, height: 42), radius: 15, color: color(0x5C5CF5, 0.90))
    fillRounded(ctx, rect: CGRect(x: frontRect.maxX - 94, y: frontRect.minY + 282, width: 50, height: 10), radius: 5, color: color(0xFFFFFF, 0.88))

    // Gesture pill hinting the three-finger left/right swipe.
    let pillRect = CGRect(x: 344, y: 700, width: 336, height: 74)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: 12), blur: 22, color: color(0x140A50, 0.35))
    fillRounded(ctx, rect: pillRect, radius: 37, color: color(0x1B125C, 0.48))
    ctx.restoreGState()
    strokeRounded(ctx, rect: pillRect, radius: 37, color: color(0xFFFFFF, 0.34), width: 3)
    drawChevron(ctx, center: CGPoint(x: 400, y: 737), direction: -1)
    drawChevron(ctx, center: CGPoint(x: 624, y: 737), direction: 1)
    let dotCenters: [CGFloat] = [476, 512, 548]
    for (index, x) in dotCenters.enumerated() {
        let radius: CGFloat = index == 1 ? 9 : 7
        ctx.setFillColor(index == 1 ? color(0x8FE8FF) : color(0xFFFFFF, 0.88))
        ctx.fillEllipse(in: CGRect(x: x - radius, y: 737 - radius, width: radius * 2, height: radius * 2))
    }
}

func render(pixelSize: Int) -> CGImage? {
    let size = CGFloat(pixelSize)
    guard let ctx = CGContext(
        data: nil,
        width: pixelSize,
        height: pixelSize,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { return nil }
    ctx.translateBy(x: 0, y: size)
    ctx.scaleBy(x: size / 1024.0, y: -size / 1024.0)
    drawIcon(ctx: ctx)
    return ctx.makeImage()
}

func writePNG(_ image: CGImage, to url: URL) throws {
    let rep = NSBitmapImageRep(cgImage: image)
    rep.size = NSSize(width: image.width, height: image.height)
    guard let data = rep.representation(using: .png, properties: [:]) else {
        throw NSError(domain: "generate_icon", code: 1, userInfo: [NSLocalizedDescriptionKey: "PNG encoding failed"])
    }
    try data.write(to: url)
}

let variants: [(String, Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024),
]

for (name, pixels) in variants {
    guard let image = render(pixelSize: pixels) else {
        fatalError("Failed to render \(name)")
    }
    try writePNG(image, to: iconsetURL.appendingPathComponent(name))
    if pixels == 1024 {
        try writePNG(image, to: outputDir.appendingPathComponent("AppIcon-1024.png"))
    }
}

let iconutil = Process()
iconutil.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
iconutil.arguments = ["-c", "icns", iconsetURL.path, "-o", outputDir.appendingPathComponent("AppIcon.icns").path]
try iconutil.run()
iconutil.waitUntilExit()
guard iconutil.terminationStatus == 0 else {
    fatalError("iconutil failed with status \(iconutil.terminationStatus)")
}
print("Generated \(outputDir.appendingPathComponent("AppIcon.icns").path) and AppIcon-1024.png")

#!/usr/bin/env swift
import AppKit
import CoreGraphics
import Foundation

// DayHelm (日舵) GitHub Social Preview Generator (1280 x 640 px, 2:1)
// Renders branding/social-preview.png using DayHelm's icon and synthetic demo screenshots.

let fileManager = FileManager.default
let scriptURL = URL(fileURLWithPath: CommandLine.arguments[0]).standardizedFileURL
let rootDir = scriptURL.deletingLastPathComponent().deletingLastPathComponent()
let brandingDir = rootDir.appendingPathComponent("branding", isDirectory: true)
let screenshotsDir = brandingDir.appendingPathComponent("screenshots", isDirectory: true)
let outputURL = brandingDir.appendingPathComponent("social-preview.png")

let width = 1280
let height = 640

func srgbColor(_ hex: UInt32, alpha: CGFloat = 1.0) -> CGColor {
    let r = CGFloat((hex >> 16) & 0xFF) / 255.0
    let g = CGFloat((hex >> 8) & 0xFF) / 255.0
    let b = CGFloat(hex & 0xFF) / 255.0
    return CGColor(colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!, components: [r, g, b, alpha])!
}

func nsColor(_ hex: UInt32, alpha: CGFloat = 1.0) -> NSColor {
    let r = CGFloat((hex >> 16) & 0xFF) / 255.0
    let g = CGFloat((hex >> 8) & 0xFF) / 255.0
    let b = CGFloat(hex & 0xFF) / 255.0
    return NSColor(srgbRed: r, green: g, blue: b, alpha: alpha)
}

func loadCGImage(at url: URL) -> CGImage? {
    guard let src = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
    return CGImageSourceCreateImageAtIndex(src, 0, nil)
}

func drawRoundedImage(
    ctx: CGContext,
    image: CGImage,
    rect: CGRect,
    cornerRadius: CGFloat,
    shadowBlur: CGFloat = 28,
    shadowOffsetY: CGFloat = -14,
    shadowAlpha: CGFloat = 0.55,
    borderAlpha: CGFloat = 0.16
) {
    let path = CGPath(roundedRect: rect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)

    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: shadowOffsetY),
        blur: shadowBlur,
        color: CGColor(gray: 0, alpha: shadowAlpha)
    )
    ctx.addPath(path)
    ctx.setFillColor(srgbColor(0x0B1120))
    ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(path)
    ctx.clip()
    ctx.interpolationQuality = .high
    ctx.draw(image, in: rect)
    ctx.restoreGState()

    if borderAlpha > 0 {
        ctx.saveGState()
        ctx.addPath(path)
        ctx.setStrokeColor(srgbColor(0xFFFFFF, alpha: borderAlpha))
        ctx.setLineWidth(1.25)
        ctx.strokePath()
        ctx.restoreGState()
    }
}

func drawTrimmedScreenshot(
    ctx: CGContext,
    image: CGImage,
    rect: CGRect,
    cropInsetFraction: CGFloat = 0.04,
    cornerRadius: CGFloat = 12,
    shadowBlur: CGFloat = 32,
    shadowOffsetY: CGFloat = -16,
    shadowAlpha: CGFloat = 0.58,
    borderAlpha: CGFloat = 0.16
) {
    let w = CGFloat(image.width)
    let h = CGFloat(image.height)
    let insetX = w * cropInsetFraction
    let insetY = h * cropInsetFraction
    let cropRect = CGRect(x: insetX, y: insetY, width: w - insetX * 2, height: h - insetY * 2)
    let cropped = image.cropping(to: cropRect) ?? image
    drawRoundedImage(
        ctx: ctx,
        image: cropped,
        rect: rect,
        cornerRadius: cornerRadius,
        shadowBlur: shadowBlur,
        shadowOffsetY: shadowOffsetY,
        shadowAlpha: shadowAlpha,
        borderAlpha: borderAlpha
    )
}

func drawText(
    _ string: String,
    in rect: CGRect,
    font: NSFont,
    color: NSColor,
    lineSpacing: CGFloat = 4
) {
    let para = NSMutableParagraphStyle()
    para.lineSpacing = lineSpacing
    para.lineBreakMode = .byWordWrapping
    let attrs: [NSAttributedString.Key: Any] = [
        .font: font,
        .foregroundColor: color,
        .paragraphStyle: para
    ]
    NSAttributedString(string: string, attributes: attrs).draw(with: rect, options: [.usesLineFragmentOrigin, .usesFontLeading])
}

func drawPill(
    ctx: CGContext,
    origin: CGPoint,
    label: String,
    dotHex: UInt32
) -> CGFloat {
    let font = NSFont.monospacedSystemFont(ofSize: 12.5, weight: .semibold)
    let attrs: [NSAttributedString.Key: Any] = [
        .font: font,
        .foregroundColor: nsColor(0xE2E8F0)
    ]
    let textSize = (label as NSString).size(withAttributes: attrs)
    let pillHeight: CGFloat = 28
    let dotDiameter: CGFloat = 7
    let padLeft: CGFloat = 11
    let padRight: CGFloat = 12
    let gap: CGFloat = 7
    let pillWidth = padLeft + dotDiameter + gap + ceil(textSize.width) + padRight

    let pillRect = CGRect(x: origin.x, y: origin.y, width: pillWidth, height: pillHeight)
    let path = CGPath(roundedRect: pillRect, cornerWidth: pillHeight / 2, cornerHeight: pillHeight / 2, transform: nil)

    ctx.saveGState()
    ctx.addPath(path)
    ctx.setFillColor(srgbColor(0x1E293B, alpha: 0.78))
    ctx.fillPath()
    ctx.addPath(path)
    ctx.setStrokeColor(srgbColor(0xFFFFFF, alpha: 0.12))
    ctx.setLineWidth(1)
    ctx.strokePath()

    let dotRect = CGRect(
        x: origin.x + padLeft,
        y: origin.y + (pillHeight - dotDiameter) / 2,
        width: dotDiameter,
        height: dotDiameter
    )
    ctx.setFillColor(srgbColor(dotHex))
    ctx.addEllipse(in: dotRect)
    ctx.fillPath()
    ctx.restoreGState()

    let textY = origin.y + (pillHeight - ceil(textSize.height)) / 2 - 0.5
    (label as NSString).draw(at: NSPoint(x: origin.x + padLeft + dotDiameter + gap, y: textY), withAttributes: attrs)

    return pillWidth
}

let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: width,
    pixelsHigh: height,
    bitsPerSample: 8,
    samplesPerPixel: 4,
    hasAlpha: true,
    isPlanar: false,
    colorSpaceName: .deviceRGB,
    bytesPerRow: 0,
    bitsPerPixel: 0
)!
rep.size = NSSize(width: width, height: height)

NSGraphicsContext.saveGraphicsState()
let nsCtx = NSGraphicsContext(bitmapImageRep: rep)!
NSGraphicsContext.current = nsCtx
let ctx = nsCtx.cgContext
ctx.setAllowsAntialiasing(true)
ctx.setShouldAntialias(true)

let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!

// 1. Background Deep Navy-Slate Gradient
let bgGradient = CGGradient(
    colorsSpace: colorSpace,
    colors: [srgbColor(0x070C18), srgbColor(0x0F172A), srgbColor(0x162238)] as CFArray,
    locations: [0.0, 0.52, 1.0]
)!
ctx.drawLinearGradient(
    bgGradient,
    start: CGPoint(x: 0, y: CGFloat(height)),
    end: CGPoint(x: CGFloat(width), y: 0),
    options: []
)

// 2. Ambient Telemetry Radial Glows
let blueGlow = CGGradient(
    colorsSpace: colorSpace,
    colors: [srgbColor(0x3B82F6, alpha: 0.25), srgbColor(0x3B82F6, alpha: 0.0)] as CFArray,
    locations: [0.0, 1.0]
)!
ctx.drawRadialGradient(
    blueGlow,
    startCenter: CGPoint(x: 920, y: 340),
    startRadius: 0,
    endCenter: CGPoint(x: 920, y: 340),
    endRadius: 460,
    options: []
)

let emeraldGlow = CGGradient(
    colorsSpace: colorSpace,
    colors: [srgbColor(0x10B981, alpha: 0.14), srgbColor(0x10B981, alpha: 0.0)] as CFArray,
    locations: [0.0, 1.0]
)!
ctx.drawRadialGradient(
    emeraldGlow,
    startCenter: CGPoint(x: 240, y: 120),
    startRadius: 0,
    endCenter: CGPoint(x: 240, y: 120),
    endRadius: 340,
    options: []
)

// 3. Precision Dot Matrix Grid
ctx.saveGState()
ctx.setFillColor(srgbColor(0x94A3B8, alpha: 0.10))
let gridStep: CGFloat = 28
var gx: CGFloat = 20
while gx < CGFloat(width) {
    var gy: CGFloat = 20
    while gy < CGFloat(height) {
        ctx.fillEllipse(in: CGRect(x: gx, y: gy, width: 1.5, height: 1.5))
        gy += gridStep
    }
    gx += gridStep
}
ctx.restoreGState()

// 4. Top Spectrum Ribbon Accent Bar (3px)
let topBarRect = CGRect(x: 0, y: CGFloat(height) - 4, width: CGFloat(width), height: 4)
let spectrumGradient = CGGradient(
    colorsSpace: colorSpace,
    colors: [srgbColor(0x3B82F6), srgbColor(0x10B981), srgbColor(0xF59E0B), srgbColor(0x8B5CF6)] as CFArray,
    locations: [0.0, 0.42, 0.76, 1.0]
)!
ctx.saveGState()
ctx.clip(to: topBarRect)
ctx.drawLinearGradient(
    spectrumGradient,
    start: CGPoint(x: 0, y: 0),
    end: CGPoint(x: CGFloat(width), y: 0),
    options: []
)
ctx.restoreGState()

// 5. Right Column: Layered UI Showcase (Cocoa coords: y=0 at bottom)
if let dailyStatsImg = loadCGImage(at: screenshotsDir.appendingPathComponent("daily-stats.png")) {
    let statsAspect = CGFloat(dailyStatsImg.height) / CGFloat(dailyStatsImg.width)
    let statsW: CGFloat = 560
    let statsH = statsW * statsAspect
    drawRoundedImage(
        ctx: ctx,
        image: dailyStatsImg,
        rect: CGRect(x: 690, y: 108, width: statsW, height: statsH),
        cornerRadius: 12,
        shadowBlur: 36,
        shadowOffsetY: -18,
        shadowAlpha: 0.62,
        borderAlpha: 0.18
    )
}

if let popoverImg = loadCGImage(at: screenshotsDir.appendingPathComponent("menubar-popover.png")) {
    // menubar-popover.png has 18pt padding around 330pt card (366pt total)
    let popW: CGFloat = 272
    let cropRatio: CGFloat = 18.0 / 366.0
    let innerW = CGFloat(popoverImg.width) * (1.0 - cropRatio * 2)
    let innerH = CGFloat(popoverImg.height) * (1.0 - cropRatio * 2)
    let popH = popW * (innerH / innerW)
    drawTrimmedScreenshot(
        ctx: ctx,
        image: popoverImg,
        rect: CGRect(x: 604, y: 54, width: popW, height: popH),
        cropInsetFraction: cropRatio,
        cornerRadius: 14,
        shadowBlur: 36,
        shadowOffsetY: -16,
        shadowAlpha: 0.68,
        borderAlpha: 0.22
    )
}

if let hudImg = loadCGImage(at: screenshotsDir.appendingPathComponent("hud-toast.png")) {
    // hud-toast.png has 20pt padding around 350pt card (390pt total)
    let hudW: CGFloat = 292
    let cropFracX: CGFloat = 20.0 / 390.0
    let imgW = CGFloat(hudImg.width)
    let imgH = CGFloat(hudImg.height)
    let cropPx = 40.0 // 20pt @ 2x
    let cropRect = CGRect(x: cropPx, y: cropPx, width: imgW - cropPx * 2, height: imgH - cropPx * 2)
    let cropped = hudImg.cropping(to: cropRect) ?? hudImg
    let hudH = hudW * (CGFloat(cropped.height) / CGFloat(cropped.width))
    _ = cropFracX
    drawRoundedImage(
        ctx: ctx,
        image: cropped,
        rect: CGRect(x: 942, y: 46, width: hudW, height: hudH),
        cornerRadius: 12,
        shadowBlur: 30,
        shadowOffsetY: -14,
        shadowAlpha: 0.65,
        borderAlpha: 0.22
    )
}

// 6. Left Column: Brand Icon, Title, Tagline, Telemetry Pills
let leftX: CGFloat = 64

if let iconImg = loadCGImage(at: brandingDir.appendingPathComponent("dayhelm-icon-1024.png")) {
    let iconRect = CGRect(x: leftX, y: 492, width: 78, height: 78)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -8), blur: 20, color: srgbColor(0x3B82F6, alpha: 0.35))
    ctx.draw(iconImg, in: iconRect)
    ctx.restoreGState()
}

let titleAttr = NSMutableAttributedString(
    string: "DayHelm",
    attributes: [
        .font: NSFont.systemFont(ofSize: 48, weight: .bold),
        .foregroundColor: nsColor(0xF8FAFC)
    ]
)
titleAttr.append(NSAttributedString(
    string: "  日舵",
    attributes: [
        .font: NSFont.systemFont(ofSize: 28, weight: .semibold),
        .foregroundColor: nsColor(0x94A3B8)
    ]
))
titleAttr.draw(with: CGRect(x: leftX + 94, y: 502, width: 380, height: 60), options: [.usesLineFragmentOrigin, .usesFontLeading])

drawText(
    "Steer Today in Real Time.",
    in: CGRect(x: leftX, y: 406, width: 500, height: 44),
    font: NSFont.systemFont(ofSize: 31, weight: .bold),
    color: nsColor(0xF8FAFC)
)

drawText(
    "Bidirectional daily time quotas, on-device Vision OCR activity memory, and zero-focus-stealing drift calibration for macOS.",
    in: CGRect(x: leftX, y: 318, width: 495, height: 80),
    font: NSFont.systemFont(ofSize: 16.5, weight: .regular),
    color: nsColor(0xCBD5E1),
    lineSpacing: 5
)

drawText(
    "面向 macOS 的当日时间配额掌舵 · 设备端活动记忆 · 温和偏航校准",
    in: CGRect(x: leftX, y: 274, width: 495, height: 28),
    font: NSFont.systemFont(ofSize: 14.5, weight: .medium),
    color: nsColor(0x94A3B8)
)

// Telemetry Feature Pills (2 rows)
var px = leftX
px += drawPill(ctx: ctx, origin: CGPoint(x: px, y: 196), label: "macOS 14+", dotHex: 0x3B82F6) + 10
px += drawPill(ctx: ctx, origin: CGPoint(x: px, y: 196), label: "100% On-Device", dotHex: 0x10B981) + 10
_ = drawPill(ctx: ctx, origin: CGPoint(x: px, y: 196), label: "~24 MB RAM", dotHex: 0x8B5CF6)

px = leftX
px += drawPill(ctx: ctx, origin: CGPoint(x: px, y: 156), label: "Vision OCR + FTS5", dotHex: 0x06B6D4) + 10
px += drawPill(ctx: ctx, origin: CGPoint(x: px, y: 156), label: "Agent CLI & HTTP", dotHex: 0xF59E0B) + 10
_ = drawPill(ctx: ctx, origin: CGPoint(x: px, y: 156), label: "MIT License", dotHex: 0xEC4899)

// Bottom Repo Footer
drawText(
    "github.com/lban2049/day-helm",
    in: CGRect(x: leftX, y: 56, width: 420, height: 24),
    font: NSFont.monospacedSystemFont(ofSize: 14, weight: .medium),
    color: nsColor(0x64748B)
)

NSGraphicsContext.restoreGraphicsState()

guard let pngData = rep.representation(using: .png, properties: [:]) else {
    fputs("Failed to encode social-preview.png\n", stderr)
    exit(1)
}
try pngData.write(to: outputURL, options: .atomic)
print("[DayHelm] Generated GitHub Social Preview: \(outputURL.path) (\(pngData.count / 1024) KB)")

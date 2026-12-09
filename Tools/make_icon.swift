import AppKit
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

// 从 Tools/AppIconSource.png 生成 macOS（带连续圆角 squircle 与阴影）和 iOS（全幅不透明 1024x1024）全套 AppIcon

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let sourceURL = CommandLine.arguments.count > 1
    ? URL(fileURLWithPath: CommandLine.arguments[1])
    : root.appendingPathComponent("Tools/AppIconSource.png")
let outDir = CommandLine.arguments.count > 2
    ? URL(fileURLWithPath: CommandLine.arguments[2])
    : root.appendingPathComponent("Resources/Assets.xcassets/AppIcon.appiconset")

guard let srcNSImage = NSImage(contentsOf: sourceURL),
      let srcCG = srcNSImage.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
    fputs("Failed to load source icon at \(sourceURL.path)\n", stderr)
    exit(1)
}

func makeMacMaster1024(from cgImage: CGImage) -> CGImage {
    let S: CGFloat = 1024
    let cs = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
    let ctx = CGContext(
        data: nil, width: 1024, height: 1024, bitsPerComponent: 8, bytesPerRow: 0,
        space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    ctx.interpolationQuality = .high

    let inset: CGFloat = 100
    let rect = CGRect(x: inset, y: inset, width: S - 2 * inset, height: S - 2 * inset)
    let squircle = RoundedRectangle(cornerRadius: 185.4, style: .continuous).path(in: rect).cgPath

    // Apple macOS 标准底部阴影
    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -12),
        blur: 26,
        color: CGColor(red: 0, green: 0, blue: 0, alpha: 0.34)
    )
    ctx.addPath(squircle)
    ctx.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
    ctx.fillPath()
    ctx.restoreGState()

    // 裁切至连续圆角区域并绘制主图标
    ctx.saveGState()
    ctx.addPath(squircle)
    ctx.clip()
    ctx.draw(cgImage, in: rect)

    // 极轻的玻璃边缘高光
    ctx.addPath(squircle)
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.16))
    ctx.setLineWidth(3)
    ctx.strokePath()
    ctx.restoreGState()

    return ctx.makeImage()!
}

func resize(_ image: CGImage, to size: Int, opaque: Bool) -> CGImage {
    let cs = image.colorSpace ?? CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
    let alpha = opaque ? CGImageAlphaInfo.noneSkipLast.rawValue : CGImageAlphaInfo.premultipliedLast.rawValue
    let ctx = CGContext(
        data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
        space: cs, bitmapInfo: alpha
    )!
    ctx.interpolationQuality = .high
    ctx.draw(image, in: CGRect(x: 0, y: 0, width: size, height: size))
    return ctx.makeImage()!
}

/// 渐进降采样到目标尺寸，避免 1024 直接缩到 16/32 出现锯齿
func progressiveDownsample(_ image: CGImage, to target: Int) -> CGImage {
    var cur = image
    while cur.width / 2 >= target && cur.width > target {
        let next = max(target, cur.width / 2)
        if next == cur.width { break }
        cur = resize(cur, to: next, opaque: false)
    }
    if cur.width != target {
        cur = resize(cur, to: target, opaque: false)
    }
    return cur
}

func writePNG(_ image: CGImage, to url: URL) {
    guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
        fputs("Failed to create PNG destination: \(url.path)\n", stderr)
        exit(1)
    }
    CGImageDestinationAddImage(dest, image, nil)
    if !CGImageDestinationFinalize(dest) {
        fputs("Failed to write PNG: \(url.path)\n", stderr)
        exit(1)
    }
}

try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

let macMaster = makeMacMaster1024(from: srcCG)
let macSizes: [(String, Int)] = [
    ("icon_16x16@1x.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32@1x.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128@1x.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256@1x.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512@1x.png", 512),
    ("icon_512x512@2x.png", 1024),
]

for (name, px) in macSizes {
    let img = px == 1024 ? macMaster : progressiveDownsample(macMaster, to: px)
    writePNG(img, to: outDir.appendingPathComponent(name))
}

// iOS 需要全幅不透明 RGB 1024x1024（无 Alpha 通道）
let iosIcon = resize(srcCG, to: 1024, opaque: true)
writePNG(iosIcon, to: outDir.appendingPathComponent("icon_ios_1024.png"))

print("Generated macOS & iOS icons into \(outDir.path)")

#!/usr/bin/env swift
import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

// MARK: - Kotonoha 角色立绘与五官贴片自动裁切工具
// 用法：swift Tools/build_sprites.swift
// 从 pic/character/<id>/ 读取透明底原图，输出到 Sprites/<id>/：
// - neutral.png（512×512 基准底图）
// - 其余表情 / 眨眼 / 嘴形自动过滤发丝与衣领的 1px 线稿微抖，只裁出真正变化的五官局部贴片（带边缘羽化）
// - manifest.json（记录每张贴片的归一化坐标 0...1，供 SwiftUI 零偏移叠加）

let canvasSize = 512
let patchPadding = 12           // 贴片四周保留的肤色过渡边距
let featherWidth: Double = 8.0  // 贴片边缘透明羽化宽度（消除拼接缝）

struct PatchRect: Codable {
    let x: Double
    let y: Double
    let w: Double
    let h: Double
}

struct SpriteManifest: Codable {
    let id: String
    let canvas: Int
    let base: String
    let patches: [String: PatchRect]
}

struct RGBAImage {
    let width: Int
    let height: Int
    var pixels: [UInt8] // RGBA unpremultiplied, 4 bytes per pixel
}

func loadAndResize(_ url: URL, size: Int) -> RGBAImage? {
    guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
          let cg = CGImageSourceCreateImageAtIndex(src, 0, nil) else {
        return nil
    }
    var buf = [UInt8](repeating: 0, count: size * size * 4)
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let bitmapInfo = CGBitmapInfo.byteOrder32Big.rawValue | CGImageAlphaInfo.premultipliedLast.rawValue
    guard let ctx = CGContext(
        data: &buf,
        width: size,
        height: size,
        bitsPerComponent: 8,
        bytesPerRow: size * 4,
        space: colorSpace,
        bitmapInfo: bitmapInfo
    ) else { return nil }

    ctx.interpolationQuality = .high
    ctx.clear(CGRect(x: 0, y: 0, width: size, height: size))
    ctx.draw(cg, in: CGRect(x: 0, y: 0, width: size, height: size))

    for i in stride(from: 0, to: buf.count, by: 4) {
        let a = Int(buf[i + 3])
        if a > 0 && a < 255 {
            buf[i]     = UInt8(min(255, Int(buf[i]) * 255 / a))
            buf[i + 1] = UInt8(min(255, Int(buf[i + 1]) * 255 / a))
            buf[i + 2] = UInt8(min(255, Int(buf[i + 2]) * 255 / a))
        }
    }
    return RGBAImage(width: size, height: size, pixels: buf)
}

func savePNG(_ img: RGBAImage, to url: URL) throws {
    var premul = img.pixels
    for i in stride(from: 0, to: premul.count, by: 4) {
        let a = Int(premul[i + 3])
        if a == 0 {
            premul[i] = 0; premul[i + 1] = 0; premul[i + 2] = 0
        } else if a < 255 {
            premul[i]     = UInt8(Int(premul[i]) * a / 255)
            premul[i + 1] = UInt8(Int(premul[i + 1]) * a / 255)
            premul[i + 2] = UInt8(Int(premul[i + 2]) * a / 255)
        }
    }
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let bitmapInfo = CGBitmapInfo.byteOrder32Big.rawValue | CGImageAlphaInfo.premultipliedLast.rawValue
    guard let provider = CGDataProvider(data: Data(premul) as CFData),
          let cg = CGImage(
            width: img.width,
            height: img.height,
            bitsPerComponent: 8,
            bitsPerPixel: 32,
            bytesPerRow: img.width * 4,
            space: colorSpace,
            bitmapInfo: CGBitmapInfo(rawValue: bitmapInfo),
            provider: provider,
            decode: nil,
            shouldInterpolate: false,
            intent: .defaultIntent
          ),
          let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
        throw NSError(domain: "build_sprites", code: 1, userInfo: [NSLocalizedDescriptionKey: "Failed to create PNG at \(url.path)"])
    }
    CGImageDestinationAddImage(dest, cg, nil)
    if !CGImageDestinationFinalize(dest) {
        throw NSError(domain: "build_sprites", code: 2, userInfo: [NSLocalizedDescriptionKey: "Failed to finalize PNG at \(url.path)"])
    }
}

func smoothstep(_ t: Double) -> Double {
    let x = max(0.0, min(1.0, t))
    return x * x * (3.0 - 2.0 * x)
}

/// 在 8×8 块网格上统计真正发生显著变化的区域，过滤掉 AI 重绘带来的 1px 边缘微抖。
func extractPatch(base: RGBAImage, target: RGBAImage, stem: String) -> (RGBAImage, PatchRect) {
    let w = base.width, h = base.height
    let cell = 8
    let gw = w / cell, gh = h / cell

    // 1. 计算每个 8×8 网格的平均 RGB 差值（对 1px 细线抖动不敏感，对眼睛/嘴巴变化非常敏感）
    var gridDiff = [Double](repeating: 0, count: gw * gh)
    for gy in 0..<gh {
        for gx in 0..<gw {
            var r1 = 0.0, g1 = 0.0, b1 = 0.0
            var r2 = 0.0, g2 = 0.0, b2 = 0.0
            var alphaSum = 0.0
            for dy in 0..<cell {
                for dx in 0..<cell {
                    let sx = gx * cell + dx
                    let sy = gy * cell + dy
                    let idx = (sy * w + sx) * 4
                    let a1 = Double(base.pixels[idx + 3]) / 255.0
                    let a2 = Double(target.pixels[idx + 3]) / 255.0
                    alphaSum += max(a1, a2)
                    r1 += Double(base.pixels[idx]) * a1
                    g1 += Double(base.pixels[idx + 1]) * a1
                    b1 += Double(base.pixels[idx + 2]) * a1
                    r2 += Double(target.pixels[idx]) * a2
                    g2 += Double(target.pixels[idx + 1]) * a2
                    b2 += Double(target.pixels[idx + 2]) * a2
                }
            }
            let n = Double(cell * cell)
            if alphaSum < n * 0.2 { continue } // 忽略透明背景边缘
            let d = (abs(r1 - r2) + abs(g1 - g2) + abs(b1 - b2)) / n
            gridDiff[gy * gw + gx] = d
        }
    }

    // 2. 根据变化能量自适应阈值：取峰值能量的一定比例，同时设下限过滤微弱色偏
    let maxDiff = gridDiff.max() ?? 0
    let isEyeOrMouth = stem.hasPrefix("eye_") || stem.hasPrefix("mouth_")
    let blockThresh = max(isEyeOrMouth ? 16.0 : 12.0, maxDiff * (isEyeOrMouth ? 0.14 : 0.09))

    // 3. 限制搜索范围在合理面部区域（仅对 eye_/mouth_ 做柔和排除衣领下半身；表情允许含汗滴/腮红）
    let minGY = 0
    let maxGY = isEyeOrMouth ? Int(Double(gh) * 0.65) : Int(Double(gh) * 0.72)

    var active = [Bool](repeating: false, count: gw * gh)
    for gy in minGY..<maxGY {
        for gx in 0..<gw {
            if gridDiff[gy * gw + gx] >= blockThresh {
                active[gy * gw + gx] = true
            }
        }
    }

    // 4. 在激活网格中找边界框（对 mouth_ 只保留能量最大的连通块，避免眉毛微动混入）
    var minX = w, minY = h, maxX = -1, maxY = -1
    if stem.hasPrefix("mouth_") {
        var visited = [Bool](repeating: false, count: gw * gh)
        var bestScore = -1.0
        var bestCells: [(Int, Int)] = []
        for gy in minGY..<maxGY {
            for gx in 0..<gw {
                let start = gy * gw + gx
                guard active[start], !visited[start] else { continue }
                var queue = [(gx, gy)]
                visited[start] = true
                var comp: [(Int, Int)] = []
                var score = 0.0
                while !queue.isEmpty {
                    let (cx, cy) = queue.removeFirst()
                    comp.append((cx, cy))
                    score += gridDiff[cy * gw + cx]
                    for dy in -2...2 {
                        for dx in -2...2 {
                            let nx = cx + dx, ny = cy + dy
                            guard nx >= 0, nx < gw, ny >= minGY, ny < maxGY else { continue }
                            let ni = ny * gw + nx
                            if active[ni] && !visited[ni] {
                                visited[ni] = true
                                queue.append((nx, ny))
                            }
                        }
                    }
                }
                if score > bestScore {
                    bestScore = score
                    bestCells = comp
                }
            }
        }
        for (gx, gy) in bestCells {
            minX = min(minX, gx * cell)
            minY = min(minY, gy * cell)
            maxX = max(maxX, (gx + 1) * cell - 1)
            maxY = max(maxY, (gy + 1) * cell - 1)
        }
    } else {
        for gy in minGY..<maxGY {
            for gx in 0..<gw {
                if active[gy * gw + gx] {
                    minX = min(minX, gx * cell)
                    minY = min(minY, gy * cell)
                    maxX = max(maxX, (gx + 1) * cell - 1)
                    maxY = max(maxY, (gy + 1) * cell - 1)
                }
            }
        }
    }

    if maxX < minX || maxY < minY {
        return (target, PatchRect(x: 0, y: 0, w: 1, h: 1))
    }

    let x0 = max(0, minX - patchPadding)
    let y0 = max(0, minY - patchPadding)
    let x1 = min(w - 1, maxX + patchPadding)
    let y1 = min(h - 1, maxY + patchPadding)
    let pw = x1 - x0 + 1
    let ph = y1 - y0 + 1

    var out = [UInt8](repeating: 0, count: pw * ph * 4)
    for py in 0..<ph {
        let sy = y0 + py
        for px in 0..<pw {
            let sx = x0 + px
            let sIdx = (sy * w + sx) * 4
            let dIdx = (py * pw + px) * 4

            var edgeFactor = 1.0
            if x0 > 0 { edgeFactor = min(edgeFactor, smoothstep(Double(px) / featherWidth)) }
            if x1 < w - 1 { edgeFactor = min(edgeFactor, smoothstep(Double(pw - 1 - px) / featherWidth)) }
            if y0 > 0 { edgeFactor = min(edgeFactor, smoothstep(Double(py) / featherWidth)) }
            if y1 < h - 1 { edgeFactor = min(edgeFactor, smoothstep(Double(ph - 1 - py) / featherWidth)) }

            out[dIdx]     = target.pixels[sIdx]
            out[dIdx + 1] = target.pixels[sIdx + 1]
            out[dIdx + 2] = target.pixels[sIdx + 2]
            out[dIdx + 3] = UInt8(min(255, max(0, Int((Double(target.pixels[sIdx + 3]) * edgeFactor).rounded()))))
        }
    }

    let rect = PatchRect(
        x: Double(x0) / Double(w),
        y: Double(y0) / Double(h),
        w: Double(pw) / Double(w),
        h: Double(ph) / Double(h)
    )
    return (RGBAImage(width: pw, height: ph, pixels: out), rect)
}

let fm = FileManager.default
let root = URL(fileURLWithPath: fm.currentDirectoryPath)
let srcRoot = root.appendingPathComponent("pic/character")
let dstRoot = root.appendingPathComponent("Sprites")

guard let entries = try? fm.contentsOfDirectory(at: srcRoot, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles]) else {
    fputs("找不到目录: \(srcRoot.path)\n", stderr)
    exit(1)
}

for dir in entries.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
    guard (try? dir.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true else { continue }
    let charID = dir.lastPathComponent
    let neutralURL = dir.appendingPathComponent("neutral.png")
    guard let base = loadAndResize(neutralURL, size: canvasSize) else {
        print("跳过 \(charID)：缺少 neutral.png")
        continue
    }

    let outDir = dstRoot.appendingPathComponent(charID)
    try? fm.createDirectory(at: outDir, withIntermediateDirectories: true)

    let baseOut = outDir.appendingPathComponent("neutral.png")
    try savePNG(base, to: baseOut)
    let baseBytes = (try? fm.attributesOfItem(atPath: baseOut.path)[.size] as? Int) ?? 0
    print(String(format: "[%@] neutral.png -> %d×%d (%.1f KB)", charID, canvasSize, canvasSize, Double(baseBytes) / 1024.0))

    var patches: [String: PatchRect] = [:]
    var totalPatchBytes = 0

    let files = (try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])) ?? []
    for file in files.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
        guard file.pathExtension.lowercased() == "png" else { continue }
        let stem = file.deletingPathExtension().lastPathComponent
        if stem == "neutral" { continue }
        guard let target = loadAndResize(file, size: canvasSize) else { continue }

        let (patchImg, rect) = extractPatch(base: base, target: target, stem: stem)
        let patchURL = outDir.appendingPathComponent("\(stem).png")
        try savePNG(patchImg, to: patchURL)
        let bytes = (try? fm.attributesOfItem(atPath: patchURL.path)[.size] as? Int) ?? 0
        totalPatchBytes += bytes
        patches[stem] = rect
        print(String(format: "  + %-12s -> %3d×%-3d (%5.1f KB)  rect=(%.3f, %.3f, %.3f, %.3f)",
                     (stem as NSString).utf8String!, patchImg.width, patchImg.height, Double(bytes) / 1024.0,
                     rect.x, rect.y, rect.w, rect.h))
    }

    let manifest = SpriteManifest(id: charID, canvas: canvasSize, base: "neutral.png", patches: patches)
    let enc = JSONEncoder()
    enc.outputFormatting = [.prettyPrinted, .sortedKeys]
    let json = try enc.encode(manifest)
    try json.write(to: outDir.appendingPathComponent("manifest.json"))

    let totalKB = Double(totalPatchBytes + baseBytes) / 1024.0
    print(String(format: "[%@] 完成！共 %d 张贴片 + 1 张底图，总计 %.1f KB\n", charID, patches.count, totalKB))
}

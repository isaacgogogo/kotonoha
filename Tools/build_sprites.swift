#!/usr/bin/env swift
import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

// MARK: - Kotonoha 角色立绘与五官贴片自动裁切工具
// 用法：swift Tools/build_sprites.swift
// 从 pic/character/<id>/ 读取透明底原图，输出到 Sprites/<id>/：
// - neutral.png（512×512 基准底图）
// - pose_*.png（512×512 动作姿势底图，如 pose_point / pose_wave，可叠加眨眼与嘴形）
// - 其余表情 / 眨眼 / 嘴形自动裁成带边缘羽化的局部贴片 PNG
//   * 嘴部贴片统一覆盖所有张嘴宽度与上唇高度（避免在开心/挥手大笑上叠小嘴时露出“胡子”残影）
//   * 嘴部贴片顶部鼻尖区域直接继承 neutral.png 像素（确保说话/不说话时鼻子阴影完全一致、零闪烁）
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
    let poses: [String]?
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

/// 在 8×8 块网格上找显著变化区域的像素边界框
func diffBBox(base: RGBAImage, target: RGBAImage, stem: String) -> (minX: Int, minY: Int, maxX: Int, maxY: Int)? {
    let w = base.width, h = base.height
    let cell = 8
    let gw = w / cell, gh = h / cell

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
            if alphaSum < n * 0.2 { continue }
            let d = (abs(r1 - r2) + abs(g1 - g2) + abs(b1 - b2)) / n
            gridDiff[gy * gw + gx] = d
        }
    }

    let maxDiff = gridDiff.max() ?? 0
    let isEyeOrMouth = stem.hasPrefix("eye_") || stem.hasPrefix("mouth_")
    let blockThresh = max(isEyeOrMouth ? 16.0 : 8.0, maxDiff * (isEyeOrMouth ? 0.14 : 0.06))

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

    if maxX < minX || maxY < minY { return nil }
    return (minX, minY, maxX, maxY)
}

func cropWithFeather(
    base: RGBAImage,
    target: RGBAImage,
    x0: Int, y0: Int, x1: Int, y1: Int,
    preserveBaseAboveY: Int? = nil,
    noseShadowBox: (minX: Int, minY: Int, maxX: Int, maxY: Int)? = nil,
    ellipticalMask: Bool = false
) -> (RGBAImage, PatchRect) {
    let w = base.width, h = base.height
    let pw = x1 - x0 + 1
    let ph = y1 - y0 + 1
    var out = [UInt8](repeating: 0, count: pw * ph * 4)
    let halfW = max(1.0, Double(pw - 1) * 0.5)
    let halfH = max(1.0, Double(ph - 1) * 0.5)

    for py in 0..<ph {
        let sy = y0 + py
        for px in 0..<pw {
            let sx = x0 + px
            let sIdx = (sy * w + sx) * 4
            let dIdx = (py * pw + px) * 4

            var edgeFactor = 1.0
            if ellipticalMask {
                // 椭圆形柔和遮罩：让嘴部贴片的四角完全透明，避免说话时切掉 happy/excited 的脸颊腮红
                let nx = (Double(px) - halfW) / halfW
                let ny = (Double(py) - halfH) / halfH
                let dist = sqrt(nx * nx + ny * ny)
                edgeFactor = 1.0 - smoothstep((dist - 0.72) / 0.28)
            } else {
                if x0 > 0 { edgeFactor = min(edgeFactor, smoothstep(Double(px) / featherWidth)) }
                if x1 < w - 1 { edgeFactor = min(edgeFactor, smoothstep(Double(pw - 1 - px) / featherWidth)) }
                if y0 > 0 { edgeFactor = min(edgeFactor, smoothstep(Double(py) / featherWidth)) }
                if y1 < h - 1 { edgeFactor = min(edgeFactor, smoothstep(Double(ph - 1 - py) / featherWidth)) }
            }

            // 若指定了鼻尖保护线：该线上方完全保留 neutral 底图（保证鼻影零闪烁且盖住下方大笑上唇），
            // 过渡带 6px 内平滑混合到 target 的嘴部
            let mixT: Double
            if let cutY = preserveBaseAboveY {
                mixT = smoothstep(Double(sy - cutY) / 6.0)
            } else {
                mixT = 1.0
            }

            var r = Double(base.pixels[sIdx]) * (1.0 - mixT) + Double(target.pixels[sIdx]) * mixT
            var g = Double(base.pixels[sIdx + 1]) * (1.0 - mixT) + Double(target.pixels[sIdx + 1]) * mixT
            var b = Double(base.pixels[sIdx + 2]) * (1.0 - mixT) + Double(target.pixels[sIdx + 2]) * mixT
            let a = Double(base.pixels[sIdx + 3]) * (1.0 - mixT) + Double(target.pixels[sIdx + 3]) * mixT

            // 表情贴片鼻影统一：在鼻尖盒内平滑替换为 neutral.png 的鼻子与鼻影，
            // 彻底消除“鼻影一会有一会没有”且避免 1px 鼻线错位重影
            if let nb = noseShadowBox,
               sx >= nb.minX, sx <= nb.maxX, sy >= nb.minY, sy <= nb.maxY {
                let fx = min(smoothstep(Double(sx - nb.minX) / 6.0), smoothstep(Double(nb.maxX - sx) / 6.0))
                let fy = min(smoothstep(Double(sy - nb.minY) / 6.0), smoothstep(Double(nb.maxY - sy) / 4.0))
                let wNose = fx * fy
                let br = Double(base.pixels[sIdx])
                let bg = Double(base.pixels[sIdx + 1])
                let bb = Double(base.pixels[sIdx + 2])
                r = r * (1.0 - wNose) + br * wNose
                g = g * (1.0 - wNose) + bg * wNose
                b = b * (1.0 - wNose) + bb * wNose
            }

            out[dIdx]     = UInt8(min(255, max(0, Int(r.rounded()))))
            out[dIdx + 1] = UInt8(min(255, max(0, Int(g.rounded()))))
            out[dIdx + 2] = UInt8(min(255, max(0, Int(b.rounded()))))
            out[dIdx + 3] = UInt8(min(255, max(0, Int((a * edgeFactor).rounded()))))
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

    let files = (try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])) ?? []
    var loaded: [(stem: String, img: RGBAImage)] = []
    for file in files.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
        guard file.pathExtension.lowercased() == "png" else { continue }
        let stem = file.deletingPathExtension().lastPathComponent
        if stem == "neutral" { continue }
        if let target = loadAndResize(file, size: canvasSize) {
            loaded.append((stem, target))
        }
    }

    // 先算所有 mouth_* 与 eye_* 的统一并集区域，用来确定大笑嘴角覆盖范围与鼻尖阴影保护盒
    var mouthUnion: (minX: Int, minY: Int, maxX: Int, maxY: Int)? = nil
    var eyeUnion: (minX: Int, minY: Int, maxX: Int, maxY: Int)? = nil
    for item in loaded {
        if item.stem.hasPrefix("mouth_"), let bb = diffBBox(base: base, target: item.img, stem: item.stem) {
            if let cur = mouthUnion {
                mouthUnion = (min(cur.minX, bb.minX), min(cur.minY, bb.minY), max(cur.maxX, bb.maxX), max(cur.maxY, bb.maxY))
            } else {
                mouthUnion = bb
            }
        } else if item.stem.hasPrefix("eye_"), let bb = diffBBox(base: base, target: item.img, stem: item.stem) {
            if let cur = eyeUnion {
                eyeUnion = (min(cur.minX, bb.minX), min(cur.minY, bb.minY), max(cur.maxX, bb.maxX), max(cur.maxY, bb.maxY))
            } else {
                eyeUnion = bb
            }
        }
    }
    // 鼻尖阴影盒：仅用于 kotone 早期缺鼻影的 happy 原图；其余角色原图自带完整鼻影，无需覆盖（避免压到小脸角色的上唇）
    let noseShadowBox: (minX: Int, minY: Int, maxX: Int, maxY: Int)? = {
        guard charID == "kotone", let mu = mouthUnion else { return nil }
        let cx = eyeUnion.map { ($0.minX + $0.maxX) / 2 } ?? ((mu.minX + mu.maxX) / 2)
        return (max(0, cx - 24), max(0, mu.minY - 34), min(canvasSize - 1, cx + 20), min(canvasSize - 1, mu.minY + 14))
    }()

    var patches: [String: PatchRect] = [:]
    var poses: [String] = []
    var totalPatchBytes = 0

    for item in loaded {
        let stem = item.stem
        let target = item.img

        if stem.hasPrefix("pose_") {
            let poseURL = outDir.appendingPathComponent("\(stem).png")
            try savePNG(target, to: poseURL)
            let bytes = (try? fm.attributesOfItem(atPath: poseURL.path)[.size] as? Int) ?? 0
            totalPatchBytes += bytes
            poses.append(stem)
            print(String(format: "  * %-12s -> %3d×%-3d (%5.1f KB)  [动作帧]",
                         (stem as NSString).utf8String!, target.width, target.height, Double(bytes) / 1024.0))
            continue
        }

        let patchImg: RGBAImage
        let rect: PatchRect
        if stem.hasPrefix("mouth_"), let mu = mouthUnion {
            // 椭圆形嘴部贴片：覆盖大笑嘴角的同时让四角透明，绝不切掉上方脸颊腮红
            let x0 = max(0, mu.minX - 12)
            let y0 = max(0, mu.minY - 6)
            let x1 = min(canvasSize - 1, mu.maxX + 12)
            let y1 = min(canvasSize - 1, mu.maxY + patchPadding)
            (patchImg, rect) = cropWithFeather(base: base, target: target, x0: x0, y0: y0, x1: x1, y1: y1, preserveBaseAboveY: mu.minY + 2, ellipticalMask: true)
        } else if let bb = diffBBox(base: base, target: target, stem: stem) {
            let isExprPatch = !stem.hasPrefix("eye_")
            let pad = isExprPatch ? 20 : patchPadding
            let x0 = max(0, bb.minX - pad)
            let y0 = max(0, bb.minY - pad)
            let x1 = min(canvasSize - 1, bb.maxX + pad)
            let y1 = min(canvasSize - 1, bb.maxY + pad)
            (patchImg, rect) = cropWithFeather(base: base, target: target, x0: x0, y0: y0, x1: x1, y1: y1, noseShadowBox: isExprPatch ? noseShadowBox : nil)
        } else {
            (patchImg, rect) = (target, PatchRect(x: 0, y: 0, w: 1, h: 1))
        }

        let patchURL = outDir.appendingPathComponent("\(stem).png")
        try savePNG(patchImg, to: patchURL)
        let bytes = (try? fm.attributesOfItem(atPath: patchURL.path)[.size] as? Int) ?? 0
        totalPatchBytes += bytes
        patches[stem] = rect
        print(String(format: "  + %-12s -> %3d×%-3d (%5.1f KB)  rect=(%.3f, %.3f, %.3f, %.3f)",
                     (stem as NSString).utf8String!, patchImg.width, patchImg.height, Double(bytes) / 1024.0,
                     rect.x, rect.y, rect.w, rect.h))
    }

    let manifest = SpriteManifest(id: charID, canvas: canvasSize, base: "neutral.png", poses: poses.isEmpty ? nil : poses, patches: patches)
    let enc = JSONEncoder()
    enc.outputFormatting = [.prettyPrinted, .sortedKeys]
    let json = try enc.encode(manifest)
    try json.write(to: outDir.appendingPathComponent("manifest.json"))

    let totalKB = Double(totalPatchBytes + baseBytes) / 1024.0
    print(String(format: "[%@] 完成！共 %d 张贴片 + %d 张动作帧 + 1 张底图，总计 %.1f KB\n", charID, patches.count, poses.count, totalKB))
}

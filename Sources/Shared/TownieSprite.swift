import Foundation
import SwiftUI
import CoreGraphics
import ImageIO

// MARK: - 角色立绘贴片引擎（App 主界面 + WidgetKit 共享）
// 从 Bundle 里的 Sprites/<id>/manifest.json 加载基准底图与五官局部贴片，
// 支持 3 帧眨眼（睁 → 半睁 → 闭 → 半睁 → 睁）与 あいうえお 5 种嘴形对口型。

struct TowniePatchRect: Codable, Hashable {
    let x: Double
    let y: Double
    let w: Double
    let h: Double
}

struct TownieSpriteManifest: Codable {
    let id: String
    let canvas: Int
    let base: String
    let poses: [String]?
    let patches: [String: TowniePatchRect]
}

final class TownieSpriteStore {
    static let shared = TownieSpriteStore()

    private let lock = NSLock()
    private var manifests: [String: TownieSpriteManifest?] = [:]
    private var images: [String: CGImage] = [:]

    private init() {}

    func hasSprite(for id: String) -> Bool {
        manifest(for: id) != nil
    }

    func manifest(for id: String) -> TownieSpriteManifest? {
        lock.lock()
        if let cached = manifests[id] {
            lock.unlock()
            return cached
        }
        lock.unlock()

        var loaded: TownieSpriteManifest? = nil
        if let url = spriteURL(id: id, filename: "manifest.json"),
           let data = try? Data(contentsOf: url),
           let m = try? JSONDecoder().decode(TownieSpriteManifest.self, from: data) {
            loaded = m
        }

        lock.lock()
        manifests[id] = loaded
        lock.unlock()
        return loaded
    }

    func image(id: String, name: String) -> CGImage? {
        let key = "\(id)/\(name)"
        lock.lock()
        if let cached = images[key] {
            lock.unlock()
            return cached
        }
        lock.unlock()

        guard let url = spriteURL(id: id, filename: name),
              let src = CGImageSourceCreateWithURL(url as CFURL, nil),
              let cg = CGImageSourceCreateImageAtIndex(src, 0, nil) else {
            return nil
        }

        lock.lock()
        images[key] = cg
        lock.unlock()
        return cg
    }

    private func spriteURL(id: String, filename: String) -> URL? {
        if let base = Bundle.main.resourceURL {
            let direct = base
                .appendingPathComponent("Sprites", isDirectory: true)
                .appendingPathComponent(id, isDirectory: true)
                .appendingPathComponent(filename)
            if FileManager.default.fileExists(atPath: direct.path) {
                return direct
            }
        }
        let stem = (filename as NSString).deletingPathExtension
        let ext = (filename as NSString).pathExtension
        return Bundle.main.url(forResource: stem, withExtension: ext.isEmpty ? nil : ext, subdirectory: "Sprites/\(id)")
    }
}

// MARK: - 贴片合成视图（零接缝叠图，WidgetKit 与主应用共用）

struct TownieSpriteCompositeView: View {
    let id: String
    /// 动作姿势名（如 "pose_wave"、"pose_point"；nil 表示使用默认 neutral 站姿）
    var poseName: String? = nil
    /// 表情整脸贴片名（如 "happy"、"excited"、"surprised"、"sad"；nil 表示使用底图表情）
    var exprPatch: String? = nil
    /// 眨眼贴片名（"eye_half" / "eye_closed"，仅在未盖住整脸表情时生效）
    var eyePatch: String? = nil
    /// 嘴形贴片名（"mouth_a" / "mouth_i" / "mouth_u" / "mouth_e" / "mouth_o"）
    var mouthPatch: String? = nil
    /// 局部胸口呼吸强度（0...1，仅对胸口区域做极轻微 GPU 形变，头部与手臂保持静止）
    var chestBreath: Double = 0

    var body: some View {
        if let manifest = TownieSpriteStore.shared.manifest(for: id),
           let baseCG = resolvedBaseImage(manifest: manifest) {
            GeometryReader { geo in
                let side = min(geo.size.width, geo.size.height)
                let ox = (geo.size.width - side) / 2
                let oy = geo.size.height - side // 底部对齐，贴合气泡与地面

                ZStack(alignment: .topLeading) {
                    let breathProfile = Self.breathProfile(for: id)
                    let scaledBreath = chestBreath * breathProfile.amplitude

                    Image(decorative: baseCG, scale: 1.0)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: side, height: side)
                        .distortionEffect(
                            ShaderLibrary.chestBreath(
                                .float2(side, side),
                                .float(Float(scaledBreath)),
                                .float4(
                                    Float(breathProfile.centerX),
                                    Float(breathProfile.topY),
                                    Float(breathProfile.bottomY),
                                    Float(breathProfile.halfWidth)
                                )
                            ),
                            maxSampleOffset: CGSize(width: 8, height: 10),
                            isEnabled: scaledBreath > 0.0001
                        )
                        .offset(x: ox, y: oy)

                    if let ep = exprPatch,
                       let rect = manifest.patches[ep],
                       let patchCG = TownieSpriteStore.shared.image(id: id, name: "\(ep).png") {
                        patchLayer(patchCG, rect: rect, side: side, ox: ox, oy: oy)
                    }
                    if let eye = eyePatch,
                       let rect = manifest.patches[eye],
                       let patchCG = TownieSpriteStore.shared.image(id: id, name: "\(eye).png") {
                        patchLayer(patchCG, rect: rect, side: side, ox: ox, oy: oy)
                    }
                    if let mouth = mouthPatch,
                       let rect = manifest.patches[mouth],
                       let patchCG = TownieSpriteStore.shared.image(id: id, name: "\(mouth).png") {
                        patchLayer(patchCG, rect: rect, side: side, ox: ox, oy: oy)
                    }
                }
                // 动作/表情/口型切帧必须瞬时完成，禁止外层 withAnimation 触发 SwiftUI 淡入淡出导致空白帧
                .transaction { tx in
                    tx.disablesAnimations = true
                    tx.animation = nil
                }
            }
            .aspectRatio(1, contentMode: .fit)
        }
    }

    private func resolvedBaseImage(manifest: TownieSpriteManifest) -> CGImage? {
        if let p = poseName,
           manifest.poses?.contains(p) == true,
           let poseCG = TownieSpriteStore.shared.image(id: id, name: "\(p).png") {
            return poseCG
        }
        return TownieSpriteStore.shared.image(id: id, name: manifest.base)
    }

    private func patchLayer(_ cg: CGImage, rect: TowniePatchRect, side: CGFloat, ox: CGFloat, oy: CGFloat) -> some View {
        Image(decorative: cg, scale: 1.0)
            .resizable()
            .interpolation(.high)
            .frame(width: side * rect.w, height: side * rect.h)
            .offset(x: ox + side * rect.x, y: oy + side * rect.y)
            .transition(.identity)
    }

    private struct BreathProfile {
        let centerX: Double
        let topY: Double
        let bottomY: Double
        let halfWidth: Double
        let amplitude: Double
    }

    /// 不同角色取景比例不同（如胸像 vs 半身抱臂），按各自胸肩位置精准限定呼吸区，避免波及下方手臂与手指
    private static func breathProfile(for id: String) -> BreathProfile {
        switch id {
        case "shiraishi":
            // 半身抱臂构图：上胸与领带在 0.43...0.62，抱臂手指从 0.635 开始，严格止于 0.63 之上且幅度更克制
            return BreathProfile(centerX: 0.48, topY: 0.43, bottomY: 0.63, halfWidth: 0.28, amplitude: 0.42)
        case "haru":
            // 运动系大肺活量：胸廓与 10 号球衣起伏更有力量感，同时仍收在两侧手臂与叉腰双手之内不波及手部
            return BreathProfile(centerX: 0.50, topY: 0.44, bottomY: 0.84, halfWidth: 0.26, amplitude: 0.85)
        case "gen":
            // 定食屋老板阔肩构图：胸口与白围裙上半区沉稳起伏，避开下方腰间双手与抱胸前臂
            return BreathProfile(centerX: 0.50, topY: 0.43, bottomY: 0.72, halfWidth: 0.25, amplitude: 0.52)
        default:
            // 标准胸像构图（琴音 / 千代等）：脖颈下方 0.60 起覆盖胸肩至底边
            return BreathProfile(centerX: 0.50, topY: 0.60, bottomY: 0.995, halfWidth: 0.46, amplitude: 1.0)
        }
    }
}

// MARK: - 逆转裁判式动画驱动（3 帧眨眼 + あいうえお 5 嘴形）

enum TownieSpriteTiming {
    /// 3 帧眨眼调度：睁 → 半睁 (0.045s) → 全闭 (0.085s) → 半睁 (0.045s) → 睁
    /// 每 3.8〜5.0 秒眨一次，偶尔连眨两下。
    static func eyePatch(at time: Double, seed: Double) -> String? {
        let period = 3.8 + seed.truncatingRemainder(dividingBy: 1.4)
        let t = time + seed * 1.3
        let cycle = Int(floor(t / period))
        let ph = t - Double(cycle) * period

        if let p = blinkStage(ph) { return p }
        // 每 4 个周期偶尔连眨第二下
        if cycle % 4 == 0, let p = blinkStage(ph - 0.28) { return p }
        return nil
    }

    private static func blinkStage(_ local: Double) -> String? {
        guard local >= 0, local < 0.175 else { return nil }
        if local < 0.045 { return "eye_half" }
        if local < 0.130 { return "eye_closed" }
        return "eye_half"
    }

    /// 根据日语台词假名元音（あいうえお）驱动 5 种嘴形；若无假名则按自然语速循环切换。
    static func mouthPatch(talking: Bool, time: Double, text: String, seed: Double) -> String? {
        guard talking else { return nil }
        let step = Int(floor(time * 9.5)) // 约 9.5 FPS，接近逆转裁判经典说话帧率
        let vowels = extractVowels(from: text)
        if !vowels.isEmpty {
            // 每 7 步插入 1 帧极短闭嘴停顿，让说话更有音节感
            if step % 7 == 6 { return nil }
            let v = vowels[step % vowels.count]
            return "mouth_\(v)"
        }
        // 兜底：无假名时按确定性伪随机节奏在 5 种嘴形与闭嘴间切换
        let table: [String?] = ["mouth_a", "mouth_e", "mouth_i", nil, "mouth_o", "mouth_a", "mouth_u", "mouth_e"]
        let idx = abs(step &* 3 + Int(seed * 7)) % table.count
        return table[idx]
    }

    private static func extractVowels(from text: String) -> [Character] {
        var result: [Character] = []
        for scalar in text.unicodeScalars {
            // 统一把片假名映射到平假名区间
            let v = scalar.value
            let hira: UInt32 = (v >= 0x30A1 && v <= 0x30F6) ? (v - 0x60) : v
            guard let ch = UnicodeScalar(hira).map(Character.init) else { continue }
            if let vowel = kanaVowel(ch) {
                result.append(vowel)
            }
        }
        return result
    }

    private static func kanaVowel(_ c: Character) -> Character? {
        switch c {
        case "あ", "ぁ", "か", "が", "さ", "ざ", "た", "だ", "な", "は", "ば", "ぱ", "ま", "や", "ゃ", "ら", "わ", "ゎ":
            return "a"
        case "い", "ぃ", "き", "ぎ", "し", "じ", "ち", "ぢ", "に", "ひ", "び", "ぴ", "み", "り":
            return "i"
        case "う", "ぅ", "く", "ぐ", "す", "ず", "つ", "づ", "っ", "ぬ", "ふ", "ぶ", "ぷ", "む", "ゆ", "ゅ", "る", "ん":
            return "u"
        case "え", "ぇ", "け", "げ", "せ", "ぜ", "て", "で", "ね", "へ", "べ", "ぺ", "め", "れ":
            return "e"
        case "お", "ぉ", "こ", "ご", "そ", "ぞ", "と", "ど", "の", "ほ", "ぼ", "ぽ", "も", "よ", "ょ", "ろ", "を":
            return "o"
        default:
            return nil
        }
    }
}

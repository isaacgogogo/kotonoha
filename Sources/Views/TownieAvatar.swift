import SwiftUI

// MARK: - 角色：矢量绘制的全身像，会眨眼、会挥手，表情随答题变化

enum Expr: Equatable { case neutral, happy, excited, sad, surprised, smug }

/// size ≥ 56 时画全身（宽 size、高 1.5×size）；更小的地方只画胸像（size×size）。
/// 角色一直在动：呼吸、晃头、眨眼、东张西望、头发飘动，偶尔做自己的小动作；说话时嘴会动。
/// animated = false 时静态绘制（0 FPS），用于顶部小图标或非当前场景缩略图。
struct TownieAvatar: View {
    let t: Townie
    var expr: Expr = .neutral
    var size: CGFloat = 64
    /// nil = 按尺寸自动决定
    var fullBody: Bool? = nil
    var animated: Bool = true

    var isFull: Bool { fullBody ?? (size >= 56) }

    var body: some View {
        Group {
            if TownieSpriteStore.shared.hasSprite(for: t.id) {
                if animated {
                    AnimatedTownieSpriteView(id: t.id, expr: expr)
                } else {
                    TownieSpriteCompositeView(id: t.id, exprPatch: expr.spritePatchName)
                }
            } else if animated {
                AnimatedTownieCanvas(t: t, expr: expr, isFull: isFull)
            } else {
                StaticTownieCanvas(t: t, expr: expr, isFull: isFull)
            }
        }
        .frame(width: size, height: isFull ? size * 1.5 : size, alignment: .bottom)
    }
}

private extension Expr {
    var spritePatchName: String? {
        switch self {
        case .neutral: return nil
        case .happy: return "happy"
        case .excited: return "excited"
        case .sad: return "sad"
        case .surprised: return "surprised"
        case .smug: return "smug"
        }
    }
}

/// 逆转裁判风格动态立绘：3 帧眨眼 + あいうえお 5 嘴形 + 多帧动作循环 + 切帧冲击与漫画演出
private struct AnimatedTownieSpriteView: View {
    let id: String
    let expr: Expr

    @State private var start = Date()
    @State private var reactAt = Date.distantPast
    @State private var reacting = false
    @State private var reactTask: Task<Void, Never>?
    @ObservedObject private var voice = TownieVoice.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.lowPowerAppearance) private var lowPowerAppearance
    @Environment(\.isBackgroundPaused) private var isBackgroundPaused
    @Environment(\.scenePhase) private var scenePhase
    #if os(macOS)
    @Environment(\.controlActiveState) private var controlActiveState
    #endif

    private var seed: Double { Pose.seed(id) }
    private var isTalking: Bool { voice.speakingID == id }
    private var isWindowActive: Bool {
        #if os(macOS)
        return scenePhase == .active && controlActiveState != .inactive
        #else
        return scenePhase == .active
        #endif
    }
    private var isPowerSaving: Bool {
        reduceMotion || lowPowerAppearance || ProcessInfo.processInfo.isLowPowerModeEnabled
    }
    private var frameInterval: TimeInterval? {
        guard isWindowActive, !isBackgroundPaused else { return nil }
        if isPowerSaving {
            return (isTalking || reacting) ? (1.0 / 24) : nil
        }
        return 1.0 / 30
    }

    var body: some View {
        Group {
            if let interval = frameInterval {
                TimelineView(.animation(minimumInterval: interval)) { tl in
                    let now = tl.date
                    let t = now.timeIntervalSince(start)
                    let r = now.timeIntervalSince(reactAt)
                    spriteBody(t: t, r: r)
                }
            } else {
                TownieSpriteCompositeView(id: id, exprPatch: expr.spritePatchName)
            }
        }
        .onAppear {
            if expr != .neutral { triggerReact(duration: 1.5) }
        }
        .onChange(of: expr) { _, _ in triggerReact(duration: 1.5) }
        .onDisappear {
            reactTask?.cancel()
            reacting = false
        }
    }

    private func spriteBody(t: Double, r: Double) -> some View {
        let manifest = TownieSpriteStore.shared.manifest(for: id)
        let allPoses = manifest?.poses ?? []
        let primaryPoses = allPoses.filter { !$0.hasSuffix("_2") }
        let hasWink = manifest?.patches["wink"] != nil

        // 按角色自动发现专属动作：有专属动作（如端茶、摇扇、推眼镜、抱胸、比耶）时优先用专属动作，不再千人一面
        let happyPose: String? = ["pose_tea", "pose_fan", "pose_thumb", "pose_greet", "pose_wave"].first { primaryPoses.contains($0) }
            ?? primaryPoses.first
        let emphasisPose: String? = ["pose_glasses", "pose_fist", "pose_arms_crossed", "pose_peace", "pose_tie", "pose_chart", "pose_clipboard", "pose_point"].first { primaryPoses.contains($0) }
            ?? primaryPoses.first(where: { $0 != happyPose })
            ?? primaryPoses.first

        // 待机轮换池：包含该角色全部主动作帧 + 可选 wink 微表情
        var idleChoices: [String] = primaryPoses
        if hasWink { idleChoices.append("__wink__") }

        let idlePeriod = 8.5 + seed.truncatingRemainder(dividingBy: 1.8)
        let idleT = t + seed * 1.7
        let idleSlot = Int(floor(idleT / idlePeriod))
        let idlePh = idleT - Double(idleSlot) * idlePeriod
        let chosenIdle: String? = idleChoices.isEmpty ? nil : idleChoices[idleSlot % idleChoices.count]

        // 动作姿势与切入耗时（用于驱动逆转裁判式 0.16s~0.22s 弹性冲击顿挫）
        let poseInfo: (name: String?, elapsed: Double) = {
            switch expr {
            case .excited, .smug:
                return (emphasisPose, r)
            case .happy:
                return (happyPose, r)
            case .neutral:
                if isTalking {
                    let slotLen = 3.2
                    let st = t + seed
                    let slot = Int(floor(st / slotLen))
                    let ph = st - Double(slot) * slotLen
                    return slot % 2 == 1 ? (emphasisPose, ph) : (nil, 99)
                }
                guard idlePh >= 1.8, idlePh < 4.2, let choice = chosenIdle, choice != "__wink__" else {
                    return (nil, 99)
                }
                return (choice, idlePh - 1.8)
            default:
                return (nil, 99)
            }
        }()

        // 通用双帧动作循环：只要存在 "<pose>_2"（如 pose_wave_2、pose_fan_2），自动来回摆动
        let resolvedPose: String? = {
            guard let base = poseInfo.name else { return nil }
            let secondFrame = "\(base)_2"
            if allPoses.contains(secondFrame) {
                let fps = (base == "pose_fan") ? 3.2 : 4.5
                return Int(floor(t * fps)) % 2 == 1 ? secondFrame : base
            }
            return base
        }()

        // 表情贴片：常态待机轮到 wink 时俏皮眨单眼；得意(smug)无专属贴片时也借用 wink
        let isIdleWink = (expr == .neutral && !isTalking && chosenIdle == "__wink__" && idlePh >= 2.0 && idlePh < 2.85)
        let ep: String? = {
            if isIdleWink { return "wink" }
            if expr == .smug, manifest?.patches["smug"] == nil, hasWink { return "wink" }
            return expr.spritePatchName
        }()

        // 3 帧眨眼：常态与惊讶自动眨眼；其他表情若存在专属 "<expr>_blink" 贴片也自动启用
        let rawBlink = TownieSpriteTiming.eyePatch(at: t, seed: seed)
        let eye: String? = {
            guard let b = rawBlink else { return nil }
            if ep == nil || expr == .surprised { return b }
            if let ep, manifest?.patches["\(ep)_blink"] != nil, b == "eye_closed" {
                return "\(ep)_blink"
            }
            return nil
        }()
        // 说话时在所有表情下都驱动 あいうえお 5 种嘴形
        let mouth = TownieSpriteTiming.mouthPatch(talking: isTalking, time: t, text: voice.speakingText, seed: seed)

        // 逆转裁判式动作冲击与节拍顿挫（无虚假拉伸呼吸）
        var shakeX: CGFloat = 0
        var offsetY: CGFloat = 0
        var punchScale: CGFloat = 1.0

        if expr == .surprised && r < 0.38 {
            shakeX = CGFloat(sin(r * 58) * 5.0 * (1.0 - r / 0.38))
        }
        if let activePose = poseInfo.name, poseInfo.elapsed >= 0 {
            let isStrongPose = (activePose == emphasisPose)
            let dur = isStrongPose ? 0.16 : 0.22
            if poseInfo.elapsed < dur {
                let env = sin((poseInfo.elapsed / dur) * .pi)
                if isStrongPose { punchScale = 1.0 + CGFloat(env * 0.032) }
                offsetY -= CGFloat(env * (isStrongPose ? 4.5 : 3.6))
            }
        }

        switch expr {
        case .excited where r < 0.9:
            offsetY -= CGFloat(abs(sin(r * 8.5)) * 5.5 * (1.0 - r / 0.9))
        case .sad:
            let sobPh = t.truncatingRemainder(dividingBy: 2.6)
            let sob: CGFloat = sobPh < 0.25 ? CGFloat(sin(sobPh / 0.25 * .pi) * 1.4) : 0
            offsetY += 2.0 + sob
        default:
            break
        }

        // 说话重音极轻顿挫（仅张嘴帧轻点 ~1px，增强音节节奏感）
        if isTalking, mouth != nil, Int(floor(t * 9.5)) % 3 == 0 {
            offsetY -= 1.0
        }

        // 局部胸口自然呼吸（约 3.8 秒一个周期：吸气略快、呼气舒缓，头部与五官纹丝不动）
        let breathPeriod = 3.8 + seed.truncatingRemainder(dividingBy: 0.6)
        let breathPhase = ((t + seed) / breathPeriod).truncatingRemainder(dividingBy: 1.0)
        let chestBreath: Double = isPowerSaving ? 0 : (0.5 - 0.5 * cos(breathPhase * 2.0 * .pi))

        return ZStack {
            ZStack {
                TownieSpriteCompositeView(
                    id: id,
                    poseName: resolvedPose,
                    exprPatch: ep,
                    eyePatch: eye,
                    mouthPatch: mouth,
                    chestBreath: chestBreath
                )
                if !isPowerSaving, resolvedPose == "pose_tea" {
                    TownieTeaSteamOverlay(t: t, seed: seed)
                }
                if !isPowerSaving, resolvedPose == "pose_glasses", poseInfo.elapsed >= 0.04, poseInfo.elapsed < 0.62 {
                    TownieGlassesGlintOverlay(elapsed: poseInfo.elapsed)
                }
            }
            .scaleEffect(punchScale, anchor: .bottom)
            .offset(x: shakeX, y: offsetY)

            if !isPowerSaving {
                TownieComicFXOverlay(expr: expr, t: t, r: r)
            }
        }
    }

    private func triggerReact(duration: Double) {
        reactAt = Date()
        reacting = true
        reactTask?.cancel()
        reactTask = Task {
            try? await Task.sleep(nanoseconds: UInt64(duration * 1_000_000_000))
            guard !Task.isCancelled else { return }
            reacting = false
        }
    }
}

/// 捧热茶动作专属：从茶杯液面袅袅升起、左右轻摆并逐渐消散的柔和蒸汽
private struct TownieTeaSteamOverlay: View {
    let t: Double
    let seed: Double

    var body: some View {
        Canvas { ctx, sz in
            let s = min(sz.width, sz.height)
            let ox = (sz.width - s) / 2
            let oy = sz.height - s
            // 对齐 pose_tea 茶水液面实测中心 (0.663, 0.675)
            let cupX = ox + s * 0.663
            let cupY = oy + s * 0.672

            // 3 缕错开相位的袅袅热气：先柔和晕染底层，再叠一层更纤细的亮丝
            let wisps: [(dx: CGFloat, period: Double, phase: Double, height: CGFloat, sway: CGFloat, width: CGFloat)] = [
                (-0.022, 2.7, 0.00, 0.145, 0.015, 0.016),
                ( 0.004, 3.1, 0.36, 0.170, 0.018, 0.019),
                ( 0.026, 2.5, 0.71, 0.135, 0.014, 0.015)
            ]

            ctx.drawLayer { layer in
                layer.addFilter(.blur(radius: max(1.6, s * 0.012)))
                for w in wisps {
                    drawWisp(&layer, baseX: cupX + s * w.dx, baseY: cupY, s: s,
                             t: t + seed, period: w.period, phase: w.phase,
                             rise: s * w.height, sway: s * w.sway,
                             lineWidth: max(2.0, s * w.width), peakAlpha: 0.52)
                }
            }
            ctx.drawLayer { layer in
                layer.addFilter(.blur(radius: max(0.6, s * 0.004)))
                for w in wisps {
                    drawWisp(&layer, baseX: cupX + s * w.dx, baseY: cupY, s: s,
                             t: t + seed, period: w.period, phase: w.phase,
                             rise: s * w.height, sway: s * w.sway,
                             lineWidth: max(1.0, s * w.width * 0.45), peakAlpha: 0.40)
                }
            }
        }
        .allowsHitTesting(false)
    }

    private func drawWisp(
        _ ctx: inout GraphicsContext,
        baseX: CGFloat, baseY: CGFloat, s: CGFloat,
        t: Double, period: Double, phase: Double,
        rise: CGFloat, sway: CGFloat,
        lineWidth: CGFloat, peakAlpha: Double
    ) {
        // 每个周期内 u 从 0→1 向上飘升：刚离杯口淡入，升到高处自然散开消散
        let u = ((t / period) + phase).truncatingRemainder(dividingBy: 1.0)
        let fadeIn = min(1.0, u / 0.22)
        let fadeOut = max(0.0, 1.0 - max(0.0, (u - 0.42) / 0.58))
        let alpha = fadeIn * fadeOut * peakAlpha
        guard alpha > 0.01 else { return }

        let segLen = rise * (0.38 + 0.22 * CGFloat(u))
        let bottomY = baseY - rise * CGFloat(u) * 0.65
        let drift = sway * CGFloat(sin(t * 1.9 + phase * 6.283))

        var path = Path()
        let steps = 10
        for i in 0...steps {
            let f = CGFloat(i) / CGFloat(steps)
            let y = bottomY - segLen * f
            let wave = sin(Double(f) * .pi * 1.65 - t * 2.6 + phase * 6.283)
            let x = baseX + drift * (0.4 + 0.6 * f) + sway * CGFloat(wave) * (0.35 + 0.65 * f)
            let pt = CGPoint(x: x, y: y)
            if i == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
        }

        ctx.stroke(
            path,
            with: .color(Color.white.opacity(alpha)),
            style: StrokeStyle(lineWidth: lineWidth * (0.75 + 0.55 * CGFloat(u)), lineCap: .round, lineJoin: .round)
        )
    }
}

/// 推眼镜动作专属：逆转裁判式镜片斜向扫光 + 镜框高光星芒
private struct TownieGlassesGlintOverlay: View {
    let elapsed: Double

    var body: some View {
        Canvas { ctx, sz in
            let s = min(sz.width, sz.height)
            let ox = (sz.width - s) / 2
            let oy = sz.height - s
            let u = max(0.0, min(1.0, (elapsed - 0.04) / 0.56))
            let alpha = sin(u * .pi)
            guard alpha > 0.01 else { return }

            // 对齐白石先生双眼镜片区域
            let lenses = [
                CGRect(x: ox + s * 0.456, y: oy + s * 0.244, width: s * 0.068, height: s * 0.040),
                CGRect(x: ox + s * 0.546, y: oy + s * 0.246, width: s * 0.062, height: s * 0.040)
            ]
            for rect in lenses {
                var clipped = ctx
                clipped.clip(to: Path(roundedRect: rect, cornerRadius: rect.height * 0.28))
                let sweepX = rect.minX - rect.width * 0.6 + rect.width * 2.2 * CGFloat(u)
                let bandW = rect.width * 0.36
                var band = Path()
                band.move(to: CGPoint(x: sweepX, y: rect.maxY + 2))
                band.addLine(to: CGPoint(x: sweepX + bandW, y: rect.maxY + 2))
                band.addLine(to: CGPoint(x: sweepX + bandW + rect.height * 0.55, y: rect.minY - 2))
                band.addLine(to: CGPoint(x: sweepX + rect.height * 0.55, y: rect.minY - 2))
                band.closeSubpath()
                clipped.fill(band, with: .color(.white.opacity(0.72 * alpha)))
            }

            // 左镜片外上角闪过一颗干脆的 4 角高光星芒
            let starU = max(0.0, min(1.0, (u - 0.18) / 0.64))
            let starAlpha = sin(starU * .pi)
            if starAlpha > 0.02 {
                let c = CGPoint(x: ox + s * 0.464, y: oy + s * 0.252)
                let r = s * 0.026 * (0.45 + 0.55 * starAlpha)
                let inner = r * 0.24
                var p = Path()
                for i in 0..<8 {
                    let ang = Double(i) * .pi / 4.0
                    let rr = (i % 2 == 0) ? r : inner
                    let pt = CGPoint(x: c.x + rr * cos(ang), y: c.y + rr * sin(ang))
                    if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
                }
                p.closeSubpath()
                ctx.fill(p, with: .color(.white.opacity(0.92 * starAlpha)))
            }
        }
        .allowsHitTesting(false)
    }
}

/// 逆转裁判/日系 AVG 轻量漫画情绪特效层（星光 / 惊讶冲击线 / 开心气泡星）
private struct TownieComicFXOverlay: View {
    let expr: Expr
    let t: Double
    let r: Double

    var body: some View {
        Canvas { ctx, sz in
            let s = min(sz.width, sz.height)
            let ox = (sz.width - s) / 2
            let oy = sz.height - s

            switch expr {
            case .excited:
                // 闪烁的 4 角动漫星光
                let p1 = 0.55 + 0.45 * sin(t * 7.2)
                let p2 = 0.55 + 0.45 * sin(t * 7.2 + 2.1)
                let p3 = 0.55 + 0.45 * sin(t * 6.0 + 4.2)
                drawSparkle(&ctx, at: CGPoint(x: ox + s * 0.16, y: oy + s * 0.22), radius: s * 0.042 * p1, color: Theme.gold)
                drawSparkle(&ctx, at: CGPoint(x: ox + s * 0.84, y: oy + s * 0.18), radius: s * 0.036 * p2, color: Theme.gold)
                drawSparkle(&ctx, at: CGPoint(x: ox + s * 0.22, y: oy + s * 0.13), radius: s * 0.022 * p3, color: .white)

            case .happy where r >= 0 && r < 1.2:
                // 开心瞬间右上角轻盈飘起的星光点缀
                let u = r / 1.2
                let alpha = sin(u * .pi)
                let rise = s * 0.06 * u
                drawSparkle(&ctx, at: CGPoint(x: ox + s * 0.80, y: oy + s * 0.22 - rise), radius: s * 0.030 * (0.7 + 0.3 * alpha), color: Theme.gold.opacity(alpha))
                drawSparkle(&ctx, at: CGPoint(x: ox + s * 0.86, y: oy + s * 0.30 - rise * 0.7), radius: s * 0.020 * alpha, color: .white.opacity(alpha))

            case .surprised where r >= 0 && r < 0.65:
                // 惊讶瞬间头顶两侧弹出漫画冲击线
                let u = r / 0.65
                let alpha = max(0, 1.0 - max(0, (u - 0.35) / 0.65))
                let burst = 0.82 + 0.28 * min(1.0, u / 0.22)
                let col = Color(red: 1.0, green: 0.42, blue: 0.28).opacity(alpha)
                let rays: [(CGPoint, CGPoint)] = [
                    (CGPoint(x: 0.17, y: 0.19), CGPoint(x: 0.10, y: 0.11)),
                    (CGPoint(x: 0.21, y: 0.14), CGPoint(x: 0.18, y: 0.06)),
                    (CGPoint(x: 0.81, y: 0.16), CGPoint(x: 0.89, y: 0.09)),
                    (CGPoint(x: 0.85, y: 0.23), CGPoint(x: 0.93, y: 0.20)),
                ]
                for (a, b) in rays {
                    let pA = CGPoint(x: ox + s * a.x, y: oy + s * a.y)
                    let pB = CGPoint(x: ox + s * (a.x + (b.x - a.x) * burst), y: oy + s * (a.y + (b.y - a.y) * burst))
                    var path = Path()
                    path.move(to: pA)
                    path.addLine(to: pB)
                    ctx.stroke(path, with: .color(col), style: StrokeStyle(lineWidth: max(2.2, s * 0.014), lineCap: .round))
                }

            default:
                break
            }
        }
        .allowsHitTesting(false)
    }

    private func drawSparkle(_ ctx: inout GraphicsContext, at c: CGPoint, radius r: CGFloat, color: Color) {
        guard r > 0.5 else { return }
        var p = Path()
        let inner = r * 0.28
        for i in 0..<8 {
            let angle = Double(i) * .pi / 4.0
            let rr = (i % 2 == 0) ? r : inner
            let pt = CGPoint(x: c.x + rr * cos(angle), y: c.y + rr * sin(angle))
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.closeSubpath()
        ctx.fill(p, with: .color(color))
        let core = CGRect(x: c.x - inner * 0.65, y: c.y - inner * 0.65, width: inner * 1.3, height: inner * 1.3)
        ctx.fill(Path(ellipseIn: core), with: .color(.white.opacity(0.85)))
    }
}

private struct StaticTownieCanvas: View {
    let t: Townie
    let expr: Expr
    let isFull: Bool

    var body: some View {
        Canvas { ctx, sz in
            TownieAvatarDraw.paint(ctx: &ctx, sz: sz, t: t, expr: expr,
                                   pose: Pose(t: 0, r: 99, talking: false, seed: Pose.seed(t.id)),
                                   isFull: isFull)
        }
    }
}

private struct AnimatedTownieCanvas: View {
    let t: Townie
    let expr: Expr
    let isFull: Bool

    @State private var start = Date()
    @State private var reactAt = Date.distantPast
    @State private var reacting = false
    @State private var reactTask: Task<Void, Never>?
    @ObservedObject private var voice = TownieVoice.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.lowPowerAppearance) private var lowPowerAppearance
    @Environment(\.isBackgroundPaused) private var isBackgroundPaused
    @Environment(\.scenePhase) private var scenePhase
    #if os(macOS)
    @Environment(\.controlActiveState) private var controlActiveState
    #endif

    private var isTalking: Bool { voice.speakingID == t.id }
    private var isWindowActive: Bool {
        #if os(macOS)
        return scenePhase == .active && controlActiveState != .inactive
        #else
        return scenePhase == .active
        #endif
    }
    private var isPowerSaving: Bool {
        reduceMotion || lowPowerAppearance || ProcessInfo.processInfo.isLowPowerModeEnabled
    }
    /// 正常流畅 60 FPS；窗口失活、被答题层遮挡、减少动态效果、系统低电量或开启「省电外观」时降为 0 FPS（说话/反应时保持 30 FPS）
    private var frameInterval: TimeInterval? {
        guard isWindowActive, !isBackgroundPaused else { return nil }
        if isPowerSaving {
            return (isTalking || reacting) ? (1.0 / 30) : nil
        }
        return 1.0 / 60
    }

    var body: some View {
        Group {
            if let interval = frameInterval {
                TimelineView(.animation(minimumInterval: interval)) { tl in
                    let pose = Pose(t: tl.date.timeIntervalSince(start), r: tl.date.timeIntervalSince(reactAt),
                                    talking: isTalking, seed: Pose.seed(t.id))
                    Canvas { ctx, sz in
                        TownieAvatarDraw.paint(ctx: &ctx, sz: sz, t: t, expr: expr, pose: pose, isFull: isFull)
                    }
                }
            } else {
                StaticTownieCanvas(t: t, expr: expr, isFull: isFull)
            }
        }
        .onAppear {
            if expr != .neutral { triggerReact(duration: 1.6) }
        }
        .onChange(of: expr) { _, _ in triggerReact(duration: 1.8) }
        .onDisappear {
            reactTask?.cancel()
            reacting = false
        }
    }

    private func triggerReact(duration: Double) {
        reactAt = Date()
        reacting = true
        reactTask?.cancel()
        reactTask = Task {
            try? await Task.sleep(nanoseconds: UInt64(duration * 1_000_000_000))
            guard !Task.isCancelled else { return }
            reacting = false
        }
    }
}

private enum TownieAvatarDraw {
    static func paint(ctx: inout GraphicsContext, sz: CGSize, t: Townie, expr: Expr, pose: Pose, isFull: Bool) {
        // 四周留一点空，跳起来、举手时不会被裁掉
        if isFull {
            let k = sz.height / 158
            ctx.translateBy(x: (sz.width - 100 * k) / 2, y: 6 * k)
            ctx.scaleBy(x: k, y: k)
        } else {
            let k = sz.width / 106
            ctx.translateBy(x: 3 * k, y: 4 * k)
            ctx.scaleBy(x: k, y: k)
        }
        AvatarPainter(t: t, expr: expr, pose: pose).draw(&ctx)
    }
}

/// 某一时刻的动作参数
struct Pose {
    var t: Double = 0          // 出现以来的秒数（持续的小动作）
    var r: Double = 99         // 表情变化以来的秒数（反应动作）
    var talking = false
    var seed: Double = 0       // 每个角色错开节奏，不会整齐划一

    static func seed(_ id: String) -> Double {
        Double(id.unicodeScalars.reduce(0) { ($0 * 31 + Int($1.value)) % 1000 }) / 97
    }
}

/// 在 100×150 的坐标里画角色（胸像只显示上面 100×100）
struct AvatarPainter {
    let t: Townie
    let expr: Expr
    var pose = Pose()
    var L: Look { t.look }
    let ink = Color(red: 0.2, green: 0.14, blue: 0.13)

    // 脸部基准
    let eyeY: CGFloat = 42
    let eyeL: CGFloat = 40, eyeR: CGFloat = 60
    let mouthY: CGFloat = 55

    var isGirl: Bool { ["kotone", "shizuku", "minami", "chiyo", "sakurai"].contains(t.id) }
    var skinShade: Color { L.skin.mix(.brown, 0.18) }
    var hairShade: Color { L.hair.mix(.black, 0.22) }
    var hairLight: Color { L.hair.mix(.white, 0.35) }

    // MARK: 动作

    /// 待机小动作类型：在平静呼吸之间轮换，避免一两个动作反复循环
    enum IdleAct: Int {
        case signature     // 角色招牌动作（推眼镜 / 比耶 / 整理领带 / 轻托下巴…）
        case secondary     // 角色第二动作（撩发 / 招手 / 抱臂思索 / 舒展活动…）
        case lookAround    // 温柔环顾四周，再回看玩家
        case nodSmile      // 轻柔点头致意 + 会心微笑
        case relaxStretch  // 深吸一口气舒展肩颈
    }

    var T: Double { pose.t + pose.seed }
    var R: Double { pose.r }
    /// 0→1→0 的包络
    func env(_ x: Double) -> Double { x <= 0 || x >= 1 ? 0 : sin(.pi * x) }

    /// 平滑起落 + 中段短暂停顿（0…1 → 0…1），动作更有呼吸感、不机械来回晃
    func smoothHold(_ x: Double) -> Double {
        guard x > 0, x < 1 else { return 0 }
        if x < 0.26 {
            let u = x / 0.26
            return u * u * (3 - 2 * u)
        } else if x < 0.74 {
            return 1
        } else {
            let u = (1 - x) / 0.26
            return u * u * (3 - 2 * u)
        }
    }

    /// 待机调度：每 9〜11 秒才触发一次约 2.55 秒的小动作，其余 6.5〜8.5 秒平静呼吸与眨眼；
    /// 5 种动作按步长 2 轮换（gcd(2,5)=1），不会连续重复同一动作。
    var idleSchedule: (act: IdleAct, p: Double, slot: Int)? {
        guard expr == .neutral, !pose.talking, R > 1.2 else { return nil }
        let slotLen = 9.0 + pose.seed.truncatingRemainder(dividingBy: 2.2)
        let actDur = 2.55
        let offset = 1.4
        let t0 = pose.t + pose.seed * 1.7
        let slotIdx = Int(floor(t0 / slotLen))
        let ph = t0 - Double(slotIdx) * slotLen
        guard ph >= offset, ph < offset + actDur else { return nil }
        let raw = ((slotIdx * 2 + Int(pose.seed * 11)) % 5 + 5) % 5
        guard let act = IdleAct(rawValue: raw) else { return nil }
        return (act, (ph - offset) / actDur, slotIdx)
    }

    func idleStrength(_ target: IdleAct) -> Double {
        guard let s = idleSchedule, s.act == target else { return 0 }
        return smoothHold(s.p)
    }

    /// 角色招牌动作强度 0…1
    var fidget: Double { idleStrength(.signature) }
    /// 角色第二动作强度 0…1
    var secondAct: Double { idleStrength(.secondary) }
    /// 环顾四周：返回 (进度 0…1, 方向 ±1)
    var lookAct: (p: Double, dir: Double) {
        guard let s = idleSchedule, s.act == .lookAround else { return (0, 1) }
        return (s.p, s.slot.isMultiple(of: 2) ? 1.0 : -1.0)
    }
    /// 轻柔点头致意强度 0…1
    var nodAct: Double { idleStrength(.nodSmile) }
    /// 深呼吸舒展强度 0…1
    var stretchAct: Double { idleStrength(.relaxStretch) }

    var blink: Bool {
        let period = 3.6 + pose.seed.truncatingRemainder(dividingBy: 1.6)
        let ph = T.truncatingRemainder(dividingBy: period)
        return ph < 0.13 || (ph > 0.28 && ph < 0.39 && Int(T / period) % 4 == 0)   // 偶尔连眨两下
    }

    /// 整个人跳起来的高度（负数向上）
    var jump: CGFloat {
        switch expr {
        case .excited:
            if R < 1.6 { return -CGFloat(abs(sin(R * 8.5)) * 8 * (1 - R / 1.6)) }
            return -CGFloat(abs(sin(T * 4)) * 1.5)
        case .happy: return R < 0.6 ? -CGFloat(sin(R / 0.6 * .pi) * 4) : 0
        case .surprised: return R < 0.45 ? -CGFloat(sin(R / 0.45 * .pi) * 6) : 0
        default:
            if let s = idleSchedule, s.act == .signature {
                if t.id == "haru" { return -CGFloat(abs(sin(s.p * .pi * 2)) * 3.6 * smoothHold(s.p)) }   // 原地轻颠
                if t.id == "minami" { return -CGFloat(sin(s.p * .pi) * 2.6) }                            // 轻快小弹跳
            }
            return 0
        }
    }

    /// 呼吸：上身微微起伏（各角色节奏略有不同），舒展动作时加深一次呼吸
    var breath: CGFloat {
        let speed: Double = (t.id == "haru" || t.id == "minami" || t.id == "kotone") ? 2.1 : (t.id == "chiyo" || t.id == "shizuku") ? 1.45 : 1.75
        let deep = CGFloat(stretchAct) * -1.4
        return CGFloat(sin(T * speed)) * 0.68 + deep + (expr == .sad ? 1.5 : 0)
    }

    /// 头的倾斜角度（度）
    var headAngle: Double {
        var a = sin(T * 0.65) * 1.4
        switch expr {
        case .sad: a = 7 + sin(T * 0.6) * 1.5
        case .smug: a = -6 + sin(T * 1.6) * 1
        case .happy:
            if t.id == "shizuku" || t.id == "shiraishi" { a = sin(T * 1.8) * 2.2 }
            else { a = sin(T * 2.6) * 3.8 }
        case .excited: a = R < 1.6 ? sin(R * 9) * 6 : sin(T * 4) * 3
        case .surprised: a = R < 0.5 ? -5 * env(R / 0.5) : sin(T * 0.8) * 2
        case .neutral:
            switch t.id {
            case "kotone":    a += 7.5 * fidget - 5.0 * secondAct
            case "minami":    a -= 6.5 * fidget + 4.5 * secondAct
            case "shizuku":   a += 4.2 * fidget - 3.5 * secondAct
            case "sakurai":   a += 3.5 * fidget - 3.0 * secondAct
            case "gonda":     a -= 3.8 * fidget + 3.0 * secondAct
            case "shiraishi": a -= 2.6 * fidget + 4.0 * secondAct
            case "haru":      a -= 3.5 * fidget + 4.5 * secondAct
            case "gen":       a += 2.8 * fidget - 3.5 * secondAct
            case "chiyo":     a += 3.0 * secondAct
            default: break
            }
            let lk = lookAct
            if lk.p > 0 { a += sin(lk.p * .pi) * 4.2 * lk.dir }
            if stretchAct > 0 { a += sin(stretchAct * .pi) * 3.2 }
        }
        if pose.talking { a += sin(T * 5) * 2 }   // 说话时点头晃脑
        return a
    }

    var headDY: CGFloat {
        var y: CGFloat = expr == .sad ? 2 : 0
        if expr == .neutral {
            if t.id == "chiyo" || t.id == "sakurai" { y += CGFloat(2.2 * fidget) }
            if t.id == "gen" || t.id == "gonda" { y += CGFloat(1.6 * fidget) }
            if nodAct > 0 {
                // 温柔地轻点两下头
                let p = idleSchedule?.p ?? 0
                y += CGFloat(abs(sin(p * .pi * 2)) * 2.1 * smoothHold(p))
            }
            if stretchAct > 0 { y -= CGFloat(stretchAct) * 0.9 }
        }
        if pose.talking { y += CGFloat(abs(sin(T * 6))) * 0.8 }
        return y
    }

    /// 头发飘动
    var sway: CGFloat { CGFloat(sin(T * 1.45)) * 1.6 + jump * 0.25 }

    /// 眼睛往哪边看：平时自然直视前方，环顾或思索时平滑转眸
    var glance: CGFloat {
        var g = sin(T * 0.32) * 0.35
        let lk = lookAct
        if lk.p > 0 {
            g += smoothHold(lk.p) * 1.75 * lk.dir
        } else if (t.id == "shiraishi" || t.id == "shizuku") && secondAct > 0 {
            g += secondAct * 1.25
        }
        return CGFloat(max(-1.8, min(1.8, g)))
    }

    func draw(_ c: inout GraphicsContext) {
        // 地上的影子：跳得越高越小
        let sh = 36 * (1 + jump / 24)
        fill(&c, ellipse(50 - sh / 2, 145, sh, 5), Color.black.opacity(0.13))

        var all = c; all.translateBy(x: 0, y: jump)
        var up = all; up.translateBy(x: 0, y: breath)
        var head = up
        head.translateBy(x: 50, y: 62); head.rotate(by: .degrees(headAngle)); head.translateBy(x: -50, y: -62)
        head.translateBy(x: 0, y: headDY)

        backHair(&head)
        legs(&all)
        neck(&up)
        torso(&up)
        arms(&up)
        ears(&head)
        face(&head)
        frontHair(&head)
        eyes(&head)
        if L.glasses != .none { glasses(&head) }
        nose(&head)
        cheeks(&head)
        mouth(&head)
        props(&up)
    }

    // MARK: 工具

    func fill(_ c: inout GraphicsContext, _ p: Path, _ col: Color) { c.fill(p, with: .color(col)) }
    func stroke(_ c: inout GraphicsContext, _ p: Path, _ col: Color, _ w: CGFloat) {
        c.stroke(p, with: .color(col), style: StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round))
    }
    func ellipse(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> Path { Path(ellipseIn: CGRect(x: x, y: y, width: w, height: h)) }
    func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
    func poly(_ ps: [(CGFloat, CGFloat)]) -> Path {
        var p = Path()
        p.move(to: pt(ps[0].0, ps[0].1))
        for q in ps.dropFirst() { p.addLine(to: pt(q.0, q.1)) }
        p.closeSubpath()
        return p
    }
    func line(_ a: (CGFloat, CGFloat), _ b: (CGFloat, CGFloat)) -> Path {
        Path { $0.move(to: pt(a.0, a.1)); $0.addLine(to: pt(b.0, b.1)) }
    }

    // MARK: 头发（后层：长发、马尾、双马尾、发髻，都在身体后面）

    func backHair(_ c: inout GraphicsContext) {
        // 后脑勺的头发，让头顶有厚度（寸头更贴合头型，大背头略饱满）
        let baseHair = L.style == .buzz ? ellipse(24, 9, 52, 46)
            : L.style == .slickback ? ellipse(21, 5, 58, 48)
            : ellipse(22, 7, 56, 50)
        fill(&c, baseHair, L.hair)
        switch L.style {
        case .long:
            var p = Path()
            p.move(to: pt(24, 24))
            p.addCurve(to: pt(18 + sway, 96), control1: pt(16, 50), control2: pt(14 + sway / 2, 80))
            p.addQuadCurve(to: pt(50 + sway, 100), control: pt(34 + sway, 104))
            p.addQuadCurve(to: pt(82 + sway, 96), control: pt(66 + sway, 104))
            p.addCurve(to: pt(76, 24), control1: pt(86 + sway / 2, 80), control2: pt(84, 50))
            p.closeSubpath()
            fill(&c, p, L.hair)
            stroke(&c, Path { $0.move(to: pt(22, 60)); $0.addQuadCurve(to: pt(24, 94), control: pt(19, 80)) }, hairShade, 1)
            stroke(&c, Path { $0.move(to: pt(78, 60)); $0.addQuadCurve(to: pt(76, 94), control: pt(81, 80)) }, hairShade, 1)
        case .bob:   // 樱井：齐肩内扣波波头
            var p = Path()
            let sw = sway * 0.5
            p.move(to: pt(23, 24))
            p.addCurve(to: pt(25 + sw, 70), control1: pt(15, 44), control2: pt(16 + sw, 64))
            p.addQuadCurve(to: pt(50 + sw, 72), control: pt(36 + sw, 74))
            p.addQuadCurve(to: pt(75 + sw, 70), control: pt(64 + sw, 74))
            p.addCurve(to: pt(77, 24), control1: pt(84 + sw, 64), control2: pt(85, 44))
            p.closeSubpath()
            fill(&c, p, L.hair)
            stroke(&c, Path { $0.move(to: pt(21, 52)); $0.addQuadCurve(to: pt(28 + sw, 69), control: pt(20, 64)) }, hairShade, 1)
            stroke(&c, Path { $0.move(to: pt(79, 52)); $0.addQuadCurve(to: pt(72 + sw, 69), control: pt(80, 64)) }, hairShade, 1)
        case .twintails:
            for side in [-1.0, 1.0] as [CGFloat] {
                let x0: CGFloat = 50 + side * 26
                var p = Path()
                p.move(to: pt(x0, 24))
                let sw = sway * 1.6 + side * abs(jump) * 0.6   // 跳起来时两条辫子往外甩
                p.addCurve(to: pt(50 + side * 34 + sw, 104 + jump * 0.3), control1: pt(50 + side * 46, 36), control2: pt(50 + side * 44 + sw / 2, 80))
                p.addQuadCurve(to: pt(50 + side * 28 + sw, 96 + jump * 0.3), control: pt(50 + side * 28 + sw, 104))
                p.addCurve(to: pt(50 + side * 22, 32), control1: pt(50 + side * 34 + sw / 2, 70), control2: pt(50 + side * 32, 44))
                p.closeSubpath()
                fill(&c, p, L.hair)
                stroke(&c, Path { $0.move(to: pt(50 + side * 34, 48)); $0.addQuadCurve(to: pt(50 + side * 34, 92), control: pt(50 + side * 40, 70)) }, hairShade, 1)
            }
        case .ponytail:
            var p = Path()
            p.move(to: pt(66, 14))
            let sw = sway * 2.2
            p.addCurve(to: pt(84 + sw, 86 + jump * 0.4), control1: pt(92, 18), control2: pt(96 + sw / 2, 56))
            p.addQuadCurve(to: pt(76 + sw, 70), control: pt(78 + sw, 82))
            p.addCurve(to: pt(64, 24), control1: pt(84 + sw / 2, 50), control2: pt(78, 30))
            p.closeSubpath()
            fill(&c, p, L.hair)
            stroke(&c, Path { $0.move(to: pt(80, 30)); $0.addQuadCurve(to: pt(84, 76), control: pt(90, 52)) }, hairShade, 1)
        case .bun:
            fill(&c, ellipse(36, -1, 28, 20), L.hair)
            stroke(&c, Path { $0.move(to: pt(40, 6)); $0.addQuadCurve(to: pt(60, 6), control: pt(50, 12)) }, hairShade, 1)
        default: break
        }
    }

    // MARK: 下半身

    func legs(_ c: inout GraphicsContext) {
        let shoe = Color(red: 0.25, green: 0.2, blue: 0.2)
        switch t.id {
        case "chiyo":   // 和服下摆一直到脚
            fill(&c, poly([(33, 100), (67, 100), (70, 144), (30, 144)]), L.outfit)
            stroke(&c, line((50, 104), (52, 144)), L.outfit.mix(.black, 0.25), 1)
            fill(&c, ellipse(36, 142, 12, 6), .white); fill(&c, ellipse(52, 142, 12, 6), .white)
        case "gonda", "shiraishi", "gen":   // 男性角色：长裤 + 鞋
            let pants = t.id == "gen" ? Color(red: 0.22, green: 0.22, blue: 0.26) : t.id == "shiraishi" ? Color(red: 0.3, green: 0.3, blue: 0.34) : L.outfit.mix(.black, 0.2)
            fill(&c, poly([(31, 104), (49, 104), (48, 144), (36, 144)]), pants)
            fill(&c, poly([(51, 104), (69, 104), (64, 144), (52, 144)]), pants)
            fill(&c, ellipse(33, 141, 16, 7), shoe); fill(&c, ellipse(51, 141, 16, 7), shoe)
        case "haru":   // 球裤 + 长筒袜 + 球鞋
            fill(&c, poly([(32, 104), (68, 104), (70, 120), (52, 120), (50, 114), (48, 120), (30, 120)]), .white)
            for x in [38.0, 54.0] as [CGFloat] {
                fill(&c, Path(CGRect(x: x, y: 119, width: 8, height: 10)), L.skin)
                fill(&c, Path(CGRect(x: x, y: 128, width: 8, height: 15)), L.outfit)
                fill(&c, Path(CGRect(x: x, y: 130, width: 8, height: 2)), .white)
                fill(&c, ellipse(x - 3, 140, 14, 7), shoe)
            }
        default:   // 裙子：水手服百褶裙 / 偶像的蓬蓬裙 / 雫的白色护士裙
            let isNurse = t.id == "shizuku"
            let skirt = t.id == "kotone" ? L.outfit.mix(.black, 0.35) : t.id == "minami" ? L.hair : Color(red: 0.96, green: 0.98, blue: 1.0)
            let bottom: CGFloat = isNurse ? 127 : 124
            let legCol = L.skin
            for x in [40.0, 53.0] as [CGFloat] {
                fill(&c, Path(CGRect(x: x, y: 112, width: 7.5, height: 31)), legCol)
                if t.id == "kotone" || isNurse { fill(&c, Path(CGRect(x: x, y: 130, width: 7.5, height: 12)), .white) }   // 白袜
                let shoeCol: Color = t.id == "minami" ? L.accent.mix(.orange, 0.3) : isNurse ? Color(red: 0.94, green: 0.95, blue: 0.98) : shoe
                fill(&c, ellipse(x - 3, 140, 13.5, 7), shoeCol)
                if isNurse { stroke(&c, ellipse(x - 3, 140, 13.5, 7), L.accent.opacity(0.6), 0.8) }
            }
            var p = Path()
            p.move(to: pt(33, 102)); p.addLine(to: pt(67, 102))
            p.addLine(to: pt(isNurse ? 72 : 74, bottom))
            p.addQuadCurve(to: pt(isNurse ? 28 : 26, bottom), control: pt(50, bottom + 4))
            p.closeSubpath()
            fill(&c, p, skirt)
            // 褶子
            for x in [38.0, 46.0, 54.0, 62.0] as [CGFloat] {
                stroke(&c, line((x + (x - 50) * 0.05, 106), (x + (x - 50) * 0.3, bottom)), skirt.mix(.black, isNurse ? 0.12 : 0.25), 0.8)
            }
            if isNurse {   // 护士裙粉色滚边
                stroke(&c, Path { $0.move(to: pt(29, bottom - 2)); $0.addQuadCurve(to: pt(71, bottom - 2), control: pt(50, bottom + 2)) }, L.accent, 1.8)
            }
            if t.id == "minami" {   // 裙摆花边
                for i in 0..<8 { fill(&c, ellipse(26 + CGFloat(i) * 6, bottom - 2, 6, 5), .white) }
            }
        }
    }

    // MARK: 脖子、上身、手臂

    func neck(_ c: inout GraphicsContext) {
        fill(&c, Path(roundedRect: CGRect(x: 44, y: 56, width: 12, height: 18), cornerRadius: 3), L.skin)
        fill(&c, ellipse(43, 58, 14, 7), skinShade.opacity(0.7))   // 下巴的影子
    }

    var shoulderW: CGFloat { t.id == "gonda" || t.id == "gen" ? 26 : t.id == "haru" || t.id == "shiraishi" ? 24 : 21 }

    func torso(_ c: inout GraphicsContext) {
        let w = shoulderW
        var p = Path()
        p.move(to: pt(50 - w + 6, 70))
        p.addLine(to: pt(50 + w - 6, 70))
        p.addQuadCurve(to: pt(50 + w, 80), control: pt(50 + w, 71))
        p.addLine(to: pt(50 + w - 4, 106))
        p.addLine(to: pt(50 - w + 4, 106))
        p.addLine(to: pt(50 - w, 80))
        p.addQuadCurve(to: pt(50 - w + 6, 70), control: pt(50 - w, 71))
        p.closeSubpath()
        let base: Color = t.id == "kotone" ? Color(white: 0.97) : L.outfit
        fill(&c, p, base)

        switch t.id {
        case "kotone":   // 水手服：蓝色大领 + 红领巾
            fill(&c, poly([(33, 70), (67, 70), (64, 80), (50, 92), (36, 80)]), L.outfit)
            fill(&c, poly([(42, 70), (58, 70), (50, 84)]), L.skin)
            stroke(&c, Path { $0.move(to: pt(36, 74)); $0.addLine(to: pt(50, 88)); $0.addLine(to: pt(64, 74)) }, .white, 1)
            fill(&c, poly([(44, 86), (56, 86), (50, 100)]), L.accent)
            fill(&c, ellipse(46, 83, 8, 6), L.accent)
        case "gonda":   // 西装：白衬衫 + 领带 + 翻领
            fill(&c, poly([(42, 70), (58, 70), (54, 104), (46, 104)]), .white)
            fill(&c, poly([(48, 74), (52, 74), (53.5, 96), (50, 100), (46.5, 96)]), L.accent)
            fill(&c, poly([(47, 71), (53, 71), (52, 75), (48, 75)]), L.accent.mix(.black, 0.2))
            fill(&c, poly([(40, 70), (47, 70), (46, 90)]), L.outfit.mix(.black, 0.15))
            fill(&c, poly([(60, 70), (53, 70), (54, 90)]), L.outfit.mix(.black, 0.15))
            fill(&c, ellipse(55.5, 95, 2.4, 2.4), ink.opacity(0.4))
        case "shiraishi":   // 老师：衬衫 + 领带 + 开衫
            fill(&c, poly([(43, 70), (57, 70), (54, 104), (46, 104)]), Color(white: 0.96))
            fill(&c, poly([(48.5, 73), (51.5, 73), (52.5, 94), (50, 97), (47.5, 94)]), Color(red: 0.55, green: 0.2, blue: 0.22))
            stroke(&c, line((45, 72), (45, 106)), L.outfit.mix(.black, 0.3), 1)
            stroke(&c, line((55, 72), (55, 106)), L.outfit.mix(.black, 0.3), 1)
        case "gen":   // 厨师：白色围裙
            fill(&c, poly([(44, 70), (56, 70), (50, 78)]), L.skin)
            fill(&c, poly([(36, 80), (64, 80), (66, 106), (34, 106)]), Color(white: 0.96))
            stroke(&c, line((38, 80), (44, 70)), Color(white: 0.96), 1.5)
            stroke(&c, line((62, 80), (56, 70)), Color(white: 0.96), 1.5)
        case "haru":   // 球衣：V 领 + 号码
            fill(&c, poly([(44, 70), (56, 70), (50, 78)]), L.skin)
            stroke(&c, Path { $0.move(to: pt(43, 70)); $0.addLine(to: pt(50, 79)); $0.addLine(to: pt(57, 70)) }, .white, 1.6)
            c.draw(Text("10").font(.system(size: 13, weight: .heavy)).foregroundColor(.white), at: pt(50, 92))
        case "shizuku":   // 护士装：白制服 + 粉滚边圆领 + 红十字胸袋 + 粉腰带
            fill(&c, poly([(44, 70), (56, 70), (50, 77)]), L.skin)
            stroke(&c, Path { $0.move(to: pt(41, 70)); $0.addLine(to: pt(50, 80)); $0.addLine(to: pt(59, 70)) }, L.accent, 1.8)
            // 门襟与小纽扣
            stroke(&c, line((50, 80), (50, 99)), L.outfit.mix(.black, 0.16), 0.9)
            for y in [84.0, 90.0, 96.0] as [CGFloat] { fill(&c, ellipse(48.9, y, 2.2, 2.2), L.accent.opacity(0.85)) }
            // 左侧小胸袋 + 迷你红十字
            fill(&c, Path(roundedRect: CGRect(x: 54.5, y: 81.5, width: 9.5, height: 9.5), cornerRadius: 2), .white)
            stroke(&c, Path(roundedRect: CGRect(x: 54.5, y: 81.5, width: 9.5, height: 9.5), cornerRadius: 2), L.accent.opacity(0.6), 0.9)
            let crossRed = Color(red: 0.92, green: 0.24, blue: 0.34)
            fill(&c, Path(CGRect(x: 58.3, y: 83.4, width: 1.9, height: 5.7)), crossRed)
            fill(&c, Path(CGRect(x: 56.4, y: 85.3, width: 5.7, height: 1.9)), crossRed)
            // 粉色腰带
            fill(&c, Path(CGRect(x: 32, y: 98.5, width: 36, height: 4.5)), L.accent)
            fill(&c, Path(roundedRect: CGRect(x: 47, y: 98, width: 6, height: 5.5), cornerRadius: 1.2), .white)
            stroke(&c, Path(roundedRect: CGRect(x: 47, y: 98, width: 6, height: 5.5), cornerRadius: 1.2), L.accent.mix(.black, 0.15), 0.8)
        case "chiyo":   // 和服：白色交领 + 腰带
            fill(&c, poly([(42, 70), (50, 70), (56, 92), (50, 92)]), .white)
            fill(&c, poly([(58, 70), (50, 70), (44, 92), (50, 92)]), .white.opacity(0.92))
            fill(&c, poly([(45, 70), (55, 70), (50, 80)]), L.skin)
            fill(&c, Path(CGRect(x: 30, y: 92, width: 40, height: 10)), L.accent)
            stroke(&c, line((30, 97), (70, 97)), .white.opacity(0.6), 1)
        case "minami":   // 偶像服：领口蝴蝶结 + 亮片
            fill(&c, poly([(44, 70), (56, 70), (50, 77)]), L.skin)
            fill(&c, poly([(42, 74), (50, 78), (42, 82)]), L.hair); fill(&c, poly([(58, 74), (50, 78), (58, 82)]), L.hair)
            fill(&c, ellipse(47.5, 75.5, 5, 5), L.hair.mix(.black, 0.15))
            for (x, y) in [(38.0, 92.0), (60.0, 88.0), (52.0, 100.0)] as [(CGFloat, CGFloat)] { star(&c, at: pt(x, y), r: 2.2, col: .white) }
        default: break
        }
    }

    func arms(_ c: inout GraphicsContext) {
        let w = shoulderW
        let sleeve: Color = t.id == "kotone" ? Color(white: 0.95) : L.outfit
        func mixP(_ a: CGPoint, _ b: CGPoint, _ k: CGFloat) -> CGPoint { pt(a.x + (b.x - a.x) * k, a.y + (b.y - a.y) * k) }

        /// 按二次贝塞尔曲线精确分段绘制手臂；短袖角色（ハル / 雫）袖子止于上臂，小臂沿同一曲线自然伸出
        func arm(_ from: CGPoint, _ elbow: CGPoint, _ hand: CGPoint) {
            let isShortSleeve = (t.id == "haru" || t.id == "shizuku")
            if isShortSleeve {
                // 先画从袖口内部（u = 0.34）延伸到手腕的皮肤小臂，完全贴合原曲线
                let uSkin: CGFloat = 0.34
                let sQ0 = mixP(from, elbow, uSkin)
                let sQ1 = mixP(elbow, hand, uSkin)
                let sM  = mixP(sQ0, sQ1, uSkin)
                var fore = Path()
                fore.move(to: sM)
                fore.addQuadCurve(to: hand, control: sQ1)
                stroke(&c, fore, skinShade.opacity(0.45), 7.6)
                stroke(&c, fore, L.skin, 6.4)
                fill(&c, ellipse(hand.x - 4.1, hand.y - 4.1, 8.2, 8.2), L.skin)
                stroke(&c, ellipse(hand.x - 4.1, hand.y - 4.1, 8.2, 8.2), skinShade.opacity(0.35), 0.7)

                // 再在上层画短袖上臂（u = 0…0.45），袖口自然盖住皮肤衔接处
                let uSleeve: CGFloat = 0.45
                let slQ0 = mixP(from, elbow, uSleeve)
                let slQ1 = mixP(elbow, hand, uSleeve)
                let slM  = mixP(slQ0, slQ1, uSleeve)
                var upper = Path()
                upper.move(to: from)
                upper.addQuadCurve(to: slM, control: slQ0)
                stroke(&c, upper, sleeve.mix(.black, 0.14), 9.8)
                stroke(&c, upper, sleeve, 8.3)
            } else {
                var p = Path(); p.move(to: from); p.addQuadCurve(to: hand, control: elbow)
                stroke(&c, p, sleeve.mix(.black, 0.12), 9.5)
                stroke(&c, p, sleeve, 8)
                fill(&c, ellipse(hand.x - 4.1, hand.y - 4.1, 8.2, 8.2), L.skin)
                stroke(&c, ellipse(hand.x - 4.1, hand.y - 4.1, 8.2, 8.2), skinShade.opacity(0.3), 0.6)
            }
        }

        let ls = pt(50 - w + 3, 76), rs = pt(50 + w - 3, 76)
        let swing = CGFloat(sin(T * 1.1)) * 1.2          // 闲着时手臂轻轻摆
        let f = CGFloat(fidget)
        let restL = pt(28 + swing, 106), restR = pt(72 - swing, 106)

        if pose.talking && expr == .neutral {
            // 说话时边说边比划
            let g = CGFloat(sin(T * 4))
            arm(ls, pt(24, 92), restL)
            arm(rs, pt(78, 88), pt(74 + g * 3, 92 - abs(g) * 6))
            return
        }
        switch expr {
        case .excited:
            // 先双手举高欢呼，再单手握拳上下挥
            let both = R < 1.6
            let pump = CGFloat(abs(sin(T * 7))) * 8
            arm(ls, both ? pt(16, 66) : pt(24, 92), both ? pt(18, 46 + pump) : pt(28, 104))
            arm(rs, pt(84, 66), pt(84, 44 + pump))
        case .happy:
            // 按性格差异化开心动作，不再千篇一律挥手
            switch t.id {
            case "minami":   // 元气比耶
                let bounce = CGFloat(sin(T * 5)) * 2
                arm(ls, pt(22, 90), pt(33, 98))
                let h = pt(77, 56 + bounce)
                arm(rs, pt(81, 74), h)
                peace(&c, at: h)
            case "haru":     // 热血握拳微举
                let pump = CGFloat(sin(T * 6)) * 2.5
                arm(ls, pt(21, 88), pt(32, 96))
                arm(rs, pt(83, 78), pt(78, 60 + pump))
            case "gen":      // 老板豪爽抱胸/轻拍胸口
                let nod = CGFloat(sin(T * 4)) * 1.5
                arm(ls, pt(22, 90), pt(48, 90 + nod))
                arm(rs, pt(78, 90), pt(52, 88 - nod))
            case "gonda":    // 部长叉腰哈哈大笑
                arm(ls, pt(18, 88), pt(33, 97))
                arm(rs, pt(82, 84), pt(78, 68 + CGFloat(sin(T * 5)) * 2))
            case "shizuku":  // 雫：克制温柔地轻抬手致意
                arm(ls, pt(26, 92), pt(34, 98))
                arm(rs, pt(76, 90), pt(66, 86 + CGFloat(sin(T * 3)) * 1.5))
            case "chiyo", "sakurai": // 奶奶与樱井：温和双手轻拢在身前
                let soft = CGFloat(sin(T * 3.2)) * 1.2
                arm(ls, pt(26, 91), pt(45, 95 + soft))
                arm(rs, pt(74, 91), pt(55, 95 - soft))
            case "shiraishi": // 白石老师：认可地微抬右手
                arm(ls, pt(24, 92), restL)
                arm(rs, pt(79, 86), pt(72, 74 + CGFloat(sin(T * 4)) * 1.8))
            default:          // 琴音：亲切挥手
                let wv = CGFloat(sin(T * 8))
                arm(ls, pt(24, 92), restL)
                arm(rs, pt(82, 80), pt(81 + wv * 4.5, 61 + abs(wv) * 1.8))
            }
        case .sad:       // 垂着手，微微晃
            arm(ls, pt(31, 93), pt(35 + swing * 0.5, 107))
            arm(rs, pt(69, 93), pt(65 - swing * 0.5, 107))
        case .surprised: // 双手张开，开头抖一下
            let jit = R < 0.8 ? CGFloat(sin(R * 60)) * 1.5 : 0
            arm(ls, pt(18, 84), pt(16 + jit, 72))
            arm(rs, pt(82, 84), pt(84 - jit, 72))
        case .smug:      // 叉腰
            arm(ls, pt(18, 90), pt(32, 100))
            arm(rs, pt(82, 90), pt(68, 100))
        case .neutral:
            // 每位角色专属常态站姿 + 招牌动作(f) + 第二动作(s2) + 舒展放松(st)
            let s2 = CGFloat(secondAct)
            let st = CGFloat(stretchAct)
            switch t.id {
            case "kotone":    // 家庭姐姐：招牌轻挥手 / 第二动作撩发整理鬓角 / 舒展放松
                let wv = CGFloat(sin(T * 8.5)) * f
                let lElb = mixP(mixP(pt(20, 89), pt(22, 92), s2), pt(22, 93), st)
                let lHnd = mixP(mixP(pt(34, 97), pt(30, 102), s2), pt(25, 104), st)
                let rElbBase = mixP(pt(76, 90), pt(78, 93), st)
                let rHndBase = mixP(pt(71 - swing, 100), pt(75, 104), st)
                let rElb = mixP(mixP(rElbBase, pt(82, 79), f), pt(82, 75), s2)
                let rHnd = mixP(mixP(rHndBase, pt(80 + wv * 4.0, 62), f), pt(74, 48), s2)
                arm(ls, lElb, lHnd)
                arm(rs, rElb, rHnd)
            case "chiyo":     // 邻居奶奶：招牌欠身致意 / 第二动作温和招手示意 / 舒展轻落
                let gentle = CGFloat(sin(T * 1.2)) * 0.6
                let lHnd = pt(45, 96 + gentle - f * 1.4 + st * 2.2)
                let rElb = mixP(pt(74, 91), pt(79, 86), s2)
                let rHnd = mixP(pt(55, 96 - gentle - f * 1.4 + st * 2.2), pt(73, 82), s2)
                arm(ls, pt(26, 91), lHnd)
                arm(rs, rElb, rHnd)
            case "shiraishi": // 白石老师：招牌推眼镜 / 第二动作抱臂托下巴思索 / 舒展放松
                let lElb = mixP(mixP(pt(24, 92), pt(23, 91), s2), pt(22, 94), st)
                let lHnd = mixP(mixP(restL, pt(50, 93), s2), pt(25, 105), st)
                let rElbBase = mixP(pt(76, 91), pt(78, 94), st)
                let rHndBase = mixP(pt(71 - swing, 101), pt(75, 105), st)
                let rElb = mixP(mixP(rElbBase, pt(84, 72), f), pt(78, 84), s2)
                let rHnd = mixP(mixP(rHndBase, pt(75, 47), f), pt(57, 69), s2)
                arm(ls, lElb, lHnd)
                arm(rs, rElb, rHnd)
            case "haru":      // 便利店阳翔：招牌热血握拳 / 第二动作抬手活动肩颈 / 舒展放松
                let lElb = mixP(mixP(pt(21, 88), pt(17, 74), s2), pt(22, 92), st)
                let lHnd = mixP(mixP(pt(33, 96), pt(29, 60), s2), pt(26, 104), st)
                let rElbBase = mixP(pt(78, 88), pt(78, 92), st)
                let rHndBase = mixP(pt(73, 94 - swing), pt(74, 104), st)
                let rElb = mixP(mixP(rElbBase, pt(84, 74), f), pt(80, 90), s2)
                let rHnd = mixP(mixP(rHndBase, pt(79, 59), f), pt(67, 96), s2)
                arm(ls, lElb, lHnd)
                arm(rs, rElb, rHnd)
            case "gen":       // 餐厅源大叔：招牌单手豪爽示意 / 第二动作双手叉腰 / 舒展放松
                let lElb = mixP(mixP(pt(21, 89), pt(18, 90), s2), pt(22, 93), st)
                let lHnd = mixP(mixP(pt(49, 91), pt(33, 98), s2), pt(46, 95), st)
                let rElb = mixP(mixP(mixP(pt(79, 89), pt(82, 84), f), pt(82, 90), s2), pt(78, 93), st)
                let rHnd = mixP(mixP(mixP(pt(51, 89), pt(74, 82), f), pt(67, 98), s2), pt(54, 93), st)
                arm(ls, lElb, lHnd)
                arm(rs, rElb, rHnd)
            case "sakurai":   // 役所樱井：招牌柔和引导手势 / 第二动作轻扶镜框 / 舒展放松
                let lHnd = pt(45, 96 + st * 2.2)
                let rElb = mixP(mixP(pt(74, 91), pt(80, 86), f), pt(81, 76), s2)
                let rHnd = mixP(mixP(pt(55, 96 + st * 2.2), pt(74, 83), f), pt(71, 52), s2)
                arm(ls, pt(26, 91), lHnd)
                arm(rs, rElb, rHnd)
            case "gonda":     // 权田部长：招牌整理红领带 / 第二动作威严抱胸 / 舒展叉腰
                let lElb = mixP(mixP(pt(18, 89), pt(21, 89), s2), pt(18, 91), st)
                let lHnd = mixP(mixP(pt(33, 98), pt(49, 91), s2), pt(32, 99), st)
                let rElbBase = mixP(pt(77, 91), pt(82, 91), st)
                let rHndBase = mixP(pt(72 - swing, 100), pt(68, 99), st)
                let rElb = mixP(mixP(rElbBase, pt(74, 86), f), pt(79, 89), s2)
                let rHnd = mixP(mixP(rHndBase, pt(53, 80), f), pt(51, 89), s2)
                arm(ls, lElb, lHnd)
                arm(rs, rElb, rHnd)
            case "minami":    // 商场美波：招牌举手比耶 / 第二动作元气摊手小舞姿 / 舒展放松
                let lElb = mixP(mixP(pt(22, 90), pt(18, 82), s2), pt(22, 93), st)
                let lHnd = mixP(mixP(pt(34, 98), pt(23, 72), s2), pt(26, 103), st)
                let rElbBase = mixP(pt(77, 91), pt(78, 93), st)
                let rHndBase = mixP(pt(72 - swing, 98), pt(74, 103), st)
                let rElb = mixP(mixP(rElbBase, pt(82, 72), f), pt(82, 84), s2)
                let h = mixP(mixP(rHndBase, pt(76, 54), f), pt(79, 77), s2)
                arm(ls, lElb, lHnd)
                arm(rs, rElb, h)
                if f > 0.55 {
                    peace(&c, at: h)
                    star(&c, at: pt(h.x + 8, h.y - 7), r: 2.8 * f, col: Theme.gold)
                }
            case "shizuku":   // 医院雫：招牌轻托下巴思索 / 第二动作温柔抬手致意 / 舒展放松
                let lElb = mixP(mixP(pt(26, 92), pt(25, 92), s2), pt(24, 94), st)
                let lHnd = mixP(mixP(pt(32 + swing * 0.6, 101), pt(44, 95), s2), pt(29, 104), st)
                let rElbBase = mixP(pt(75, 91), pt(76, 94), st)
                let rHndBase = mixP(pt(61, 95), pt(70, 104), st)
                let rElb = mixP(mixP(rElbBase, pt(77, 83), f), pt(80, 86), s2)
                let rHnd = mixP(mixP(rHndBase, pt(57, 67), f), pt(74, 81), s2)
                arm(ls, lElb, lHnd)
                arm(rs, rElb, rHnd)
            default:
                arm(ls, pt(25, 92), restL)
                arm(rs, pt(75, 92), restR)
            }
        }
    }

    /// 比耶的两根手指
    func peace(_ c: inout GraphicsContext, at h: CGPoint) {
        stroke(&c, Path { $0.move(to: pt(h.x - 1, h.y - 2)); $0.addLine(to: pt(h.x - 3.5, h.y - 9)) }, L.skin, 2.4)
        stroke(&c, Path { $0.move(to: pt(h.x + 1, h.y - 2)); $0.addLine(to: pt(h.x + 3.5, h.y - 9)) }, L.skin, 2.4)
    }

    // MARK: 脸

    func ears(_ c: inout GraphicsContext) {
        for x in [22.5, 70.5] as [CGFloat] {
            fill(&c, ellipse(x, 37, 7, 11), L.skin)
            fill(&c, ellipse(x + 2, 40, 3, 5), skinShade.opacity(0.6))
        }
    }

    var facePath: Path {
        var p = Path()
        p.move(to: pt(26, 36))
        p.addCurve(to: pt(50, 63), control1: pt(26, 52), control2: pt(38, 63))
        p.addCurve(to: pt(74, 36), control1: pt(62, 63), control2: pt(74, 52))
        p.addCurve(to: pt(50, 12), control1: pt(74, 21), control2: pt(64, 12))
        p.addCurve(to: pt(26, 36), control1: pt(36, 12), control2: pt(26, 21))
        p.closeSubpath()
        return p
    }

    func face(_ c: inout GraphicsContext) {
        fill(&c, facePath, L.skin)
        if t.id == "chiyo" {   // 奶奶的皱纹
            stroke(&c, Path { $0.move(to: pt(30, 46)); $0.addQuadCurve(to: pt(33, 50), control: pt(30, 49)) }, skinShade, 0.8)
            stroke(&c, Path { $0.move(to: pt(70, 46)); $0.addQuadCurve(to: pt(67, 50), control: pt(70, 49)) }, skinShade, 0.8)
        }
    }

    // MARK: 头发（前层：盖住整个头顶，再加刘海和鬓角）

    /// 头顶发帽：从左鬓角经过头顶（高于头皮）到右鬓角，再沿刘海边缘回来
    func cap(_ fringe: [(CGFloat, CGFloat)], top: CGFloat = 5, sideY: CGFloat = 46) -> Path {
        var p = Path()
        p.move(to: pt(23, sideY))
        p.addCurve(to: pt(50, top), control1: pt(19, 18), control2: pt(32, top))
        p.addCurve(to: pt(77, sideY), control1: pt(68, top), control2: pt(81, 18))
        for f in fringe { p.addLine(to: pt(f.0, f.1)) }
        p.closeSubpath()
        return p
    }

    func lock(_ c: inout GraphicsContext, side: CGFloat, to y: CGFloat, width: CGFloat = 6) {
        let x: CGFloat = side < 0 ? 26 : 74
        var p = Path()
        p.move(to: pt(x - side * 1, 28))
        p.addQuadCurve(to: pt(x + side * 1, y), control: pt(x - side * 4, (28 + y) / 2))
        p.addQuadCurve(to: pt(x + side * width, 34), control: pt(x + side * width * 0.6, (34 + y) / 2))
        p.closeSubpath()
        fill(&c, p, L.hair)
    }

    func frontHair(_ c: inout GraphicsContext) {
        switch L.style {
        case .ponytail:   // 琴音：斜刘海 + 鬓发 + 发圈 + 发夹
            var p = Path()
            p.move(to: pt(23, 46))
            p.addCurve(to: pt(50, 5), control1: pt(19, 18), control2: pt(32, 5))
            p.addCurve(to: pt(77, 46), control1: pt(68, 5), control2: pt(81, 18))
            p.addLine(to: pt(74, 34))
            p.addQuadCurve(to: pt(56, 22), control: pt(68, 24))
            p.addQuadCurve(to: pt(34, 36), control: pt(44, 30))
            p.addLine(to: pt(36, 28))
            p.addQuadCurve(to: pt(27, 40), control: pt(29, 31))
            p.closeSubpath()
            fill(&c, p, L.hair)
            lock(&c, side: -1, to: 56); lock(&c, side: 1, to: 54)
            fill(&c, ellipse(64, 9, 10, 9), L.accent)
            fill(&c, Path(roundedRect: CGRect(x: 29, y: 29, width: 9, height: 2.6), cornerRadius: 1.3), Theme.gold)
        case .spiky:   // 阳翔：翘起的短发 + 头带
            var p = Path()
            p.move(to: pt(23, 44))
            let tips: [(CGFloat, CGFloat)] = [(20, 20), (28, 16), (27, 2), (39, 10), (46, -2), (54, 8), (64, 0), (66, 12), (78, 8), (76, 20), (82, 22)]
            for (i, tp) in tips.enumerated() {
                p.addLine(to: pt(tp.0, tp.1))
                if i < tips.count - 1 { p.addLine(to: pt((tp.0 + tips[i + 1].0) / 2, min(tp.1, tips[i + 1].1) + 8)) }
            }
            p.addLine(to: pt(77, 44))
            p.addLine(to: pt(72, 30)); p.addLine(to: pt(66, 34)); p.addLine(to: pt(60, 27)); p.addLine(to: pt(54, 33))
            p.addLine(to: pt(48, 27)); p.addLine(to: pt(42, 33)); p.addLine(to: pt(36, 27)); p.addLine(to: pt(30, 33)); p.addLine(to: pt(26, 30))
            p.closeSubpath()
            fill(&c, p, L.hair)
            fill(&c, Path(roundedRect: CGRect(x: 24, y: 21, width: 52, height: 5), cornerRadius: 2.5), L.accent)
            fill(&c, poly([(23, 44), (27, 34), (28, 47)]), L.hair)     // 鬓角
            fill(&c, poly([(77, 44), (73, 34), (72, 47)]), L.hair)
        case .buzz:   // 源大叔：利落寸头 + 日式厨师扭结毛巾头带（ねじり鉢巻）
            fill(&c, cap([(73, 28), (64, 24), (50, 23), (36, 24), (27, 28)], top: 9, sideY: 41), L.hair)
            // 头顶寸头短茬质感
            for (x, y) in [(36.0, 15.0), (43.0, 12.5), (50.0, 12.0), (57.0, 12.5), (64.0, 15.0)] as [(CGFloat, CGFloat)] {
                stroke(&c, line((x, y), (x, y + 3.2)), hairShade, 1.1)
            }
            // 利落短鬓角
            fill(&c, poly([(24, 41), (27, 31), (28, 42)]), L.hair)
            fill(&c, poly([(76, 41), (73, 31), (72, 42)]), L.hair)
            // 白色扭结头带（ねじり鉢巻）
            let band = Path(roundedRect: CGRect(x: 24, y: 18.5, width: 52, height: 6.2), cornerRadius: 3.1)
            fill(&c, band, L.accent)
            stroke(&c, band, Color.black.opacity(0.22), 0.9)
            // 扭结斜纹
            for x in stride(from: 29.0, through: 69.0, by: 6.5) as StrideThrough<CGFloat> {
                stroke(&c, line((x, 19.2), (x + 3.2, 24.0)), Color.black.opacity(0.18), 1.0)
            }
            // 右侧小绳结与飘带
            fill(&c, ellipse(72, 18.2, 6.2, 6.2), L.accent)
            stroke(&c, ellipse(72, 18.2, 6.2, 6.2), Color.black.opacity(0.22), 0.9)
            fill(&c, poly([(76.5, 21), (82.5, 25.5), (79.5, 27.5), (75, 23)]), L.accent)
            stroke(&c, poly([(76.5, 21), (82.5, 25.5), (79.5, 27.5), (75, 23)]), Color.black.opacity(0.2), 0.7)
        case .long:   // 雫：柔和中分弧形刘海 + 两侧垂下的长发 + 护士帽
            var p = Path()
            p.move(to: pt(23, 46))
            p.addCurve(to: pt(50, 5), control1: pt(19, 18), control2: pt(32, 5))
            p.addCurve(to: pt(77, 46), control1: pt(68, 5), control2: pt(81, 18))
            p.addLine(to: pt(74, 35))
            p.addQuadCurve(to: pt(52, 23), control: pt(66, 33))
            p.addLine(to: pt(50, 19))
            p.addLine(to: pt(48, 23))
            p.addQuadCurve(to: pt(26, 35), control: pt(34, 33))
            p.closeSubpath()
            fill(&c, p, L.hair)
            stroke(&c, line((50, 11), (50, 19)), hairShade, 1)
            lock(&c, side: -1, to: 74, width: 7); lock(&c, side: 1, to: 74, width: 7)
            if t.id == "shizuku" {
                // 经典白色护士帽 + 粉色饰边 + 红十字
                var hat = Path()
                hat.move(to: pt(34, 11))
                hat.addLine(to: pt(38, 0.5))
                hat.addQuadCurve(to: pt(62, 0.5), control: pt(50, -3))
                hat.addLine(to: pt(66, 11))
                hat.addQuadCurve(to: pt(34, 11), control: pt(50, 13.5))
                hat.closeSubpath()
                fill(&c, hat, .white)
                stroke(&c, hat, Color(red: 0.78, green: 0.82, blue: 0.88), 1.1)
                stroke(&c, Path { $0.move(to: pt(35.5, 9.5)); $0.addQuadCurve(to: pt(64.5, 9.5), control: pt(50, 11.5)) }, L.accent, 1.5)
                let crossRed = Color(red: 0.92, green: 0.24, blue: 0.34)
                fill(&c, Path(CGRect(x: 48.8, y: 1.8, width: 2.4, height: 6.4)), crossRed)
                fill(&c, Path(CGRect(x: 46.8, y: 3.8, width: 6.4, height: 2.4)), crossRed)
            }
        case .twintails:   // 美波：空气刘海 + 发带 + 星星发卡
            fill(&c, cap([(75, 32), (70, 29), (64, 33), (58, 28), (52, 33), (46, 28), (40, 33), (34, 28), (28, 32)]), L.hair)
            lock(&c, side: -1, to: 52); lock(&c, side: 1, to: 52)
            for x in [20.0, 80.0] as [CGFloat] {   // 双马尾上的蝴蝶结
                fill(&c, poly([(x - 7, 15), (x, 20), (x - 7, 25)]), L.accent)
                fill(&c, poly([(x + 7, 15), (x, 20), (x + 7, 25)]), L.accent)
                fill(&c, ellipse(x - 2.5, 17.5, 5, 5), L.accent.mix(.orange, 0.3))
            }
            star(&c, at: pt(66, 22), r: 4.5, col: .white)
        case .combover:   // 白石老师：利落偏分短发
            var p = Path()
            p.move(to: pt(23, 46))
            p.addCurve(to: pt(50, 7), control1: pt(19, 18), control2: pt(32, 7))
            p.addCurve(to: pt(77, 46), control1: pt(68, 7), control2: pt(81, 18))
            p.addLine(to: pt(75, 32))
            p.addQuadCurve(to: pt(40, 22), control: pt(62, 18))
            p.addQuadCurve(to: pt(26, 34), control: pt(30, 24))
            p.closeSubpath()
            fill(&c, p, L.hair)
            stroke(&c, Path { $0.move(to: pt(37, 10)); $0.addQuadCurve(to: pt(38, 22), control: pt(36, 16)) }, hairShade, 1.2)   // 分线
            for dx in [0.0, 7.0, 14.0] as [CGFloat] {
                stroke(&c, Path { $0.move(to: pt(42 + dx, 13)); $0.addQuadCurve(to: pt(68, 24 + dx / 3), control: pt(58 + dx / 2, 12)) }, hairLight.opacity(0.6), 0.9)
            }
            fill(&c, poly([(23, 46), (26, 32), (28, 47)]), L.hair)
            fill(&c, poly([(77, 46), (74, 32), (72, 47)]), L.hair)
        case .slickback:   // 权田部长：蓬松大背头、两鬓斑白
            var p = Path()
            p.move(to: pt(22, 45))
            p.addCurve(to: pt(50, 3), control1: pt(17, 15), control2: pt(30, 3))
            p.addCurve(to: pt(78, 45), control1: pt(70, 3), control2: pt(83, 15))
            p.addLine(to: pt(75, 32))
            p.addQuadCurve(to: pt(64, 22), control: pt(72, 24))
            p.addQuadCurve(to: pt(50, 24), control: pt(57, 20))
            p.addQuadCurve(to: pt(36, 22), control: pt(43, 20))
            p.addQuadCurve(to: pt(25, 32), control: pt(28, 24))
            p.closeSubpath()
            fill(&c, p, L.hair)
            // 往后梳的背头线条
            for x in [34.0, 42.0, 50.0, 58.0, 66.0] as [CGFloat] {
                let lean = (x - 50) * 0.25
                stroke(&c, Path { $0.move(to: pt(x, 22)); $0.addQuadCurve(to: pt(x + lean, 7.5), control: pt(x + lean * 0.5, 13)) }, hairLight.opacity(0.55), 1.0)
            }
            // 斑白的鬓角
            fill(&c, poly([(22, 45), (26, 31), (28, 46)]), Color(white: 0.78))
            fill(&c, poly([(78, 45), (74, 31), (72, 46)]), Color(white: 0.78))
        case .bob:   // 樱井小姐：斜分刘海 + 内扣波波头 + 侧边发夹
            var p = Path()
            p.move(to: pt(22, 48))
            p.addCurve(to: pt(50, 6), control1: pt(18, 18), control2: pt(32, 6))
            p.addCurve(to: pt(78, 48), control1: pt(68, 6), control2: pt(82, 18))
            p.addLine(to: pt(74, 35))
            p.addQuadCurve(to: pt(62, 27), control: pt(70, 28))
            p.addQuadCurve(to: pt(40, 23), control: pt(52, 22))
            p.addLine(to: pt(38, 30))
            p.addQuadCurve(to: pt(26, 36), control: pt(30, 28))
            p.closeSubpath()
            fill(&c, p, L.hair)
            // 两侧自然内扣的鬓发
            lock(&c, side: -1, to: 65, width: 6.5)
            lock(&c, side: 1, to: 65, width: 6.5)
            // 精致的金色侧边发夹
            let clip = Path(roundedRect: CGRect(x: 27, y: 26.5, width: 10, height: 2.8), cornerRadius: 1.4)
            fill(&c, clip, L.accent)
            stroke(&c, clip, L.accent.mix(.black, 0.25), 0.6)
        case .bun:   // 千代：中分、往后梳的银发 + 簪子
            var p = Path()
            p.move(to: pt(23, 46))
            p.addCurve(to: pt(50, 6), control1: pt(19, 18), control2: pt(32, 6))
            p.addCurve(to: pt(77, 46), control1: pt(68, 6), control2: pt(81, 18))
            p.addQuadCurve(to: pt(50, 21), control: pt(74, 22))
            p.addQuadCurve(to: pt(23, 46), control: pt(26, 22))
            p.closeSubpath()
            fill(&c, p, L.hair)
            stroke(&c, line((50, 8), (50, 20)), hairShade, 1)
            for dx in [-12.0, -6.0, 6.0, 12.0] as [CGFloat] {
                stroke(&c, Path { $0.move(to: pt(50 + dx * 0.3, 21)); $0.addQuadCurve(to: pt(50 + dx * 2.2, 12), control: pt(50 + dx * 1.6, 20)) }, hairShade.opacity(0.6), 0.8)
            }
            stroke(&c, line((58, 3), (74, 0)), Color(red: 0.55, green: 0.32, blue: 0.2), 1.8)   // 簪子
            fill(&c, ellipse(72, -2.5, 5, 5), L.accent)
        case .cat:
            fill(&c, cap([(74, 32), (26, 32)]), L.hair)
        }
        // 高光
        stroke(&c, Path { $0.move(to: pt(36, 14)); $0.addQuadCurve(to: pt(56, 10), control: pt(45, 9)) }, hairLight.opacity(0.55), 1.6)
    }

    // MARK: 五官

    func eyes(_ c: inout GraphicsContext) {
        let iris = L.hair.mix(.black, 0.45)
        let gx = glance
        let closed = (t.id == "chiyo" && (fidget > 0.35 || nodAct > 0.4))
            || (nodAct > 0.45 && (t.id == "kotone" || t.id == "sakurai"))      // 温柔点头时浅笑眯眼
        let wink = (t.id == "minami" || t.id == "kotone") && fidget > 0.55     // 美波比耶 / 琴音歪头时俏皮眨一只眼
        let calmLids = (t.id == "shizuku" || t.id == "gen") && expr == .neutral
        if closed {
            for x in [eyeL, eyeR] { stroke(&c, Path { $0.move(to: pt(x - 4.5, eyeY + 1.5)); $0.addQuadCurve(to: pt(x + 4.5, eyeY + 1.5), control: pt(x, eyeY - 4)) }, ink, 2) }
        } else if blink && expr != .happy && expr != .excited {
            for x in [eyeL, eyeR] { stroke(&c, Path { $0.move(to: pt(x - 4, eyeY)); $0.addQuadCurve(to: pt(x + 4, eyeY), control: pt(x, eyeY + 2)) }, ink, 1.8) }
        } else {
            switch expr {
            case .happy, .excited:
                if expr == .happy && t.id == "shizuku" {
                    // 雫开心时仍是温柔含笑的睁眼，不夸张眯眼
                    for x in [eyeL, eyeR] {
                        fill(&c, ellipse(x - 3.8, eyeY - 3.8, 7.6, 7.6), .white)
                        fill(&c, ellipse(x - 2.9 + gx * 0.5, eyeY - 3.4, 5.8, 6.8), iris)
                        fill(&c, ellipse(x - 1.5 + gx * 0.5, eyeY - 2.0, 3.0, 3.2), ink)
                        fill(&c, ellipse(x - 0.2 + gx * 0.5, eyeY - 3.0, 2.0, 2.0), .white)
                        stroke(&c, Path { $0.move(to: pt(x - 4.5, eyeY - 2.5)); $0.addQuadCurve(to: pt(x + 4.5, eyeY - 2.8), control: pt(x, eyeY - 5.6)) }, ink, 1.5)
                    }
                } else {
                    for x in [eyeL, eyeR] {
                        stroke(&c, Path { $0.move(to: pt(x - 4.5, eyeY + 1.5)); $0.addQuadCurve(to: pt(x + 4.5, eyeY + 1.5), control: pt(x, eyeY - 5)) }, ink, 2.2)
                    }
                }
                if expr == .excited {   // 闪烁的星星
                    let tw = CGFloat(sin(T * 8))
                    star(&c, at: pt(14, 20), r: 4 + tw, col: Theme.gold)
                    star(&c, at: pt(88, 24), r: 3 - tw * 0.8, col: Theme.gold)
                }
            case .surprised:
                for x in [eyeL, eyeR] {
                    fill(&c, ellipse(x - 4.5, eyeY - 5.5, 9, 11), .white)
                    stroke(&c, ellipse(x - 4.5, eyeY - 5.5, 9, 11), ink, 1.2)
                    fill(&c, ellipse(x - 2, eyeY - 2.5, 4, 5), iris)
                }
            case .smug:
                for x in [eyeL, eyeR] {
                    fill(&c, ellipse(x - 3.5, eyeY - 1.5, 7, 5), iris)
                    stroke(&c, Path { $0.move(to: pt(x - 5, eyeY - 1)); $0.addLine(to: pt(x + 5, eyeY - 2)) }, ink, 1.7)
                }
            default:
                for x in [eyeL, eyeR] {
                    if wink && x == eyeL {
                        stroke(&c, Path { $0.move(to: pt(x - 4.5, eyeY + 1)); $0.addQuadCurve(to: pt(x + 4.5, eyeY + 1), control: pt(x, eyeY - 4)) }, ink, 2)
                        continue
                    }
                    fill(&c, ellipse(x - 3.8, eyeY - 4.2, 7.6, 8.4), .white)
                    fill(&c, ellipse(x - 3 + gx, eyeY - 3.8, 6, 7.6), iris)
                    fill(&c, ellipse(x - 1.6 + gx, eyeY - 2.2, 3.2, 3.6), ink)
                    fill(&c, ellipse(x - 0.2 + gx, eyeY - 3.2, 2, 2), .white)
                    if calmLids {
                        // 冷静/沉稳角色：略平缓的上眼睑线条
                        fill(&c, Path(CGRect(x: x - 4.2, y: eyeY - 5.0, width: 8.4, height: 2.3)), L.skin)
                        stroke(&c, Path { $0.move(to: pt(x - 4.5, eyeY - 2.5)); $0.addQuadCurve(to: pt(x + 4.5, eyeY - 2.7), control: pt(x, eyeY - 4.0)) }, ink, 1.55)
                    } else {
                        stroke(&c, Path { $0.move(to: pt(x - 4.5, eyeY - 3)); $0.addQuadCurve(to: pt(x + 4.5, eyeY - 3.5), control: pt(x, eyeY - 6.5)) }, ink, 1.4)   // 上睫毛
                    }
                }
            }
        }
        // 眉毛（颜色跟发色）
        let brow = L.hair.mix(.black, 0.3)
        let by = eyeY - 8
        switch expr {
        case .sad:
            stroke(&c, line((eyeL - 5, by + 1), (eyeL + 4, by - 2)), brow, 1.6)
            stroke(&c, line((eyeR + 5, by + 1), (eyeR - 4, by - 2)), brow, 1.6)
            fill(&c, ellipse(eyeR + 3, eyeY + 3, 3.5, 6), Color(red: 0.5, green: 0.75, blue: 1))   // 眼泪
        case .surprised:
            for x in [eyeL, eyeR] { stroke(&c, Path { $0.move(to: pt(x - 4, by - 2)); $0.addQuadCurve(to: pt(x + 4, by - 2), control: pt(x, by - 6)) }, brow, 1.5) }
        case .smug:
            stroke(&c, line((eyeL - 5, by), (eyeL + 4, by)), brow, 1.6)
            stroke(&c, line((eyeR - 4, by - 1), (eyeR + 5, by - 3)), brow, 1.6)
        default:
            for x in [eyeL, eyeR] { stroke(&c, Path { $0.move(to: pt(x - 4.5, by)); $0.addQuadCurve(to: pt(x + 4.5, by), control: pt(x, by - 2.5)) }, brow, 1.5) }
        }
        if t.id == "gonda" {   // 浓眉
            for x in [eyeL, eyeR] { stroke(&c, line((x - 5, by - 0.5), (x + 5, by - 0.5)), L.hair.mix(.black, 0.2), 2.4) }
        }
    }

    func glasses(_ c: inout GraphicsContext) {
        switch L.glasses {
        case .none:
            return
        case .round:
            // 樱井：温润茶色细圆框
            let col = Color(red: 0.55, green: 0.35, blue: 0.2)
            for x in [eyeL, eyeR] {
                let r = CGRect(x: x - 7.5, y: eyeY - 6.5, width: 15, height: 13)
                fill(&c, Path(ellipseIn: r), .white.opacity(0.12))
                stroke(&c, Path(ellipseIn: r), col, 1.4)
            }
            stroke(&c, Path { $0.move(to: pt(eyeL + 7.5, eyeY - 1)); $0.addQuadCurve(to: pt(eyeR - 7.5, eyeY - 1), control: pt(50, eyeY - 3)) }, col, 1.4)
            stroke(&c, line((eyeL - 7.5, eyeY - 2), (26, eyeY - 3)), col, 1.2)
            stroke(&c, line((eyeR + 7.5, eyeY - 2), (74, eyeY - 3)), col, 1.2)
        case .halfRim:
            // 白石老师：斯文银灰细金属半框（下缘无框 + 镜片微反光）
            let col = Color(red: 0.36, green: 0.42, blue: 0.48)
            let glint = (t.id == "shiraishi" && fidget > 0.35) ? fidget : 0
            for x in [eyeL, eyeR] {
                let r = CGRect(x: x - 7.2, y: eyeY - 5.2, width: 14.4, height: 10.6)
                fill(&c, Path(roundedRect: r, cornerRadius: 2.2), .white.opacity(0.16 + 0.16 * glint))
                // 镜片斜向高光（推眼镜时微微反光）
                stroke(&c, line((r.minX + 2.4, r.maxY - 2.4), (r.minX + 5.6, r.minY + 2.2)), .white.opacity(0.35 + 0.55 * glint), 1.0 + CGFloat(glint) * 0.9)
                // 上框与左右上半侧边（下框留白）
                var rim = Path()
                rim.move(to: pt(r.minX, r.minY + 5.0))
                rim.addLine(to: pt(r.minX, r.minY + 1.6))
                rim.addQuadCurve(to: pt(r.minX + 1.8, r.minY), control: pt(r.minX, r.minY))
                rim.addLine(to: pt(r.maxX - 1.8, r.minY))
                rim.addQuadCurve(to: pt(r.maxX, r.minY + 1.6), control: pt(r.maxX, r.minY))
                rim.addLine(to: pt(r.maxX, r.minY + 5.0))
                stroke(&c, rim, col, 1.55)
            }
            stroke(&c, Path { $0.move(to: pt(eyeL + 7.2, eyeY - 3.0)); $0.addQuadCurve(to: pt(eyeR - 7.2, eyeY - 3.0), control: pt(50, eyeY - 4.4)) }, col, 1.3)
            stroke(&c, line((eyeL - 7.2, eyeY - 3.2), (26, eyeY - 4.0)), col, 1.1)
            stroke(&c, line((eyeR + 7.2, eyeY - 3.2), (74, eyeY - 4.0)), col, 1.1)
        case .square:
            // 权田部长：沉稳粗黑全框 + 加粗上眉梁
            let col = Color(red: 0.14, green: 0.15, blue: 0.19)
            for x in [eyeL, eyeR] {
                let r = CGRect(x: x - 7.8, y: eyeY - 6.4, width: 15.6, height: 12.6)
                fill(&c, Path(roundedRect: r, cornerRadius: 2.2), .white.opacity(0.10))
                stroke(&c, Path(roundedRect: r, cornerRadius: 2.2), col, 2.0)
                // 加粗上框眉梁，强化威严感
                stroke(&c, line((r.minX + 0.6, r.minY + 0.4), (r.maxX - 0.6, r.minY + 0.4)), col, 2.8)
            }
            stroke(&c, line((eyeL + 7.8, eyeY - 2.6), (eyeR - 7.8, eyeY - 2.6)), col, 2.1)
            stroke(&c, line((eyeL - 7.8, eyeY - 3.2), (25.5, eyeY - 4.0)), col, 1.8)
            stroke(&c, line((eyeR + 7.8, eyeY - 3.2), (74.5, eyeY - 4.0)), col, 1.8)
        }
    }

    func nose(_ c: inout GraphicsContext) {
        stroke(&c, Path { $0.move(to: pt(50.5, 47)); $0.addQuadCurve(to: pt(49, 51), control: pt(51.5, 50)) }, skinShade, 1.2)
    }

    func cheeks(_ c: inout GraphicsContext) {
        let warmBoost = (expr == .neutral) ? (nodAct * 0.14 + (t.id == "minami" || t.id == "kotone" ? fidget * 0.12 : 0)) : 0
        let o: Double = (expr == .happy || expr == .excited) ? 0.5 : (isGirl ? 0.25 + warmBoost : warmBoost)
        guard o > 0 else { return }
        fill(&c, ellipse(28, 48, 9, 5), Color(red: 1, green: 0.5, blue: 0.55).opacity(o))
        fill(&c, ellipse(63, 48, 9, 5), Color(red: 1, green: 0.5, blue: 0.55).opacity(o))
    }

    func mouth(_ c: inout GraphicsContext) {
        let y = mouthY
        if t.id == "gonda" {   // 小胡子
            var m = Path()
            m.move(to: pt(41, y - 2)); m.addQuadCurve(to: pt(50, y - 3.5), control: pt(45, y - 7))
            m.addQuadCurve(to: pt(59, y - 2), control: pt(55, y - 7))
            m.addQuadCurve(to: pt(41, y - 2), control: pt(50, y + 0.5))
            fill(&c, m, L.hair.mix(.black, 0.2))
        }
        let lip = Color(red: 0.6, green: 0.2, blue: 0.22)
        if pose.talking {
            // 对口型：开合大小随时间起伏
            let o = CGFloat(abs(sin(T * 13)) * 0.7 + abs(sin(T * 7.3)) * 0.3)
            let h = 1.2 + o * 5.5
            fill(&c, ellipse(50 - 3.5 - o, y - 1, 7 + o * 2, h), lip)
            if h > 3.5 { fill(&c, ellipse(48, y - 1 + h * 0.55, 4 + o, h * 0.35), Color(red: 1, green: 0.5, blue: 0.55)) }
            return
        }
        switch expr {
        case .happy:
            stroke(&c, Path { $0.move(to: pt(45, y)); $0.addQuadCurve(to: pt(55, y), control: pt(50, y + 5)) }, ink, 1.6)
        case .excited:
            var p = Path(); p.move(to: pt(44, y - 1)); p.addLine(to: pt(56, y - 1))
            p.addQuadCurve(to: pt(44, y - 1), control: pt(50, y + 9)); p.closeSubpath()
            fill(&c, p, lip)
            fill(&c, ellipse(47, y + 2, 6, 3), Color(red: 1, green: 0.5, blue: 0.55))
        case .sad:
            stroke(&c, Path { $0.move(to: pt(46, y + 3)); $0.addQuadCurve(to: pt(54, y + 3), control: pt(50, y - 0.5)) }, ink, 1.6)
        case .surprised:
            fill(&c, ellipse(47.5, y - 1, 5, 6), lip)
        case .smug:
            stroke(&c, Path { $0.move(to: pt(45, y + 1.5)); $0.addQuadCurve(to: pt(55, y - 1.5), control: pt(52, y + 3)) }, ink, 1.6)
        case .neutral:
            let smile = CGFloat(max(fidget, nodAct * 0.9))
            switch t.id {
            case "haru", "kotone", "minami":
                // 元气角色：常态嘴角更上扬，小动作或点头致意时露出更灿烂的笑
                let lift: CGFloat = 3.2 + smile * 1.4
                stroke(&c, Path { $0.move(to: pt(45.5, y)); $0.addQuadCurve(to: pt(54.5, y), control: pt(50, y + lift)) }, ink, 1.55)
            case "shizuku":
                // 雫：克制淡淡的浅笑
                stroke(&c, Path { $0.move(to: pt(47.2, y + 0.6)); $0.addQuadCurve(to: pt(52.8, y + 0.5), control: pt(50, y + 1.6 + smile * 0.9)) }, ink, 1.35)
            case "gonda":
                // 部长：自信微扬
                stroke(&c, Path { $0.move(to: pt(45.5, y + 0.8)); $0.addQuadCurve(to: pt(54.5, y - 0.5), control: pt(50.5, y + 2.4 + smile * 0.8)) }, ink, 1.5)
            case "gen":
                // 源大叔：豪爽笑意
                stroke(&c, Path { $0.move(to: pt(45.5, y + 0.2)); $0.addQuadCurve(to: pt(54.5, y + 0.2), control: pt(50, y + 3.0 + smile * 0.9)) }, ink, 1.6)
            default:
                stroke(&c, Path { $0.move(to: pt(46.0, y + 0.4)); $0.addQuadCurve(to: pt(54.0, y + 0.4), control: pt(50, y + 2.4 + smile * 1.0)) }, ink, 1.45)
            }
        }
    }

    // MARK: 小道具

    func props(_ c: inout GraphicsContext) {
    }

    func star(_ c: inout GraphicsContext, at p: CGPoint, r: CGFloat, col: Color) {
        var s = Path()
        for i in 0..<10 {
            let a = Double(i) * .pi / 5 - .pi / 2
            let rr = i % 2 == 0 ? r : r * 0.45
            let q = CGPoint(x: p.x + rr * cos(a), y: p.y + rr * sin(a))
            i == 0 ? s.move(to: q) : s.addLine(to: q)
        }
        s.closeSubpath()
        fill(&c, s, col)
    }
}

extension Color {
    /// 和另一种颜色按比例混合（用来做阴影/高光）
    func mix(_ o: Color, _ f: Double) -> Color {
        let a = rgbComponents, b = o.rgbComponents
        return Color(red: a.r * (1 - f) + b.r * f,
                     green: a.g * (1 - f) + b.g * f,
                     blue: a.b * (1 - f) + b.b * f)
    }
}

// MARK: - 角色说话：头像 + 气泡（日文台词 + 中文意思）

struct TownieSays: View {
    let t: Townie
    var expr: Expr = .neutral
    let line: Line
    var size: CGFloat = 56
    var showName = true
    var showAvatar = true
    /// 说话的人在气泡的哪一边（尖角朝那边指）
    var tail: Edge = .leading
    /// 尖角位置：0〜1 是沿边的比例，大于 1 是离起点的点数
    var tailAt: CGFloat = 0.5
    var speakOnTap = true

    var body: some View {
        HStack(alignment: .center, spacing: 4) {
            if showAvatar { TownieAvatar(t: t, expr: expr, size: size) }
            VStack(alignment: .leading, spacing: 3) {
                if showName { Text(t.name).font(.caption.weight(.heavy)).foregroundStyle(t.nameColor) }
                Text(line.ja).font(.custom(Theme.jpFont, size: size >= 60 ? 18 : 16).bold())
                    .foregroundStyle(GameColors.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text(line.zh).font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .comicBubble(tail: tail, at: tailAt)
            .id(line)
            .transition(.scale(scale: 0.85, anchor: tail == .leading ? .leading : tail == .top ? .top : .bottom).combined(with: .opacity))
            .contentShape(Rectangle())
            .onTapGesture { if speakOnTap { TownieVoice.shared.say(t, line) } }
            .help(speakOnTap ? L10n.tr("townieAvatar.3d6f0ecb", "点一下听{0}说", t.name) : "")
        }
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: line)
    }
}

/// 漫画式对话气泡：圆角框 + 平滑尖角，尖角指向说话的人
struct BubbleShape: Shape {
    var tail: Edge = .leading
    var at: CGFloat = 0.5
    var size: CGFloat = 10

    func path(in r: CGRect) -> Path {
        var box = r
        switch tail {
        case .leading: box.origin.x += size; box.size.width -= size
        case .trailing: box.size.width -= size
        case .top: box.origin.y += size; box.size.height -= size
        case .bottom: box.size.height -= size
        }
        let body = Path(roundedRect: box, cornerRadius: min(16, box.height / 2.2), style: .continuous)
        let horizontal = tail == .leading || tail == .trailing
        let len = horizontal ? box.height : box.width
        var pos = at > 1 ? at : len * at
        pos = min(max(pos, 18), len - 18)
        let half = min(7.5, len / 4)
        var t = Path()
        switch tail {
        case .leading:
            let y = box.minY + pos
            t.move(to: CGPoint(x: box.minX + 6, y: y - half))
            t.addQuadCurve(to: CGPoint(x: r.minX + 1.5, y: y + 1), control: CGPoint(x: box.minX - size * 0.25, y: y - half * 0.35))
            t.addQuadCurve(to: CGPoint(x: box.minX + 6, y: y + half), control: CGPoint(x: box.minX - size * 0.2, y: y + half * 0.55))
        case .trailing:
            let y = box.minY + pos
            t.move(to: CGPoint(x: box.maxX - 6, y: y - half))
            t.addQuadCurve(to: CGPoint(x: r.maxX - 1.5, y: y + 1), control: CGPoint(x: box.maxX + size * 0.25, y: y - half * 0.35))
            t.addQuadCurve(to: CGPoint(x: box.maxX - 6, y: y + half), control: CGPoint(x: box.maxX + size * 0.2, y: y + half * 0.55))
        case .top:
            let x = box.minX + pos
            t.move(to: CGPoint(x: x - half, y: box.minY + 6))
            t.addQuadCurve(to: CGPoint(x: x - 1, y: r.minY + 1.5), control: CGPoint(x: x - half * 0.35, y: box.minY - size * 0.25))
            t.addQuadCurve(to: CGPoint(x: x + half, y: box.minY + 6), control: CGPoint(x: x + half * 0.55, y: box.minY - size * 0.2))
        case .bottom:
            let x = box.minX + pos
            t.move(to: CGPoint(x: x - half, y: box.maxY - 6))
            t.addQuadCurve(to: CGPoint(x: x - 1, y: r.maxY - 1.5), control: CGPoint(x: x - half * 0.35, y: box.maxY + size * 0.25))
            t.addQuadCurve(to: CGPoint(x: x + half, y: box.maxY - 6), control: CGPoint(x: x + half * 0.55, y: box.maxY + size * 0.2))
        }
        t.closeSubpath()
        return body.union(t)
    }
}

extension View {
    /// 套上漫画气泡：柔和阴影 + 细描边
    func comicBubble(tail: Edge = .leading, at: CGFloat = 0.5, fill: Color = GameColors.panel) -> some View {
        let shape = BubbleShape(tail: tail, at: at)
        return self
            .padding(.horizontal, 14).padding(.vertical, 10)
            .padding(tail == .leading ? .leading : tail == .trailing ? .trailing : tail == .top ? .top : .bottom, shape.size)
            .background {
                ZStack {
                    shape.fill(fill)
                        .shadow(color: .black.opacity(0.22), radius: 5, y: 2)
                    shape.stroke(GameColors.ink.opacity(0.75), style: StrokeStyle(lineWidth: 1.8, lineJoin: .round))
                }
            }
    }
}

#if DEBUG
/// 调试：-auditSpeech 把题库里会朗读的日语逐条找内置录音，打印缺的句子后退出
enum SpeechAudit {
    @MainActor static func runIfRequested() {
        guard CommandLine.arguments.contains("-auditSpeech") else { return }
        let lib = ContentLibrary.shared
        var items: [String: ListeningLine] = [:]
        func add(_ t: String, _ npc: Townie) {
            guard QuestionView.speakable(t) else { return }
            let k = "\(npc.id)|\(t)"
            if items[k] == nil { items[k] = ListeningLine(speaker: npc.voiceSpeaker, text: t, voice: npc.id) }
        }
        let keys = lib.vocab.map(\.key) + lib.grammar.map(\.key) + lib.kanji.map(\.key)
        for k in keys {
            for _ in 0..<8 {
                guard let q = Planner.question(for: k) else { continue }
                let npc = Cast.host(for: q)
                // 和 QuestionView 一致：只有会显示朗读按钮的题干才算
                let zh = [.match, .translateZhJa].contains(q.kind) || (q.kind == .reorder && q.title != L10n.tr("moreQuestions.31b10efc", "假名拼词"))
                    || [L10n.tr("questions.b62a88ac", "说日语"), L10n.tr("questions.910ad1af", "选出对应的日语"), L10n.tr("moreQuestions.ae1e64a3", "选出日语句子"), L10n.tr("moreQuestions.06d2e548", "例句重组"), L10n.tr("moreQuestions.f56febe0", "部件拼字")].contains(q.title) || JapaneseText.looksChinese(q.prompt)
                let reveals = q.title.hasPrefix("問題1") || [L10n.tr("moreQuestions.31b10efc", "假名拼词"),L10n.tr("questions.03a1876b", "读音输入"), L10n.tr("questions.8ceb2290", "汉字词读音"), L10n.tr("questions.38dddcde", "读音判断"), L10n.tr("questions.910ad1af", "选出对应的日语"), L10n.tr("questions.cc0229e2", "汉字书写"), L10n.tr("questions.c838d10b", "形近字找茬")].contains(q.title)
                if !zh && !reveals { add(q.prompt, npc) }
                if q.kind == .match { q.pairs.forEach { add($0.left, npc) } }
                if q.kind == .speak { add(q.prompt, npc) }
            }
        }
        for l in lib.listening {
            for x in l.lines {
                let k = "\(x.voice ?? x.speaker)|\(x.text)"
                if items[k] == nil { items[k] = x }
            }
        }
        var miss: [String] = []
        for (_, line) in items where SpeechService.bundledURL(line) == nil { miss.append(line.text) }
        print("SPEECH_AUDIT total=\(items.count) missing=\(miss.count)")
        for m in miss { print("MISS " + m) }
        // -auditSpeech <文件>：把缺的句子写进文件，交给 Tools/voices/build_voices.py 补录
        if let i = CommandLine.arguments.firstIndex(of: "-auditSpeech"), i + 1 < CommandLine.arguments.count, !CommandLine.arguments[i + 1].hasPrefix("-") {
            let path = CommandLine.arguments[i + 1]
            // 和已有清单合并：已经补录过的句子也要留着，否则生成脚本会把它们的录音当成多余的删掉
            let old = (try? String(contentsOfFile: path, encoding: .utf8))?.split(separator: "\n").map(String.init) ?? []
            try? Set(old + miss).sorted().joined(separator: "\n").write(toFile: path, atomically: true, encoding: .utf8)
        }
        exit(0)
    }
}

/// 调试：-renderAvatars <输出.png> 把全部角色 × 表情画成一张图后退出
enum AvatarSheet {
    @MainActor static func renderIfRequested() {
        let args = CommandLine.arguments
        guard let i = args.firstIndex(of: "-renderAvatars"), i + 1 < args.count else { return }
        // -avatarT 秒数：画某一时刻的动作（默认 0.4 秒，正好在反应动作中间）
        let frameT = args.firstIndex(of: "-avatarT").flatMap { Double(args[safe: $0 + 1] ?? "") } ?? 0.4
        let exprs: [Expr] = [.neutral, .happy, .excited, .sad, .surprised, .smug]
        let sheet = VStack(alignment: .leading, spacing: 8) {
            ForEach(Cast.all) { t in
                HStack(alignment: .bottom, spacing: 10) {
                    ForEach(Array(exprs.enumerated()), id: \.offset) { _, e in
                        Canvas { ctx, sz in
                            ctx.scaleBy(x: sz.width / 100, y: sz.width / 100)
                            AvatarPainter(t: t, expr: e, pose: Pose(t: frameT, r: frameT, talking: false, seed: Pose.seed(t.id))).draw(&ctx)
                        }.frame(width: 120, height: 186)
                    }
                    Canvas { ctx, sz in
                        ctx.scaleBy(x: sz.width / 100, y: sz.width / 100)
                        AvatarPainter(t: t, expr: .neutral, pose: Pose(t: frameT, r: frameT, talking: true, seed: Pose.seed(t.id))).draw(&ctx)
                    }.frame(width: 40, height: 40)
                }
            }
        }
        .padding(10).background(Color(white: 0.12))
        let r = ImageRenderer(content: sheet)
        r.scale = 1
        #if os(macOS)
        if let img = r.nsImage, let tiff = img.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff),
           let png = rep.representation(using: .png, properties: [:]) {
            try? png.write(to: URL(fileURLWithPath: args[i + 1]))
        }
        #else
        try? r.uiImage?.pngData()?.write(to: URL(fileURLWithPath: args[i + 1]))
        #endif
        exit(0)
    }
}
#endif

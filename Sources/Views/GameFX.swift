import SwiftUI

// MARK: - 游戏化视觉效果（多邻国式：立体按钮、抖动、彩带、XP 飘字）

/// 立体“糖果”按钮：底部有一条深色厚边，按下时整体下沉
struct TileButtonStyle: ButtonStyle {
    var fill: Color = GameColors.tile
    var edge: Color = GameColors.edge
    var stroke: Color = GameColors.rim
    var radius: CGFloat = 14
    var depth: CGFloat = 4

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        configuration.label
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: radius).fill(GameColors.tile).offset(y: pressed ? 0 : depth)
                    RoundedRectangle(cornerRadius: radius).fill(edge).offset(y: pressed ? 0 : depth)
                    // 先铺不透明底色，半透明的着色才不会透出底下的厚边
                    RoundedRectangle(cornerRadius: radius).fill(GameColors.tile)
                    RoundedRectangle(cornerRadius: radius).fill(fill)
                    RoundedRectangle(cornerRadius: radius).strokeBorder(stroke, lineWidth: 2)
                }
            )
            .offset(y: pressed ? depth : 0)
            .padding(.bottom, depth)
            .animation(.easeOut(duration: 0.08), value: pressed)
    }
}

/// 大号主按钮（“继续”“检查”）
struct ChunkyButtonStyle: ButtonStyle {
    var color: Color
    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        configuration.label
            .font(.headline.weight(.heavy))
            .foregroundStyle(.white)
            .padding(.horizontal, 26).padding(.vertical, 4)
            .frame(minHeight: GameButtonMetrics.large)
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: 16, style: .continuous).fill(color).overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(.black.opacity(0.22))).offset(y: pressed ? 0 : 4)
                    RoundedRectangle(cornerRadius: 16, style: .continuous).fill(color)
                }
            )
            .offset(y: pressed ? 4 : 0)
            .padding(.bottom, 4)
            .animation(.easeOut(duration: 0.08), value: pressed)
            .onChange(of: pressed) { _, p in if p { SFX.play(.tap) } }
    }
}

/// 答错时左右抖动
struct Shake: GeometryEffect {
    var travel: CGFloat = 9
    var shakes: CGFloat = 3
    var animatableData: CGFloat
    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: travel * sin(animatableData * .pi * shakes * 2), y: 0))
    }
}

/// 彩带：开头一阵爆发，然后飘落消失
struct ConfettiView: View {
    struct Bit {
        var x: CGFloat, y: CGFloat, vx: CGFloat, vy: CGFloat, spin: Double, size: CGFloat, color: Color, shape: Int
    }
    @State private var bits: [Bit] = []
    @State private var start = Date()
    @State private var finished = false
    var duration: Double = 3.2

    static let colors: [Color] = [Theme.coral, Theme.gold, Theme.matcha, .blue, .purple, .pink, .orange, .teal]

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: finished)) { tl in
            Canvas { ctx, size in
                let t = tl.date.timeIntervalSince(start)
                guard t < duration else { return }
                let fade = t > duration - 0.8 ? (duration - t) / 0.8 : 1
                for b in bits {
                    let x = b.x * size.width + b.vx * t
                    let y = b.y * size.height + b.vy * t + 260 * t * t
                    var c = ctx
                    c.opacity = fade
                    c.translateBy(x: x, y: y)
                    c.rotate(by: .degrees(b.spin * t))
                    let r = CGRect(x: -b.size / 2, y: -b.size / 4, width: b.size, height: b.shape == 0 ? b.size / 2 : b.size)
                    c.fill(b.shape == 2 ? Path(ellipseIn: r) : Path(r), with: .color(b.color))
                }
            }
        }
        .allowsHitTesting(false)
        .onAppear {
            start = Date()
            finished = false
            bits = (0..<140).map { _ in
                Bit(x: .random(in: 0.2...0.8), y: .random(in: 0.15...0.35),
                    vx: .random(in: -320...320), vy: .random(in: -520 ... -120),
                    spin: .random(in: -540...540), size: .random(in: 7...13),
                    color: Self.colors.randomElement()!, shape: .random(in: 0...2))
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + duration + 0.1) { finished = true }
        }
    }
}

enum Praise {
    static let correct = ["素晴らしい！", L10n.tr("gameFX.c545086e", "正解！"), "その通り！", "完璧！", "いいね！", "さすが！", "お見事！"]
    static let wrong = ["惜しい！", "ドンマイ！", "もう一息！", L10n.tr("gameFX.315e57b0", "次は大丈夫！")]
}

// MARK: - 连对反馈

/// 连对里程碑（3、5、10…）时在屏幕中央爆出的大号连击字样 + 火花
struct ComboBurst: View {
    let combo: Int
    @State private var shown = false
    @State private var start = Date()
    @State private var finished = false
    @State private var sparks: [(angle: Double, speed: CGFloat, size: CGFloat, color: Color)] = []

    var color: Color { combo >= 10 ? .red : combo >= 5 ? .orange : Theme.gold }

    var body: some View {
        ZStack {
            // 火花向四周飞散
            TimelineView(.animation(minimumInterval: 1.0 / 30, paused: finished)) { tl in
                Canvas { ctx, size in
                    let t = tl.date.timeIntervalSince(start)
                    guard t < 1.1 else { return }
                    let c = CGPoint(x: size.width / 2, y: size.height / 2)
                    for s in sparks {
                        let d = s.speed * CGFloat(t) * (1.4 - CGFloat(t) * 0.5)
                        let p = CGPoint(x: c.x + cos(s.angle) * d, y: c.y + sin(s.angle) * d)
                        var g = ctx
                        g.opacity = max(0, 1 - t / 1.1)
                        g.fill(Path(ellipseIn: CGRect(x: p.x - s.size / 2, y: p.y - s.size / 2, width: s.size, height: s.size)), with: .color(s.color))
                    }
                }
            }
            .frame(width: 520, height: 360)
            // 光环
            Circle()
                .stroke(color.opacity(0.55), lineWidth: 10)
                .frame(width: 150, height: 150)
                .scaleEffect(shown ? 2.4 : 0.3)
                .opacity(shown ? 0 : 1)
            VStack(spacing: 0) {
                Text("🔥").font(.system(size: combo >= 10 ? 64 : 52))
                Text("\(combo)").font(.system(size: combo >= 10 ? 96 : 80, weight: .black, design: .rounded))
                    .foregroundStyle(LinearGradient(colors: [Theme.gold, color], startPoint: .top, endPoint: .bottom))
                    .shadow(color: color.opacity(0.8), radius: 14)
                Text(combo >= 10 ? L10n.tr("gameFX.569db31c", "連続正解！本気モード XP×1.5") : L10n.tr("gameFX.cedb5269", "連続正解！"))
                    .font(.custom(Theme.jpFont, size: 24).bold())
                    .foregroundStyle(color)
                    .padding(.horizontal, 14).padding(.vertical, 4)
                    .background(Capsule().fill(.regularMaterial))
            }
            .scaleEffect(shown ? 1 : 0.2)
            .rotationEffect(.degrees(shown ? 0 : -12))
        }
        .allowsHitTesting(false)
        .onAppear {
            start = Date()
            finished = false
            let cs: [Color] = [Theme.gold, .orange, .red, .yellow, .pink]
            sparks = (0..<(combo >= 10 ? 70 : 44)).map { _ in
                (Double.random(in: 0..<(2 * .pi)), CGFloat.random(in: 160...360), CGFloat.random(in: 5...11), cs.randomElement()!)
            }
            withAnimation(.spring(response: 0.38, dampingFraction: 0.55)) { shown = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { finished = true }
        }
    }
}

/// 连对 3 题以上时窗口四周发光，连得越多越亮，像“手感火热”（无全屏 blur，连击升级时闪亮一次）
struct ComboGlow: View {
    let combo: Int
    @State private var flash = false
    var body: some View {
        let level = min(1, Double(combo - 2) / 8)   // 3 连 → 0.125，10 连 → 1
        let c: Color = combo >= 10 ? .red : .orange
        let grad = LinearGradient(colors: [c.opacity(0.9), Theme.gold.opacity(0.7), c.opacity(0.9)], startPoint: .topLeading, endPoint: .bottomTrailing)
        ZStack {
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(grad, lineWidth: 6 + 6 * level)
                .opacity((0.18 + 0.25 * level) * (flash ? 1.35 : 1))
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(grad, lineWidth: 2 + 2.5 * level)
                .opacity((0.45 + 0.45 * level) * (flash ? 1.15 : 1))
        }
        .allowsHitTesting(false)
        .onAppear { triggerFlash() }
        .onChange(of: combo) { _, _ in triggerFlash() }
    }
    private func triggerFlash() {
        withAnimation(.easeOut(duration: 0.25)) { flash = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            withAnimation(.easeInOut(duration: 0.45)) { flash = false }
        }
    }
}

// MARK: - 游戏界面视觉系统（面板、按钮、背景、彩带标题）

extension Color {
}

enum GameColors {
    /// 页面底色：浅冷灰 / 深夜蓝
    static let bg = Color.dyn(Color.hex(0xF3F4F9), Color.hex(0x12141F))
    /// 卡片底色：纯白 / 深灰蓝
    static let panel = Color.dyn(Color.hex(0xFFFFFF), Color.hex(0x1D2030))
    /// 玻璃面板上叠的那层颜色和描边
    static let glassTint = Color.dyn(Color.hex(0xFFFFFF), Color.hex(0x161927))
    static let glassRim = Color.dyn(Color.hex(0xFFFFFF), Color.hex(0x5A6080))
    /// 卡片底边（扁平风只留一条很薄的同色系底边）
    static let edge = Color.dyn(Color.hex(0xE2E5EE), Color.hex(0x0B0C14))
    /// 卡片描边
    static let rim = Color.dyn(Color.hex(0xE8EAF2), Color.hex(0x2C3046))
    /// 进度条、圆环的底槽
    static let track = Color.dyn(Color.hex(0xD5D9E6), Color.hex(0x343A55))   // 玻璃面板上也要看得见
    /// 卡片里的小块：比卡片略灰
    static let tile = Color.dyn(Color.hex(0xF5F6FA), Color.hex(0x262A3D))
    static let ink = Color.dyn(Color.hex(0x1D2033), Color.hex(0xF2F3F8))
    /// 侧栏：纯色深海军蓝
    static let menuTop = Color(platform: Color.hex(0x1D2033))
    static let menuBottom = Color(platform: Color.hex(0x1D2033))
    static let cream = Color.dyn(Color.hex(0xFFFFFF), Color.hex(0x262A3D))
}

/// 卡片背景：纯色底 + 细描边 + 底部一条薄边（活力扁平）
struct GamePanelBackground: View {
    var radius: CGFloat = 20
    var fill: Color = GameColors.panel
    var depth: CGFloat = 3
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        if fill == GameColors.panel {
            // 默认面板：毛玻璃，背景图从后面透出来
            GlassShape(shape: shape)
        } else {
            GlassShape(shape: shape, color: fill)
        }
    }
}

private struct GlassOpacityKey: EnvironmentKey { static let defaultValue: Double = 0.5 }
private struct LowPowerAppearanceKey: EnvironmentKey { static let defaultValue: Bool = false }
private struct SceneAccentKey: EnvironmentKey { static let defaultValue: Color? = nil }
private struct SceneErrorAccentKey: EnvironmentKey { static let defaultValue: Color? = nil }

extension EnvironmentValues {
    var glassOpacity: Double {
        get { self[GlassOpacityKey.self] }
        set { self[GlassOpacityKey.self] = newValue }
    }
    var lowPowerAppearance: Bool {
        get { self[LowPowerAppearanceKey.self] }
        set { self[LowPowerAppearanceKey.self] = newValue }
    }
    var sceneAccent: Color? {
        get { self[SceneAccentKey.self] }
        set { self[SceneAccentKey.self] = newValue }
    }
    var sceneErrorAccent: Color? {
        get { self[SceneErrorAccentKey.self] }
        set { self[SceneErrorAccentKey.self] = newValue }
    }
}

/// 玻璃质感：通过 Environment 响应玻璃透明度、省电外观与场景色，不再直接订阅整个 UserStore
struct GlassShape<S: InsettableShape>: View {
    let shape: S
    var tint: Double = 0.42
    /// 带颜色的玻璃（例如选中项）；nil 是无色玻璃
    var color: Color? = nil
    @Environment(\.glassOpacity) private var glassOpacity
    @Environment(\.lowPowerAppearance) private var lowPowerAppearance
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.sceneAccent) private var envAccent
    var body: some View {
        let op = max(0.08, min(0.96, glassOpacity))
        let sceneAccent = envAccent ?? Theme.accent
        let simplified = lowPowerAppearance || reduceTransparency || ProcessInfo.processInfo.isLowPowerModeEnabled
        if simplified {
            ZStack {
                shape.fill(GameColors.panel.opacity(max(0.84, min(0.96, 0.72 + op * 0.24))))
                if let color {
                    shape.fill(color.opacity(0.14 + op * 0.12))
                } else {
                    shape.fill(sceneAccent.opacity(0.045))
                }
                shape.strokeBorder(
                    (color ?? sceneAccent).opacity(color == nil ? 0.22 : 0.35),
                    lineWidth: 0.9
                )
            }
        } else if #available(iOS 26, macOS 26, *) {
            ZStack {
                Color.clear
                    .glassEffect(color.map { Glass.regular.tint($0.opacity(0.26)) } ?? Glass.regular.tint(sceneAccent.opacity(0.08)), in: shape)
                    .opacity(min(1, 0.35 + op * 0.65))
                shape.fill((color ?? GameColors.glassTint).opacity(op * (color == nil ? 0.56 : 0.30)))
                if color == nil {
                    shape.fill(sceneAccent.opacity(0.05))
                }
            }
        } else {
            ZStack {
                shape.fill(.ultraThinMaterial).opacity(min(1, 0.30 + op * 0.70))
                shape.fill(GameColors.glassTint.opacity(op * 0.58))
                if let color {
                    shape.fill(color.opacity(0.18 + op * 0.18))
                } else {
                    shape.fill(sceneAccent.opacity(0.055))
                }
                shape.fill(LinearGradient(colors: [.white.opacity(0.22), .clear, .white.opacity(0.06)],
                                          startPoint: .topLeading, endPoint: .bottomTrailing))
                shape.strokeBorder(
                    LinearGradient(colors: [
                        color == nil ? sceneAccent.opacity(0.26) : .white.opacity(0.65),
                        .white.opacity(0.14),
                        .white.opacity(0.32)
                    ],
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    lineWidth: 0.9
                )
            }
            .shadow(color: .black.opacity(0.10), radius: 12, y: 5)
        }
    }
}

/// 火焰图标：出现时轻跳几下，不常驻 120Hz 空转
struct AnimatedFlame: View {
    var size: CGFloat = 16
    var hot: Bool = false
    @State private var flick = false
    var body: some View {
        Text("🔥")
            .font(.system(size: size))
            .scaleEffect(x: flick ? (hot ? 1.12 : 1.06) : 1, y: flick ? (hot ? 1.18 : 1.10) : 1, anchor: .bottom)
            .rotationEffect(.degrees(flick ? (hot ? 6 : 3) : 0), anchor: .bottom)
            .shadow(color: (hot ? Color.red : Color.orange).opacity(hot ? 0.55 : 0.32), radius: hot ? 5 : 2.5)
            .onAppear {
                withAnimation(.easeInOut(duration: hot ? 0.32 : 0.45).repeatCount(4, autoreverses: true)) {
                    flick = true
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + (hot ? 1.3 : 1.8)) { flick = false }
            }
    }
}

/// 无背景文字加一圈柔和阴影/光晕，在任意壁纸背景上都清晰可读（精简至 2 层阴影以降低离屏合成开销）
struct ReadableShadow: ViewModifier {
    var lightText: Bool = false
    @Environment(\.colorScheme) private var scheme
    func body(content: Content) -> some View {
        if lightText || scheme == .dark {
            content
                .shadow(color: .black.opacity(0.92), radius: 1.5, x: 0, y: 0.5)
                .shadow(color: .black.opacity(0.60), radius: 4.5, x: 0, y: 1)
        } else {
            content
                .shadow(color: .white.opacity(0.96), radius: 2.8, x: 0, y: 0)
                .shadow(color: .black.opacity(0.32), radius: 1.8, x: 0, y: 1)
        }
    }
}

extension View {
    /// 任意形状套上玻璃底
    func glass<S: InsettableShape>(_ shape: S, tint: Double = 0.42) -> some View {
        background(GlassShape(shape: shape, tint: tint))
    }
    /// 给没有背景卡片的文字加一圈清晰阴影
    func readableShadow(lightText: Bool = false) -> some View {
        modifier(ReadableShadow(lightText: lightText))
    }
}

/// 按钮统一高度（不含底部厚边）：不管文字、图标、头像，同一尺寸的按钮并排时一样高
enum GameButtonMetrics {
    static let large: CGFloat = 46
    static let regular: CGFloat = 36
    static let small: CGFloat = 26
}

/// 立体游戏按钮。主按钮用当前 tint 着色（兼容原来的 .tint(...) 写法），次按钮是奶油色小木牌
struct GameButtonStyle: ButtonStyle {
    var prominent = true
    func makeBody(configuration: Configuration) -> some View {
        GameButtonBody(configuration: configuration, prominent: prominent)
    }
}

private struct GameButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let prominent: Bool
    @Environment(\.isEnabled) private var enabled
    @Environment(\.controlSize) private var size
    @State private var hover = false

    var body: some View {
        let pressed = configuration.isPressed && enabled
        let large = size == .large || size == .extraLarge
        let small = size == .small || size == .mini
        let depth: CGFloat = large ? 4 : small ? 2 : 3
        let radius: CGFloat = large ? 16 : small ? 9 : 12
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        let destructive = configuration.role == .destructive
        configuration.label
            .font(large ? .headline.weight(.heavy) : small ? .caption.weight(.bold) : .callout.weight(.bold))
            .foregroundStyle(prominent ? AnyShapeStyle(Color.white) : destructive ? AnyShapeStyle(Color.red) : AnyShapeStyle(GameColors.ink))
            .padding(.horizontal, large ? 22 : small ? 9 : 14)
            .padding(.vertical, small ? 2 : 4)
            .frame(minHeight: large ? GameButtonMetrics.large : small ? GameButtonMetrics.small : GameButtonMetrics.regular)
            .background {
                ZStack {
                    if prominent {
                        shape.fill(.tint).overlay(shape.fill(Color.black.opacity(0.22))).offset(y: pressed ? 0 : depth)
                        shape.fill(.tint)
                    } else {
                        shape.fill(GameColors.edge).offset(y: pressed ? 0 : depth)
                        shape.fill(GameColors.panel)
                        shape.strokeBorder(GameColors.rim, lineWidth: 2)
                    }
                }
            }
            .brightness(hover && enabled && !pressed ? 0.05 : 0)
            .saturation(enabled ? 1 : 0)
            .opacity(enabled ? 1 : 0.5)
            .offset(y: pressed ? depth : 0)
            .padding(.bottom, depth)
            .contentShape(Rectangle())
            .onHover { hover = $0 }
            .onChange(of: pressed) { _, p in if p { SFX.play(.tap) } }
            .animation(.easeOut(duration: 0.08), value: pressed)
    }
}

extension ButtonStyle where Self == GameButtonStyle {
    static var game: GameButtonStyle { GameButtonStyle() }
    static var gameSecondary: GameButtonStyle { GameButtonStyle(prominent: false) }
}

/// 全局进度条：粗胶囊 + 高光，颜色跟随 .tint；不确定进度时仍用系统转圈
struct GameProgressStyle: ProgressViewStyle {
    func makeBody(configuration: Configuration) -> some View {
        if let f = configuration.fractionCompleted {
            VStack(alignment: .leading, spacing: 4) {
                configuration.label
                GameBar(value: f)
                configuration.currentValueLabel
            }
        } else {
            ProgressView(configuration).progressViewStyle(.circular)
        }
    }
}

struct GameBar: View {
    let value: Double
    var height: CGFloat = 12
    var body: some View {
        GeometryReader { geo in
            let v = min(1, max(0, value))
            ZStack(alignment: .leading) {
                Capsule().fill(GameColors.track)
                if v > 0 {
                    Capsule().fill(.tint)
                        .frame(width: max(height, geo.size.width * v))
                        .animation(.spring(response: 0.5, dampingFraction: 0.75), value: v)
                }
            }
        }
        .frame(height: height)
    }
}

/// 区块标题：彩色字 + 淡色胶囊底（活力扁平，取代原来的燕尾彩带）
struct RibbonTitle: View {
    let text: String
    var color: Color? = nil
    @Environment(\.colorScheme) private var scheme
    @Environment(\.sceneAccent) private var envAccent
    var body: some View {
        let c = color ?? envAccent ?? Theme.accent
        Text(text)
            .font(.custom(Theme.jpFont, size: 16).weight(.heavy))
            .foregroundStyle(scheme == .dark ? Color.white : c)
            .padding(.horizontal, 12).padding(.vertical, 5)
            .background(Capsule().fill(c.opacity(scheme == .dark ? 0.85 : 0.14)))
            .overlay {
                if scheme == .dark {
                    Capsule().strokeBorder(.white.opacity(0.22), lineWidth: 1)
                }
            }
    }
}

struct RibbonShape: Shape {
    func path(in r: CGRect) -> Path {
        let n: CGFloat = 10
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX - n, y: r.midY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX + n, y: r.midY))
        p.closeSubpath()
        return p
    }
}

/// 一天中的时段：背景天色、太阳月亮和窗灯都跟着变
enum DayPhase {
    case dawn, day, dusk, night
    static func now(dark: Bool, date: Date = Date()) -> DayPhase {
        if dark { return .night }
        switch Calendar.current.component(.hour, from: date) {
        case 5..<8: return .dawn
        case 8..<16: return .day
        case 16..<19: return .dusk
        default: return .night
        }
    }
    var sky: (UInt32, UInt32) {
        switch self {
        case .dawn: return (0xF6B9A6, 0xFFE8C4)
        case .day: return (0xBFE4F7, 0xFFF3DF)
        case .dusk: return (0xE7836F, 0xFFD08F)
        case .night: return (0x141833, 0x2A2250)
        }
    }
    /// 三层山（远 → 近）
    var hills: [UInt32] {
        switch self {
        case .dawn: return [0xD9B9B0, 0xB7C79A, 0x9DBB82]
        case .day: return [0xBFDDB0, 0xA5CF95, 0x8DC17D]
        case .dusk: return [0xC98A86, 0x9E8E6E, 0x7E8A5C]
        case .night: return [0x2E3561, 0x262C55, 0x1F2448]
        }
    }
}

/// 游戏场景背景：天空渐变 + 太阳/月亮 + 云或星星 + 三层远山 + 山上的小房子（夜里亮灯）
struct GameBackdrop: View {
    @Environment(\.colorScheme) private var scheme
    @ObservedObject private var store = UserStore.shared
    var body: some View {
        let _ = store.state.settings.scene
        // 有首页插画（Assets 里的 home_h / home_v）就铺插画，没有就用几团柔和的彩色光斑，让玻璃面板有东西可透
        GeometryReader { g in
            let portrait = g.size.height > g.size.width
            ZStack {
                GameColors.bg
                if let name = Self.art(portrait: portrait) {
                    Image(name).resizable().scaledToFill()
                        .frame(width: g.size.width, height: g.size.height).clipped()
                        .overlay(Color.black.opacity(scheme == .dark ? 0.5 : 0))
                } else {
                    let w = g.size.width, h = g.size.height
                    Circle().fill(Theme.accent.opacity(scheme == .dark ? 0.22 : 0.28)).frame(width: w * 0.9).blur(radius: 90).position(x: w * 0.05, y: h * 0.08)
                    Circle().fill(Theme.sky.opacity(scheme == .dark ? 0.22 : 0.30)).frame(width: w * 0.9).blur(radius: 100).position(x: w * 0.95, y: h * 0.45)
                    Circle().fill(Theme.gold.opacity(scheme == .dark ? 0.16 : 0.26)).frame(width: w * 0.8).blur(radius: 100).position(x: w * 0.2, y: h * 0.95)
                    Circle().fill(Theme.matcha.opacity(scheme == .dark ? 0.14 : 0.20)).frame(width: w * 0.6).blur(radius: 90).position(x: w * 0.75, y: h * 0.0)
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    /// 首页插画：竖屏优先 home_v，横屏优先 home_h，缺哪张用另一张
    static func art(portrait: Bool) -> String? {
        let order = portrait ? ["home_v", "home_h"] : ["home_h", "home_v"]
        return order.first { name in
            #if os(macOS)
            NSImage(named: name) != nil
            #else
            UIImage(named: name) != nil
            #endif
        }
    }

    static func c(_ v: UInt32) -> Color { Color(platform: Color.hex(v)) }

    static func paint(ctx: inout GraphicsContext, size: CGSize, phase: DayPhase) {
        let w = size.width, h = size.height
        let night = phase == .night
        ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(
            Gradient(colors: [c(phase.sky.0), c(phase.sky.1)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
        var rng = SplitMix(seed: 7)
        // 太阳 / 月亮
        switch phase {
        case .day, .dawn:
            let center = CGPoint(x: w * 0.86, y: phase == .dawn ? h * 0.42 : h * 0.13)
            for (r, a) in [(120.0, 0.12), (80.0, 0.2), (46.0, 1.0)] {
                ctx.fill(Path(ellipseIn: CGRect(x: center.x - r / 2, y: center.y - r / 2, width: r, height: r)),
                         with: .color(c(phase == .dawn ? 0xFFB37A : 0xFFE28A).opacity(a)))
            }
        case .dusk:
            let center = CGPoint(x: w * 0.78, y: h * 0.6)
            for (r, a) in [(220.0, 0.12), (140.0, 0.22), (80.0, 1.0)] {
                ctx.fill(Path(ellipseIn: CGRect(x: center.x - r / 2, y: center.y - r / 2, width: r, height: r)), with: .color(c(0xFF8A4C).opacity(a)))
            }
        case .night:
            let center = CGPoint(x: w * 0.85, y: h * 0.14)
            ctx.fill(Path(ellipseIn: CGRect(x: center.x - 60, y: center.y - 60, width: 120, height: 120)), with: .color(c(0xFFF4C8).opacity(0.08)))
            var moon = Path(ellipseIn: CGRect(x: center.x - 24, y: center.y - 24, width: 48, height: 48))
            moon = moon.subtracting(Path(ellipseIn: CGRect(x: center.x - 12, y: center.y - 32, width: 48, height: 48)))
            ctx.fill(moon, with: .color(c(0xFFF1B8)))
        }
        // 云或星星：位置固定（伪随机），不随重绘跳动
        if night {
            for _ in 0..<90 {
                let x = rng.next() * w, y = rng.next() * h * 0.7, s = 1 + rng.next() * 2
                ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: s, height: s)), with: .color(.white.opacity(0.25 + rng.next() * 0.5)))
            }
        } else {
            let cloud = phase == .dusk ? c(0xFFE3C8) : phase == .dawn ? c(0xFFF0E6) : .white
            for _ in 0..<7 {
                let x = rng.next() * w, y = 30 + rng.next() * h * 0.35, s = 50 + rng.next() * 70
                var g = ctx
                g.opacity = 0.75
                for (dx, dy, k) in [(0.0, 0.0, 1.0), (0.55, -0.25, 0.8), (1.05, 0.05, 0.75), (-0.5, 0.1, 0.7)] {
                    let r = s * k
                    g.fill(Path(ellipseIn: CGRect(x: x + dx * s, y: y + dy * s, width: r * 1.3, height: r * 0.8)), with: .color(cloud))
                }
            }
        }
        // 三层远山
        let layers: [(Double, Double, Double)] = [(0.72, 38, 0.006), (0.80, 30, 0.009), (0.88, 22, 0.013)]
        func ridge(_ i: Int, _ x: Double) -> Double {
            let l = layers[i]
            return h * l.0 - l.1 * sin(x * l.2 + Double(i) * 1.7) - l.1 * 0.5 * sin(x * l.2 * 2.3 + Double(i))
        }
        for i in 0..<3 {
            var p = Path()
            p.move(to: CGPoint(x: 0, y: h))
            var x = 0.0
            while x <= w + 10 { p.addLine(to: CGPoint(x: x, y: ridge(i, x))); x += 8 }
            p.addLine(to: CGPoint(x: w, y: h))
            p.closeSubpath()
            ctx.fill(p, with: .color(c(phase.hills[i]).opacity(night ? 0.9 : 0.6)))
            // 中间那层山上的小房子
            if i == 1 {
                var hr = SplitMix(seed: 42)
                let n = max(4, Int(w / 150))
                for k in 0..<n {
                    let hx = (Double(k) + 0.3 + hr.next() * 0.4) * w / Double(n)
                    let s = 16 + hr.next() * 10
                    let base = ridge(1, hx) + 4
                    let body = CGRect(x: hx - s / 2, y: base - s * 0.8, width: s, height: s * 0.8)
                    let wall = night ? c(0x2B3160) : c(phase == .dusk ? 0xE9CDB0 : 0xFFF6E8)
                    let roofC = night ? c(0x1A1E3C) : [c(0xC8434B), c(0x3E5C9A), c(0x5F8F55)][k % 3]
                    ctx.fill(Path(body), with: .color(wall.opacity(night ? 1 : 0.85)))
                    var roof = Path()
                    roof.move(to: CGPoint(x: body.minX - 3, y: body.minY))
                    roof.addLine(to: CGPoint(x: hx, y: body.minY - s * 0.55))
                    roof.addLine(to: CGPoint(x: body.maxX + 3, y: body.minY))
                    roof.closeSubpath()
                    ctx.fill(roof, with: .color(roofC.opacity(night ? 1 : 0.85)))
                    let win = CGRect(x: hx - s * 0.16, y: body.minY + s * 0.22, width: s * 0.32, height: s * 0.28)
                    if night || phase == .dusk {
                        // 窗灯：外面一圈光晕
                        let glow = c(0xFFD36B)
                        ctx.fill(Path(ellipseIn: win.insetBy(dx: -s * 0.4, dy: -s * 0.4)), with: .color(glow.opacity(night ? 0.18 : 0.1)))
                        ctx.fill(Path(win), with: .color(glow))
                    } else {
                        ctx.fill(Path(win), with: .color(c(0x8FB8D8)))
                    }
                }
            }
        }
    }
}

/// 固定种子的伪随机数（返回 0..<1）
struct SplitMix {
    var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> Double {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        z ^= z >> 31
        return Double(z >> 11) / Double(1 << 53)
    }
}

/// 首页的对话：头像 + 漫画气泡（名字贴在气泡左上角）
struct RPGDialog: View {
    let t: Townie
    var expr: Expr = .happy
    let text: String
    var body: some View {
        HStack(alignment: .center, spacing: 4) {
            TownieAvatar(t: t, expr: expr, size: 78)
            VStack(alignment: .leading, spacing: 4) {
                Text(t.name)
                    .font(.custom(Theme.jpFont, size: 13).weight(.heavy))
                    .foregroundStyle(t.nameColor)
                Text(text)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(GameColors.ink)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .comicBubble(tail: .leading)
        }
    }
}

/// 顶部资源栏的一个小块（像游戏里的金币/体力显示）
struct HUDChip<Content: View>: View {
    var color: Color = GameColors.panel
    @ViewBuilder var content: Content
    @Environment(\.isCompact) private var compact
    var body: some View {
        HStack(spacing: compact ? 4 : 6) { content }
            .font(.system(size: compact ? 12 : 14, weight: .heavy, design: .rounded).monospacedDigit())
            .foregroundStyle(GameColors.ink)
            .lineLimit(1)
            .padding(.horizontal, compact ? 8 : 12).padding(.vertical, compact ? 4 : 6)
            .background {
                if color == GameColors.panel { GlassShape(shape: Capsule(), tint: 0.5) } else { Capsule().fill(color) }
            }
    }
}

extension View {
    /// 系统列表/表格去掉白底，装进游戏面板
    func gamePanelList() -> some View {
        self
            .scrollContentBackground(.hidden)
            .padding(6)
            .background(GamePanelBackground(radius: 16))
            .padding(.bottom, 5)
    }
}

/// 替代 .plain：外观不变，加轻微按压缩放
struct GamePlainButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { GamePlainBody(configuration: configuration) }
}
private struct GamePlainBody: View {
    let configuration: ButtonStyleConfiguration
    @Environment(\.isEnabled) private var enabled
    var body: some View {
        configuration.label
            .contentShape(Rectangle())
            .scaleEffect(configuration.isPressed && enabled ? 0.97 : 1)
            .animation(.easeOut(duration: 0.08), value: configuration.isPressed)
    }
}

/// 替代 .borderless：文字用 tint 着色（删除类为红色）
struct GameLinkButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { GameLinkBody(configuration: configuration) }
}
private struct GameLinkBody: View {
    let configuration: ButtonStyleConfiguration
    @Environment(\.isEnabled) private var enabled
    var body: some View {
        configuration.label
            .foregroundStyle(configuration.role == .destructive ? AnyShapeStyle(Color.red) : AnyShapeStyle(.tint))
            .fontWeight(.semibold)
            .opacity(enabled ? (configuration.isPressed ? 0.55 : 1) : 0.4)
            .contentShape(Rectangle())
    }
}

extension ButtonStyle where Self == GamePlainButtonStyle {
    static var gamePlain: GamePlainButtonStyle { GamePlainButtonStyle() }
}
extension ButtonStyle where Self == GameLinkButtonStyle {
    static var gameLink: GameLinkButtonStyle { GameLinkButtonStyle() }
}

/// 页面切换转场：一排云从右向左飘过
struct CloudWipe: View {
    @State private var go = false
    @State private var done = false
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let c = scheme == .dark ? Color(platform: Color.hex(0x3A3F6E)) : Color.white
            ZStack {
                ForEach(0..<9, id: \.self) { i in
                    let r = h * (0.28 + 0.06 * Double((i * 7) % 5))
                    Circle().fill(c)
                        .frame(width: r, height: r)
                        .position(x: w * 0.5 + CGFloat((i * 37) % 60) - 30 + CGFloat(i % 2) * r * 0.3,
                                  y: h * (Double(i) / 8.0))
                }
                Rectangle().fill(c).frame(width: w * 0.35, height: h).position(x: w * 0.5, y: h / 2)
            }
            .shadow(color: .black.opacity(0.08), radius: 10)
            .offset(x: go ? -w * 1.3 : w * 1.3)
        }
        .opacity(done ? 0 : 1)
        .allowsHitTesting(false)
        .onAppear {
            withAnimation(.easeInOut(duration: 0.55)) { go = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { done = true }
        }
    }
}


/// 宝箱：未通关时显示木纹宝箱；通关打开后隐藏箱子，只保留奖杯与金光
struct TreasureChest: View {
    let open: Bool
    var size: CGFloat = 60
    @State private var wobble = false
    @State private var shown = false
    @State private var spin = false

    private var goldMetal: LinearGradient {
        LinearGradient(colors: [
            Color(platform: Color.hex(0xFFF0B3)),
            Color(platform: Color.hex(0xE8B43C)),
            Color(platform: Color.hex(0xB37A18)),
            Color(platform: Color.hex(0xF5D26B))
        ], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    var body: some View {
        ZStack {
            if open {
                Ellipse()
                    .fill(.black.opacity(0.20))
                    .frame(width: size * 0.58, height: size * 0.13)
                    .blur(radius: 2)
                    .offset(y: size * 0.36)

                ForEach(0..<10, id: \.self) { i in
                    Capsule().fill(LinearGradient(colors: [Theme.gold.opacity(0.65), Theme.gold.opacity(0)], startPoint: .bottom, endPoint: .top))
                        .frame(width: size * 0.10, height: size * 0.78)
                        .offset(y: -size * 0.36)
                        .rotationEffect(.degrees(Double(i) * 36))
                }
                .rotationEffect(.degrees(spin ? 36 : 0))
                .animation(.easeOut(duration: 1.4), value: spin)
                .opacity(shown ? 1 : 0)

                Text("🏆")
                    .font(.system(size: size * 0.68))
                    .shadow(color: Theme.gold.opacity(0.75), radius: 8)
                    .scaleEffect(shown ? 1 : 0.65)
                    .opacity(shown ? 1 : 0)
            } else {
                Ellipse()
                    .fill(.black.opacity(0.26))
                    .frame(width: size * 0.92, height: size * 0.16)
                    .blur(radius: 2)
                    .offset(y: size * 0.45)

                ZStack {
                    RoundedRectangle(cornerRadius: size * 0.09, style: .continuous)
                        .fill(Color(platform: Color.hex(0x3D200C)))
                        .offset(y: size * 0.04)
                    RoundedRectangle(cornerRadius: size * 0.09, style: .continuous)
                        .fill(LinearGradient(colors: [
                            Color(platform: Color.hex(0xA8602D)),
                            Color(platform: Color.hex(0x7B421B)),
                            Color(platform: Color.hex(0x522A10))
                        ], startPoint: .top, endPoint: .bottom))
                    VStack(spacing: size * 0.13) {
                        Rectangle().fill(.black.opacity(0.24)).frame(height: 1)
                        Rectangle().fill(.black.opacity(0.24)).frame(height: 1)
                    }
                    HStack {
                        Rectangle().fill(goldMetal).frame(width: size * 0.10)
                        Spacer()
                        Rectangle().fill(goldMetal).frame(width: size * 0.10)
                    }
                    .padding(.horizontal, size * 0.12)
                    VStack {
                        HStack {
                            Circle().fill(Color(platform: Color.hex(0xFFF4C8))).frame(width: size * 0.05)
                            Spacer()
                            Circle().fill(Color(platform: Color.hex(0xFFF4C8))).frame(width: size * 0.05)
                        }
                        Spacer()
                        HStack {
                            Circle().fill(Color(platform: Color.hex(0xFFF4C8))).frame(width: size * 0.05)
                            Spacer()
                            Circle().fill(Color(platform: Color.hex(0xFFF4C8))).frame(width: size * 0.05)
                        }
                    }
                    .padding(.horizontal, size * 0.145)
                    .padding(.vertical, size * 0.07)
                    RoundedRectangle(cornerRadius: size * 0.09, style: .continuous)
                        .strokeBorder(goldMetal, lineWidth: size * 0.055)
                    VStack {
                        Rectangle().fill(.black.opacity(0.35)).frame(height: size * 0.05)
                        Spacer()
                    }
                    ZStack {
                        RoundedRectangle(cornerRadius: size * 0.05, style: .continuous)
                            .fill(Color(platform: Color.hex(0x7A4E0D)))
                            .offset(y: size * 0.025)
                        RoundedRectangle(cornerRadius: size * 0.05, style: .continuous)
                            .fill(goldMetal)
                            .overlay(RoundedRectangle(cornerRadius: size * 0.05, style: .continuous).strokeBorder(.white.opacity(0.55), lineWidth: 0.8))
                        VStack(spacing: 0) {
                            Circle().fill(Color(platform: Color.hex(0x3B1F0B))).frame(width: size * 0.065)
                            Rectangle().fill(Color(platform: Color.hex(0x3B1F0B))).frame(width: size * 0.032, height: size * 0.06).offset(y: -1)
                        }
                    }
                    .frame(width: size * 0.20, height: size * 0.24)
                    .offset(y: -size * 0.13)
                }
                .frame(width: size * 0.90, height: size * 0.50)
                .offset(y: size * 0.20)

                ZStack {
                    let lidShape = UnevenRoundedRectangle(topLeadingRadius: size * 0.24, bottomLeadingRadius: 2, bottomTrailingRadius: 2, topTrailingRadius: size * 0.24)
                    lidShape.fill(LinearGradient(colors: [
                        Color(platform: Color.hex(0xD99252)),
                        Color(platform: Color.hex(0xA65F2A)),
                        Color(platform: Color.hex(0x6D3916))
                    ], startPoint: .top, endPoint: .bottom))
                    Capsule()
                        .fill(.white.opacity(0.24))
                        .frame(width: size * 0.72, height: size * 0.05)
                        .offset(y: -size * 0.08)
                    HStack {
                        Rectangle().fill(goldMetal).frame(width: size * 0.10)
                        Spacer()
                        Rectangle().fill(goldMetal).frame(width: size * 0.10)
                    }
                    .padding(.horizontal, size * 0.12)
                    lidShape.strokeBorder(goldMetal, lineWidth: size * 0.055)
                }
                .frame(width: size * 0.94, height: size * 0.30)
                .offset(y: -size * 0.15)
            }
        }
        .frame(width: size, height: size)
        .rotationEffect(.degrees(wobble ? 6 : 0), anchor: .bottom)
        .onAppear {
            if open {
                withAnimation(.spring(response: 0.48, dampingFraction: 0.62)) { shown = true }
                spin = true
            }
        }
    }
}

// MARK: - 游戏风格的系统控件

/// 页签式选择器（替代分段选择器）：选中的一格是立体的彩色块，切换时滑过去
struct GameSegmented<T: Hashable>: View {
    var label: String? = nil
    @Binding var selection: T
    let options: [(String, T)]
    @Namespace private var ns

    var body: some View {
        HStack(spacing: 8) {
            if let label { Text(label).font(.callout.weight(.bold)).foregroundStyle(.secondary).fixedSize() }
            HStack(spacing: 3) {
                ForEach(options.indices, id: \.self) { i in
                    let on = options[i].1 == selection
                    Button {
                        guard !on else { return }
                        SFX.play(.tap)
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) { selection = options[i].1 }
                    } label: {
                        Text(options[i].0)
                            .font(.system(size: 13, weight: .heavy, design: .rounded))
                            .lineLimit(1).minimumScaleFactor(0.8)
                            .foregroundStyle(on ? AnyShapeStyle(Color.white) : AnyShapeStyle(GameColors.ink.opacity(0.75)))
                            .padding(.horizontal, 10).padding(.vertical, 5)
                            .frame(maxWidth: .infinity)
                            .background {
                                if on {
                                    ZStack {
                                        RoundedRectangle(cornerRadius: 9, style: .continuous).fill(.tint).overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(.black.opacity(0.3))).offset(y: 2.5)
                                        RoundedRectangle(cornerRadius: 9, style: .continuous).fill(.tint)
                                    }
                                    .matchedGeometryEffect(id: "sel", in: ns)
                                }
                            }
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.gamePlain)
                }
            }
            .padding(4).padding(.bottom, 2)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(GameColors.track))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(GameColors.rim, lineWidth: 1.5))
        }
    }
}

/// 输入框：奶油色底、粗描边，获得焦点时描边变成朱色并发光
struct GameTextFieldStyle: TextFieldStyle {
    func _body(configuration: TextField<Self._Label>) -> some View {
        GameFieldBody(field: configuration)
    }
}

private struct GameFieldBody<F: View>: View {
    let field: F
    @FocusState private var focused: Bool
    @Environment(\.sceneAccent) private var envAccent
    @ObservedObject private var store = UserStore.shared
    var body: some View {
        let _ = store.state.settings.scene
        let accent = envAccent ?? Theme.accent
        field
            .textFieldStyle(.plain)
            .focused($focused)
            .padding(.horizontal, 12).padding(.vertical, 8)
            .background {
                RoundedRectangle(cornerRadius: 12, style: .continuous).fill(GameColors.tile)
            }
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(focused ? accent : GameColors.rim, lineWidth: focused ? 2.5 : 2))
            .animation(.easeOut(duration: 0.15), value: focused)
    }
}

/// 开关：跟随当前主题色的胶囊 + 会滑动的白色圆钮
struct GameToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack {
            configuration.label
            Spacer(minLength: 8)
            Button {
                SFX.play(.tap)
                withAnimation(.spring(response: 0.28, dampingFraction: 0.7)) { configuration.isOn.toggle() }
            } label: {
                ZStack(alignment: configuration.isOn ? .trailing : .leading) {
                    Capsule().fill(configuration.isOn ? AnyShapeStyle(.tint) : AnyShapeStyle(GameColors.track))
                        .overlay(
                            Capsule().strokeBorder(configuration.isOn ? AnyShapeStyle(.tint) : AnyShapeStyle(GameColors.rim), lineWidth: 1.5)
                                .opacity(configuration.isOn ? 0.6 : 1)
                        )
                    Circle().fill(.white)
                        .overlay(Circle().strokeBorder(.black.opacity(0.08), lineWidth: 1))
                        .shadow(color: .black.opacity(0.25), radius: 1, y: 1.5)
                        .padding(3)
                        .overlay(Text(configuration.isOn ? "✓" : "").font(.system(size: 9, weight: .black)).foregroundStyle(.tint))
                }
                .frame(width: 44, height: 24)
            }
            .buttonStyle(.gamePlain)
        }
    }
}

// MARK: - 连胜火焰弹框（点击提示 / 连胜增长炫酷庆祝动画）

struct StreakModalView: View {
    let fromStreak: Int
    let toStreak: Int
    let celebrating: Bool
    let close: () -> Void
    var goStudy: (() -> Void)? = nil

    @EnvironmentObject var store: UserStore
    @Environment(\.isCompact) private var compact

    @State private var cardIn = false
    @State private var shownStreak: Int = 0
    @State private var ignited = false
    @State private var shockwave = false
    @State private var numberPop = false
    @State private var deltaShown = false
    @State private var raySpin = false
    @State private var pulse = false
    @State private var emberStart = Date()
    @State private var embersDone = false
    @State private var embers: [Ember] = []
    @State private var sharePayload: ShareCardPayload?

    private struct Ember {
        let angle: Double
        let speed: CGFloat
        let lift: CGFloat
        let size: CGFloat
        let color: Color
        let delay: Double
        let diamond: Bool
    }

    private var studied: Bool { celebrating || store.state.lastStudyDay == UserStore.todayKey }
    private var delta: Int { max(1, toStreak - fromStreak) }
    private var isMilestone: Bool { celebrating && StreakInfo.milestones.contains(toStreak) }

    private var nextMilestone: (prev: Int, target: Int)? {
        let cur = max(toStreak, store.state.streak)
        guard let target = StreakInfo.milestones.first(where: { $0 > cur }) else { return nil }
        let prev = StreakInfo.milestones.last(where: { $0 <= cur }) ?? 0
        return (prev, target)
    }

    private var fireGradient: LinearGradient {
        LinearGradient(
            colors: studied
                ? [Color(platform: Color.hex(0xFFE066)), Color(platform: Color.hex(0xFF8C1A)), Color(platform: Color.hex(0xFF3B30))]
                : [Color.secondary.opacity(0.85), Color.secondary.opacity(0.6)],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    var body: some View {
        ZStack {
            // 深色背景幕布 + 暖色环境光
            Color.black.opacity(cardIn ? 0.62 : 0)
                .ignoresSafeArea()
                .onTapGesture { dismiss() }

            if studied {
                RadialGradient(
                    colors: [
                        Color.orange.opacity(ignited ? 0.42 : 0.16),
                        Color.red.opacity(ignited ? 0.18 : 0.04),
                        Color.clear
                    ],
                    center: .center,
                    startRadius: 20,
                    endRadius: compact ? 260 : 340
                )
                .ignoresSafeArea()
                .allowsHitTesting(false)
                .scaleEffect(ignited ? 1.15 : 0.75)
            }

            // 里程碑全屏彩带
            if isMilestone && ignited {
                ConfettiView(duration: 3.0)
                    .ignoresSafeArea()
            }

            // 主弹框卡片
            VStack(spacing: 14) {
                // 顶部状态徽章 + 关闭按钮
                HStack {
                    HStack(spacing: 5) {
                        Text(celebrating ? "⚡" : (studied ? "🔥" : "⏳"))
                            .font(.caption)
                        Text(statusBadgeText)
                            .font(.system(size: 12, weight: .heavy, design: .rounded))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 11).padding(.vertical, 5)
                    .background(
                        Capsule().fill(
                            celebrating
                                ? LinearGradient(colors: [.orange, .red], startPoint: .leading, endPoint: .trailing)
                                : studied
                                    ? LinearGradient(colors: [Theme.gold, .orange], startPoint: .leading, endPoint: .trailing)
                                    : LinearGradient(colors: [Color.orange.opacity(0.85), Color(platform: Color.hex(0xD9534F))], startPoint: .leading, endPoint: .trailing)
                        )
                    )
                    .shadow(color: Color.orange.opacity(0.45), radius: 6, y: 2)

                    Spacer()

                    Button { dismiss() } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 11, weight: .black))
                            .foregroundStyle(.secondary)
                            .frame(width: 28, height: 28)
                            .background(Circle().fill(GameColors.tile))
                    }
                    .buttonStyle(.gamePlain)
                    .keyboardShortcut(.escape, modifiers: [])
                }

                // 火焰核心舞台（光束 + 冲击波 + 火星粒子 + 大火焰）
                ZStack {
                    if studied {
                        // 12 道旋转光芒
                        ZStack {
                            ForEach(0..<12, id: \.self) { i in
                                Capsule()
                                    .fill(
                                        LinearGradient(
                                            colors: [Theme.gold.opacity(ignited ? 0.65 : 0.25), Color.orange.opacity(0)],
                                            startPoint: .bottom,
                                            endPoint: .top
                                        )
                                    )
                                    .frame(width: celebrating ? 9 : 7, height: celebrating ? 78 : 58)
                                    .offset(y: celebrating ? -54 : -42)
                                    .rotationEffect(.degrees(Double(i) * 30))
                            }
                        }
                        .rotationEffect(.degrees(raySpin ? 360 : 0))
                        .scaleEffect(ignited ? 1.08 : 0.65)
                        .opacity(ignited ? 1 : 0.45)

                        // 双层扩散冲击波（增长点燃瞬间爆发）
                        if celebrating {
                            Circle()
                                .stroke(
                                    LinearGradient(colors: [Theme.gold, .orange, .red], startPoint: .top, endPoint: .bottom),
                                    lineWidth: shockwave ? 1.5 : 8
                                )
                                .frame(width: 96, height: 96)
                                .scaleEffect(shockwave ? 2.5 : 0.35)
                                .opacity(shockwave ? 0 : 0.95)

                            Circle()
                                .stroke(Theme.gold.opacity(0.8), lineWidth: shockwave ? 1 : 5)
                                .frame(width: 78, height: 78)
                                .scaleEffect(shockwave ? 2.1 : 0.45)
                                .opacity(shockwave ? 0 : 0.85)
                        }

                        // 火焰核心辉光
                        Circle()
                            .fill(
                                RadialGradient(
                                    colors: [Theme.gold.opacity(0.55), Color.orange.opacity(0.28), Color.clear],
                                    center: .center,
                                    startRadius: 8,
                                    endRadius: 68
                                )
                            )
                            .frame(width: 136, height: 136)
                            .scaleEffect(pulse ? 1.12 : 0.94)
                    }

                    // 飞溅的火星 / 粒子动画（结束后自动暂停，零后台空转）
                    if celebrating && !embers.isEmpty {
                        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: embersDone)) { tl in
                            Canvas { ctx, size in
                                let elapsed = tl.date.timeIntervalSince(emberStart)
                                guard elapsed < 2.6 else { return }
                                let c = CGPoint(x: size.width / 2, y: size.height / 2 + 8)
                                for e in embers {
                                    let t = elapsed - e.delay
                                    guard t > 0, t < 1.9 else { continue }
                                    let p = t / 1.9
                                    let dist = e.speed * CGFloat(t) * (1.25 - 0.38 * CGFloat(p))
                                    let x = c.x + cos(e.angle) * dist
                                    let y = c.y + sin(e.angle) * dist - e.lift * CGFloat(t * t)
                                    let s = e.size * CGFloat(max(0.2, 1 - p * 0.75))
                                    var g = ctx
                                    g.opacity = max(0, (1 - p) * (p < 0.12 ? p / 0.12 : 1))
                                    if e.diamond {
                                        g.translateBy(x: x, y: y)
                                        g.rotate(by: .degrees(45 + t * 180))
                                        g.fill(Path(CGRect(x: -s / 2, y: -s / 2, width: s, height: s)), with: .color(e.color))
                                    } else {
                                        g.fill(Path(ellipseIn: CGRect(x: x - s / 2, y: y - s / 2, width: s, height: s)), with: .color(e.color))
                                    }
                                }
                            }
                        }
                        .frame(width: 300, height: 210)
                        .allowsHitTesting(false)
                    }

                    // 巨大火焰本体
                    Text("🔥")
                        .font(.system(size: celebrating ? 82 : 70))
                        .grayscale(studied ? 0 : 0.92)
                        .opacity(studied ? 1 : 0.72)
                        .scaleEffect(flameScale, anchor: .bottom)
                        .rotationEffect(.degrees(pulse && studied ? 3 : -2), anchor: .bottom)
                        .shadow(color: studied ? Color.orange.opacity(ignited ? 0.95 : 0.5) : .clear, radius: ignited ? 22 : 10, y: 2)
                        .shadow(color: studied && ignited ? Color.red.opacity(0.65) : .clear, radius: 10, y: 4)
                }
                .frame(height: celebrating ? 132 : 112)

                // 大号连胜天数 + 增长 +1 浮标
                VStack(spacing: 4) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text("\(shownStreak)")
                            .font(.system(size: celebrating ? 62 : 52, weight: .black, design: .rounded).monospacedDigit())
                            .foregroundStyle(fireGradient)
                            .contentTransition(.numericText(countsDown: false))
                            .scaleEffect(numberPop ? 1.28 : 1.0)
                            .shadow(color: studied ? Color.orange.opacity(numberPop ? 0.75 : 0.28) : .clear, radius: numberPop ? 14 : 4, y: 2)
                        Text(L10n.tr("streak.daysUnit", "天连胜"))
                            .font(.system(size: 18, weight: .heavy, design: .rounded))
                            .foregroundStyle(studied ? Color.orange : .secondary)
                    }
                    .overlay(alignment: .topTrailing) {
                        if celebrating && deltaShown {
                            Text("+\(delta)")
                                .font(.system(size: 14, weight: .black, design: .rounded))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 8).padding(.vertical, 3)
                                .background(Capsule().fill(LinearGradient(colors: [Theme.gold, .orange, .red], startPoint: .topLeading, endPoint: .bottomTrailing)))
                                .shadow(color: .orange.opacity(0.6), radius: 6, y: 2)
                                .offset(x: 22, y: -10)
                                .transition(.asymmetric(
                                    insertion: .scale(scale: 0.2).combined(with: .offset(y: 18)).combined(with: .opacity),
                                    removal: .opacity
                                ))
                        }
                    }

                    Text(headlineText)
                        .font(.custom(Theme.jpFont, size: 17).weight(.heavy))
                        .foregroundStyle(GameColors.ink)
                        .multilineTextAlignment(.center)

                    Text(detailText)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }

                // 里程碑奖励横幅
                if isMilestone {
                    HStack(spacing: 8) {
                        Text("🧿").font(.title3)
                        Text(L10n.tr("streak.milestoneReward", "达成 {0} 天里程碑！额外获得 1 个断签御守", toStreak))
                            .font(.caption.weight(.heavy))
                            .foregroundStyle(Color(platform: Color.hex(0x9E5A00)))
                    }
                    .padding(.horizontal, 14).padding(.vertical, 8)
                    .frame(maxWidth: .infinity)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.gold.opacity(0.24)))
                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Theme.gold.opacity(0.7), lineWidth: 1.5))
                }

                // 本周 7 天打卡点
                WeekDots()
                    .padding(.vertical, 6)
                    .padding(.horizontal, 12)
                    .frame(maxWidth: .infinity)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(GameColors.tile))

                // 历史最长 + 断签御守
                HStack(spacing: 10) {
                    streakStatTile(
                        icon: "🏆",
                        title: L10n.tr("streak.best", "历史最长"),
                        value: L10n.tr("streak.daysCount", "{0} 天", max(store.state.bestStreak, toStreak)),
                        sub: nil
                    )
                    streakStatTile(
                        icon: "🧿",
                        title: L10n.tr("streak.omamori", "断签御守"),
                        value: L10n.tr("streak.omamoriCount", "{0} 个", store.state.omamori),
                        sub: L10n.tr("streak.omamoriNote", "漏签 1 天自动守护")
                    )
                }

                // 下一个里程碑进度条
                if let m = nextMilestone {
                    let cur = max(toStreak, store.state.streak)
                    let progress = Double(max(0, cur - m.prev)) / Double(max(1, m.target - m.prev))
                    VStack(alignment: .leading, spacing: 5) {
                        HStack {
                            Text(L10n.tr("streak.nextMilestone", "距离 {0} 天里程碑", m.target))
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text(L10n.tr("streak.daysLeft", "还差 {0} 天", max(0, m.target - cur)))
                                .font(.caption.weight(.heavy).monospacedDigit())
                                .foregroundStyle(.orange)
                        }
                        GameBar(value: progress, height: 9).tint(.orange)
                    }
                }

                // 主操作按钮 + 分享战绩图
                VStack(spacing: 8) {
                    Button {
                        if !studied, let goStudy {
                            dismiss()
                            goStudy()
                        } else {
                            dismiss()
                        }
                    } label: {
                        Text(buttonTitle)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(ChunkyButtonStyle(color: studied ? .orange : Theme.accent))
                    .keyboardShortcut(.defaultAction)

                    if studied && max(toStreak, store.state.streak) > 0 {
                        Button {
                            SFX.play(.tap)
                            let week = Planner.currentWeek
                            sharePayload = .streak(
                                days: max(toStreak, store.state.streak),
                                best: max(store.state.bestStreak, toStreak),
                                weekStudied: currentWeekStudiedFlags(store: store),
                                host: Cast.host(scene: week),
                                scene: week
                            )
                        } label: {
                            Label(L10n.tr("gameFX.0376b143", "生成连胜战绩图"), systemImage: "square.and.arrow.up")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.gameSecondary)
                    }
                }
                .padding(.top, 2)
            }
            .padding(compact ? 18 : 22)
            .frame(maxWidth: 380)
            .background(GamePanelBackground(radius: 26))
            .overlay(
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: studied
                                ? [Theme.gold.opacity(ignited ? 0.9 : 0.5), Color.orange.opacity(0.65), Color.red.opacity(0.35)]
                                : [GameColors.rim, GameColors.rim.opacity(0.4)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: celebrating ? 2.4 : 1.5
                    )
            )
            .shadow(color: (studied ? Color.orange : Color.black).opacity(ignited ? 0.42 : 0.28), radius: ignited ? 26 : 18, y: 10)
            .padding(.horizontal, 20)
            .scaleEffect(cardIn ? 1 : 0.84)
            .opacity(cardIn ? 1 : 0)
        }
        .onAppear(perform: startAnimation)
        .sheet(item: $sharePayload) { payload in
            SharePosterSheet(payload: payload) { sharePayload = nil }
        }
    }

    private var flameScale: CGFloat {
        if celebrating {
            if numberPop { return 1.38 }
            return ignited ? 1.06 : 0.72
        }
        return pulse && studied ? 1.06 : 1.0
    }

    private var statusBadgeText: String {
        if celebrating {
            return fromStreak == 0
                ? L10n.tr("streak.badgeStarted", "连胜开启！")
                : L10n.tr("streak.badgeUp", "连胜 +{0}！火焰升级", delta)
        }
        return studied
            ? L10n.tr("streak.badgeDone", "今日已打卡")
            : L10n.tr("streak.badgePending", "今日尚未打卡")
    }

    private var headlineText: String {
        if celebrating {
            if isMilestone { return L10n.tr("streak.headlineMilestone", "🔥 达成 {0} 天连胜里程碑！", toStreak) }
            return fromStreak == 0
                ? L10n.tr("streak.headlineFirst", "第一团学习之火已点燃！")
                : L10n.tr("streak.headlineUp", "连胜增长到 {0} 天，势不可挡！", toStreak)
        }
        return L10n.tr("streak.title", "连续学习天数")
    }

    private var detailText: String {
        if celebrating {
            return StreakInfo.message(toStreak)
        }
        if studied {
            return toStreak > 0
                ? StreakInfo.message(toStreak)
                : L10n.tr("streak.todayDoneNote", "今天已完成学习打卡，明天继续保持就能延续连胜！")
        }
        return toStreak > 0
            ? L10n.tr("streak.pendingKeep", "已连续学习 {0} 天！今天完成任意练习就能点亮火焰、继续连胜。", toStreak)
            : L10n.tr("streak.pendingStart", "每天完成任意一次练习就会点亮火焰，开始记录你的连续学习天数。")
    }

    private var buttonTitle: String {
        if celebrating { return L10n.tr("streak.btnCelebrate", "太棒了，继续加油！🔥") }
        return studied ? L10n.tr("streak.btnKeep", "继续保持 🔥") : L10n.tr("streak.btnGo", "去点亮火焰 🔥")
    }

    private func streakStatTile(icon: String, title: String, value: String, sub: String?) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 4) {
                Text(icon).font(.caption)
                Text(title).font(.caption.weight(.bold)).foregroundStyle(.secondary)
            }
            Text(value)
                .font(.system(size: 16, weight: .black, design: .rounded).monospacedDigit())
                .foregroundStyle(GameColors.ink)
            if let sub {
                Text(sub).font(.caption2).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(GameColors.tile))
    }

    private func startAnimation() {
        shownStreak = celebrating ? fromStreak : toStreak
        withAnimation(.spring(response: 0.38, dampingFraction: 0.78)) {
            cardIn = true
        }
        if studied {
            withAnimation(.linear(duration: 14).repeatForever(autoreverses: false)) {
                raySpin = true
            }
            withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) {
                pulse = true
            }
        }
        if celebrating {
            let colors: [Color] = [Theme.gold, .orange, .red, .yellow, Color(platform: Color.hex(0xFF6B35)), .white]
            embers = (0..<72).map { _ in
                Ember(
                    angle: Double.random(in: 0..<(2 * .pi)),
                    speed: CGFloat.random(in: 75...210),
                    lift: CGFloat.random(in: 24...85),
                    size: CGFloat.random(in: 4...10),
                    color: colors.randomElement()!,
                    delay: Double.random(in: 0...0.22),
                    diamond: Bool.random()
                )
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.42) {
                emberStart = Date()
                embersDone = false
                SFX.play(isMilestone ? .victory : .combo)
                #if os(iOS)
                let gen = UINotificationFeedbackGenerator()
                gen.notificationOccurred(.success)
                #endif
                withAnimation(.spring(response: 0.42, dampingFraction: 0.52)) {
                    ignited = true
                    numberPop = true
                    shownStreak = toStreak
                }
                withAnimation(.easeOut(duration: 0.85)) {
                    shockwave = true
                }
                withAnimation(.spring(response: 0.45, dampingFraction: 0.62).delay(0.1)) {
                    deltaShown = true
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.34) {
                    withAnimation(.spring(response: 0.38, dampingFraction: 0.65)) {
                        numberPop = false
                    }
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.7) {
                    embersDone = true
                }
            }
        } else if studied {
            ignited = true
        }
    }

    private func dismiss() {
        SFX.play(.tap)
        withAnimation(.easeOut(duration: 0.18)) {
            cardIn = false
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
            close()
        }
    }
}

// MARK: - 等级徽章（每档称号专属配色、纹章轮廓与图标）

/// 纹章轮廓：六角盾形或星芒印章
struct BadgeCrestShape: Shape {
    let points: Int
    let innerRatio: CGFloat   // 1.0 为正多边形，<1.0 为星芒/花瓣印章

    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let r = min(rect.width, rect.height) / 2
        let total = innerRatio < 0.99 ? points * 2 : points
        var p = Path()
        for i in 0..<total {
            let angle = (Double(i) / Double(total)) * 2 * .pi - .pi / 2
            let rad = (innerRatio < 0.99 && i % 2 == 1) ? r * innerRatio : r
            let pt = CGPoint(x: c.x + CGFloat(cos(angle)) * rad, y: c.y + CGFloat(sin(angle)) * rad)
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.closeSubpath()
        return p
    }
}

/// 称号专属徽章：支持纯图标（列表展示）、带等级数字（HUD / 弹窗主徽章）、预览锁定态与神秘问号态
struct LevelTierBadge: View {
    let tier: UserStore.LevelTier
    var level: Int? = nil
    var size: CGFloat = 38
    var unlocked: Bool = true
    var mystery: Bool = false

    private var topColor: Color { Color(platform: Color.hex(tier.colorTop)) }
    private var bottomColor: Color { Color(platform: Color.hex(tier.colorBottom)) }

    private var fillGradient: LinearGradient {
        if mystery {
            return LinearGradient(
                colors: [Color.secondary.opacity(0.32), Color.secondary.opacity(0.18)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
        if tier.minLevel >= 100 {
            return LinearGradient(
                colors: [Color(platform: Color.hex(0xFFD43B)), Color(platform: Color.hex(0xF06595)), Color(platform: Color.hex(0x9775FA))],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
        return LinearGradient(colors: [topColor, bottomColor], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    private var rimColor: Color {
        if mystery { return Color.secondary.opacity(0.35) }
        switch tier.frameStyle {
        case 3: return Color(platform: Color.hex(0xFFF3BF))
        case 2: return Color(platform: Color.hex(0xFFE066)).opacity(0.9)
        case 1: return Color.white.opacity(0.65)
        default: return Color.white.opacity(0.4)
        }
    }

    @ViewBuilder
    private var badgeBackdrop: some View {
        switch tier.frameStyle {
        case 3:
            BadgeCrestShape(points: 10, innerRatio: 0.86)
                .fill(fillGradient)
                .overlay(BadgeCrestShape(points: 10, innerRatio: 0.86).stroke(rimColor, lineWidth: max(1.4, size * 0.05)))
                .overlay(Circle().stroke(.white.opacity(mystery ? 0.12 : 0.35), lineWidth: max(0.8, size * 0.025)).padding(size * 0.16))
        case 2:
            BadgeCrestShape(points: 6, innerRatio: 1.0)
                .fill(fillGradient)
                .overlay(BadgeCrestShape(points: 6, innerRatio: 1.0).stroke(rimColor, lineWidth: max(1.3, size * 0.048)))
                .overlay(BadgeCrestShape(points: 6, innerRatio: 1.0).stroke(.white.opacity(mystery ? 0.1 : 0.28), lineWidth: max(0.7, size * 0.022)).padding(size * 0.12))
        case 1:
            Circle()
                .fill(fillGradient)
                .overlay(Circle().strokeBorder(rimColor, lineWidth: max(1.3, size * 0.05)))
                .overlay(Circle().strokeBorder(.white.opacity(mystery ? 0.1 : 0.3), lineWidth: max(0.7, size * 0.024)).padding(size * 0.13))
        default:
            Circle()
                .fill(fillGradient)
                .overlay(Circle().strokeBorder(rimColor, lineWidth: max(1.0, size * 0.04)))
        }
    }

    var body: some View {
        ZStack {
            badgeBackdrop
                .shadow(color: mystery ? .clear : bottomColor.opacity(unlocked ? 0.45 : 0.18), radius: size * 0.15, y: size * 0.06)

            // 顶部柔和高光
            if !mystery {
                Circle()
                    .fill(LinearGradient(colors: [.white.opacity(0.35), .clear], startPoint: .top, endPoint: .center))
                    .padding(size * 0.1)
            }

            if mystery {
                Text("?")
                    .font(.system(size: size * 0.44, weight: .black, design: .rounded))
                    .foregroundStyle(.secondary.opacity(0.75))
            } else if let level {
                // 带等级数字：上方小图标 / Lv，下方大号等级
                VStack(spacing: -size * 0.06) {
                    if size >= 54 {
                        Image(systemName: tier.icon)
                            .font(.system(size: size * 0.22, weight: .black))
                            .padding(.bottom, size * 0.03)
                        Text("Lv \(level)")
                            .font(.system(size: size * 0.24, weight: .black, design: .rounded).monospacedDigit())
                            .contentTransition(.numericText(value: Double(level)))
                    } else {
                        Text("Lv")
                            .font(.system(size: max(8, size * 0.23), weight: .heavy, design: .rounded))
                        Text("\(level)")
                            .font(.system(size: max(13, size * 0.43), weight: .black, design: .rounded).monospacedDigit())
                            .contentTransition(.numericText(value: Double(level)))
                    }
                }
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.25), radius: 1, y: 1)
            } else {
                // 纯徽章图标
                Image(systemName: tier.icon)
                    .font(.system(size: size * 0.44, weight: .bold))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.25), radius: 1, y: 1)
            }
        }
        .frame(width: size, height: size)
        .saturation(unlocked || mystery ? 1 : 0.35)
        .opacity(unlocked || mystery ? 1 : 0.65)
        .overlay(alignment: .bottomTrailing) {
            // HUD 紧凑态右下角贴一个迷你称号图标角标
            if level != nil, size < 54, !mystery {
                Image(systemName: tier.icon)
                    .font(.system(size: size * 0.22, weight: .black))
                    .foregroundStyle(.white)
                    .frame(width: size * 0.40, height: size * 0.40)
                    .background(Circle().fill(bottomColor).overlay(Circle().strokeBorder(.white.opacity(0.85), lineWidth: 1)))
                    .offset(x: 3, y: 3)
            } else if !unlocked && !mystery {
                Image(systemName: "lock.fill")
                    .font(.system(size: max(7, size * 0.22), weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: size * 0.40, height: size * 0.40)
                    .background(Circle().fill(Color.black.opacity(0.55)).overlay(Circle().strokeBorder(.white.opacity(0.6), lineWidth: 0.8)))
                    .offset(x: 2, y: 2)
            }
        }
    }
}

// MARK: - 等级与经验详情弹框

struct LevelDetailModalView: View {
    let close: () -> Void

    @EnvironmentObject var store: UserStore
    @Environment(\.isCompact) private var compact
    @State private var cardIn = false
    @State private var sharePayload: ShareCardPayload?

    private var xp: (cur: Int, need: Int) { store.xpForNext }
    private var progress: Double { Double(xp.cur) / Double(max(1, xp.need)) }
    private var remainingXP: Int { max(0, xp.need - xp.cur) }
    private var todayXP: Int { store.today.xp ?? 0 }
    private var currentTier: UserStore.LevelTier { store.currentTier }
    private var tierAccent: Color { Color(platform: Color.hex(currentTier.colorTop)) }

    private var boostMinutesLeft: Int? {
        guard store.boostActive, let until = store.state.boostUntil else { return nil }
        return max(1, Int(ceil(until.timeIntervalSinceNow / 60)))
    }

    var body: some View {
        ZStack {
            Color.black.opacity(cardIn ? 0.55 : 0)
                .ignoresSafeArea()
                .onTapGesture { dismiss() }

            RadialGradient(
                colors: [tierAccent.opacity(cardIn ? 0.24 : 0), Color.clear],
                center: .center,
                startRadius: 20,
                endRadius: compact ? 240 : 320
            )
            .ignoresSafeArea()
            .allowsHitTesting(false)

            VStack(spacing: 14) {
                // 顶部徽章 + 关闭按钮
                HStack {
                    HStack(spacing: 5) {
                        Image(systemName: currentTier.icon).font(.caption.weight(.bold))
                        Text(L10n.tr("level.modalBadge", "等级与经验"))
                            .font(.system(size: 12, weight: .heavy, design: .rounded))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 11).padding(.vertical, 5)
                    .background(
                        Capsule().fill(
                            LinearGradient(
                                colors: [Color(platform: Color.hex(currentTier.colorTop)), Color(platform: Color.hex(currentTier.colorBottom))],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                    )
                    .shadow(color: tierAccent.opacity(0.45), radius: 6, y: 2)

                    Spacer()

                    #if DEBUG
                    Button {
                        let target = store.level
                        dismiss()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                            Router.shared.previewLevelUp(to: target)
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "sparkles")
                            Text("预览升级")
                        }
                        .font(.system(size: 11, weight: .heavy, design: .rounded))
                        .foregroundStyle(Theme.gold)
                        .padding(.horizontal, 9).padding(.vertical, 5)
                        .background(Capsule().fill(GameColors.tile))
                        .overlay(Capsule().strokeBorder(Theme.gold.opacity(0.6), lineWidth: 1))
                    }
                    .buttonStyle(.gamePlain)
                    #endif

                    Button { dismiss() } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 11, weight: .black))
                            .foregroundStyle(.secondary)
                            .frame(width: 28, height: 28)
                            .background(Circle().fill(GameColors.tile))
                    }
                    .buttonStyle(.gamePlain)
                    .keyboardShortcut(.escape, modifiers: [])
                }

                // 等级徽章 + 称号 + 当前进度条
                HStack(spacing: 14) {
                    LevelTierBadge(tier: currentTier, level: store.level, size: 68)

                    VStack(alignment: .leading, spacing: 5) {
                        HStack(spacing: 7) {
                            Text(store.levelTitle)
                                .font(.custom(Theme.jpFont, size: 20).weight(.heavy))
                                .foregroundStyle(GameColors.ink)
                            LevelPill(level: Planner.learnerLevel)
                        }
                        HStack(spacing: 6) {
                            Text("\(xp.cur) / \(xp.need) XP")
                                .font(.system(size: 13, weight: .heavy, design: .rounded).monospacedDigit())
                                .foregroundStyle(Theme.gold)
                            Text("·")
                                .foregroundStyle(.secondary)
                            Text("\(Int((progress * 100).rounded()))%")
                                .font(.system(size: 12, weight: .bold, design: .rounded).monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                        GameBar(value: progress, height: 11).tint(Theme.gold)
                        Text(L10n.tr("level.nextNeed", "再获 {0} XP 升级至 Lv {1}", remainingXP, store.level + 1))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(GameColors.tile))

                // 双倍经验生效提示
                if let mins = boostMinutesLeft {
                    HStack(spacing: 8) {
                        Text("⚡").font(.callout)
                        Text(L10n.tr("level.boostActive", "双倍经验生效中 · 剩余约 {0} 分钟", mins))
                            .font(.caption.weight(.heavy))
                            .foregroundStyle(Color(platform: Color.hex(0x9E5A00)))
                        Spacer()
                    }
                    .padding(.horizontal, 12).padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.gold.opacity(0.24)))
                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Theme.gold.opacity(0.65), lineWidth: 1.2))
                }

                // 核心数据四格（含试炼之塔最高层数）
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: compact ? 2 : 4), spacing: 8) {
                    statTile(icon: "⭐", title: L10n.tr("level.totalXP", "累计经验"), value: "\(store.state.xp) XP")
                    statTile(icon: "☀️", title: L10n.tr("level.todayXP", "今日获得"), value: "+\(todayXP) XP")
                    statTile(icon: "🔥", title: L10n.tr("level.bestCombo", "最高连击"), value: L10n.tr("level.comboUnit", "{0} 连", store.state.bestCombo))
                    statTile(icon: "🗼", title: L10n.tr("level.bestTower", "试炼最高"), value: store.state.bestTowerFloor > 0 ? "\(store.state.bestTowerFloor)F" : "—")
                }

                // 称号晋升阶梯
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(L10n.tr("level.tierLadder", "称号阶梯"))
                            .font(.caption.weight(.heavy))
                            .foregroundStyle(.secondary)
                        Spacer()
                        #if DEBUG
                        Text("DEBUG · 点击任意等级切换")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(Theme.gold)
                        #else
                        Text(L10n.tr("level.xpRule", "答题、复习、通关均可获得 XP"))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        #endif
                    }
                    .padding(.horizontal, 2)

                    ScrollViewReader { proxy in
                        let tiers = UserStore.levelTiers
                        let currentIdx = tiers.firstIndex(where: { $0.contains(store.level) }) ?? 0
                        ScrollView(.vertical, showsIndicators: true) {
                            VStack(spacing: 5) {
                                ForEach(Array(tiers.enumerated()), id: \.element.id) { idx, tier in
                                    let current = idx == currentIdx
                                    let unlocked = idx <= currentIdx
                                    let revealed = idx <= currentIdx + 1
                                    HStack(spacing: 10) {
                                        LevelTierBadge(
                                            tier: tier,
                                            size: 30,
                                            unlocked: unlocked,
                                            mystery: !revealed
                                        )

                                        Text(revealed ? tier.title : "？？？")
                                            .font(.custom(Theme.jpFont, size: 13).weight(current ? .heavy : .bold))
                                            .foregroundStyle(unlocked ? GameColors.ink : (revealed ? .secondary : .secondary.opacity(0.6)))
                                            .lineLimit(1)
                                            .minimumScaleFactor(0.85)

                                        if current {
                                            Text(L10n.tr("level.currentTag", "当前"))
                                                .font(.system(size: 10, weight: .heavy, design: .rounded))
                                                .foregroundStyle(.white)
                                                .padding(.horizontal, 6).padding(.vertical, 2)
                                                .background(Capsule().fill(Color(platform: Color.hex(tier.colorTop))))
                                                .fixedSize()
                                        }

                                        Spacer(minLength: 4)

                                        Text(tier.levelRangeText)
                                            .font(.system(size: 11, weight: .bold, design: .rounded).monospacedDigit())
                                            .foregroundStyle(current ? Color(platform: Color.hex(tier.colorTop)) : .secondary)
                                            .fixedSize()

                                        Text("\(tier.requiredXP) XP")
                                            .font(.system(size: 11, weight: .semibold, design: .rounded).monospacedDigit())
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                            .minimumScaleFactor(0.85)
                                            .frame(width: 86, alignment: .trailing)
                                    }
                                    .padding(.horizontal, 10).padding(.vertical, 6)
                                    .background(
                                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                                            .fill(current ? Color(platform: Color.hex(tier.colorTop)).opacity(0.16) : GameColors.tile.opacity(unlocked ? 0.9 : 0.5))
                                    )
                                    .overlay {
                                        if current {
                                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                                .strokeBorder(Color(platform: Color.hex(tier.colorTop)).opacity(0.75), lineWidth: 1.3)
                                        }
                                    }
                                    #if DEBUG
                                    .contentShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                                    .onTapGesture {
                                        SFX.play(.levelup)
                                        withAnimation(.spring(response: 0.35, dampingFraction: 0.78)) {
                                            store.update { $0.xp = tier.requiredXP }
                                        }
                                    }
                                    #endif
                                    .id(tier.id)
                                }
                            }
                            .padding(.vertical, 1)
                        }
                        .frame(maxHeight: compact ? 200 : 245)
                        .onAppear {
                            let cur = tiers[currentIdx]
                            DispatchQueue.main.async {
                                proxy.scrollTo(cur.id, anchor: .center)
                            }
                        }
                    }
                }

                VStack(spacing: 8) {
                    Button { dismiss() } label: {
                        Text(L10n.tr("level.btnClose", "我知道了"))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(ChunkyButtonStyle(color: Theme.gold))
                    .keyboardShortcut(.defaultAction)

                    Button {
                        SFX.play(.tap)
                        let week = Planner.currentWeek
                        sharePayload = .level(
                            level: store.level,
                            tier: currentTier,
                            jlpt: Planner.learnerLevel,
                            totalXP: store.state.xp,
                            bestCombo: store.state.bestCombo,
                            bestTowerFloor: store.state.bestTowerFloor,
                            streak: store.state.streak,
                            host: Cast.host(scene: week),
                            scene: week
                        )
                    } label: {
                        Label(L10n.tr("level.btnShare", "分享等级名片"), systemImage: "square.and.arrow.up")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.gameSecondary)
                }
                .padding(.top, 2)
            }
            .padding(compact ? 18 : 22)
            .frame(maxWidth: 430)
            .background(GamePanelBackground(radius: 26))
            .overlay(
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [tierAccent.opacity(0.75), Color(platform: Color.hex(currentTier.colorBottom)).opacity(0.45), tierAccent.opacity(0.25)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.6
                    )
            )
            .shadow(color: tierAccent.opacity(0.25), radius: 22, y: 10)
            .padding(.horizontal, 20)
            .scaleEffect(cardIn ? 1 : 0.88)
            .opacity(cardIn ? 1 : 0)
        }
        .onAppear {
            withAnimation(.spring(response: 0.36, dampingFraction: 0.78)) {
                cardIn = true
            }
        }
        .sheet(item: $sharePayload) { payload in
            SharePosterSheet(payload: payload) { sharePayload = nil }
        }
    }

    private func statTile(icon: String, title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 4) {
                Text(icon).font(.caption2)
                Text(title).font(.caption2.weight(.bold)).foregroundStyle(.secondary)
            }
            Text(value)
                .font(.system(size: 14, weight: .black, design: .rounded).monospacedDigit())
                .foregroundStyle(GameColors.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(.horizontal, 10).padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(GameColors.tile))
    }

    private func dismiss() {
        SFX.play(.tap)
        withAnimation(.easeOut(duration: 0.18)) {
            cardIn = false
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
            close()
        }
    }
}

// MARK: - 升级庆祝动画（Lv 1 一路攀升至当前等级，随后飞向左上角 HUD 徽章）

/// 用于把左上角 GameHUD 中等级徽章的精确屏幕位置传递给 RootView
struct LevelBadgeAnchorKey: PreferenceKey {
    static var defaultValue: Anchor<CGRect>? = nil
    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
        value = nextValue() ?? value
    }
}

struct LevelUpCelebrationView: View {
    let fromLevel: Int
    let toLevel: Int
    let targetRect: CGRect?
    let onDocked: () -> Void
    let onFinish: () -> Void

    @Environment(\.isCompact) private var compact

    private enum Phase { case entering, counting, arrived, flying }

    @State private var phase: Phase = .entering
    @State private var shownLevel: Int = 1
    @State private var backdropIn = false
    @State private var raySpin = false
    @State private var badgePop = false
    @State private var tierFlash = false
    @State private var shockwave = false
    @State private var flyOut = false
    @State private var badgeFade = false
    @State private var sparkStart = Date()
    @State private var sparksDone = false
    @State private var sparks: [Spark] = []
    @State private var runTask: Task<Void, Never>?
    @State private var autoFlyTask: Task<Void, Never>?

    private struct Spark {
        let angle: Double
        let speed: CGFloat
        let size: CGFloat
        let color: Color
        let delay: Double
        let diamond: Bool
    }

    private var displayTier: UserStore.LevelTier { UserStore.tier(for: shownLevel) }
    private var tierTop: Color { Color(platform: Color.hex(displayTier.colorTop)) }
    private var tierBottom: Color { Color(platform: Color.hex(displayTier.colorBottom)) }
    private var tierUpgraded: Bool { UserStore.tier(for: toLevel).id != UserStore.tier(for: fromLevel).id }

    private let badgeBaseSize: CGFloat = 132

    var body: some View {
        GeometryReader { geo in
            let center = CGPoint(x: geo.size.width / 2, y: geo.size.height / 2)
            let dest = targetRect.map { CGPoint(x: $0.midX, y: $0.midY) }
                ?? CGPoint(x: compact ? 38 : 276, y: compact ? 34 : 36)
            let destScale = (targetRect?.width ?? 38) / badgeBaseSize
            let showStage = backdropIn && !flyOut

            ZStack {
                // 深色幕布 + 随当前称号变色的环境光晕
                Color.black.opacity(showStage ? 0.68 : 0)
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture { handleTap() }

                RadialGradient(
                    colors: [
                        tierTop.opacity(showStage ? (phase == .arrived ? 0.46 : 0.28) : 0),
                        tierBottom.opacity(showStage ? 0.14 : 0),
                        Color.clear
                    ],
                    center: .center,
                    startRadius: 16,
                    endRadius: compact ? 260 : 380
                )
                .ignoresSafeArea()
                .allowsHitTesting(false)
                .animation(.easeInOut(duration: 0.28), value: displayTier.id)

                // 到达目标等级时的全屏彩带
                if phase == .arrived && !flyOut {
                    ConfettiView(duration: 2.2)
                        .ignoresSafeArea()
                }

                // 中央舞台背景特效（光芒 + 冲击波 + 粒子）
                ZStack {
                    // 12 道旋转光芒
                    ZStack {
                        ForEach(0..<12, id: \.self) { i in
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: [tierTop.opacity(phase == .arrived ? 0.72 : 0.36), tierTop.opacity(0)],
                                        startPoint: .bottom,
                                        endPoint: .top
                                    )
                                )
                                .frame(width: phase == .arrived ? 11 : 8, height: phase == .arrived ? 118 : 88)
                                .offset(y: phase == .arrived ? -84 : -66)
                                .rotationEffect(.degrees(Double(i) * 30))
                        }
                    }
                    .rotationEffect(.degrees(raySpin ? 360 : 0))
                    .scaleEffect(showStage ? 1 : 0.4)

                    // 称号进阶瞬间的闪光环
                    Circle()
                        .stroke(tierTop.opacity(tierFlash ? 0.85 : 0), lineWidth: tierFlash ? 6 : 1)
                        .frame(width: 148, height: 148)
                        .scaleEffect(tierFlash ? 1.55 : 0.9)

                    // 到达最终等级时的双层扩散冲击波
                    if phase == .arrived {
                        Circle()
                            .stroke(
                                LinearGradient(colors: [Theme.gold, tierTop, tierBottom], startPoint: .top, endPoint: .bottom),
                                lineWidth: shockwave ? 1.5 : 9
                            )
                            .frame(width: 136, height: 136)
                            .scaleEffect(shockwave ? 2.8 : 0.55)
                            .opacity(shockwave ? 0 : 0.95)

                        Circle()
                            .stroke(Theme.gold.opacity(0.85), lineWidth: shockwave ? 1 : 5)
                            .frame(width: 112, height: 112)
                            .scaleEffect(shockwave ? 2.3 : 0.65)
                            .opacity(shockwave ? 0 : 0.85)
                    }

                    // 飞溅的星芒粒子
                    if !sparks.isEmpty {
                        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: sparksDone)) { tl in
                            Canvas { ctx, size in
                                let elapsed = tl.date.timeIntervalSince(sparkStart)
                                guard elapsed < 2.2 else { return }
                                let c = CGPoint(x: size.width / 2, y: size.height / 2)
                                for s in sparks {
                                    let t = elapsed - s.delay
                                    guard t > 0, t < 1.5 else { continue }
                                    let p = t / 1.5
                                    let dist = s.speed * CGFloat(t) * (1.2 - 0.35 * CGFloat(p))
                                    let x = c.x + cos(s.angle) * dist
                                    let y = c.y + sin(s.angle) * dist
                                    let sz = s.size * CGFloat(max(0.2, 1 - p * 0.75))
                                    var g = ctx
                                    g.opacity = max(0, (1 - p) * (p < 0.12 ? p / 0.12 : 1))
                                    if s.diamond {
                                        g.translateBy(x: x, y: y)
                                        g.rotate(by: .degrees(45 + t * 200))
                                        g.fill(Path(CGRect(x: -sz / 2, y: -sz / 2, width: sz, height: sz)), with: .color(s.color))
                                    } else {
                                        g.fill(Path(ellipseIn: CGRect(x: x - sz / 2, y: y - sz / 2, width: sz, height: sz)), with: .color(s.color))
                                    }
                                }
                            }
                        }
                        .frame(width: 380, height: 380)
                        .allowsHitTesting(false)
                    }
                }
                .position(x: center.x, y: center.y - 26)
                .opacity(showStage ? 1 : 0)
                .allowsHitTesting(false)

                // 上方 LEVEL UP! 标题横幅
                VStack(spacing: 6) {
                    HStack(spacing: 6) {
                        Image(systemName: "sparkles")
                        Text(phase == .arrived && tierUpgraded ? L10n.tr("level.tierUpBanner", "称号晋升！") : "LEVEL UP!")
                        Image(systemName: "sparkles")
                    }
                    .font(.system(size: 16, weight: .black, design: .rounded))
                    .tracking(2)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 18).padding(.vertical, 7)
                    .background(
                        Capsule().fill(
                            LinearGradient(colors: [Theme.gold, tierTop], startPoint: .leading, endPoint: .trailing)
                        )
                    )
                    .shadow(color: tierTop.opacity(0.6), radius: 12, y: 4)

                    Text("Lv \(fromLevel)  →  Lv \(toLevel)")
                        .font(.system(size: 13, weight: .heavy, design: .rounded).monospacedDigit())
                        .foregroundStyle(.white.opacity(0.85))
                }
                .position(x: center.x, y: center.y - 148)
                .scaleEffect(showStage ? 1 : 0.7)
                .opacity(showStage ? 1 : 0)
                .allowsHitTesting(false)

                // 下方称号名 + 进度 + 提示
                VStack(spacing: 8) {
                    Text(displayTier.title)
                        .font(.custom(Theme.jpFont, size: 30).weight(.heavy))
                        .foregroundStyle(.white)
                        .shadow(color: tierTop.opacity(0.7), radius: 12, y: 2)
                        .id(displayTier.id)
                        .transition(.asymmetric(
                            insertion: .scale(scale: 0.78).combined(with: .opacity),
                            removal: .opacity
                        ))

                    if phase == .arrived {
                        Text(tierUpgraded
                             ? L10n.tr("level.unlockedNewTier", "解锁新称号徽章 · Lv {0}", toLevel)
                             : L10n.tr("level.reachedLevel", "已晋升至 Lv {0}！", toLevel))
                            .font(.callout.weight(.bold))
                            .foregroundStyle(Theme.gold)
                            .transition(.scale(scale: 0.8).combined(with: .opacity))

                        Text(L10n.tr("level.tapToContinue", "即将收纳至左上角 · 轻点任意处跳过"))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.65))
                            .padding(.top, 6)
                            .transition(.opacity)
                    } else {
                        Text("Lv \(shownLevel) / \(toLevel)")
                            .font(.system(size: 13, weight: .bold, design: .rounded).monospacedDigit())
                            .foregroundStyle(.white.opacity(0.75))
                    }
                }
                .position(x: center.x, y: center.y + 106)
                .opacity(showStage ? 1 : 0)
                .allowsHitTesting(false)

                // 主角：大号等级徽章（最终缩小并精准飞入左上角 HUD 徽章位置）
                LevelTierBadge(tier: displayTier, level: shownLevel, size: badgeBaseSize)
                    .shadow(color: tierTop.opacity(flyOut ? 0.85 : 0.55), radius: flyOut ? 14 : 24, y: 4)
                    .scaleEffect(flyOut ? destScale : (badgePop ? 1.24 : (backdropIn ? 1.0 : 0.3)))
                    .position(flyOut ? dest : CGPoint(x: center.x, y: center.y - 26))
                    .opacity(badgeFade ? 0 : 1)
                    .allowsHitTesting(false)
            }
        }
        .onAppear(perform: startSequence)
        .onDisappear {
            runTask?.cancel()
            autoFlyTask?.cancel()
        }
    }

    private func startSequence() {
        shownLevel = 1
        withAnimation(.spring(response: 0.36, dampingFraction: 0.76)) {
            backdropIn = true
        }
        withAnimation(.linear(duration: 12).repeatForever(autoreverses: false)) {
            raySpin = true
        }

        runTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 280_000_000)
            guard !Task.isCancelled else { return }
            phase = .counting

            let target = max(1, toLevel)
            if target > 1 {
                let steps = target - 1
                // 总攀升时长：低等级约 0.9s，中高等级约 1.4s–2.1s，越接近目标越放缓制造期待感
                let totalSec = min(2.1, max(0.85, Double(steps) * 0.115))
                let weights = (1...steps).map { i -> Double in
                    let p = Double(i) / Double(steps)
                    return 0.32 + 1.85 * pow(p, 2.3)
                }
                let weightSum = weights.reduce(0, +)

                for i in 1...steps {
                    let stepSec = totalSec * (weights[i - 1] / weightSum)
                    try? await Task.sleep(nanoseconds: UInt64(max(0.018, stepSec) * 1_000_000_000))
                    guard !Task.isCancelled else { return }
                    let nextLv = 1 + i
                    let crossedTier = UserStore.tier(for: nextLv).id != UserStore.tier(for: nextLv - 1).id
                    withAnimation(.spring(response: 0.22, dampingFraction: 0.7)) {
                        shownLevel = nextLv
                    }
                    if crossedTier {
                        SFX.play(.coin)
                        withAnimation(.easeOut(duration: 0.16)) { tierFlash = true; badgePop = true }
                        try? await Task.sleep(nanoseconds: 140_000_000)
                        guard !Task.isCancelled else { return }
                        withAnimation(.easeIn(duration: 0.18)) { tierFlash = false; badgePop = false }
                    } else if steps <= 20 || i % max(1, steps / 18) == 0 {
                        SFX.play(.tap)
                    }
                }
            }

            arriveAtTarget()
        }
    }

    private func arriveAtTarget() {
        guard phase != .arrived && phase != .flying else { return }
        shownLevel = max(1, toLevel)
        let finalTier = UserStore.tier(for: shownLevel)
        let colors: [Color] = [
            Theme.gold,
            Color(platform: Color.hex(finalTier.colorTop)),
            Color(platform: Color.hex(finalTier.colorBottom)),
            .white,
            .orange
        ]
        sparks = (0..<64).map { _ in
            Spark(
                angle: Double.random(in: 0..<(2 * .pi)),
                speed: CGFloat.random(in: 95...240),
                size: CGFloat.random(in: 5...11),
                color: colors.randomElement()!,
                delay: Double.random(in: 0...0.16),
                diamond: Bool.random()
            )
        }
        sparkStart = Date()
        sparksDone = false
        SFX.play(tierUpgraded ? .victory : .levelup)
        #if os(iOS)
        let gen = UINotificationFeedbackGenerator()
        gen.notificationOccurred(.success)
        #endif

        withAnimation(.spring(response: 0.36, dampingFraction: 0.56)) {
            phase = .arrived
            badgePop = true
        }
        withAnimation(.easeOut(duration: 0.85)) {
            shockwave = true
        }

        autoFlyTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 280_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.spring(response: 0.36, dampingFraction: 0.68)) {
                badgePop = false
            }
            try? await Task.sleep(nanoseconds: 1_450_000_000)
            guard !Task.isCancelled else { return }
            sparksDone = true
            startFlyToCorner()
        }
    }

    private func handleTap() {
        switch phase {
        case .entering, .counting:
            runTask?.cancel()
            arriveAtTarget()
        case .arrived:
            autoFlyTask?.cancel()
            sparksDone = true
            startFlyToCorner()
        case .flying:
            break
        }
    }

    private func startFlyToCorner() {
        guard phase != .flying else { return }
        phase = .flying
        withAnimation(.spring(response: 0.58, dampingFraction: 0.8)) {
            flyOut = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.50) {
            onDocked()
            withAnimation(.easeOut(duration: 0.16)) {
                badgeFade = true
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.68) {
            onFinish()
        }
    }
}





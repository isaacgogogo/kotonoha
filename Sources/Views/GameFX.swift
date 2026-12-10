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
            .pawCursor()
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
            .pawCursor()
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
    var duration: Double = 3.2

    static let colors: [Color] = [Theme.accent, Theme.gold, Theme.matcha, .blue, .purple, .pink, .orange, .teal]

    var body: some View {
        TimelineView(.animation) { tl in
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
            bits = (0..<140).map { _ in
                Bit(x: .random(in: 0.2...0.8), y: .random(in: 0.15...0.35),
                    vx: .random(in: -320...320), vy: .random(in: -520 ... -120),
                    spin: .random(in: -540...540), size: .random(in: 7...13),
                    color: Self.colors.randomElement()!, shape: .random(in: 0...2))
            }
        }
    }
}

enum Praise {
    static let correct = ["素晴らしい！", "正解！", "その通り！", "完璧！", "いいね！", "さすが！", "お見事！"]
    static let wrong = ["惜しい！", "ドンマイ！", "もう一息！", "次は大丈夫！"]
}

// MARK: - 连对反馈

/// 连对里程碑（3、5、10…）时在屏幕中央爆出的大号连击字样 + 火花
struct ComboBurst: View {
    let combo: Int
    @State private var shown = false
    @State private var start = Date()
    @State private var sparks: [(angle: Double, speed: CGFloat, size: CGFloat, color: Color)] = []

    var color: Color { combo >= 10 ? .red : combo >= 5 ? .orange : Theme.gold }

    var body: some View {
        ZStack {
            // 火花向四周飞散
            TimelineView(.animation) { tl in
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
                Text(combo >= 10 ? "連続正解！本気モード XP×1.5" : "連続正解！")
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
            let cs: [Color] = [Theme.gold, .orange, .red, .yellow, .pink]
            sparks = (0..<(combo >= 10 ? 70 : 44)).map { _ in
                (Double.random(in: 0..<(2 * .pi)), CGFloat.random(in: 160...360), CGFloat.random(in: 5...11), cs.randomElement()!)
            }
            withAnimation(.spring(response: 0.38, dampingFraction: 0.55)) { shown = true }
        }
    }
}

/// 连对 3 题以上时窗口四周发光，连得越多越亮，像“手感火热”
struct ComboGlow: View {
    let combo: Int
    @State private var pulse = false
    var body: some View {
        let level = min(1, Double(combo - 2) / 8)   // 3 连 → 0.125，10 连 → 1
        let c: Color = combo >= 10 ? .red : .orange
        RoundedRectangle(cornerRadius: 14)
            .strokeBorder(
                LinearGradient(colors: [c.opacity(0.9), Theme.gold.opacity(0.7), c.opacity(0.9)], startPoint: .topLeading, endPoint: .bottomTrailing),
                lineWidth: 3 + 5 * level)
            .blur(radius: 6)
            .opacity((0.35 + 0.55 * level) * (pulse ? 1 : 0.6))
            .allowsHitTesting(false)
            .onAppear {
                withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true)) { pulse = true }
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

/// 玻璃质感：实时响应设置中的玻璃透明度滑块
struct GlassShape<S: InsettableShape>: View {
    let shape: S
    var tint: Double = 0.42
    /// 带颜色的玻璃（例如选中项）；nil 是无色玻璃
    var color: Color? = nil
    @ObservedObject private var store = UserStore.shared
    var body: some View {
        let op = max(0.08, min(0.96, store.state.settings.glassOpacity))
        if #available(iOS 26, macOS 26, *) {
            ZStack {
                Color.clear
                    .glassEffect(color.map { Glass.regular.tint($0.opacity(0.26)) } ?? .regular, in: shape)
                    .opacity(min(1, 0.35 + op * 0.65))
                shape.fill((color ?? GameColors.glassTint).opacity(op * (color == nil ? 0.56 : 0.30)))
            }
        } else {
            ZStack {
                shape.fill(.ultraThinMaterial).opacity(min(1, 0.30 + op * 0.70))
                shape.fill(GameColors.glassTint.opacity(op * 0.58))
                if let color { shape.fill(color.opacity(0.18 + op * 0.18)) }
                shape.fill(LinearGradient(colors: [.white.opacity(0.22), .clear, .white.opacity(0.06)],
                                          startPoint: .topLeading, endPoint: .bottomTrailing))
                shape.strokeBorder(
                    LinearGradient(colors: [.white.opacity(0.65), .white.opacity(0.14), .white.opacity(0.32)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    lineWidth: 0.9
                )
            }
            .shadow(color: .black.opacity(0.10), radius: 12, y: 5)
        }
    }
}

/// 跳动的火焰图标：用于今日连胜与答题连击
struct AnimatedFlame: View {
    var size: CGFloat = 16
    var hot: Bool = false
    @State private var flick = false
    var body: some View {
        Text("🔥")
            .font(.system(size: size))
            .scaleEffect(x: flick ? (hot ? 1.14 : 1.07) : 0.96, y: flick ? (hot ? 1.20 : 1.12) : 0.94, anchor: .bottom)
            .rotationEffect(.degrees(flick ? (hot ? 7 : 4) : (hot ? -7 : -4)), anchor: .bottom)
            .shadow(color: (hot ? Color.red : Color.orange).opacity(flick ? 0.65 : 0.25), radius: hot ? 6 : 3)
            .onAppear {
                withAnimation(.easeInOut(duration: hot ? 0.36 : 0.58).repeatForever(autoreverses: true)) {
                    flick = true
                }
            }
    }
}

/// 无背景文字加一圈柔和阴影/光晕，在任意壁纸背景上都清晰可读
struct ReadableShadow: ViewModifier {
    var lightText: Bool = false
    @Environment(\.colorScheme) private var scheme
    func body(content: Content) -> some View {
        if lightText || scheme == .dark {
            content
                .shadow(color: .black.opacity(0.75), radius: 2.5, x: 0, y: 1)
                .shadow(color: .black.opacity(0.45), radius: 5, x: 0, y: 0)
        } else {
            content
                .shadow(color: .white.opacity(0.92), radius: 2.5, x: 0, y: 0)
                .shadow(color: .white.opacity(0.75), radius: 5, x: 0, y: 0)
                .shadow(color: .black.opacity(0.16), radius: 1.5, x: 0, y: 1)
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
    @State private var cursorID = UUID()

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
            .pawCursor(enabled)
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
    var color: Color = Theme.accent
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        Text(text)
            .font(.custom(Theme.jpFont, size: 16).weight(.heavy))
            .foregroundStyle(scheme == .dark ? Color.white : color)
            .padding(.horizontal, 12).padding(.vertical, 5)
            .background(Capsule().fill(color.opacity(scheme == .dark ? 0.85 : 0.14)))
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
    var body: some View {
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
                    .foregroundStyle(t.look.outfit)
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
            .font(.system(size: compact ? 13 : 14, weight: .heavy, design: .rounded).monospacedDigit())
            .foregroundStyle(GameColors.ink)
            .lineLimit(1)
            .padding(.horizontal, compact ? 8 : 12).padding(.vertical, 6)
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

// MARK: - 游戏鼠标指针（朱色箭头 + 可点击时的猫爪，仅 macOS）

#if os(macOS)
@MainActor
enum GameCursor {
    // 画布 36×36 点，矢量绘制，Retina 下自动用高分辨率
    static let canvasSize = NSSize(width: 36, height: 36)
    static let hotSpot = NSPoint(x: 6.5, y: 3.0)

    /// 普通指针：左斜 30° 戴白手套的右手（食指指向）
    static let arrow: NSCursor = make(hot: hotSpot) {
        drawHand(fill: [0xFFFFFF, 0xF7F8FB, 0xDCE1EC], cuffFill: [0xFFFFFF, 0xDFE4EE], hover: false, pressed: false)
    }
    /// 可点击：白手套泛出暖金光泽，提示可以点击
    static let paw: NSCursor = make(hot: hotSpot) {
        drawHand(fill: [0xFFFFFF, 0xFFF7E0, 0xF5D47A], cuffFill: [0xFFF8E6, 0xE8BE5A], hover: true, pressed: false)
    }
    /// 按下时：微微下压反馈
    static let pawDown: NSCursor = make(hot: hotSpot) {
        drawHand(fill: [0xFFF8E6, 0xF5D98B, 0xDFB14B], cuffFill: [0xF5D98B, 0xD3A03A], hover: true, pressed: true)
    }

    /// 左斜 30° 戴白手套的右手指针：手背朝外，食指伸直指向左上 30°，拇指在左、其余三指在右自然收拢
    static func drawHand(fill: [UInt32], cuffFill: [UInt32], hover: Bool, pressed: Bool) {
        func rr(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) -> NSBezierPath {
            NSBezierPath(roundedRect: NSRect(x: x, y: y, width: w, height: h), xRadius: r, yRadius: r)
        }
        // 局部坐标系：(0, 0) 为食指指尖，食指向上（手腕向 +y 延伸）
        let index = NSBezierPath()
        index.move(to: NSPoint(x: 0.0, y: 0.0))
        index.curve(to: NSPoint(x: 2.55, y: 3.2), controlPoint1: NSPoint(x: 1.65, y: 0.0), controlPoint2: NSPoint(x: 2.55, y: 1.2))
        index.line(to: NSPoint(x: 2.85, y: 13.5))
        index.line(to: NSPoint(x: -2.65, y: 13.5))
        index.line(to: NSPoint(x: -2.55, y: 3.2))
        index.curve(to: NSPoint(x: 0.0, y: 0.0), controlPoint1: NSPoint(x: -2.55, y: 1.2), controlPoint2: NSPoint(x: -1.65, y: 0.0))
        index.close()

        // 弯曲的中指、无名指、小指（位于食指右侧，阶梯式收拢）
        let f2 = rr(2.1, 8.2, 4.3, 7.6, 2.15)
        let f3 = rr(5.9, 9.3, 4.1, 7.2, 2.05)
        let f4 = rr(9.4, 11.1, 3.7, 6.6, 1.85)

        // 手掌
        let palm = NSBezierPath()
        palm.move(to: NSPoint(x: -3.2, y: 12.2))
        palm.line(to: NSPoint(x: 12.9, y: 13.2))
        palm.curve(to: NSPoint(x: 11.8, y: 22.8), controlPoint1: NSPoint(x: 13.5, y: 17.5), controlPoint2: NSPoint(x: 13.0, y: 21.0))
        palm.curve(to: NSPoint(x: 9.2, y: 24.6), controlPoint1: NSPoint(x: 11.2, y: 23.8), controlPoint2: NSPoint(x: 10.2, y: 24.5))
        palm.line(to: NSPoint(x: -0.6, y: 24.6))
        palm.curve(to: NSPoint(x: -3.8, y: 20.8), controlPoint1: NSPoint(x: -2.4, y: 24.2), controlPoint2: NSPoint(x: -3.5, y: 22.8))
        palm.close()

        // 拇指（在手掌左侧，自然收拢）
        let thumb = NSBezierPath()
        thumb.move(to: NSPoint(x: -2.2, y: 12.6))
        thumb.curve(to: NSPoint(x: -7.0, y: 12.6), controlPoint1: NSPoint(x: -4.2, y: 10.6), controlPoint2: NSPoint(x: -6.4, y: 10.8))
        thumb.curve(to: NSPoint(x: -5.8, y: 18.6), controlPoint1: NSPoint(x: -7.8, y: 14.8), controlPoint2: NSPoint(x: -7.2, y: 17.2))
        thumb.curve(to: NSPoint(x: -1.4, y: 23.2), controlPoint1: NSPoint(x: -4.6, y: 20.0), controlPoint2: NSPoint(x: -3.2, y: 22.2))
        thumb.line(to: NSPoint(x: 0.4, y: 21.0))
        thumb.close()

        // 白手套微喇叭形袖口
        let cuff = NSBezierPath()
        cuff.move(to: NSPoint(x: -1.3, y: 23.6))
        cuff.line(to: NSPoint(x: 9.9, y: 23.6))
        cuff.curve(to: NSPoint(x: 10.9, y: 26.8), controlPoint1: NSPoint(x: 10.5, y: 24.4), controlPoint2: NSPoint(x: 11.1, y: 25.8))
        cuff.curve(to: NSPoint(x: 9.3, y: 28.0), controlPoint1: NSPoint(x: 10.8, y: 27.6), controlPoint2: NSPoint(x: 10.1, y: 28.0))
        cuff.line(to: NSPoint(x: -0.7, y: 28.0))
        cuff.curve(to: NSPoint(x: -2.3, y: 26.8), controlPoint1: NSPoint(x: -1.5, y: 28.0), controlPoint2: NSPoint(x: -2.2, y: 27.6))
        cuff.curve(to: NSPoint(x: -1.3, y: 23.6), controlPoint1: NSPoint(x: -2.5, y: 25.8), controlPoint2: NSPoint(x: -1.9, y: 24.4))
        cuff.close()

        let bodyParts = [palm, thumb, index, f2, f3, f4]
        let silhouette = NSBezierPath()
        silhouette.windingRule = .nonZero
        bodyParts.forEach { silhouette.append($0) }
        let allParts = bodyParts + [cuff]

        func applyTransform() {
            let t = NSAffineTransform()
            t.translateX(by: hotSpot.x, yBy: hotSpot.y)
            if pressed {
                t.translateX(by: 0.4, yBy: 0.7)
                t.scaleX(by: 0.94, yBy: 0.94)
            } else if hover {
                t.scaleX(by: 1.03, yBy: 1.03)
            }
            t.rotate(byDegrees: -30)
            t.concat()
        }

        // 1. 柔和投影
        for (dx, dy, a) in [(0.8, pressed ? 0.6 : 1.3, 0.20), (1.4, pressed ? 1.1 : 2.2, 0.09)] as [(CGFloat, CGFloat, CGFloat)] {
            NSGraphicsContext.current?.saveGraphicsState()
            let m = NSAffineTransform(); m.translateX(by: dx, yBy: dy); m.concat()
            applyTransform()
            NSColor.black.withAlphaComponent(a).setFill()
            allParts.forEach { $0.fill() }
            NSGraphicsContext.current?.restoreGraphicsState()
        }

        NSGraphicsContext.current?.saveGraphicsState()
        applyTransform()

        // 2. 简洁外轮廓与整体填充
        let ink = rgb(0x231F20)
        ink.setStroke()
        bodyParts.forEach { $0.lineWidth = 1.9; $0.lineJoinStyle = .round; $0.lineCapStyle = .round; $0.stroke() }
        NSGradient(colors: [rgb(fill[0]), rgb(fill[1]), rgb(fill[2])], atLocations: [0, 0.65, 1], colorSpace: .sRGB)?
            .draw(in: silhouette, angle: -25)

        // 3. 仅保留三条简洁指缝
        rgb(0x231F20, 0.72).setStroke()
        for (x, y0, y1) in [(2.4, 9.8, 14.0), (6.1, 10.6, 14.5), (9.6, 12.1, 15.2)] as [(CGFloat, CGFloat, CGFloat)] {
            let l = NSBezierPath()
            l.move(to: NSPoint(x: x, y: y0)); l.line(to: NSPoint(x: x, y: y1))
            l.lineWidth = 0.95; l.lineCapStyle = .round; l.stroke()
        }

        // 4. 简洁白手套袖口
        ink.setStroke()
        cuff.lineWidth = 1.75; cuff.lineJoinStyle = .round; cuff.stroke()
        NSGradient(colors: [rgb(cuffFill[0]), rgb(cuffFill[1])], atLocations: [0, 1], colorSpace: .sRGB)?
            .draw(in: cuff, angle: -25)

        NSGraphicsContext.current?.restoreGraphicsState()
    }

    static func rgb(_ v: UInt32, _ a: CGFloat = 1) -> NSColor { Color.hex(v).withAlphaComponent(a) }

    static func poly(_ pts: [(CGFloat, CGFloat)]) -> NSBezierPath {
        let p = NSBezierPath()
        p.move(to: NSPoint(x: pts[0].0, y: pts[0].1))
        for q in pts.dropFirst() { p.line(to: NSPoint(x: q.0, y: q.1)) }
        p.close()
        p.lineJoinStyle = .round
        return p
    }

    static func drawArrow() {
        let outer = poly([(3, 2.5), (3, 25), (8.8, 20), (13, 28.6), (17.6, 26.4), (13.4, 18), (20.8, 17.6)])
        let inner = poly([(5.4, 8.2), (5.4, 20.4), (9.6, 16.8), (14, 25.6), (15.4, 24.9), (11, 15.9), (16, 15.7)])
        // 1. 投影：两层偏移的半透明暗色，模拟柔和阴影
        for (dx, dy, a) in [(1.2, 1.8, 0.22), (2.0, 3.0, 0.14)] as [(CGFloat, CGFloat, CGFloat)] {
            NSGraphicsContext.current?.saveGraphicsState()
            let m = NSAffineTransform(); m.translateX(by: dx, yBy: dy); m.concat()
            NSColor.black.withAlphaComponent(a).setFill(); outer.fill()
            NSGraphicsContext.current?.restoreGraphicsState()
        }
        rgb(0x2A1508).setFill(); outer.fill()
        // 2. 金属外框：多段金色渐变做出斜面反光
        NSGradient(colors: [rgb(0xFFF6C8), rgb(0xF2C14E), rgb(0xA8680E), rgb(0xFBE08A), rgb(0x8A5208)],
                   atLocations: [0, 0.25, 0.5, 0.72, 1], colorSpace: .sRGB)?.draw(in: outer, angle: -55)
        // 外框上沿的细高光
        NSGraphicsContext.current?.saveGraphicsState()
        outer.addClip()
        let rimHi = poly([(3, 2.5), (3, 25), (4.4, 23.8), (4.4, 5)])
        rgb(0xFFFFFF, 0.55).setFill(); rimHi.fill()
        NSGraphicsContext.current?.restoreGraphicsState()
        // 3. 朱漆内芯：竖向渐变 + 左上的径向亮斑
        NSGradient(colors: [rgb(0xFF7A66), rgb(0xD12F35), rgb(0x7C0F1A)], atLocations: [0, 0.55, 1], colorSpace: .sRGB)?.draw(in: inner, angle: -75)
        NSGraphicsContext.current?.saveGraphicsState()
        inner.addClip()
        NSGradient(colors: [rgb(0xFFD0C4, 0.85), rgb(0xFF8A78, 0)])?.draw(in: NSRect(x: 2, y: 5, width: 11, height: 11), relativeCenterPosition: NSPoint(x: -0.2, y: 0.2))
        // 4. 玻璃高光：左上半边一片半透明白
        let gloss = poly([(5.4, 8.2), (5.4, 15.5), (11.6, 13)])
        NSGradient(colors: [rgb(0xFFFFFF, 0.75), rgb(0xFFFFFF, 0.05)])?.draw(in: gloss, angle: -40)
        NSGraphicsContext.current?.restoreGraphicsState()
        // 内芯与金框之间的暗线，让两层分开
        inner.lineWidth = 0.7; rgb(0x5A0A10, 0.8).setStroke(); inner.stroke()
        // 5. 外轮廓：深色细边，在任何背景上都清晰
        outer.lineWidth = 1.1; rgb(0x2A1508).setStroke(); outer.stroke()
        // 6. 箭头尖上的一点星光
        sparkle(at: NSPoint(x: 6.6, y: 10.2), r: 2.2)
    }

    /// 四角星形的闪光
    static func sparkle(at c: NSPoint, r: CGFloat) {
        let p = NSBezierPath()
        p.move(to: NSPoint(x: c.x, y: c.y - r))
        p.curve(to: NSPoint(x: c.x + r, y: c.y), controlPoint1: NSPoint(x: c.x + r * 0.15, y: c.y - r * 0.15), controlPoint2: NSPoint(x: c.x + r * 0.15, y: c.y - r * 0.15))
        p.curve(to: NSPoint(x: c.x, y: c.y + r), controlPoint1: NSPoint(x: c.x + r * 0.15, y: c.y + r * 0.15), controlPoint2: NSPoint(x: c.x + r * 0.15, y: c.y + r * 0.15))
        p.curve(to: NSPoint(x: c.x - r, y: c.y), controlPoint1: NSPoint(x: c.x - r * 0.15, y: c.y + r * 0.15), controlPoint2: NSPoint(x: c.x - r * 0.15, y: c.y + r * 0.15))
        p.curve(to: NSPoint(x: c.x, y: c.y - r), controlPoint1: NSPoint(x: c.x - r * 0.15, y: c.y - r * 0.15), controlPoint2: NSPoint(x: c.x - r * 0.15, y: c.y - r * 0.15))
        p.close()
        NSColor.white.setFill(); p.fill()
    }

    /// 毛茸茸的椭圆：边缘是一圈柔和的绒毛（尖细的毛尖 + 圆润的凹处），首尾无缝衔接
    static func furry(_ r: NSRect, tufts: Int = 28, depth: CGFloat = 0.9, seed: Int = 0) -> NSBezierPath {
        let p = NSBezierPath()
        let cx = r.midX, cy = r.midY, rx = r.width / 2, ry = r.height / 2
        let samples = tufts * 8
        for i in 0..<samples {
            let t = Double(i) / Double(samples) * 2 * .pi
            let phase = Double(seed) * 0.7
            let wave = pow(abs(cos(Double(tufts) * t / 2 + phase)), 6)          // 尖细的毛尖
            let wobble = 0.15 * sin(Double(tufts / 3) * t + phase)              // 毛长短不一
            let k = 1 + depth / max(rx, ry) * CGFloat(wave * (0.85 + wobble) - 0.25)
            let pt = NSPoint(x: cx + rx * k * CGFloat(cos(t)), y: cy + ry * k * CGFloat(sin(t)))
            if i == 0 { p.move(to: pt) } else { p.line(to: pt) }
        }
        p.close()
        p.lineJoinStyle = .round
        return p
    }

    static func drawPaw(pressed: Bool) {
        let t = NSAffineTransform()
        t.translateX(by: 16, yBy: 17)
        t.rotate(byDegrees: -12)
        if pressed { t.scaleX(by: 1.04, yBy: 0.92) }
        t.translateX(by: -16, yBy: -17)
        t.concat()

        // 脚趾紧贴掌垫，像真的猫爪从下面看
        let toeRects = [NSRect(x: 3.6, y: 10.4, width: 7.2, height: 8), NSRect(x: 9.2, y: 4.6, width: 7, height: 8.6),
                        NSRect(x: 16, y: 4.6, width: 7, height: 8.6), NSRect(x: 21.4, y: 10.4, width: 7.2, height: 8)]
        let padRect = NSRect(x: 6.6, y: 13.2, width: 19, height: 15.4)
        let parts = [furry(padRect, tufts: 34, depth: 0.75, seed: 1)] + toeRects.enumerated().map { furry($1, tufts: 16, depth: 0.6, seed: $0 + 2) }
        // 脚趾和掌垫之间的填充：只填色不描边，盖住两者之间的缝
        let web = poly([(7.4, 14.6), (12.7, 9.2), (19.3, 9.2), (24.6, 14.6), (22, 20.5), (10, 20.5)])
        let silhouette = NSBezierPath()
        silhouette.windingRule = .nonZero
        (parts + [web]).forEach { silhouette.append($0) }

        // 1. 投影：两层偏移的半透明暗色，模拟柔和阴影
        for (dx, dy, a) in [(1.0, pressed ? 1.0 : 2.0, 0.18), (1.6, pressed ? 1.6 : 3.0, 0.14)] as [(CGFloat, CGFloat, CGFloat)] {
            NSGraphicsContext.current?.saveGraphicsState()
            let m = NSAffineTransform(); m.translateX(by: dx, yBy: dy); m.concat()
            NSColor.black.withAlphaComponent(a).setFill()
            parts.forEach { $0.fill() }
            NSGraphicsContext.current?.restoreGraphicsState()
        }
        // 2. 先描一圈深色边，再整体填毛色：重叠处的边被盖掉，只剩最外一圈轮廓
        rgb(0x6B4A30).setStroke()
        parts.forEach { $0.lineWidth = 1.8; $0.stroke() }
        rgb(0xFFFFFF).setFill()
        (parts + [web]).forEach { $0.fill() }
        // 3. 毛皮体积：整只爪一个径向渐变（左上亮、右下暗）
        NSGradient(colors: [rgb(0xFFFFFF), rgb(0xFBF2E4), rgb(0xE9D3B4), rgb(0xCFB08A)], atLocations: [0, 0.45, 0.8, 1], colorSpace: .sRGB)?
            .draw(in: silhouette, relativeCenterPosition: NSPoint(x: -0.35, y: -0.4))
        // 4. 趾缝：脚趾之间几道浅褐色的弧线
        NSGraphicsContext.current?.saveGraphicsState()
        silhouette.addClip()
        // 边缘几缕细毛
        rgb(0xFFFFFF, 0.9).setStroke()
        for (x0, y0, x1, y1) in [(7.2, 22, 6.2, 24.4), (24.8, 22, 25.8, 24.4), (11, 27.2, 10.6, 28.8), (21, 27.2, 21.4, 28.8)] as [(CGFloat, CGFloat, CGFloat, CGFloat)] {
            let l = NSBezierPath(); l.move(to: NSPoint(x: x0, y: y0)); l.line(to: NSPoint(x: x1, y: y1))
            l.lineWidth = 0.6; l.lineCapStyle = .round; l.stroke()
        }
        NSGraphicsContext.current?.restoreGraphicsState()

        // 5. 肉垫：粉色径向渐变 + 暗边 + 内侧阴影 + 白色光泽
        let beanLight = pressed ? rgb(0xF49AAD) : rgb(0xFFCBD6)
        let beanMid = pressed ? rgb(0xE07090) : rgb(0xF08FA6)
        let beanDark = pressed ? rgb(0xB24462) : rgb(0xD0607E)
        func bean(_ p: NSBezierPath, hi: NSRect) {
            NSGradient(colors: [beanLight, beanMid, beanDark], atLocations: [0, 0.55, 1], colorSpace: .sRGB)?
                .draw(in: p, relativeCenterPosition: NSPoint(x: -0.3, y: -0.4))
            p.lineWidth = 0.6; rgb(0x8E2E48, 0.7).setStroke(); p.stroke()
            NSGradient(colors: [rgb(0xFFFFFF, 0.95), rgb(0xFFFFFF, 0)])?.draw(in: NSBezierPath(ovalIn: hi), relativeCenterPosition: .zero)
        }
        // 主肉垫：上窄下宽、底部三瓣
        let main = NSBezierPath()
        main.move(to: NSPoint(x: 16, y: 17.4))
        main.curve(to: NSPoint(x: 22.4, y: 22.8), controlPoint1: NSPoint(x: 19.4, y: 17.4), controlPoint2: NSPoint(x: 22.4, y: 19.8))
        main.curve(to: NSPoint(x: 19.6, y: 26.8), controlPoint1: NSPoint(x: 22.4, y: 25.4), controlPoint2: NSPoint(x: 21.2, y: 26.9))
        main.curve(to: NSPoint(x: 17.6, y: 26.1), controlPoint1: NSPoint(x: 18.8, y: 26.8), controlPoint2: NSPoint(x: 18.2, y: 26.1))
        main.curve(to: NSPoint(x: 16, y: 27.2), controlPoint1: NSPoint(x: 17, y: 26.1), controlPoint2: NSPoint(x: 16.7, y: 27.2))
        main.curve(to: NSPoint(x: 14.4, y: 26.1), controlPoint1: NSPoint(x: 15.3, y: 27.2), controlPoint2: NSPoint(x: 15, y: 26.1))
        main.curve(to: NSPoint(x: 12.4, y: 26.8), controlPoint1: NSPoint(x: 13.8, y: 26.1), controlPoint2: NSPoint(x: 13.2, y: 26.8))
        main.curve(to: NSPoint(x: 9.6, y: 22.8), controlPoint1: NSPoint(x: 10.8, y: 26.9), controlPoint2: NSPoint(x: 9.6, y: 25.4))
        main.curve(to: NSPoint(x: 16, y: 17.4), controlPoint1: NSPoint(x: 9.6, y: 19.8), controlPoint2: NSPoint(x: 12.6, y: 17.4))
        main.close()
        bean(main, hi: NSRect(x: 11.8, y: 18.8, width: 5, height: 2.6))
        for (i, r) in toeRects.enumerated() {
            let b = r.insetBy(dx: 1.7, dy: 1.9).offsetBy(dx: i == 0 ? 0.3 : i == 3 ? -0.3 : 0, dy: 0.4)
            bean(NSBezierPath(ovalIn: b), hi: NSRect(x: b.minX + b.width * 0.2, y: b.minY + b.height * 0.15, width: b.width * 0.42, height: b.height * 0.3))
        }
    }

    private static func make(hot: NSPoint, draw: @escaping () -> Void) -> NSCursor {
        let img = NSImage(size: canvasSize, flipped: true) { _ in draw(); return true }
        return NSCursor(image: img, hotSpot: hot)
    }

    private static var pressed = false
    private static var hoverOwner: UUID?
    private static var monitor: Any?

    /// 安装：系统要显示普通箭头或手形时，换成我们的指针；输入框的 I 形、窗口缩放等系统指针保持不变
    static func install() {
        guard monitor == nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.mouseMoved, .leftMouseDown, .leftMouseUp, .leftMouseDragged, .scrollWheel, .cursorUpdate, .mouseEntered, .mouseExited]) { e in
            if e.type == .leftMouseDown { pressed = true } else if e.type == .leftMouseUp { pressed = false }
            DispatchQueue.main.async { refresh() }
            return e
        }
        NotificationCenter.default.addObserver(forName: NSWindow.didBecomeKeyNotification, object: nil, queue: .main) { n in
            (n.object as? NSWindow)?.acceptsMouseMovedEvents = true
            MainActor.assumeIsolated { refresh() }
        }
        NSApp.windows.forEach { $0.acceptsMouseMovedEvents = true }
        refresh()
    }

    static func refresh() {
        let cur = NSCursor.current
        guard cur == NSCursor.arrow || cur == NSCursor.pointingHand || cur === arrow || cur === paw || cur === pawDown else { return }
        let want = hoverOwner != nil ? (pressed ? pawDown : paw) : arrow
        if cur !== want { want.set() }
    }

    static func hover(_ id: UUID, _ inside: Bool) {
        if inside { hoverOwner = id } else if hoverOwner == id { hoverOwner = nil }
        refresh()
    }
}

#endif

/// 鼠标移到可点的东西上时手变成金色（触屏设备上不做任何事）
struct PawCursor: ViewModifier {
    var enabled = true
    @State private var id = UUID()
    func body(content: Content) -> some View {
        #if os(macOS)
        content
            .onHover { GameCursor.hover(id, $0 && enabled) }
            .onDisappear { GameCursor.hover(id, false) }
            .onChange(of: enabled) { _, on in if !on { GameCursor.hover(id, false) } }
        #else
        content
        #endif
    }
}

extension View {
    func pawCursor(_ enabled: Bool = true) -> some View { modifier(PawCursor(enabled: enabled)) }
}

/// 替代 .plain：外观不变，加猫爪指针和轻微按压缩放
struct GamePlainButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { GamePlainBody(configuration: configuration) }
}
private struct GamePlainBody: View {
    let configuration: ButtonStyleConfiguration
    @Environment(\.isEnabled) private var enabled
    var body: some View {
        configuration.label
            .scaleEffect(configuration.isPressed && enabled ? 0.97 : 1)
            .animation(.easeOut(duration: 0.08), value: configuration.isPressed)
            .pawCursor(enabled)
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
            .pawCursor(enabled)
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


/// 宝箱：拟真木纹 + 金属包边铆钉 + 锁扣高光；未通关时偶尔晃一下，通关后打开金光四射
struct TreasureChest: View {
    let open: Bool
    var size: CGFloat = 60
    @State private var wobble = false
    @State private var lid = false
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
            Ellipse()
                .fill(.black.opacity(0.26))
                .frame(width: size * 0.92, height: size * 0.16)
                .blur(radius: 2)
                .offset(y: size * 0.45)

            if lid {
                ForEach(0..<10, id: \.self) { i in
                    Capsule().fill(LinearGradient(colors: [Theme.gold.opacity(0.82), Theme.gold.opacity(0)], startPoint: .bottom, endPoint: .top))
                        .frame(width: size * 0.12, height: size * 0.92)
                        .offset(y: -size * 0.44)
                        .rotationEffect(.degrees(Double(i) * 36))
                }
                .rotationEffect(.degrees(spin ? 360 : 0))
                .animation(.linear(duration: 9).repeatForever(autoreverses: false), value: spin)
                .offset(y: -size * 0.06)
                Text("🏆").font(.system(size: size * 0.48))
                    .shadow(color: Theme.gold.opacity(0.8), radius: 6)
                    .offset(y: -size * 0.42)
                    .transition(.offset(y: size * 0.4).combined(with: .opacity))
            }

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
            .rotation3DEffect(.degrees(lid ? 72 : 0), axis: (x: 1, y: 0, z: 0), anchor: .top, perspective: 0.6)
            .offset(y: lid ? -size * 0.12 : 0)
        }
        .frame(width: size, height: size)
        .rotationEffect(.degrees(wobble ? 6 : 0), anchor: .bottom)
        .onAppear {
            if open {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                    withAnimation(.spring(response: 0.5, dampingFraction: 0.55)) { lid = true }
                    spin = true
                }
            }
        }
        .onReceive(Timer.publish(every: 3.2, on: .main, in: .common).autoconnect()) { _ in
            guard !open else { return }
            withAnimation(.easeInOut(duration: 0.09).repeatCount(5, autoreverses: true)) { wobble.toggle() }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { withAnimation(.easeOut(duration: 0.1)) { wobble = false } }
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
    var body: some View {
        field
            .textFieldStyle(.plain)
            .focused($focused)
            .padding(.horizontal, 12).padding(.vertical, 8)
            .background {
                RoundedRectangle(cornerRadius: 12, style: .continuous).fill(GameColors.tile)
            }
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(focused ? Theme.accent : GameColors.rim, lineWidth: focused ? 2.5 : 2))
                        .animation(.easeOut(duration: 0.15), value: focused)
    }
}

/// 开关：抹茶绿胶囊 + 会滑动的白色圆钮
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
                    Capsule().fill(configuration.isOn ? AnyShapeStyle(Theme.matcha) : AnyShapeStyle(GameColors.track))
                        .overlay(Capsule().strokeBorder(configuration.isOn ? Theme.matcha.opacity(0.6) : GameColors.rim, lineWidth: 1.5))
                    Circle().fill(.white)
                        .overlay(Circle().strokeBorder(.black.opacity(0.08), lineWidth: 1))
                        .shadow(color: .black.opacity(0.25), radius: 1, y: 1.5)
                        .padding(3)
                        .overlay(Text(configuration.isOn ? "✓" : "").font(.system(size: 9, weight: .black)).foregroundStyle(Theme.matcha))
                }
                .frame(width: 44, height: 24)
            }
            .buttonStyle(.gamePlain)
        }
    }
}


#if DEBUG && os(macOS)
/// 调试：-renderCursors <输出.png> 把三个指针在浅色、深色背景上各放大画一遍后退出
enum CursorSheet {
    @MainActor static func renderIfRequested() {
        let args = CommandLine.arguments
        guard let i = args.firstIndex(of: "-renderCursors"), i + 1 < args.count else { return }
        let base = GameCursor.canvasSize.width
        let scale: CGFloat = 6
        let cell: CGFloat = base * scale + 40
        let img = NSImage(size: NSSize(width: cell * 3, height: cell * 2 + cell * 0.5), flipped: true) { _ in
            for (row, bg) in [NSColor(srgbRed: 0.75, green: 0.89, blue: 0.97, alpha: 1), NSColor(srgbRed: 0.12, green: 0.13, blue: 0.25, alpha: 1)].enumerated() {
                bg.setFill(); NSRect(x: 0, y: CGFloat(row) * cell, width: cell * 3, height: cell).fill()
                for (col, c) in [GameCursor.arrow, GameCursor.paw, GameCursor.pawDown].enumerated() {
                    c.image.draw(in: NSRect(x: CGFloat(col) * cell + 20, y: CGFloat(row) * cell + 20, width: base * scale, height: base * scale))
                }
            }
            // 实际大小（1x）
            NSColor(srgbRed: 1, green: 0.95, blue: 0.87, alpha: 1).setFill()
            NSRect(x: 0, y: cell * 2, width: cell * 3, height: cell * 0.5).fill()
            for (col, c) in [GameCursor.arrow, GameCursor.paw, GameCursor.pawDown].enumerated() {
                c.image.draw(in: NSRect(x: CGFloat(col) * cell + cell / 2 - base / 2, y: cell * 2 + 30, width: base, height: base))
            }
            return true
        }
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(cell * 3 * 2), pixelsHigh: Int(cell * 2.5 * 2), bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        rep.size = img.size
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        img.draw(in: NSRect(origin: .zero, size: img.size))
        NSGraphicsContext.restoreGraphicsState()
        try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: args[i + 1]))
        exit(0)
    }
}
#endif

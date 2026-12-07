import SwiftUI

// MARK: - 游戏化视觉效果（多邻国式：立体按钮、抖动、彩带、XP 飘字）

/// 立体“糖果”按钮：底部有一条深色厚边，按下时整体下沉
struct TileButtonStyle: ButtonStyle {
    var fill: Color = Color(nsColor: .controlBackgroundColor)
    var edge: Color = Color.primary.opacity(0.18)
    var stroke: Color = Color.primary.opacity(0.15)
    var radius: CGFloat = 14
    var depth: CGFloat = 4

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        configuration.label
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: radius).fill(Color(nsColor: .windowBackgroundColor)).offset(y: pressed ? 0 : depth)
                    RoundedRectangle(cornerRadius: radius).fill(edge).offset(y: pressed ? 0 : depth)
                    // 先铺不透明底色，半透明的着色才不会透出底下的厚边
                    RoundedRectangle(cornerRadius: radius).fill(Color(nsColor: .windowBackgroundColor))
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
            .font(.headline)
            .foregroundStyle(.white)
            .padding(.horizontal, 26).padding(.vertical, 12)
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: 14).fill(color).overlay(RoundedRectangle(cornerRadius: 14).fill(.black.opacity(0.3))).offset(y: pressed ? 0 : 4)
                    RoundedRectangle(cornerRadius: 14).fill(color)
                }
            )
            .offset(y: pressed ? 4 : 0)
            .padding(.bottom, 4)
            .animation(.easeOut(duration: 0.08), value: pressed)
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

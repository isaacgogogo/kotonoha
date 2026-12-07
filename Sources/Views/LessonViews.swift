import SwiftUI

// MARK: - 首页：今日闯关路线（多邻国式蜿蜒路径）

struct LessonPathView: View {
    let done: [LessonRecord]
    let upcoming: [Lesson]
    let ready: Bool
    let start: (Lesson) -> Void

    /// 节点左右摆动的偏移，形成蜿蜒小路
    static let wiggle: [CGFloat] = [0, 46, 70, 46, 0, -46, -70, -46]
    @State private var pulse = false

    var body: some View {
        let shownDone = Array(done.suffix(2))
        let hiddenDone = done.count - shownDone.count
        let shownUp = Array(upcoming.prefix(5))
        let hiddenUp = upcoming.count - shownUp.count
        VStack(spacing: 6) {
            if hiddenDone > 0 {
                Text("✓ 已通关 \(done.count) 关").font(.caption).foregroundStyle(.secondary)
            }
            ForEach(Array(shownDone.enumerated()), id: \.offset) { i, r in
                doneNode(r).offset(x: Self.wiggle[(hiddenDone + i) % Self.wiggle.count])
            }
            if !ready {
                ProgressView().controlSize(.small).padding()
            }
            ForEach(Array(shownUp.enumerated()), id: \.element.id) { i, l in
                let pos = done.count + i
                if i == 0 { currentNode(l).offset(x: Self.wiggle[pos % Self.wiggle.count]) }
                else { lockedNode(l).offset(x: Self.wiggle[pos % Self.wiggle.count]) }
            }
            if hiddenUp > 0 {
                Text("… 还有 \(hiddenUp) 关").font(.caption).foregroundStyle(.secondary)
            }
            trophy.offset(x: Self.wiggle[(done.count + upcoming.count) % Self.wiggle.count])
        }
        .frame(maxWidth: .infinity)
        .onAppear { pulse = true }
    }

    func doneNode(_ r: LessonRecord) -> some View {
        let k = LessonKind(rawValue: r.kind) ?? .review
        return HStack(spacing: 12) {
            ZStack {
                Circle().fill(k.color).frame(width: 52, height: 52)
                Image(systemName: "checkmark").font(.title2.bold()).foregroundStyle(.white)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(r.title).font(.callout).foregroundStyle(.secondary)
                StarRow(stars: r.stars, size: 12)
            }
            .frame(width: 150, alignment: .leading)
        }
        .offset(x: 81)   // 让圆点本身落在中线上
    }

    func currentNode(_ l: Lesson) -> some View {
        Button { start(l) } label: {
            HStack(spacing: 12) {
                ZStack {
                    Circle().stroke(l.kind.color.opacity(0.35), lineWidth: 6).frame(width: 84, height: 84)
                        .scaleEffect(pulse ? 1.12 : 0.96)
                        .animation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true), value: pulse)
                    Circle().fill(l.kind.color).frame(width: 70, height: 70)
                        .shadow(color: l.kind.color.opacity(0.5), radius: 6, y: 3)
                    Text(l.kind.emoji).font(.system(size: 32))
                    TownieAvatar(t: Cast.host(for: l.kind), expr: .happy, size: 38)
                        .background(Circle().fill(Color(nsColor: .windowBackgroundColor)).padding(2))
                        .offset(x: 34, y: 30)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text("START ▶ · \(Cast.host(for: l.kind).name)带你学").font(.caption2.bold()).foregroundStyle(l.kind.color)
                    Text(l.title).font(.headline)
                    Text(l.subtitle).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    Text("约 \(l.minutes) 分钟").font(.caption2).foregroundStyle(.secondary)
                }
                .frame(width: 150, alignment: .leading)
            }
        }
        .buttonStyle(.plain)
        .offset(x: 81)
        .help("开始这一关")
    }

    func lockedNode(_ l: Lesson) -> some View {
        HStack(spacing: 12) {
            ZStack {
                Circle().fill(Color.secondary.opacity(0.15)).frame(width: 52, height: 52)
                Text(l.kind.emoji).font(.system(size: 22)).grayscale(1).opacity(0.6)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(l.title).font(.callout).foregroundStyle(.secondary)
                Text(l.subtitle).font(.caption2).foregroundStyle(.tertiary).lineLimit(1)
            }
            .frame(width: 150, alignment: .leading)
        }
        .offset(x: 81)
    }

    var trophy: some View {
        let allDone = upcoming.isEmpty && ready
        return HStack(spacing: 12) {
            ZStack {
                Circle().fill(allDone ? Theme.gold : Color.secondary.opacity(0.12)).frame(width: 60, height: 60)
                Text(allDone ? "🏆" : "🎁").font(.system(size: 28)).grayscale(allDone ? 0 : 0.6)
            }
            Text(allDone ? "今日全部通关！" : "全部通关：+50 XP")
                .font(.callout).foregroundStyle(allDone ? .primary : .secondary)
                .frame(width: 150, alignment: .leading)
        }
        .offset(x: 81)
    }
}

struct StarRow: View {
    let stars: Int
    var size: CGFloat = 14
    var body: some View {
        HStack(spacing: 2) {
            ForEach(0..<3, id: \.self) { i in
                Image(systemName: i < stars ? "star.fill" : "star")
                    .font(.system(size: size))
                    .foregroundStyle(i < stars ? Theme.gold : Color.secondary.opacity(0.4))
            }
        }
    }
}


import SwiftUI

// MARK: - 手机底部标签栏

extension NavItem {
    /// 手机底部标签栏直接放的几页，其余收进“更多”
    static let tabs: [NavItem] = [.home, .map, .yokai, .mock]
    var shortLabel: String {
        switch self {
        case .home: return "今日"
        case .map: return "地图"
        case .cast: return "NPC"
        case .yokai: return "错题"
        case .mock: return "模考"
        default: return label
        }
    }
}

struct GameTabBar: View {
    let badge: (NavItem) -> Int
    @ObservedObject private var router = Router.shared
    @State private var showMore = false

    var body: some View {
        HStack(spacing: 0) {
            ForEach(NavItem.tabs) { item in
                tab(icon: item.icon, label: item.shortLabel, color: item.color,
                    selected: router.nav == item, badge: badge(item)) { go(item) }
            }
            let inMore = !NavItem.tabs.contains(router.nav)
            tab(icon: inMore ? router.nav.icon : "square.grid.2x2.fill",
                label: inMore ? router.nav.shortLabel : "更多",
                color: inMore ? router.nav.color : Color(platform: Color.hex(0x8A8FA8)),
                selected: inMore, badge: badge(.yokai)) { showMore = true }
        }
        .padding(.horizontal, 6).padding(.top, 6)
        .background {
            ZStack(alignment: .top) {
                LinearGradient(colors: [GameColors.menuTop, GameColors.menuBottom], startPoint: .top, endPoint: .bottom)
                Rectangle().fill(Theme.gold.opacity(0.75)).frame(height: 2)
            }
            .ignoresSafeArea(edges: .bottom)
        }
        .sheet(isPresented: $showMore) {
            MoreMenu(badge: badge) { item in showMore = false; go(item) }
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
    }

    func go(_ item: NavItem) {
        guard router.nav != item else { return }
        SFX.play(.flip)
        withAnimation(.easeOut(duration: 0.15)) { router.nav = item }
    }

    func tab(icon: String, label: String, color: Color, selected: Bool, badge: Int, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 3) {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 34, height: 30)
                    .background {
                        RoundedRectangle(cornerRadius: 9, style: .continuous).fill(selected ? color : color.opacity(0.35))
                            .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(.white.opacity(selected ? 0.6 : 0.15), lineWidth: 1.5))
                            .shadow(color: .black.opacity(0.3), radius: 0, y: selected ? 2 : 0)
                    }
                    .overlay(alignment: .topTrailing) {
                        if badge > 0 {
                            Text("\(min(badge, 99))")
                                .font(.system(size: 9, weight: .heavy, design: .rounded)).monospacedDigit()
                                .foregroundStyle(.white)
                                .padding(.horizontal, 4).padding(.vertical, 1)
                                .background(Capsule().fill(Color.red))
                                .overlay(Capsule().strokeBorder(.white, lineWidth: 1))
                                .offset(x: 8, y: -5)
                        }
                    }
                Text(label)
                    .font(.system(size: 10, weight: selected ? .heavy : .bold, design: .rounded))
                    .foregroundStyle(selected ? GameColors.cream : .white.opacity(0.7))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.gamePlain)
        .accessibilityLabel(label)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// “更多”：全部页面按分组排成网格
struct MoreMenu: View {
    let badge: (NavItem) -> Int
    let pick: (NavItem) -> Void
    @ObservedObject private var router = Router.shared

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                ForEach(NavItem.sections, id: \.0) { sec in
                    HStack(spacing: 6) {
                        Text("✦").foregroundStyle(Theme.gold)
                        Text(sec.0).foregroundStyle(.white.opacity(0.6))
                        Rectangle().fill(.white.opacity(0.12)).frame(height: 1)
                    }
                    .font(.system(size: 12, weight: .heavy, design: .rounded))
                    .padding(.top, 10)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 10) {
                        ForEach(sec.1) { item in
                            Button { pick(item) } label: {
                                VStack(spacing: 5) {
                                    Image(systemName: item.icon)
                                        .font(.system(size: 18, weight: .bold))
                                        .foregroundStyle(.white)
                                        .frame(width: 46, height: 46)
                                        .background {
                                            RoundedRectangle(cornerRadius: 12, style: .continuous).fill(item.color)
                                                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(.white.opacity(router.nav == item ? 0.9 : 0.3), lineWidth: router.nav == item ? 2.5 : 1.5))
                                                .shadow(color: .black.opacity(0.3), radius: 0, y: 2)
                                        }
                                        .overlay(alignment: .topTrailing) {
                                            if badge(item) > 0 {
                                                Text("\(min(badge(item), 99))")
                                                    .font(.system(size: 10, weight: .heavy, design: .rounded)).monospacedDigit()
                                                    .foregroundStyle(.white)
                                                    .padding(.horizontal, 5).padding(.vertical, 1)
                                                    .background(Capsule().fill(Color.red))
                                                    .offset(x: 6, y: -6)
                                            }
                                        }
                                    Text(item.label)
                                        .font(.system(size: 11, weight: .bold, design: .rounded))
                                        .foregroundStyle(.white.opacity(0.92))
                                        .lineLimit(1).minimumScaleFactor(0.8)
                                }
                                .frame(maxWidth: .infinity)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.gamePlain)
                        }
                    }
                }
            }
            .padding(.horizontal, 18).padding(.vertical, 16)
        }
        .background(LinearGradient(colors: [GameColors.menuTop, GameColors.menuBottom], startPoint: .top, endPoint: .bottom).ignoresSafeArea())
        .fontDesign(.rounded)
    }
}

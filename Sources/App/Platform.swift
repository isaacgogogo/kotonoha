import SwiftUI

// 平台差异集中在这里：macOS 用 AppKit，iOS / iPadOS 用 UIKit

#if os(macOS)
import AppKit
typealias PlatformColor = NSColor

extension Color {
    init(platform c: NSColor) { self.init(nsColor: c) }
    /// 随浅色/深色模式切换的颜色
    static func dyn(_ light: NSColor, _ dark: NSColor) -> Color {
        Color(nsColor: NSColor(name: nil) { $0.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light })
    }
    /// 文本区背景色
    static let textBackground = Color(nsColor: .textBackgroundColor)
}

/// App 回到前台时发出的通知
let appDidBecomeActive = NSApplication.didBecomeActiveNotification
/// App 即将退到后台
let appWillResignActive = NSApplication.willResignActiveNotification

#else
import UIKit
typealias PlatformColor = UIColor

extension UIColor {
    convenience init(srgbRed r: CGFloat, green g: CGFloat, blue b: CGFloat, alpha a: CGFloat) {
        self.init(red: r, green: g, blue: b, alpha: a)
    }
}

extension Color {
    init(platform c: UIColor) { self.init(uiColor: c) }
    /// 随浅色/深色模式切换的颜色
    static func dyn(_ light: UIColor, _ dark: UIColor) -> Color {
        Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? dark : light })
    }
    /// 文本区背景色
    static let textBackground = Color(uiColor: .systemBackground)
}

/// App 回到前台时发出的通知
let appDidBecomeActive = UIApplication.didBecomeActiveNotification
/// App 即将退到后台
let appWillResignActive = UIApplication.willResignActiveNotification
#endif

extension Color {
    static func hex(_ v: UInt32) -> PlatformColor {
        PlatformColor(srgbRed: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255, blue: CGFloat(v & 0xFF) / 255, alpha: 1)
    }
    /// 取 sRGB 分量（两个平台通用）
    var rgbComponents: (r: Double, g: Double, b: Double) {
        var r: CGFloat = 0.5, g: CGFloat = 0.5, b: CGFloat = 0.5, a: CGFloat = 1
        #if os(macOS)
        (NSColor(self).usingColorSpace(.sRGB) ?? .gray).getRed(&r, green: &g, blue: &b, alpha: &a)
        #else
        UIColor(self).getRed(&r, green: &g, blue: &b, alpha: &a)
        #endif
        return (Double(r), Double(g), Double(b))
    }
}

/// 转圈指示器
struct Spinner: View {
    var size: CGFloat = 20
    var body: some View {
        ProgressView().progressViewStyle(.circular)
            .controlSize(size >= 28 ? .large : .regular)
    }
}

/// 左右分栏：macOS 可拖动分隔线，iOS 上是普通并排
struct SplitPane<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        #if os(macOS)
        HSplitView { content }
        #else
        HStack(spacing: 0) { content }
        #endif
    }
}

extension View {
    /// 表格不画斑马纹（iOS 表格本来就没有）
    @ViewBuilder func plainTableRows() -> some View {
        #if os(macOS)
        alternatingRowBackgrounds(.disabled)
        #else
        self
        #endif
    }
}

#if os(iOS)
import AVFoundation

enum AudioSessionSetup {
    /// iOS 要先声明音频用途：既要播放语音和音效，又要给口语题录音
    static func configure() {
        let s = AVAudioSession.sharedInstance()
        try? s.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetoothA2DP, .mixWithOthers])
        try? s.setActive(true)
    }
}
#endif

// MARK: - 窄屏（iPhone）布局

private struct IsCompactKey: EnvironmentKey { static let defaultValue = false }
private struct IsBackgroundPausedKey: EnvironmentKey { static let defaultValue = false }

extension EnvironmentValues {
    /// 窄屏布局（iPhone 竖屏、iPad 分屏窄栏）；macOS 永远是 false
    var isCompact: Bool {
        get { self[IsCompactKey.self] }
        set { self[IsCompactKey.self] = newValue }
    }
    /// 当前视图被上层全屏覆盖（如窗口内答题层）时为 true，用于暂停底层持续动画省电
    var isBackgroundPaused: Bool {
        get { self[IsBackgroundPausedKey.self] }
        set { self[IsBackgroundPausedKey.self] = newValue }
    }
}

/// 在根视图上调用：按系统的水平尺寸类别设置 isCompact
struct CompactDetector: ViewModifier {
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var hsc
    #endif
    func body(content: Content) -> some View {
        #if os(iOS)
        content.environment(\.isCompact, hsc == .compact)
        #else
        content
        #endif
    }
}

/// 宽屏横排、窄屏竖排
struct AdaptiveStack<Content: View>: View {
    var spacing: CGFloat = 16
    var alignment: VerticalAlignment = .top
    @ViewBuilder var content: Content
    @Environment(\.isCompact) private var compact
    var body: some View {
        if compact {
            VStack(alignment: .leading, spacing: spacing) { content }
        } else {
            HStack(alignment: alignment, spacing: spacing) { content }
        }
    }
}

private struct AdaptiveWidth: ViewModifier {
    let width: CGFloat
    let alignment: Alignment
    let fill: Bool
    @Environment(\.isCompact) private var compact
    func body(content: Content) -> some View {
        if compact {
            content.frame(maxWidth: fill ? .infinity : width, alignment: alignment)
        } else {
            content.frame(width: width, alignment: alignment)
        }
    }
}

private struct AdaptiveMaxWidth: ViewModifier {
    let width: CGFloat
    let alignment: Alignment
    @Environment(\.isCompact) private var compact
    func body(content: Content) -> some View {
        content.frame(maxWidth: compact ? .infinity : width, alignment: alignment)
    }
}

private struct PagePadding: ViewModifier {
    let regular: CGFloat
    @Environment(\.isCompact) private var compact
    func body(content: Content) -> some View { content.padding(compact ? 14 : regular) }
}

extension View {
    /// 宽屏固定宽度；窄屏撑满（fill）或以它为最大宽度
    func adaptiveWidth(_ w: CGFloat, alignment: Alignment = .center, fill: Bool = true) -> some View {
        modifier(AdaptiveWidth(width: w, alignment: alignment, fill: fill))
    }
    /// 宽屏限制最大宽度；窄屏撑满
    func adaptiveMaxWidth(_ w: CGFloat, alignment: Alignment = .center) -> some View {
        modifier(AdaptiveMaxWidth(width: w, alignment: alignment))
    }
    /// 页面四周留白：窄屏收窄
    func pagePadding(_ regular: CGFloat = 24) -> some View { modifier(PagePadding(regular: regular)) }

    /// 弹窗尺寸：macOS 用固定尺寸，iOS 交给系统（全屏或表单）
    @ViewBuilder func sheetFrame(width: CGFloat? = nil, height: CGFloat? = nil) -> some View {
        #if os(macOS)
        frame(width: width, height: height)
        #else
        frame(maxWidth: .infinity, maxHeight: .infinity)
        #endif
    }
    /// 弹窗最小尺寸：只在 macOS 上生效
    @ViewBuilder func sheetMinFrame(minWidth: CGFloat? = nil, minHeight: CGFloat? = nil) -> some View {
        #if os(macOS)
        frame(minWidth: minWidth, minHeight: minHeight)
        #else
        self
        #endif
    }
}

enum Device {
    static var isPhone: Bool {
        #if os(iOS)
        UIDevice.current.userInterfaceIdiom == .phone
        #else
        false
        #endif
    }
    /// 自适应网格的最小列宽：手机上不超过屏幕能放下的宽度
    static func gridMin(_ v: CGFloat) -> CGFloat { isPhone ? min(v, 300) : v }
}

#if os(macOS)
private struct InWindowSessionCover<Item: Identifiable, Cover: View>: ViewModifier {
    @Binding var item: Item?
    let cover: (Item) -> Cover

    @State private var renderedItem: Item?
    @State private var visible = false
    @State private var dismissTask: Task<Void, Never>?

    func body(content: Content) -> some View {
        let covering = renderedItem != nil
        ZStack {
            content
                .environment(\.isBackgroundPaused, visible)
                .scaleEffect(visible ? 0.97 : 1.0)
                .opacity(visible ? 0.0 : 1.0)
                .allowsHitTesting(!covering)
                .disabled(covering)

            if covering {
                Color.black
                    .opacity(visible ? 0.18 : 0.0)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
                    .zIndex(99)
            }

            if let value = renderedItem {
                cover(value)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(GameBackdrop())
                    .opacity(visible ? 1.0 : 0.0)
                    .scaleEffect(visible ? 1.0 : 0.965)
                    .offset(y: visible ? 0 : 26)
                    .allowsHitTesting(visible)
                    .zIndex(100)
            }
        }
        .clipped()
        .onAppear {
            if let initial = item {
                renderedItem = initial
                visible = true
            }
        }
        .onChange(of: item?.id) { _, _ in
            syncItem()
        }
        .onDisappear {
            dismissTask?.cancel()
            dismissTask = nil
        }
    }

    private func syncItem() {
        dismissTask?.cancel()
        dismissTask = nil

        if let next = item {
            if renderedItem != nil && visible {
                withAnimation(.easeInOut(duration: 0.22)) {
                    renderedItem = next
                }
            } else {
                renderedItem = next
                visible = false
                DispatchQueue.main.async {
                    guard item?.id == next.id else { return }
                    withAnimation(.spring(response: 0.38, dampingFraction: 0.86)) {
                        visible = true
                    }
                }
            }
        } else if renderedItem != nil {
            withAnimation(.easeInOut(duration: 0.26)) {
                visible = false
            }
            dismissTask = Task { @MainActor in
                try? await Task.sleep(nanoseconds: 280_000_000)
                guard !Task.isCancelled, item == nil else { return }
                renderedItem = nil
            }
        }
    }
}
#endif

extension View {
    /// 学习会话：iOS 全屏覆盖，macOS 直接在当前窗口内带进出动画覆盖绘制
    @ViewBuilder func sessionCover<Item: Identifiable, V: View>(item: Binding<Item?>, @ViewBuilder content: @escaping (Item) -> V) -> some View {
        #if os(iOS)
        fullScreenCover(item: item, content: content)
        #else
        modifier(InWindowSessionCover(item: item, cover: content))
        #endif
    }
}

/// 宽屏是一行（HStack）；窄屏放不下时自动换行
struct AdaptiveRow<Content: View>: View {
    var spacing: CGFloat = 8
    var alignment: VerticalAlignment = .center
    @ViewBuilder var content: Content
    @Environment(\.isCompact) private var compact
    var body: some View {
        if compact {
            WrapLayout(spacing: spacing) { content }
        } else {
            HStack(alignment: alignment, spacing: spacing) { content }
        }
    }
}

// MARK: - 夜间配色

/// 夜里背景换成深色夜空时，浅色模式下的黑字会看不清：这时让内容也用深色配色
struct NightAware: ViewModifier {
    @Environment(\.colorScheme) private var scheme
    func body(content: Content) -> some View {
        TimelineView(.everyMinute) { tl in
            let night = scheme == .light && DayPhase.now(dark: false, date: tl.date) == .night
            content.environment(\.colorScheme, night ? .dark : scheme)
        }
    }
}

extension View {
    func nightAware() -> some View { modifier(NightAware()) }
}

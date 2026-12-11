import Foundation
import Network
import SwiftUI

/// iCloud 同步：每台设备把自己的学习数据写成 iCloud 容器里的一个文件（state-<设备>.json），
/// 再读取其它设备的文件合并进来。每个文件只有一台设备写，所以不会有写入冲突；
/// 合并规则见 StateMerge。
///
/// 需要 iCloud 能力（签名团队 + iCloud Documents 容器），见 Config/Signing.xcconfig。
/// 没有 iCloud 时（未登录、未签名、模拟器未登录）自动停用，不影响本地使用。
@MainActor
final class CloudSync: ObservableObject {
    static let shared = CloudSync()
    nonisolated static let containerID = "iCloud.com.isaac.kotonoha"

    enum SyncMode: String, CaseIterable, Identifiable {
        case always
        case wifiOnly
        case off

        var id: String { rawValue }
    }

    enum Status: Equatable {
        case off            // 用户关掉了
        case waitingForWiFi // iOS 仅 Wi-Fi 同步模式下，当前未连 Wi-Fi
        case connecting
        case unavailable    // 没登录 iCloud，或这个版本没有 iCloud 能力
        case ready
    }

    @Published private(set) var status: Status = .connecting
    @Published private(set) var lastSync: Date?
    /// 发现的其它设备数
    @Published private(set) var peers = 0
    @Published var mode: SyncMode {
        didSet {
            UserDefaults.standard.set(mode.rawValue, forKey: "iCloudSyncMode")
            UserDefaults.standard.set(mode != .off, forKey: "iCloudSyncOn")
            applyModeChange()
        }
    }

    /// macOS 设置里的单一开关绑定
    var enabled: Bool {
        get { mode != .off }
        set { mode = newValue ? .always : .off }
    }

    private var folder: URL?
    private var query: NSMetadataQuery?
    private var observers: [NSObjectProtocol] = []
    private var pushTask: Task<Void, Never>?
    private var started = false
    private let io = SyncIO()

    #if os(iOS)
    private let netMonitor = NWPathMonitor()
    private let netQueue = DispatchQueue(label: "com.isaac.kotonoha.cloudsync.net")
    private var isOnWiFi = false
    #endif

    /// 本机文件名（每台设备一个固定 id）
    private let fileName: String = {
        let k = "iCloudSyncDeviceID"
        let id = UserDefaults.standard.string(forKey: k) ?? {
            let n = UUID().uuidString
            UserDefaults.standard.set(n, forKey: k)
            return n
        }()
        return "state-\(id).json"
    }()

    private var canSyncNow: Bool {
        #if os(iOS)
        switch mode {
        case .always: return true
        case .wifiOnly: return isOnWiFi
        case .off: return false
        }
        #else
        return mode != .off
        #endif
    }

    private init() {
        if let raw = UserDefaults.standard.string(forKey: "iCloudSyncMode"),
           let saved = SyncMode(rawValue: raw) {
            #if os(iOS)
            mode = saved
            #else
            mode = saved == .off ? .off : .always
            #endif
        } else {
            let on = UserDefaults.standard.object(forKey: "iCloudSyncOn") as? Bool ?? true
            mode = on ? .always : .off
        }

        #if os(iOS)
        netMonitor.pathUpdateHandler = { [weak self] path in
            let wifi = path.status == .satisfied && path.usesInterfaceType(.wifi)
            Task { @MainActor [weak self] in
                self?.handleWiFiChange(wifi)
            }
        }
        netMonitor.start(queue: netQueue)
        #endif
    }

    // MARK: 连接

    /// App 启动时调用一次
    func start() {
        guard mode != .off else { status = .off; return }
        guard canSyncNow else { status = .waitingForWiFi; return }
        guard !started else { pull(); return }
        started = true
        status = .connecting
        Task.detached(priority: .utility) {
            // 第一次取容器地址可能要等 iCloud 准备好，不能在主线程上
            let url = FileManager.default.url(forUbiquityContainerIdentifier: CloudSync.containerID)
            await MainActor.run { self.connected(url) }
        }
    }

    private func applyModeChange() {
        switch mode {
        case .off:
            stop(newStatus: .off)
        case .always:
            start()
        case .wifiOnly:
            if canSyncNow {
                start()
            } else {
                stop(newStatus: .waitingForWiFi)
            }
        }
    }

    #if os(iOS)
    private func handleWiFiChange(_ wifi: Bool) {
        let changed = (wifi != isOnWiFi)
        isOnWiFi = wifi
        guard mode == .wifiOnly else { return }
        if wifi {
            if status != .ready && status != .connecting {
                start()
            } else if changed {
                pull()
            }
        } else {
            stop(newStatus: .waitingForWiFi)
        }
    }
    #endif

    private func stop(newStatus: Status = .off) {
        query?.stop(); query = nil
        observers.forEach { NotificationCenter.default.removeObserver($0) }
        observers = []
        pushTask?.cancel()
        folder = nil
        started = false
        status = newStatus
    }

    private func connected(_ container: URL?) {
        guard mode != .off else { started = false; status = .off; return }
        guard canSyncNow else { started = false; status = .waitingForWiFi; return }
        guard let container else { status = .unavailable; started = false; return }
        let dir = container.appendingPathComponent("Sync", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        folder = dir
        status = .ready
        startQuery()
        pushNow()
    }

    /// 监听 iCloud 里其它设备文件的变化
    private func startQuery() {
        let q = NSMetadataQuery()
        q.searchScopes = [NSMetadataQueryUbiquitousDataScope]
        q.predicate = NSPredicate(format: "%K LIKE %@", NSMetadataItemFSNameKey, "state-*.json")
        for name in [Notification.Name.NSMetadataQueryDidFinishGathering, .NSMetadataQueryDidUpdate] {
            observers.append(NotificationCenter.default.addObserver(forName: name, object: q, queue: .main) { _ in
                MainActor.assumeIsolated { CloudSync.shared.pull() }
            })
        }
        q.start()
        query = q
    }

    // MARK: 读取其它设备

    /// 读取其它设备的文件并合并（App 回到前台、iCloud 有更新时调用）
    func pull() {
        guard canSyncNow, status == .ready, let folder else { return }
        var urls: [URL] = []
        if let q = query {
            q.disableUpdates()
            for case let item as NSMetadataItem in q.results {
                if let u = item.value(forAttribute: NSMetadataItemURLKey) as? URL { urls.append(u) }
            }
            q.enableUpdates()
        }
        if urls.isEmpty {
            urls = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        }
        let mine = fileName
        let others = urls.filter { $0.lastPathComponent.hasPrefix("state-") && $0.lastPathComponent.hasSuffix(".json") && $0.lastPathComponent != mine }
        peers = others.count
        guard !others.isEmpty else { lastSync = Date(); return }
        let io = self.io
        Task.detached(priority: .utility) {
            let states = io.readChanged(others)
            await MainActor.run { self.apply(states) }
        }
    }

    private func apply(_ remotes: [UserState]) {
        lastSync = Date()
        guard !remotes.isEmpty else { return }
        let store = UserStore.shared
        var merged = store.state
        for r in remotes { merged = StateMerge.merge(merged, r) }
        if !StateMerge.same(merged, store.state) {
            store.applyMerged(merged)   // 会保存并把合并结果推上去，其它设备随之一致
        }
    }

    // MARK: 写入本机文件

    /// 本地保存后调用：稍等片刻再推，连续答题时不会每题都写一次
    func schedulePush() {
        guard canSyncNow, status == .ready else { return }
        pushTask?.cancel()
        pushTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            guard !Task.isCancelled else { return }
            self?.pushNow()
        }
    }

    /// 立即把本机数据写到 iCloud（App 进入后台时也调用）
    func pushNow() {
        pushTask?.cancel()
        guard canSyncNow, status == .ready, let folder,
              let data = try? JSONEncoder.iso.encode(UserStore.shared.state) else { return }
        let url = folder.appendingPathComponent(fileName)
        let io = self.io
        Task.detached(priority: .utility) {
            let ok = io.write(data, to: url)
            if ok { await MainActor.run { self.lastSync = Date() } }
        }
    }

    /// 删除 iCloud 容器里所有设备的同步进度文件（重置全部进度时调用）
    func deleteAllCloudData() {
        pushTask?.cancel()
        var knownURLs: [URL] = []
        if let q = query {
            q.disableUpdates()
            for case let item as NSMetadataItem in q.results {
                if let u = item.value(forAttribute: NSMetadataItemURLKey) as? URL { knownURLs.append(u) }
            }
            q.enableUpdates()
        }
        let existingFolder = self.folder
        let io = self.io
        Task.detached(priority: .utility) {
            let dir = existingFolder ?? FileManager.default
                .url(forUbiquityContainerIdentifier: CloudSync.containerID)?
                .appendingPathComponent("Sync", isDirectory: true)
            guard let dir else { return }
            io.deleteAll(in: dir, extra: knownURLs)
            await MainActor.run {
                self.peers = 0
                self.lastSync = nil
            }
        }
    }

    var statusText: String {
        switch status {
        case .off: return L10n.tr("cloudSync.f628761b", "已关闭")
        case .waitingForWiFi: return L10n.tr("cloudSync.5596e92c", "等待连接 Wi-Fi 后同步")
        case .connecting: return L10n.tr("cloudSync.39a98507", "正在连接 iCloud…")
        case .unavailable: return L10n.tr("cloudSync.4311c3f6", "不可用：请在系统设置里登录 iCloud 并打开 iCloud 云盘（自行编译的版本还需要配置签名团队）")
        case .ready:
            let prefix = mode == .wifiOnly ? L10n.tr("cloudSync.dd69fe80", "已开启（仅 Wi-Fi）") : L10n.tr("cloudSync.d78cde07", "已开启")
            let others = peers == 0 ? L10n.tr("cloudSync.73f22c13", "还没有发现其它设备") : L10n.tr("cloudSync.9213a2a5", "已连接 {0} 台其它设备", peers)
            if let t = lastSync {
                let f = DateFormatter(); f.dateFormat = "HH:mm:ss"
                return L10n.tr("cloudSync.70326c7e", "{0} · {1} · 上次同步 {2}", prefix, others, f.string(from: t))
            }
            return "\(prefix) · \(others)"
        }
    }
}

/// 文件读写放在后台线程，用 NSFileCoordinator 协调 iCloud 的下载和上传
private final class SyncIO: @unchecked Sendable {
    private let lock = NSLock()
    /// 每个文件上次读到时的修改时间，没变就不再读
    private var seen: [String: Date] = [:]

    func readChanged(_ urls: [URL]) -> [UserState] {
        var out: [UserState] = []
        for url in urls {
            // 还没下载到本机的先请求下载，下载完 NSMetadataQuery 会再通知一次
            let keys: Set<URLResourceKey> = [.ubiquitousItemDownloadingStatusKey, .contentModificationDateKey]
            let v = try? url.resourceValues(forKeys: keys)
            if let st = v?.ubiquitousItemDownloadingStatus, st != .current {
                try? FileManager.default.startDownloadingUbiquitousItem(at: url)
                if st == .notDownloaded { continue }
            }
            let mod = v?.contentModificationDate ?? Date()
            lock.lock(); let last = seen[url.lastPathComponent]; lock.unlock()
            if let last, last >= mod { continue }

            var data: Data?
            var err: NSError?
            NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &err) { u in
                data = try? Data(contentsOf: u)
            }
            guard let data, let s = try? JSONDecoder.iso.decode(UserState.self, from: data) else { continue }
            lock.lock(); seen[url.lastPathComponent] = mod; lock.unlock()
            out.append(s)
        }
        return out
    }

    func write(_ data: Data, to url: URL) -> Bool {
        var ok = false
        var err: NSError?
        NSFileCoordinator().coordinate(writingItemAt: url, options: .forReplacing, error: &err) { u in
            ok = (try? data.write(to: u, options: .atomic)) != nil
        }
        return ok && err == nil
    }

    func deleteAll(in dir: URL, extra: [URL] = []) {
        lock.lock(); seen.removeAll(); lock.unlock()
        let dirURLs = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []
        var targets: [URL] = []
        var visited = Set<String>()
        for url in extra + dirURLs {
            let name = url.lastPathComponent
            let isState = (name.hasPrefix("state-") && name.hasSuffix(".json"))
                || (name.hasPrefix(".state-") && name.hasSuffix(".json.icloud"))
            if isState && visited.insert(url.path).inserted {
                targets.append(url)
            }
        }
        for url in targets {
            var err: NSError?
            NSFileCoordinator().coordinate(writingItemAt: url, options: .forDeleting, error: &err) { u in
                try? FileManager.default.removeItem(at: u)
            }
        }
    }
}

import Foundation
import SwiftUI

enum HubTab: Int, CaseIterable {
    case servers = 0
    case production = 1
    case agents = 2
    case system = 3
}

struct ThreadItem: Identifiable {
    var id: String
    var isDraft: Bool
    var convId: String
    var title: String
    var model: String = "pro"
    var draftText: String = ""
    var pendingUserMsg: String = ""
    var sending: Bool = false
}

struct SubAppTarget: Identifiable {
    let id = UUID()
    let url: URL
    let title: String
}

struct MonoDialogContent: Identifiable {
    let id = UUID()
    let title: String
    let text: String
    var projectIdForClear: String? = nil
    var showCopyMarkdown: Bool = false
}

struct GalleryEntry: Identifiable, Hashable {
    var id: String { path }
    let path: String
    let title: String
    let meta: String
    var width: Int = 0
    var height: Int = 0
}

struct MarkdownDocTarget: Identifiable {
    let id = UUID()
    let path: String
}

struct VideoPreviewTarget: Identifiable {
    let id = UUID()
    let path: String
    let title: String
}

struct GalleryPreviewSession: Identifiable {
    let id = UUID()
    let items: [GalleryEntry]
    let startIndex: Int
    let loadFullComfy: Bool
    let isComfy: Bool
    var comfyFolder: String = "output"
}

struct NewThreadPrefill: Identifiable {
    let id = UUID()
    let hubProjectId: String
    let initTitle: String
    let initPrompt: String
}

struct ProjectEditTarget: Identifiable {
    let id = UUID()
    let existing: JSONObj?
}

@MainActor
final class HubStore: ObservableObject {
    static let appVersion: String = (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "3.7.2"
    static let buildNumber: Int = Int((Bundle.main.infoDictionary?["CFBundleVersion"] as? String) ?? "14") ?? 14

    let api = HubApiClient()
    let sound = SoundFx()

    @Published var isConnecting: Bool = true
    @Published var isUnlocked: Bool = false
    @Published var lockMessage: String = "Đang tự dò máy chủ RTX 3060..."
    @Published var activeTab: HubTab = .servers
    @Published var statusFilter: String = "all"
    @Published var searchQuery: String = ""
    @Published var activeDuAnId: String = ""
    @Published var splitTwoCols: Bool = true

    @Published var themeMode: String
    @Published var soundEnabled: Bool
    @Published var comfyBlurEnabled: Bool
    @Published var comfyGridSize: String
    @Published var comfyVaultUnlocked: Bool = false
    @Published var comfyFolder: String = "output"
    @Published var comfyLoadedFolder: String = ""
    @Published var comfyLoading: Bool = false
    @Published var comfyLoadError: String = ""
    @Published var comfyShowAll: Bool = false
    @Published var comfyItems: [GalleryEntry] = []
    @Published var comfyOutputCount: Int = 0
    @Published var comfyVaultCount: Int = -1
    @Published var showComfyChangePass: Bool = false
    @Published var showQuickVaultUnlock: Bool = false
    @Published var comfySelectMode: Bool = false
    @Published var comfySelectedPaths: Set<String> = []
    var pendingMovePathsAfterUnlock: [String]? = nil
    var pendingMoveTargetAfterUnlock: String = "vault"

    @Published var overview: JSONObj? = nil
    @Published var appVersionInfo: JSONObj? = nil
    @Published var liveStamp: String = "Đang kết nối..."
    @Published var busyProjectIds: Set<String> = []
    @Published var busyMacros: Set<String> = []
    @Published var scanningRadar: Bool = false
    @Published var refreshingSupabase: Bool = false

    @Published var boards: [String: [ThreadItem]] = [:]
    @Published var activeKeyByBoard: [String: String] = [:]
    @Published var threadCache: [String: JSONObj] = [:]
    @Published var expandedToolTurns: Set<String> = []

    @Published var toastText: String? = nil
    @Published var toastIsError: Bool = false

    // Shared modal/sheet states
    @Published var showServerPicker: Bool = false
    @Published var showCleanupSheet: Bool = false
    @Published var subAppTarget: SubAppTarget? = nil
    @Published var monoDialog: MonoDialogContent? = nil
    @Published var markdownDocTarget: MarkdownDocTarget? = nil
    @Published var videoTarget: VideoPreviewTarget? = nil
    @Published var gallerySession: GalleryPreviewSession? = nil
    @Published var projectEditTarget: ProjectEditTarget? = nil
    @Published var newThreadPrefill: NewThreadPrefill? = nil
    @Published var fanoutProjectId: String? = nil
    @Published var historyPickerProjectId: String? = nil

    private var prevRunningAgents: Set<String>? = nil
    private var prevProjectStatuses: [String: String]? = nil
    private var lastReplySig: [String: String] = [:]
    private var hydratedBoardsFromServer: Bool = false
    private var overviewTask: Task<Void, Never>? = nil
    private var threadTask: Task<Void, Never>? = nil
    private var comfyReqSeq: Int = 0
    private var toastDismissTask: Task<Void, Never>? = nil

    init() {
        self.themeMode = api.themeMode
        self.soundEnabled = api.isSoundEnabled
        self.comfyBlurEnabled = api.isComfyBlurEnabled
        self.comfyGridSize = api.comfyGridSize
        self.sound.isEnabled = self.soundEnabled
    }

    func startDiscovery() {
        isConnecting = true
        lockMessage = "Đang tự dò máy chủ RTX 3060 (Tailscale / LAN)..."
        Task {
            let found = await api.autoDiscover()
            isConnecting = false
            guard let found = found else {
                isUnlocked = false
                lockMessage = "Chưa tìm thấy máy chủ. Kiểm tra Tailscale / Wi-Fi hoặc bấm Đổi máy chủ."
                return
            }
            if !found.remoteEnabled {
                isUnlocked = false
                lockMessage = "Truy cập từ xa đang tắt trên máy chủ (\(found.url)). Hãy mở Trạm Chỉ Huy trên PC → Từ xa để bật."
            } else if found.authenticated {
                isUnlocked = true
                await fetchOverview(force: true)
            } else {
                isUnlocked = false
                lockMessage = "Đã kết nối: \(found.url)"
            }
        }
    }

    func startPolling() {
        stopPolling()
        overviewTask = Task {
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 4_500_000_000)
                if Task.isCancelled { break }
                if isUnlocked {
                    await fetchOverview(force: false)
                }
            }
        }
        threadTask = Task {
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 2_200_000_000)
                if Task.isCancelled { break }
                if isUnlocked && activeTab == .agents {
                    await refreshVisibleThreads()
                }
            }
        }
    }

    func stopPolling() {
        overviewTask?.cancel()
        overviewTask = nil
        threadTask?.cancel()
        threadTask = nil
    }

    func login(pin: String) async -> String? {
        let res = await api.login(pin: pin)
        if res.statusCode == 200, let j = res.json, j.bool("ok") {
            let tok = j.str("token")
            if !tok.isEmpty {
                api.token = tok
            }
            sound.playDone()
            isUnlocked = true
            await fetchOverview(force: true)
            return nil
        }
        sound.playError()
        return res.error ?? "Mã PIN không đúng."
    }

    func logout() {
        Task {
            _ = await api.logout()
            api.token = ""
            isUnlocked = false
            lockMessage = "Đã khóa ứng dụng. Nhập mã PIN để mở lại."
        }
    }

    func cycleTheme() {
        let next = themeMode == "auto" ? "dark" : (themeMode == "dark" ? "light" : "auto")
        themeMode = next
        api.themeMode = next
    }

    var themeLabel: String {
        if themeMode == "dark" { return "Tối" }
        if themeMode == "light" { return "Sáng" }
        return "Tự động"
    }

    func toggleSound() {
        soundEnabled.toggle()
        api.isSoundEnabled = soundEnabled
        sound.isEnabled = soundEnabled
        if soundEnabled {
            sound.playDone(force: true)
        }
    }

    func toggleComfyBlur() {
        comfyBlurEnabled.toggle()
        api.isComfyBlurEnabled = comfyBlurEnabled
    }

    func setComfyGridSize(_ sz: String) {
        let clean = ["s", "m", "l", "xl"].contains(sz) ? sz : "m"
        comfyGridSize = clean
        api.comfyGridSize = clean
    }

    func lockComfyVault() {
        api.comfyVaultToken = ""
        comfyVaultUnlocked = false
        comfyVaultCount = -1
        comfySelectMode = false
        comfySelectedPaths.removeAll()
        comfyShowAll = false
        comfyFolder = "output"
        comfyLoadedFolder = ""
        comfyLoadError = ""
        MediaCache.shared.removeAll()
        Task { await reloadComfyFolder("output") }
        showToast("Đã khóa lại Kho Bí Mật.")
    }

    func refreshAppVersion() async {
        let res = await api.fetchAppVersion()
        if res.statusCode == 200, let j = res.json {
            appVersionInfo = j
        }
    }

    func reloadComfyFolder(_ folder: String) async {
        comfyReqSeq += 1
        let mySeq = comfyReqSeq
        let f = folder == "vault" ? "vault" : "output"
        comfyFolder = f
        if f == "vault" && !comfyVaultUnlocked {
            comfyItems = []
            comfyLoadedFolder = ""
            comfyLoadError = ""
            return
        }
        comfyLoading = true
        comfyLoadError = ""
        let res = await api.fetchComfyGallery(folder: f, limit: 300)
        guard mySeq == comfyReqSeq, comfyFolder == f else { return }
        comfyLoading = false
        if res.statusCode == 403 {
            if f == "vault" {
                api.comfyVaultToken = ""
                comfyVaultUnlocked = false
                comfyVaultCount = -1
                comfyItems = []
                comfyLoadedFolder = ""
                showToast("Kho Bí Mật đang khóa. Vui lòng nhập Pass.", isError: true)
            } else {
                comfyLoadedFolder = ""
                comfyLoadError = res.error ?? "Server đang yêu cầu Pass Bí Mật cho cả mục Output."
            }
            return
        }
        guard res.statusCode == 200, let j = res.json else {
            comfyLoadedFolder = ""
            comfyLoadError = res.error ?? "Không tải được kho ảnh ComfyUI."
            return
        }
        comfyOutputCount = j.int("outputCount")
        if j.raw["vaultCount"] is NSNull {
            comfyVaultCount = -1
        } else {
            comfyVaultCount = j.int("vaultCount", comfyVaultUnlocked ? 0 : -1)
        }
        comfyItems = j.arr("items").compactMap { it in
            let p = it.str("path")
            guard !p.isEmpty else { return nil }
            let kb = it.double("sizeKb")
            return GalleryEntry(
                path: p,
                title: it.str("name", "image.png"),
                meta: kb > 0 ? String(format: "%.1f KB", kb) : "",
                width: it.int("width"),
                height: it.int("height")
            )
        }
        comfyLoadedFolder = f
        comfyLoadError = ""
    }

    func setupComfyPass(currentPass: String, newPass: String) async -> String? {
        let res = await api.setupComfyPass(currentPass: currentPass, newPass: newPass)
        if res.statusCode == 200, let j = res.json, !j.str("vaultToken").isEmpty {
            api.comfyVaultToken = j.str("vaultToken")
            comfyVaultUnlocked = true
            await completePendingMoveOrReload()
            await fetchOverview(force: true)
            showToast(currentPass.isEmpty ? "Đã đặt Pass Bí Mật & mở kho!" : "Đã đổi Pass Bí Mật kho ComfyUI!")
            return nil
        }
        return res.error ?? "Không đặt được Pass"
    }

    func unlockComfy(_ pass: String) async -> String? {
        let res = await api.unlockComfy(pass: pass)
        if res.statusCode == 200, let j = res.json, !j.str("vaultToken").isEmpty {
            api.comfyVaultToken = j.str("vaultToken")
            comfyVaultUnlocked = true
            await completePendingMoveOrReload()
            showToast("Đã mở Kho Bí Mật!")
            return nil
        }
        return res.error ?? "Pass Bí Mật không đúng"
    }

    private func completePendingMoveOrReload() async {
        if let pending = pendingMovePathsAfterUnlock, !pending.isEmpty {
            let tgt = pendingMoveTargetAfterUnlock
            pendingMovePathsAfterUnlock = nil
            let res = await api.moveComfy(paths: pending, target: tgt)
            if res.statusCode == 200 {
                comfySelectedPaths.removeAll()
                comfySelectMode = false
                showToast(tgt == "vault" ? "Đã cất vào Kho Bí Mật" : "Đã trả về Output")
            } else {
                showToast(res.error ?? "Lỗi chuyển ảnh", isError: true)
            }
        }
        await reloadComfyFolder(comfyFolder)
    }

    func moveSelectedComfy() async {
        let paths = Array(comfySelectedPaths)
        guard !paths.isEmpty else { return }
        let tgt = comfyFolder == "vault" ? "output" : "vault"
        if !comfyVaultUnlocked {
            pendingMovePathsAfterUnlock = paths
            pendingMoveTargetAfterUnlock = tgt
            showQuickVaultUnlock = true
            return
        }
        let res = await api.moveComfy(paths: paths, target: tgt)
        if res.statusCode == 200 {
            comfySelectedPaths.removeAll()
            comfySelectMode = false
            await reloadComfyFolder(comfyFolder)
            showToast(tgt == "vault" ? "Đã cất vào Kho Bí Mật" : "Đã trả về Output")
        } else if res.statusCode == 403 {
            api.comfyVaultToken = ""
            comfyVaultUnlocked = false
            pendingMovePathsAfterUnlock = paths
            pendingMoveTargetAfterUnlock = tgt
            showQuickVaultUnlock = true
        } else {
            showToast(res.error ?? "Lỗi chuyển ảnh", isError: true)
        }
    }

    func toggleSelectAllVisibleComfy() {
        let total = comfyItems.count
        let shown = comfyShowAll ? total : min(24, total)
        let visiblePaths = comfyItems.prefix(shown).map { $0.path }
        if !visiblePaths.isEmpty && visiblePaths.allSatisfy({ comfySelectedPaths.contains($0) }) {
            comfySelectedPaths.removeAll()
        } else {
            comfySelectedPaths = Set(visiblePaths)
        }
    }

    func deleteSelectedComfy() async {
        let paths = Array(comfySelectedPaths)
        guard !paths.isEmpty else { return }
        let res = await api.deleteComfy(paths: paths)
        if res.statusCode == 200 {
            comfySelectedPaths.removeAll()
            comfySelectMode = false
            await reloadComfyFolder(comfyFolder)
            showToast("Đã xoá ảnh đã chọn")
        } else if res.statusCode == 403 {
            api.comfyVaultToken = ""
            comfyVaultUnlocked = false
            showQuickVaultUnlock = true
        } else {
            showToast(res.error ?? "Lỗi xoá ảnh", isError: true)
        }
    }

    func showToast(_ msg: String, isError: Bool = false) {
        toastText = msg
        toastIsError = isError
        toastDismissTask?.cancel()
        toastDismissTask = Task {
            try? await Task.sleep(nanoseconds: 2_800_000_000)
            if !Task.isCancelled {
                toastText = nil
            }
        }
    }

    func fetchOverview(force: Bool) async {
        let res = await api.fetchOverview(force: force)
        if res.statusCode == 401 {
            api.token = ""
            isUnlocked = false
            lockMessage = "Phiên đăng nhập đã hết hạn. Vui lòng nhập lại mã PIN."
            return
        }
        guard res.statusCode == 200, let json = res.json else {
            liveStamp = "Mất kết nối"
            if force {
                showToast("Lỗi tải dữ liệu: \(res.error ?? "không rõ")", isError: true)
            }
            return
        }
        detectTransitionsAndPlaySounds(json)
        overview = json
        api.updateNetworkHints(json.obj("networkHints"))
        hydrateBoardsIfNeeded(json)
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.dateFormat = "HH:mm:ss"
        liveStamp = "Live · \(df.string(from: Date()))"
        if activeDuAnId.isEmpty {
            activeDuAnId = defaultDuAnId()
        }
    }

    private func hydrateBoardsIfNeeded(_ data: JSONObj) {
        guard !hydratedBoardsFromServer, let ht = data.obj("hubThreads") else { return }
        hydratedBoardsFromServer = true
        let convs = data.arr("recentConversations")
        var convMap: [String: JSONObj] = [:]
        for c in convs {
            let cid = c.str("id")
            if !cid.isEmpty { convMap[cid] = c }
        }
        if let boardsObj = ht.obj("boards") {
            for (pid, rawVal) in boardsObj.raw {
                guard let dict = rawVal as? [String: Any] else { continue }
                let bObj = JSONObj(dict)
                let openIds = bObj.strArr("openConvIds")
                if openIds.isEmpty || !(boards[pid]?.isEmpty ?? true) { continue }
                var items: [ThreadItem] = []
                for cid in openIds {
                    let title = convMap[cid]?.str("title") ?? String(cid.prefix(8))
                    items.append(ThreadItem(id: cid, isDraft: false, convId: cid, title: title))
                }
                if !items.isEmpty {
                    boards[pid] = items
                    activeKeyByBoard[pid] = items[0].id
                }
            }
        }
        let srvActive = ht.str("activeHubProjectId")
        if activeDuAnId.isEmpty && !srvActive.isEmpty {
            activeDuAnId = srvActive
        }
    }

    func syncBoard(duAnId: String) {
        let openIds = (boards[duAnId] ?? []).compactMap { $0.isDraft || $0.convId.isEmpty ? nil : $0.convId }
        let cols = splitTwoCols ? 2 : 1
        Task {
            _ = await api.saveBoard(hubProjectId: duAnId, openConvIds: openIds, cols: cols)
        }
    }

    func toggleSplitCols(duAnId: String) {
        splitTwoCols.toggle()
        syncBoard(duAnId: duAnId)
    }

    private func detectTransitionsAndPlaySounds(_ data: JSONObj) {
        var nowRunning = Set<String>()
        for c in data.arr("recentConversations") {
            if c.bool("isRunning") {
                nowRunning.insert(c.str("id"))
            }
        }
        if let prev = prevRunningAgents {
            if prev.contains(where: { !nowRunning.contains($0) }) {
                sound.playDone()
            }
        }
        prevRunningAgents = nowRunning

        var nowStatuses: [String: String] = [:]
        for p in data.arr("projects") {
            nowStatuses[p.str("id")] = p.str("status")
        }
        if let prevS = prevProjectStatuses {
            for (k, v) in nowStatuses {
                if let old = prevS[k], old != "running", v == "running" {
                    sound.playServerUp()
                    break
                }
            }
        }
        prevProjectStatuses = nowStatuses
    }

    func defaultDuAnId() -> String {
        if let first = overview?.arr("projects").first {
            return first.str("id")
        }
        return "__general__"
    }

    func findProject(_ id: String) -> JSONObj? {
        overview?.arr("projects").first(where: { $0.str("id") == id })
    }

    static func shortName(_ raw: String) -> String {
        let parts = raw.components(separatedBy: " · ")
        let first = parts.first?.trimmingCharacters(in: .whitespaces) ?? raw
        return first.isEmpty ? raw : first
    }

    func switchTab(_ tab: HubTab) {
        activeTab = tab
        if tab == .agents {
            if activeDuAnId.isEmpty {
                activeDuAnId = defaultDuAnId()
            }
            ensureBoardInitialized(activeDuAnId)
            Task { await refreshVisibleThreads() }
        }
    }

    func openDuAnBoard(_ id: String) {
        activeDuAnId = id
        ensureBoardInitialized(id)
        activeTab = .agents
        Task { await refreshVisibleThreads() }
    }

    func runProjectAction(id: String, name: String, action: String) {
        busyProjectIds.insert(id)
        Task {
            let res = await api.projectAction(id: id, action: action)
            busyProjectIds.remove(id)
            if res.statusCode == 200 && (res.json?.bool("ok", true) ?? true) {
                showToast("Đã \(action): \(Self.shortName(name))")
            } else {
                showToast("Lỗi: \(res.error ?? action)", isError: true)
            }
            await fetchOverview(force: true)
        }
    }

    func runMacro(projectId: String, action: JSONObj) {
        let actionId = action.str("id")
        let label = action.str("label")
        let key = "\(projectId):\(actionId)"
        busyMacros.insert(key)
        Task {
            let res = await api.runMacro(projectId: projectId, actionId: actionId)
            busyMacros.remove(key)
            let ok = res.statusCode == 200 && (res.json?.bool("ok", false) ?? false)
            showToast(ok ? "Xong: \(label)" : "Lỗi: \(label)", isError: !ok)
            let out = res.json?.str("output") ?? res.error ?? ""
            if !out.isEmpty {
                monoDialog = MonoDialogContent(title: label, text: out)
            }
            await fetchOverview(force: true)
        }
    }

    func openLogs(projectId: String, name: String) {
        Task {
            let res = await api.fetchLogs(projectId: projectId)
            guard res.statusCode == 200, let j = res.json else {
                showToast("Lỗi đọc log: \(res.error ?? "không rõ")", isError: true)
                return
            }
            var tail = j.str("logTail")
            if tail.isEmpty { tail = "(Chưa có log chạy từ Project Hub.)" }
            monoDialog = MonoDialogContent(
                title: "Log · \(Self.shortName(name))",
                text: tail,
                projectIdForClear: projectId
            )
        }
    }

    func clearLogs(projectId: String) {
        Task {
            _ = await api.clearLogs(projectId: projectId)
            monoDialog = nil
            showToast("Đã xóa sạch log.")
        }
    }

    func openSubApp(projectId: String, name: String) {
        guard let url = api.proxyUrl(for: projectId) else { return }
        subAppTarget = SubAppTarget(url: url, title: Self.shortName(name))
    }

    func openLedger() {
        Task {
            let res = await api.recordLedger()
            guard res.statusCode == 200, let j = res.json else {
                showToast("Lỗi chốt sổ: \(res.error ?? "không rõ")", isError: true)
                return
            }
            monoDialog = MonoDialogContent(
                title: "Chốt sổ sản lượng hôm nay",
                text: j.str("markdown"),
                showCopyMarkdown: true
            )
        }
    }

    func triggerScanRadar() {
        scanningRadar = true
        Task {
            let res = await api.scanRadar()
            scanningRadar = false
            showToast(res.statusCode == 200 ? "Đã quét xong Radar kênh!" : "Lỗi: \(res.error ?? "không rõ")", isError: res.statusCode != 200)
            await fetchOverview(force: true)
        }
    }

    func triggerRefreshSupabase() {
        refreshingSupabase = true
        Task {
            let res = await api.refreshSupabase()
            refreshingSupabase = false
            showToast(res.statusCode == 200 ? "Đã cập nhật Supabase Egress" : (res.error ?? "Lỗi cập nhật"), isError: res.statusCode != 200)
            await fetchOverview(force: true)
        }
    }

    // MARK: - Per-Project Agent Boards

    func ensureBoardInitialized(_ duAnId: String) {
        if let existing = boards[duAnId], !existing.isEmpty {
            if activeKeyByBoard[duAnId] == nil {
                activeKeyByBoard[duAnId] = existing[0].id
            }
            return
        }
        var items: [ThreadItem] = []
        if let conv = overview?.arr("recentConversations").first(where: { $0.str("hubProjectId") == duAnId }) {
            let cid = conv.str("id")
            let title = conv.str("title", String(cid.prefix(8)))
            items.append(ThreadItem(id: cid, isDraft: false, convId: cid, title: title))
        } else {
            let draftId = "draft-\(Int(Date().timeIntervalSince1970 * 1000))"
            items.append(ThreadItem(id: draftId, isDraft: true, convId: "", title: "Luồng sạch mới"))
        }
        boards[duAnId] = items
        activeKeyByBoard[duAnId] = items[0].id
    }

    func addDraftThread(duAnId: String) {
        ensureBoardInitialized(duAnId)
        let draftId = "draft-\(Int(Date().timeIntervalSince1970 * 1000))"
        let draft = ThreadItem(id: draftId, isDraft: true, convId: "", title: "Luồng sạch · 0 history")
        boards[duAnId, default: []].insert(draft, at: 0)
        activeKeyByBoard[duAnId] = draftId
    }

    func closeThread(duAnId: String, threadId: String) {
        var list = boards[duAnId] ?? []
        list.removeAll { $0.id == threadId }
        boards[duAnId] = list
        if list.isEmpty {
            ensureBoardInitialized(duAnId)
        } else if activeKeyByBoard[duAnId] == threadId {
            activeKeyByBoard[duAnId] = list[0].id
        }
        syncBoard(duAnId: duAnId)
    }

    func openExistingThread(duAnId: String, conv: JSONObj) {
        ensureBoardInitialized(duAnId)
        let cid = conv.str("id")
        var list = boards[duAnId] ?? []
        if !list.contains(where: { $0.convId == cid }) {
            let item = ThreadItem(id: cid, isDraft: false, convId: cid, title: conv.str("title", String(cid.prefix(8))))
            list.insert(item, at: 0)
            boards[duAnId] = list
        }
        activeKeyByBoard[duAnId] = cid
        activeTab = .agents
        syncBoard(duAnId: duAnId)
        Task { await refreshVisibleThreads() }
    }

    func visibleThreads(for duAnId: String, wide: Bool) -> [ThreadItem] {
        let list = boards[duAnId] ?? []
        if list.isEmpty { return [] }
        let maxCols = (wide && splitTwoCols) ? 2 : 1
        if list.count <= maxCols { return list }
        let actKey = activeKeyByBoard[duAnId] ?? list[0].id
        let idx = list.firstIndex(where: { $0.id == actKey }) ?? 0
        let start = min(idx, max(0, list.count - maxCols))
        return Array(list[start..<(start + maxCols)])
    }

    func updateThread(duAnId: String, threadId: String, _ mutate: (inout ThreadItem) -> Void) {
        guard var list = boards[duAnId], let idx = list.firstIndex(where: { $0.id == threadId }) else { return }
        mutate(&list[idx])
        boards[duAnId] = list
    }

    func refreshVisibleThreads() async {
        let curId = activeDuAnId.isEmpty ? defaultDuAnId() : activeDuAnId
        let list = boards[curId] ?? []
        let targets = list.prefix(2).filter { !$0.isDraft && !$0.convId.isEmpty }
        for item in targets {
            let res = await api.fetchThread(convId: item.convId)
            guard res.statusCode == 200, let j = res.json, j.bool("ok") else { continue }
            let turns = j.arr("turns")
            let running = j.bool("isRunning")
            var lastMsgSig = ""
            if let lastTurn = turns.last {
                let msgs = lastTurn.arr("messages")
                if let lm = msgs.last {
                    lastMsgSig = "\(msgs.count):\(lm.str("text").count)"
                }
                lastMsgSig += ":\(lastTurn.str("focus"))"
            }
            let sig = "\(turns.count):\(lastMsgSig):\(running ? "R" : "I")"
            if let prev = lastReplySig[item.convId], prev != sig, !running {
                sound.playDone()
            }
            lastReplySig[item.convId] = sig
            threadCache[item.convId] = j
            let newTitle = j.str("title")
            if !newTitle.isEmpty {
                updateThread(duAnId: curId, threadId: item.id) { tr in
                    tr.title = newTitle
                }
            }
        }
    }

    func submitMessage(duAnId: String, threadId: String, text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let list = boards[duAnId],
              let cur = list.first(where: { $0.id == threadId }),
              !cur.sending else { return }

        // Clear composer immediately before network call
        updateThread(duAnId: duAnId, threadId: threadId) { tr in
            tr.draftText = ""
            tr.pendingUserMsg = trimmed
            tr.sending = true
        }
        sound.playSend()

        let isDraft = cur.isDraft
        let model = cur.model
        let convId = cur.convId

        Task {
            if isDraft {
                let res = await api.dispatchThread(hubProjectId: duAnId, model: model, title: "", prompt: trimmed)
                if res.statusCode == 200, let j = res.json, !j.str("conversationId").isEmpty {
                    let newCid = j.str("conversationId")
                    let newTitle = j.str("title", String(trimmed.prefix(36)))
                    updateThread(duAnId: duAnId, threadId: threadId) { tr in
                        tr.isDraft = false
                        tr.convId = newCid
                        tr.id = newCid
                        tr.title = newTitle
                        tr.pendingUserMsg = ""
                        tr.sending = false
                    }
                    activeKeyByBoard[duAnId] = newCid
                    syncBoard(duAnId: duAnId)
                    await refreshVisibleThreads()
                    await fetchOverview(force: false)
                } else {
                    updateThread(duAnId: duAnId, threadId: threadId) { tr in
                        tr.pendingUserMsg = ""
                        tr.draftText = trimmed
                        tr.sending = false
                    }
                    showToast("Lỗi gửi lệnh: \(res.error ?? "không rõ")", isError: true)
                }
            } else {
                let res = await api.sendMessage(convId: convId, model: model, message: trimmed)
                if res.statusCode == 200 {
                    updateThread(duAnId: duAnId, threadId: threadId) { tr in
                        tr.sending = false
                    }
                    try? await Task.sleep(nanoseconds: 700_000_000)
                    updateThread(duAnId: duAnId, threadId: threadId) { tr in
                        tr.pendingUserMsg = ""
                    }
                    await refreshVisibleThreads()
                } else {
                    updateThread(duAnId: duAnId, threadId: threadId) { tr in
                        tr.sending = false
                        tr.pendingUserMsg = ""
                        tr.draftText = trimmed
                    }
                    showToast("Lỗi gửi tin: \(res.error ?? "không rõ")", isError: true)
                }
            }
        }
    }

    func toggleToolTurn(_ key: String) {
        if expandedToolTurns.contains(key) {
            expandedToolTurns.remove(key)
        } else {
            expandedToolTurns.insert(key)
        }
    }
}

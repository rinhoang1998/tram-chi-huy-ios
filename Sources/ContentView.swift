import SwiftUI
import UIKit

struct ContentView: View {
    @EnvironmentObject var store: HubStore
    @Environment(\.colorScheme) private var systemScheme

    private var pal: GraphitePalette {
        GraphitePalette.resolve(themeMode: store.themeMode, systemScheme: systemScheme)
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            pal.bg.ignoresSafeArea()

            if store.isConnecting {
                ConnectingSplashView(pal: pal, message: store.lockMessage)
            } else if !store.isUnlocked {
                PinLockView(pal: pal)
            } else {
                AdaptiveShellView(pal: pal)
            }

            if let toast = store.toastText {
                Text(toast)
                    .font(.system(size: 12.6, weight: .semibold))
                    .foregroundColor(store.toastIsError ? pal.red : pal.ink)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(store.toastIsError ? pal.redSoft : pal.raised)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(store.toastIsError ? pal.redBorder : pal.borderStrong, lineWidth: 1)
                    )
                    .padding(.bottom, 18)
                    .padding(.horizontal, 16)
                    .transition(.opacity)
            }
        }
        .sheet(isPresented: $store.showServerPicker) {
            ServerPickerSheet(pal: pal)
        }
        .sheet(isPresented: $store.showCleanupSheet) {
            TempCleanupSheet(pal: pal)
        }
        .sheet(isPresented: $store.showComfyChangePass) {
            ComfyChangePassSheet(pal: pal)
        }
        .sheet(isPresented: $store.showQuickVaultUnlock) {
            QuickVaultUnlockSheet(pal: pal)
        }
        .sheet(item: $store.markdownDocTarget) { target in
            MarkdownDocSheet(pal: pal, target: target)
        }
        .sheet(item: $store.videoTarget) { target in
            VideoPlayerSheet(pal: pal, target: target)
        }
        .sheet(item: $store.subAppTarget) { target in
            SubAppWebView(url: target.url, title: target.title, token: store.api.token, pal: pal)
        }
        .sheet(item: $store.monoDialog) { content in
            MonoTextSheet(pal: pal, content: content)
        }
        .sheet(item: $store.gallerySession) { session in
            ImageLightboxSheet(pal: pal, session: session)
        }
        .sheet(item: $store.projectEditTarget) { target in
            ProjectEditSheet(pal: pal, existing: target.existing)
        }
        .sheet(item: $store.newThreadPrefill) { prefill in
            NewThreadSheet(pal: pal, prefill: prefill)
        }
        .sheet(isPresented: Binding(
            get: { store.fanoutProjectId != nil },
            set: { if !$0 { store.fanoutProjectId = nil } }
        )) {
            if let pid = store.fanoutProjectId {
                FanoutSheet(pal: pal, hubProjectId: pid)
            }
        }
        .sheet(isPresented: Binding(
            get: { store.historyPickerProjectId != nil },
            set: { if !$0 { store.historyPickerProjectId = nil } }
        )) {
            if let pid = store.historyPickerProjectId {
                HistoryPickerSheet(pal: pal, hubProjectId: pid)
            }
        }
    }
}

private struct ConnectingSplashView: View {
    let pal: GraphitePalette
    let message: String

    var body: some View {
        VStack(spacing: 14) {
            if let img = UIImage(named: "logo_hub") {
                Image(uiImage: img)
                    .resizable()
                    .frame(width: 56, height: 56)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            Text("Trạm Chỉ Huy Dự Án")
                .font(.system(size: 20, weight: .bold))
                .foregroundColor(pal.ink)
            Text(message)
                .font(.system(size: 13))
                .foregroundColor(pal.ink3)
                .multilineTextAlignment(.center)
            ProgressView()
                .tint(pal.ink2)
                .padding(.top, 4)
        }
        .padding(24)
    }
}

private struct PinLockView: View {
    @EnvironmentObject var store: HubStore
    let pal: GraphitePalette
    @State private var pin: String = ""
    @State private var errText: String? = nil
    @State private var checking: Bool = false

    var body: some View {
        ScrollView {
            VStack {
                Spacer(minLength: 40)
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 12) {
                        if let img = UIImage(named: "logo_hub") {
                            Image(uiImage: img)
                                .resizable()
                                .frame(width: 40, height: 40)
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Trạm Chỉ Huy Dự Án")
                                .font(.system(size: 17, weight: .bold))
                                .foregroundColor(pal.ink)
                            Text("App Native iOS · v\(HubStore.appVersion)")
                                .font(.system(size: 12))
                                .foregroundColor(pal.ink3)
                        }
                    }

                    Text(store.lockMessage)
                        .font(.system(size: 12))
                        .foregroundColor(pal.ink2)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 8).fill(pal.raised))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(pal.border, lineWidth: 1))

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Mã PIN / Mật khẩu mở khóa")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(pal.ink2)
                        SecureField("Nhập mã PIN...", text: $pin)
                            .font(.system(size: 16))
                            .foregroundColor(pal.ink)
                            .submitLabel(.go)
                            .onSubmit { performLogin() }
                            .padding(.horizontal, 13)
                            .padding(.vertical, 11)
                            .background(RoundedRectangle(cornerRadius: 9).fill(pal.raised))
                            .overlay(RoundedRectangle(cornerRadius: 9).stroke(pal.borderStrong, lineWidth: 1))
                    }

                    if let err = errText {
                        Text(err)
                            .font(.system(size: 12.2))
                            .foregroundColor(pal.red)
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(RoundedRectangle(cornerRadius: 8).fill(pal.redSoft))
                            .overlay(RoundedRectangle(cornerRadius: 8).stroke(pal.redBorder, lineWidth: 1))
                    }

                    Button(action: performLogin) {
                        Text(checking ? "Đang kiểm tra..." : "Mở khóa Trạm Chỉ Huy")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(pal.primaryFg)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(RoundedRectangle(cornerRadius: 9).fill(pal.primaryBg))
                    }
                    .buttonStyle(.plain)
                    .disabled(checking || pin.trimmingCharacters(in: .whitespaces).isEmpty)
                    .opacity(checking ? 0.65 : 1.0)

                    HStack(spacing: 8) {
                        HubActionButton(title: "↻ Tự dò lại", bg: pal.raised, fg: pal.ink2, border: pal.border, fontSize: 12) {
                            store.startDiscovery()
                        }
                        .frame(maxWidth: .infinity)
                        HubActionButton(title: "Đổi máy chủ", bg: pal.raised, fg: pal.ink2, border: pal.border, fontSize: 12) {
                            store.showServerPicker = true
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .padding(22)
                .frame(maxWidth: 400)
                .graphiteCard(pal, radius: 14, border: pal.borderStrong)
                .padding(20)
                Spacer(minLength: 40)
            }
            .frame(maxWidth: .infinity)
        }
    }

    private func performLogin() {
        let trimmed = pin.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !checking else { return }
        errText = nil
        checking = true
        Task {
            let err = await store.login(pin: trimmed)
            checking = false
            if let err = err {
                errText = err
            } else {
                pin = ""
            }
        }
    }
}

private struct AdaptiveShellView: View {
    @EnvironmentObject var store: HubStore
    let pal: GraphitePalette

    var body: some View {
        GeometryReader { geo in
            let wide = geo.size.width >= 720
            if wide {
                HStack(spacing: 0) {
                    SidebarView(pal: pal)
                        .frame(width: 252)
                    Rectangle()
                        .fill(pal.border)
                        .frame(width: 1)
                    stageContent(wide: true)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            } else {
                VStack(spacing: 0) {
                    CompactTopBarView(pal: pal)
                    Rectangle()
                        .fill(pal.border)
                        .frame(height: 1)
                    stageContent(wide: false)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
    }

    @ViewBuilder
    private func stageContent(wide: Bool) -> some View {
        if store.overview == nil {
            VStack(spacing: 10) {
                ProgressView().tint(pal.ink3)
                Text("Đang tải dữ liệu từ máy chủ...")
                    .font(.system(size: 13.5))
                    .foregroundColor(pal.ink3)
            }
        } else {
            switch store.activeTab {
            case .servers:
                ServersStageView(pal: pal, wide: wide)
            case .production:
                ProductionStageView(pal: pal, wide: wide)
            case .agents:
                AgentsStageView(pal: pal, wide: wide)
            case .system:
                SystemStageView(pal: pal)
            }
        }
    }
}

private struct SidebarView: View {
    @EnvironmentObject var store: HubStore
    let pal: GraphitePalette

    private var serverBadge: String {
        guard let s = store.overview?.obj("summary") else { return "—" }
        return "\(s.int("runningProjects"))/\(s.int("totalProjects"))"
    }

    private var productionBadge: String {
        guard let prod = store.overview?.obj("production") else { return "0" }
        var cnt = prod.obj("pinXiu")?.int("scheduledCount") ?? 0
        cnt += prod.obj("shorts")?.arr("items").count ?? 0
        return "\(cnt)"
    }

    private var systemBadge: String {
        let w = store.overview?.arr("watchers").count ?? 0
        let a = store.overview?.arr("automations").count ?? 0
        return "\(w + a)"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 9) {
                if let img = UIImage(named: "logo_hub") {
                    Image(uiImage: img)
                        .resizable()
                        .frame(width: 30, height: 30)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text("Trạm Chỉ Huy")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(pal.ink)
                    Text(store.liveStamp)
                        .font(.system(size: 10.2, design: .monospaced))
                        .foregroundColor(pal.ink3)
                }
                Spacer()
                Button {
                    Task {
                        await store.fetchOverview(force: true)
                        if store.activeTab == .agents {
                            await store.refreshVisibleThreads()
                        }
                    }
                } label: {
                    Text("↻")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(pal.ink3)
                        .padding(6)
                }
                .buttonStyle(.plain)
            }
            .padding(.bottom, 12)

            Text("Điều hành")
                .font(.system(size: 10.8, weight: .semibold))
                .foregroundColor(pal.ink3)
                .padding(.horizontal, 8)
                .padding(.bottom, 4)

            sidebarNavRow(.servers, "Điều hành Server", serverBadge)
            sidebarNavRow(.production, "Sản xuất & Kênh", productionBadge)
            sidebarNavRow(.system, "Hạn mức & Hệ thống", systemBadge)

            Rectangle()
                .fill(pal.border)
                .frame(height: 1)
                .padding(.vertical, 8)

            Text("Bàn Agent Dự Án")
                .font(.system(size: 10.8, weight: .semibold))
                .foregroundColor(pal.ink3)
                .padding(.horizontal, 8)
                .padding(.bottom, 4)

            ScrollView {
                VStack(spacing: 2) {
                    ForEach(Array((store.overview?.arr("projects") ?? []).enumerated()), id: \.offset) { _, p in
                        let pid = p.str("id")
                        let st = p.str("status", "stopped")
                        sidebarProjectRow(
                            id: pid,
                            label: HubStore.shortName(p.str("name", pid)),
                            live: st == "running" || st == "starting",
                            runCount: p.int("agentRunningCount"),
                            totCount: p.int("agentThreadCount")
                        )
                    }
                    let genConvs = (store.overview?.arr("recentConversations") ?? []).filter { $0.str("hubProjectId") == "__general__" }
                    let genRun = genConvs.filter { $0.bool("isRunning") }.count
                    sidebarProjectRow(id: "__general__", label: "Chung / Ngoài dự án", live: false, runCount: genRun, totCount: genConvs.count)
                }
            }
            .frame(maxHeight: .infinity)

            if let hw = store.overview?.obj("hardware") {
                HardwareDockView(pal: pal, hw: hw)
                    .padding(9)
                    .graphiteCard(pal, radius: 9, border: pal.border)
                    .padding(.vertical, 6)
            }

            HStack(spacing: 4) {
                Button("Dọn tạm") { store.showCleanupSheet = true }
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(pal.ink3)
                    .padding(.vertical, 4)
                    .padding(.horizontal, 5)
                Spacer()
                Button(store.soundEnabled ? "Âm: Bật" : "Âm: Tắt") { store.toggleSound() }
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(pal.ink3)
                    .padding(.vertical, 4)
                    .padding(.horizontal, 5)
                Spacer()
                Button("Khóa") { store.logout() }
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(pal.ink3)
                    .padding(.vertical, 4)
                    .padding(.horizontal, 5)
            }
            .buttonStyle(.plain)

            HStack(spacing: 6) {
                HubActionButton(title: store.themeLabel, bg: pal.raised, fg: pal.ink2, border: pal.border, fontSize: 11, padH: 8, padV: 5) {
                    store.cycleTheme()
                }
                .frame(maxWidth: .infinity)
                HubActionButton(title: "Máy chủ", bg: pal.raised, fg: pal.ink2, border: pal.border, fontSize: 11, padH: 8, padV: 5) {
                    store.showServerPicker = true
                }
                .frame(maxWidth: .infinity)
            }
            .padding(.top, 4)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 12)
        .background(pal.sidebarBg)
    }

    private func sidebarNavRow(_ tab: HubTab, _ label: String, _ badge: String) -> some View {
        let active = store.activeTab == tab
        return Button {
            store.switchTab(tab)
        } label: {
            HStack {
                Text(label)
                    .font(.system(size: 12.6, weight: active ? .bold : .medium))
                    .foregroundColor(active ? pal.ink : pal.ink2)
                Spacer()
                StatusPill(text: badge, bg: pal.raised, fg: pal.ink3, fontSize: 10.2)
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 7)
            .background(RoundedRectangle(cornerRadius: 8).fill(active ? pal.surface : Color.clear))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(active ? pal.border : Color.clear, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .padding(.bottom, 2)
    }

    private func sidebarProjectRow(id: String, label: String, live: Bool, runCount: Int, totCount: Int) -> some View {
        let active = store.activeTab == .agents && store.activeDuAnId == id
        return Button {
            store.openDuAnBoard(id)
        } label: {
            HStack(spacing: 8) {
                ProjectLogoView(pal: pal, projectId: id, name: label, size: 22, showLiveDot: live)
                Text(label)
                    .font(.system(size: 12.2, weight: active ? .bold : .regular))
                    .foregroundColor(active ? pal.ink : pal.ink2)
                    .lineLimit(1)
                Spacer()
                if runCount > 0 {
                    StatusPill(text: "\(runCount)", bg: pal.greenSoft, fg: pal.green, fontSize: 10)
                } else if totCount > 0 {
                    StatusPill(text: "\(totCount)", bg: pal.raised, fg: pal.ink3, fontSize: 10)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(RoundedRectangle(cornerRadius: 8).fill(active ? pal.surface : Color.clear))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(active ? pal.border : Color.clear, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}

private struct CompactTopBarView: View {
    @EnvironmentObject var store: HubStore
    let pal: GraphitePalette

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                if let img = UIImage(named: "logo_hub") {
                    Image(uiImage: img)
                        .resizable()
                        .frame(width: 28, height: 28)
                        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text("Trạm Chỉ Huy")
                        .font(.system(size: 14.5, weight: .bold))
                        .foregroundColor(pal.ink)
                    Text(store.liveStamp)
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundColor(pal.ink3)
                }
                Spacer()
                HubActionButton(title: store.soundEnabled ? "Âm" : "Tắt âm", bg: pal.raised, fg: pal.ink2, border: pal.border, fontSize: 11, padH: 8, padV: 4) {
                    store.toggleSound()
                }
                HubActionButton(title: "↻", bg: pal.raised, fg: pal.ink2, border: pal.border, fontSize: 13, padH: 9, padV: 4) {
                    Task {
                        await store.fetchOverview(force: true)
                        if store.activeTab == .agents {
                            await store.refreshVisibleThreads()
                        }
                    }
                }
                Menu {
                    Button("Dọn file tạm") { store.showCleanupSheet = true }
                    Button("Đổi giao diện (\(store.themeLabel))") { store.cycleTheme() }
                    Button("Đổi máy chủ") { store.showServerPicker = true }
                    Button("Khóa ứng dụng", role: .destructive) { store.logout() }
                } label: {
                    Text("⋮")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(pal.ink2)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .frame(minHeight: 30)
                        .background(RoundedRectangle(cornerRadius: 8).fill(pal.raised))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(pal.border, lineWidth: 1))
                }
            }

            HStack(spacing: 4) {
                compactTabBtn(.servers, "Server")
                compactTabBtn(.production, "Sản xuất")
                compactTabBtn(.agents, "Agent")
                compactTabBtn(.system, "Hệ thống")
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .background(pal.sidebarBg)
    }

    private func compactTabBtn(_ tab: HubTab, _ label: String) -> some View {
        let active = store.activeTab == tab
        return Button {
            store.switchTab(tab)
        } label: {
            Text(label)
                .font(.system(size: 11.8, weight: .semibold))
                .foregroundColor(active ? pal.primaryFg : pal.ink2)
                .frame(maxWidth: .infinity, minHeight: 30)
                .background(RoundedRectangle(cornerRadius: 8).fill(active ? pal.primaryBg : pal.surface))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(active ? Color.clear : pal.border, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}

struct HardwareDockView: View {
    let pal: GraphitePalette
    let hw: JSONObj

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            if let cpu = hw.obj("cpu"), cpu.bool("available") {
                hwRow("CPU", "\(cpu.double("pct"))% · \(cpu.int("cores")) luồng", cpu.double("pct"))
            }
            if let ram = hw.obj("ram"), ram.bool("available") {
                hwRow("RAM", "\(ram.double("usedGb"))/\(ram.double("totalGb")) GB · \(ram.double("usedPct"))%", ram.double("usedPct"))
            }
            if let gpu = hw.obj("gpu"), gpu.bool("available") {
                Rectangle().fill(pal.border).frame(height: 1).padding(.vertical, 2)
                let ug = String(format: "%.1f", gpu.double("vramUsedMb") / 1024.0)
                let tg = String(format: "%.1f", gpu.double("vramTotalMb") / 1024.0)
                hwRow(gpu.str("shortName", "GPU"), "\(ug)/\(tg) GB · \(gpu.int("utilPct"))% · \(gpu.int("tempC"))°C", gpu.double("vramPct"))
            }
            let disks = hw.arr("disks")
            if !disks.isEmpty {
                Rectangle().fill(pal.border).frame(height: 1).padding(.vertical, 2)
                ForEach(Array(disks.enumerated()), id: \.offset) { _, dk in
                    hwRow("Ổ \(dk.str("drive"))", "\(dk.double("freeGb")) GB trống", dk.double("usedPct"))
                }
            }
        }
    }

    private func hwRow(_ name: String, _ meta: String, _ pct: Double) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(name)
                    .font(.system(size: 10.6, weight: .bold))
                    .foregroundColor(pal.ink)
                Spacer()
                Text(meta)
                    .font(.system(size: 9.8, design: .monospaced))
                    .foregroundColor(pal.ink2)
            }
            MeterBarView(pal: pal, pct: pct)
        }
    }
}

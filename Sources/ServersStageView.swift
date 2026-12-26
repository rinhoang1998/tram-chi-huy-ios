import SwiftUI

struct ServersStageView: View {
    @EnvironmentObject var store: HubStore
    let pal: GraphitePalette
    let wide: Bool

    @State private var confirmMacro: (projectId: String, action: JSONObj)? = nil

    private var filteredProjects: [JSONObj] {
        let all = store.overview?.arr("projects") ?? []
        let q = store.searchQuery.trimmingCharacters(in: .whitespaces).lowercased()
        return all.filter { p in
            let st = p.str("status", "stopped")
            if store.statusFilter == "running" && st != "running" && st != "starting" { return false }
            if store.statusFilter == "stopped" && st != "stopped" { return false }
            if store.statusFilter == "degraded" && st != "degraded" { return false }
            if !q.isEmpty {
                let hay = "\(p.str("name")) \(p.str("group")) \(p.str("port")) \(p.str("notes"))".lowercased()
                if !hay.contains(q) { return false }
            }
            return true
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                headerRow

                TextField("Tìm tên project, cổng :8095, thư mục...", text: $store.searchQuery)
                    .font(.system(size: 14))
                    .foregroundColor(pal.ink)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(RoundedRectangle(cornerRadius: 8).fill(pal.surface))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(pal.borderStrong, lineWidth: 1))

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        filterPill("all", "Tất cả")
                        filterPill("running", "Đang chạy")
                        filterPill("stopped", "Đang tắt")
                        filterPill("degraded", "Chú ý")
                    }
                }

                if !wide, let hw = store.overview?.obj("hardware") {
                    HardwareDockView(pal: pal, hw: hw)
                        .padding(11)
                        .graphiteCard(pal, radius: 10, border: pal.border)
                }

                if filteredProjects.isEmpty {
                    Text("Không tìm thấy dự án nào khớp bộ lọc.")
                        .font(.system(size: 13))
                        .foregroundColor(pal.ink3)
                        .padding(.top, 12)
                } else {
                    let cols = wide ? [GridItem(.flexible(), spacing: 10, alignment: .top), GridItem(.flexible(), spacing: 10, alignment: .top)] : [GridItem(.flexible())]
                    LazyVGrid(columns: cols, spacing: 10) {
                        ForEach(filteredProjects, id: \.selfId) { p in
                            ProjectCardView(pal: pal, proj: p) { pid, act in
                                handleMacro(project: p, action: act)
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
        }
        .refreshable {
            await store.fetchOverview(force: true)
        }
        .alert(
            confirmMacro.map { "Chạy \"\($0.action.str("label"))\"?" } ?? "",
            isPresented: Binding(
                get: { confirmMacro != nil },
                set: { if !$0 { confirmMacro = nil } }
            )
        ) {
            Button("Chạy ngay") {
                if let cm = confirmMacro {
                    store.runMacro(projectId: cm.projectId, action: cm.action)
                }
                confirmMacro = nil
            }
            Button("Hủy", role: .cancel) { confirmMacro = nil }
        } message: {
            Text(confirmMacro?.action.str("target") ?? "")
        }
    }

    private var headerRow: some View {
        HStack(spacing: 8) {
            Text("Điều hành Server")
                .font(.system(size: 18, weight: .bold))
                .foregroundColor(pal.ink)

            if let s = store.overview?.obj("summary") {
                StatusPill(
                    text: "\(s.int("runningProjects"))/\(s.int("totalProjects")) · \(s.int("totalRamMb")) MB",
                    bg: pal.greenSoft,
                    fg: pal.green,
                    border: pal.greenBorder
                )
                let runAg = s.int("runningAgents")
                StatusPill(
                    text: runAg > 0 ? "Agent: \(runAg)" : "Rảnh",
                    bg: pal.raised,
                    fg: pal.ink2,
                    border: pal.border
                )
            }
            Spacer()
            HubActionButton(title: "+ Dự án", bg: pal.primaryBg, fg: pal.primaryFg, fontSize: 11.4, padH: 10, padV: 5) {
                store.projectEditTarget = ProjectEditTarget(existing: nil)
            }
        }
    }

    private func filterPill(_ key: String, _ label: String) -> some View {
        let act = store.statusFilter == key
        return HubActionButton(
            title: label,
            bg: act ? pal.primaryBg : pal.surface,
            fg: act ? pal.primaryFg : pal.ink2,
            border: act ? .clear : pal.border,
            fontSize: 12,
            padH: 12,
            padV: 6
        ) {
            store.statusFilter = key
        }
    }

    private func handleMacro(project: JSONObj, action: JSONObj) {
        let pid = project.str("id")
        if action.str("kind") == "agent_prompt" {
            let title = "\(HubStore.shortName(project.str("name"))) · \(action.str("label"))"
            store.newThreadPrefill = NewThreadPrefill(hubProjectId: pid, initTitle: title, initPrompt: action.str("target"))
            return
        }
        if action.bool("confirm") {
            confirmMacro = (pid, action)
        } else {
            store.runMacro(projectId: pid, action: action)
        }
    }
}

private extension JSONObj {
    var selfId: String { str("id") }
}

private struct ProjectCardView: View {
    @EnvironmentObject var store: HubStore
    let pal: GraphitePalette
    let proj: JSONObj
    let onMacro: (String, JSONObj) -> Void

    private var pid: String { proj.str("id") }
    private var name: String { proj.str("name", pid) }
    private var status: String { proj.str("status", "stopped") }
    private var port: Int { proj.int("port") }
    private var isLive: Bool { status == "running" || status == "starting" || status == "degraded" }
    private var busy: Bool { store.busyProjectIds.contains(pid) }

    private var statusLabel: String {
        if busy { return "Đang xử lý..." }
        switch status {
        case "running": return "Đang chạy"
        case "starting": return "Đang bật..."
        case "degraded": return "Cần chú ý"
        default: return "Đang tắt"
        }
    }

    private var statusColors: (Color, Color) {
        if status == "running" { return (pal.greenSoft, pal.green) }
        if status == "stopped" { return (pal.raised, pal.ink3) }
        return (pal.amberSoft, pal.amber)
    }

    private var telemetry: String {
        var parts: [String] = []
        if port > 0 { parts.append(":\(port)") }
        if proj.int("pid") > 0 { parts.append("\(proj.int("memoryMb")) MB") }
        if let h = proj.obj("health"), h.bool("healthy") { parts.append("\(h.int("latencyMs")) ms") }
        return parts.joined(separator: " · ")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 10) {
                ProjectLogoView(pal: pal, projectId: pid, name: name, size: 38)
                VStack(alignment: .leading, spacing: 4) {
                    Text(name)
                        .font(.system(size: 13.8, weight: .bold))
                        .foregroundColor(status == "stopped" ? pal.ink2 : pal.ink)
                        .lineLimit(2)
                    HStack(spacing: 6) {
                        StatusPill(text: statusLabel, bg: statusColors.0, fg: statusColors.1)
                        if !telemetry.isEmpty {
                            Text(telemetry)
                                .font(.system(size: 10.6, design: .monospaced))
                                .foregroundColor(pal.ink3)
                                .lineLimit(1)
                        }
                    }
                }
                Spacer(minLength: 4)
                let agRun = proj.int("agentRunningCount")
                let agTot = proj.int("agentThreadCount")
                HubActionButton(
                    title: agRun > 0 ? "● \(agRun)" : "Agent\(agTot > 0 ? " \(agTot)" : "")",
                    bg: agRun > 0 ? pal.greenSoft : pal.raised,
                    fg: agRun > 0 ? pal.green : pal.ink2,
                    border: agRun > 0 ? pal.greenBorder : pal.border,
                    fontSize: 11,
                    padH: 8,
                    padV: 4
                ) {
                    store.openDuAnBoard(pid)
                }
            }

            let notes = proj.str("notes")
            if !notes.isEmpty {
                Text(notes)
                    .font(.system(size: 12))
                    .foregroundColor(pal.ink2)
                    .lineLimit(2)
            }

            if let git = proj.obj("git") {
                let clean = git.bool("clean")
                let txt = "git: \(git.str("branch")) · \(clean ? "sạch" : "\(git.int("modified")) sửa, \(git.int("untracked")) mới")"
                Text(txt)
                    .font(.system(size: 10.6, design: .monospaced))
                    .foregroundColor(clean ? pal.ink3 : pal.amber)
            }

            let reason = proj.str("statusReason")
            if !reason.isEmpty {
                Text(reason)
                    .font(.system(size: 11))
                    .foregroundColor(pal.amber)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 7).fill(pal.amberSoft))
                    .overlay(RoundedRectangle(cornerRadius: 7).stroke(pal.amberBorder, lineWidth: 1))
            }

            let summary = proj.str("stateSummary")
            if !summary.isEmpty {
                Text(summary)
                    .font(.system(size: 10.8, design: .monospaced))
                    .foregroundColor(pal.ink2)
                    .lineLimit(1)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 7).fill(pal.raised))
                    .overlay(RoundedRectangle(cornerRadius: 7).stroke(pal.border, lineWidth: 1))
            }

            let macros = proj.arr("quickActions")
            if !macros.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 5) {
                        ForEach(Array(macros.enumerated()), id: \.offset) { _, act in
                            let key = "\(pid):\(act.str("id"))"
                            HubActionButton(
                                title: store.busyMacros.contains(key) ? "Đang chạy..." : act.str("label"),
                                bg: pal.raised,
                                fg: pal.ink2,
                                border: pal.borderStrong,
                                fontSize: 11,
                                padH: 9,
                                padV: 4,
                                disabled: store.busyMacros.contains(key)
                            ) {
                                onMacro(pid, act)
                            }
                        }
                    }
                }
            }

            Rectangle().fill(pal.border).frame(height: 1)

            HStack(spacing: 5) {
                if !isLive {
                    HubActionButton(title: "▶ Bật Server", bg: pal.surface, fg: pal.green, border: pal.greenBorder, fontSize: 11.6, padH: 11, padV: 5, disabled: busy) {
                        store.runProjectAction(id: pid, name: name, action: "start")
                    }
                } else {
                    if port > 0 {
                        HubActionButton(title: "↗ Mở UI", bg: pal.raised, fg: pal.ink, border: pal.borderStrong, fontSize: 11.4, padH: 10, padV: 5) {
                            store.openSubApp(projectId: pid, name: name)
                        }
                    }
                    HubActionButton(title: "↻", bg: pal.surface, fg: pal.ink2, border: pal.border, fontSize: 13, padH: 9, padV: 5, disabled: busy) {
                        store.runProjectAction(id: pid, name: name, action: "restart")
                    }
                    HubActionButton(title: "■ Tắt", bg: .clear, fg: pal.ink2, border: pal.border, fontSize: 11.4, padH: 9, padV: 5, disabled: busy) {
                        store.runProjectAction(id: pid, name: name, action: "stop")
                    }
                }
                Spacer()
                Button("Log") { store.openLogs(projectId: pid, name: name) }
                    .font(.system(size: 11.4, weight: .semibold))
                    .foregroundColor(pal.ink3)
                    .padding(.horizontal, 6)
                Button("Sửa") { store.projectEditTarget = ProjectEditTarget(existing: proj) }
                    .font(.system(size: 11.4, weight: .semibold))
                    .foregroundColor(pal.ink3)
                    .padding(.horizontal, 6)
            }
            .buttonStyle(.plain)
        }
        .padding(14)
        .graphiteCard(pal, radius: 12, border: status == "degraded" ? pal.amberBorder : pal.border)
    }
}

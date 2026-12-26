import SwiftUI

struct AgentsStageView: View {
    @EnvironmentObject var store: HubStore
    let pal: GraphitePalette
    let wide: Bool

    private var curId: String {
        store.activeDuAnId.isEmpty ? store.defaultDuAnId() : store.activeDuAnId
    }

    private var curProj: JSONObj? {
        store.findProject(curId)
    }

    private var board: [ThreadItem] {
        store.boards[curId] ?? []
    }

    var body: some View {
        VStack(spacing: 0) {
            if !wide {
                compactProjectSwitcher
                Rectangle().fill(pal.border).frame(height: 1)
            }

            workbenchHeader
            Rectangle().fill(pal.border).frame(height: 1)

            if board.count > 1 {
                threadTabsStrip
                Rectangle().fill(pal.border).frame(height: 1)
            }

            let visible = store.visibleThreads(for: curId, wide: wide)
            HStack(spacing: 10) {
                ForEach(visible) { item in
                    ChatPaneView(pal: pal, duAnId: curId, item: item)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .padding(10)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .onAppear {
            store.ensureBoardInitialized(curId)
            Task { await store.refreshVisibleThreads() }
        }
    }

    private var compactProjectSwitcher: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(Array((store.overview?.arr("projects") ?? []).enumerated()), id: \.offset) { _, p in
                    let pid = p.str("id")
                    switcherPill(
                        id: pid,
                        label: HubStore.shortName(p.str("name", pid)),
                        live: p.str("status") == "running",
                        runCount: p.int("agentRunningCount")
                    )
                }
                switcherPill(id: "__general__", label: "Chung", live: false, runCount: 0)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
        }
        .background(pal.sidebarBg)
    }

    private func switcherPill(id: String, label: String, live: Bool, runCount: Int) -> some View {
        let act = id == curId
        return Button {
            store.openDuAnBoard(id)
        } label: {
            HStack(spacing: 6) {
                ProjectLogoView(pal: pal, projectId: id, name: label, size: 18, showLiveDot: live)
                Text(runCount > 0 ? "\(label) (\(runCount))" : label)
                    .font(.system(size: 11.6, weight: act ? .bold : .medium))
                    .foregroundColor(act ? pal.primaryFg : pal.ink2)
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(RoundedRectangle(cornerRadius: 8).fill(act ? pal.primaryBg : pal.surface))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(act ? Color.clear : pal.border, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private var workbenchHeader: some View {
        HStack(spacing: 7) {
            ProjectLogoView(pal: pal, projectId: curId, name: curProj?.str("name") ?? "Chung", size: 24)
            Text(curProj.map { HubStore.shortName($0.str("name")) } ?? "Chung")
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(pal.ink)
                .lineLimit(1)
            Spacer(minLength: 4)
            HubActionButton(title: "+ Sạch", bg: pal.raised, fg: pal.ink, border: pal.borderStrong, fontSize: 11.2, padH: 8, padV: 4) {
                store.addDraftThread(duAnId: curId)
            }
            HubActionButton(title: "Tách việc", bg: pal.raised, fg: pal.ink2, border: pal.border, fontSize: 11.2, padH: 8, padV: 4) {
                store.fanoutProjectId = curId
            }
            if wide && board.count > 1 {
                HubActionButton(title: store.splitTwoCols ? "2 Cột" : "1 Cột", bg: pal.raised, fg: pal.ink2, border: pal.border, fontSize: 11.2, padH: 8, padV: 4) {
                    store.toggleSplitCols(duAnId: curId)
                }
            }
            HubActionButton(title: "Phiên cũ", bg: pal.raised, fg: pal.ink2, border: pal.border, fontSize: 11.2, padH: 8, padV: 4) {
                store.historyPickerProjectId = curId
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(pal.surface)
    }

    private var threadTabsStrip: some View {
        let actKey = store.activeKeyByBoard[curId] ?? ""
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(board) { tr in
                    let isAct = tr.id == actKey
                    HStack(spacing: 4) {
                        Button {
                            store.activeKeyByBoard[curId] = tr.id
                            Task { await store.refreshVisibleThreads() }
                        } label: {
                            Text(tr.title)
                                .font(.system(size: 11.4, weight: isAct ? .bold : .regular))
                                .foregroundColor(isAct ? pal.ink : pal.ink2)
                                .lineLimit(1)
                                .frame(maxWidth: 180, alignment: .leading)
                        }
                        .buttonStyle(.plain)

                        Button {
                            store.closeThread(duAnId: curId, threadId: tr.id)
                        } label: {
                            Text("×")
                                .font(.system(size: 13.5, weight: .semibold))
                                .foregroundColor(pal.ink3)
                                .padding(.horizontal, 2)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 7).fill(isAct ? pal.raised : pal.surface))
                    .overlay(RoundedRectangle(cornerRadius: 7).stroke(isAct ? pal.borderStrong : pal.border, lineWidth: 1))
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
        }
        .background(pal.bg)
    }
}

private struct ChatPaneView: View {
    @EnvironmentObject var store: HubStore
    let pal: GraphitePalette
    let duAnId: String
    let item: ThreadItem

    private var threadData: JSONObj? {
        (!item.isDraft && !item.convId.isEmpty) ? store.threadCache[item.convId] : nil
    }

    private var isRunning: Bool {
        threadData?.bool("isRunning") ?? false
    }

    private var draftBinding: Binding<String> {
        Binding(
            get: {
                store.boards[duAnId]?.first(where: { $0.id == item.id })?.draftText ?? ""
            },
            set: { newVal in
                store.updateThread(duAnId: duAnId, threadId: item.id) { tr in
                    tr.draftText = newVal
                }
            }
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Text(threadData?.str("title").isEmpty == false ? threadData!.str("title") : item.title)
                    .font(.system(size: 12.6, weight: .bold))
                    .foregroundColor(pal.ink)
                    .lineLimit(1)
                Spacer()
                let badge = item.isDraft ? "0 history" : (isRunning ? "Đang chạy" : "Rảnh")
                StatusPill(
                    text: badge,
                    bg: isRunning ? pal.greenSoft : pal.surface,
                    fg: isRunning ? pal.green : pal.ink3,
                    border: pal.border,
                    fontSize: 10
                )
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(pal.raised)

            Rectangle().fill(pal.border).frame(height: 1)

            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        streamBody
                        Color.clear
                            .frame(height: 1)
                            .id("bottom-anchor")
                    }
                    .padding(12)
                }
                .onChange(of: scrollSignature) { _ in
                    withAnimation(.easeOut(duration: 0.2)) {
                        proxy.scrollTo("bottom-anchor", anchor: .bottom)
                    }
                }
            }

            Rectangle().fill(pal.border).frame(height: 1)

            composerView
        }
        .graphiteCard(pal, radius: 12, border: isRunning ? pal.greenBorder : pal.border)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var scrollSignature: String {
        let turns = threadData?.arr("turns") ?? []
        let lastLen = turns.last?.arr("messages").last?.str("text").count ?? 0
        return "\(turns.count):\(lastLen):\(item.pendingUserMsg.count):\(isRunning)"
    }

    @ViewBuilder
    private var streamBody: some View {
        if item.isDraft && item.pendingUserMsg.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Text("Luồng sạch mới · 0 history cũ")
                    .font(.system(size: 13.8, weight: .bold))
                    .foregroundColor(pal.ink)
                Text("Mọi lệnh bạn gửi sẽ tạo hội thoại độc lập mới trong đúng thư mục dự án này, không mang lịch sử chat cũ.")
                    .font(.system(size: 12.2))
                    .foregroundColor(pal.ink2)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .graphiteCard(pal, radius: 10, border: pal.borderStrong)
        } else if let data = threadData {
            let artifacts = data.arr("artifacts")
            if !artifacts.isEmpty {
                artifactsBar(artifacts)
            }
            let turns = data.arr("turns")
            if turns.isEmpty && item.pendingUserMsg.isEmpty {
                Text("Chưa có tin nhắn nào.")
                    .font(.system(size: 12.5))
                    .foregroundColor(pal.ink3)
            } else {
                ForEach(Array(turns.enumerated()), id: \.offset) { idx, turn in
                    turnView(idx: idx, turn: turn, isLast: idx == turns.count - 1)
                }
            }
        } else if !item.isDraft {
            HStack(spacing: 8) {
                ProgressView().tint(pal.ink3)
                Text("Đang tải nội dung hội thoại...")
                    .font(.system(size: 12.5))
                    .foregroundColor(pal.ink3)
            }
        }

        if !item.pendingUserMsg.isEmpty {
            userBubble(item.pendingUserMsg)
            Text("● Đang gửi lệnh tới Agent...")
                .font(.system(size: 11.6, weight: .semibold))
                .foregroundColor(pal.green)
        }
    }

    @ViewBuilder
    private func artifactsBar(_ artifacts: [JSONObj]) -> some View {
        let mdArts = artifacts.filter { $0.str("kind") == "markdown" }
        let vidArts = artifacts.filter { $0.str("kind") == "video" }
        let imgEntries: [GalleryEntry] = artifacts.compactMap { ar in
            guard ar.str("kind") == "image" else { return nil }
            let p = ar.str("path")
            guard !p.isEmpty else { return nil }
            let kb = ar.double("sizeKb")
            return GalleryEntry(
                path: p,
                title: ar.str("name", "image.png"),
                meta: kb > 0 ? String(format: "%.1f KB", kb) : "",
                width: ar.int("width"),
                height: ar.int("height")
            )
        }
        if !mdArts.isEmpty || !vidArts.isEmpty || !imgEntries.isEmpty {
            VStack(alignment: .leading, spacing: 7) {
                Text("Tệp & Media trong phiên (\(mdArts.count) MD · \(vidArts.count) video · \(imgEntries.count) ảnh)")
                    .font(.system(size: 11.4, weight: .bold))
                    .foregroundColor(pal.ink2)

                if !mdArts.isEmpty || !vidArts.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(Array(mdArts.enumerated()), id: \.offset) { _, m in
                                let mp = m.str("path")
                                let kb = String(format: "%.1f", m.double("sizeKb"))
                                HubActionButton(
                                    title: "📄 \(m.str("name")) (\(kb) KB)",
                                    bg: pal.raised,
                                    fg: pal.ink,
                                    border: pal.borderStrong,
                                    fontSize: 11,
                                    padH: 9,
                                    padV: 4
                                ) {
                                    store.markdownDocTarget = MarkdownDocTarget(path: mp)
                                }
                            }
                            ForEach(Array(vidArts.enumerated()), id: \.offset) { _, v in
                                let vp = v.str("path")
                                let vn = v.str("name", "video.mp4")
                                let kb = String(format: "%.1f", v.double("sizeKb"))
                                HubActionButton(
                                    title: "🎬 \(vn) (\(kb) KB)",
                                    bg: pal.raised,
                                    fg: pal.ink,
                                    border: pal.borderStrong,
                                    fontSize: 11,
                                    padH: 9,
                                    padV: 4
                                ) {
                                    store.videoTarget = VideoPreviewTarget(path: vp, title: vn)
                                }
                            }
                        }
                    }
                }

                if !imgEntries.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 7) {
                            ForEach(Array(imgEntries.enumerated()), id: \.offset) { idx, entry in
                                Button {
                                    store.gallerySession = GalleryPreviewSession(items: imgEntries, startIndex: idx, loadFullComfy: false, isComfy: false)
                                } label: {
                                    VStack(alignment: .leading, spacing: 0) {
                                        AuthenticatedMediaImage(api: store.api, path: entry.path, pal: pal, isBlurred: false, contentMode: .fill, maxWidth: 360)
                                            .frame(width: 110, height: 74)
                                        Text(entry.title)
                                            .font(.system(size: 9.8))
                                            .foregroundColor(pal.ink2)
                                            .lineLimit(1)
                                            .padding(.horizontal, 5)
                                            .padding(.vertical, 3)
                                            .frame(width: 110, alignment: .leading)
                                    }
                                    .graphiteCard(pal, radius: 7, border: pal.border)
                                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .graphiteCard(pal, radius: 10, border: pal.borderStrong)
        }
    }

    @ViewBuilder
    private func turnView(idx: Int, turn: JSONObj, isLast: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            userBubble(turn.str("userText"))

            let msgs = turn.arr("messages")
            let tools = turn.arr("tools")
            let interCount = msgs.count > 1 ? msgs.count - 1 : 0
            if interCount > 0 || !tools.isEmpty {
                let tKey = "\(item.id):\(idx)"
                let expanded = store.expandedToolTurns.contains(tKey)
                Button {
                    store.toggleToolTurn(tKey)
                } label: {
                    let lbl = "\(expanded ? "▾" : "▸") Quá trình xử lý · \(tools.count) thao tác" + (interCount > 0 ? " · \(interCount) cập nhật" : "")
                    Text(lbl)
                        .font(.system(size: 11.4, weight: .semibold))
                        .foregroundColor(pal.ink2)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 7).fill(pal.raised))
                        .overlay(RoundedRectangle(cornerRadius: 7).stroke(pal.border, lineWidth: 1))
                }
                .buttonStyle(.plain)

                if expanded && !tools.isEmpty {
                    VStack(alignment: .leading, spacing: 3) {
                        ForEach(Array(tools.enumerated()), id: \.offset) { _, tool in
                            let sum = tool.str("summary")
                            Text("• \(tool.str("name"))\(sum.isEmpty ? "" : " (\(sum))")")
                                .font(.system(size: 10.6, design: .monospaced))
                                .foregroundColor(pal.ink3)
                        }
                    }
                    .padding(.leading, 10)
                }
            }

            if let lastMsg = msgs.last {
                MarkdownBlockView(
                    pal: pal,
                    text: lastMsg.str("text"),
                    baseSize: 13.4,
                    api: store.api,
                    showCopyButton: true,
                    onOpenMd: { mdPath in
                        store.markdownDocTarget = MarkdownDocTarget(path: mdPath)
                    },
                    onOpenImages: { imgs, startIdx in
                        store.gallerySession = GalleryPreviewSession(items: imgs, startIndex: startIdx, loadFullComfy: false, isComfy: false)
                    },
                    onOpenVideo: { vp, vt in
                        store.videoTarget = VideoPreviewTarget(path: vp, title: vt)
                    }
                )
            }

            if isLast && isRunning {
                let focus = turn.str("focus")
                Text("● \(focus.isEmpty ? "Agent đang xử lý..." : focus)")
                    .font(.system(size: 11.8, weight: .semibold))
                    .foregroundColor(pal.green)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 8).fill(pal.greenSoft))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(pal.greenBorder, lineWidth: 1))
            }

            if isLast {
                let qs = turn.arr("questions")
                ForEach(Array(qs.enumerated()), id: \.offset) { _, q in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(q.str("question"))
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(pal.amber)
                        ForEach(q.strArr("options"), id: \.self) { opt in
                            HubActionButton(title: opt, bg: pal.raised, fg: pal.ink, border: pal.border, fontSize: 11.5) {
                                store.submitMessage(duAnId: duAnId, threadId: item.id, text: opt)
                            }
                        }
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .graphiteCard(pal, radius: 8, border: pal.amberBorder)
                }
            }

            Rectangle()
                .fill(pal.border)
                .frame(height: 1)
                .padding(.top, 4)
        }
    }

    private func userBubble(_ text: String) -> some View {
        HStack {
            Spacer(minLength: 36)
            Text(text)
                .font(.system(size: 13.4))
                .foregroundColor(pal.primaryFg)
                .textSelection(.enabled)
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(pal.primaryBg))
        }
    }

    private var composerView: some View {
        VStack(spacing: 0) {
            TextField(
                item.isDraft ? "Ra lệnh luồng sạch (0 history cũ)..." : "Nhắn tiếp cho Agent...",
                text: draftBinding,
                axis: .vertical
            )
            .font(.system(size: 15.5))
            .foregroundColor(pal.ink)
            .lineLimit(1...5)
            .padding(.horizontal, 12)
            .padding(.top, 10)
            .padding(.bottom, 4)

            HStack {
                HubActionButton(
                    title: item.model == "pro" ? "Pro ▾" : "Flash ▾",
                    bg: pal.surface,
                    fg: pal.ink2,
                    border: pal.border,
                    fontSize: 11.2,
                    padH: 9,
                    padV: 4
                ) {
                    store.updateThread(duAnId: duAnId, threadId: item.id) { tr in
                        tr.model = tr.model == "pro" ? "flash" : "pro"
                    }
                }
                Spacer()
                HubActionButton(
                    title: item.sending ? "..." : "Gửi",
                    bg: pal.primaryBg,
                    fg: pal.primaryFg,
                    fontSize: 12.2,
                    padH: 15,
                    padV: 6,
                    disabled: item.sending
                ) {
                    let msg = store.boards[duAnId]?.first(where: { $0.id == item.id })?.draftText ?? ""
                    store.submitMessage(duAnId: duAnId, threadId: item.id, text: msg)
                }
            }
            .padding(.horizontal, 10)
            .padding(.bottom, 8)
            .padding(.top, 4)
        }
        .background(RoundedRectangle(cornerRadius: 11).fill(pal.raised))
        .overlay(RoundedRectangle(cornerRadius: 11).stroke(pal.borderStrong, lineWidth: 1))
        .padding(10)
        .background(pal.surface)
    }
}

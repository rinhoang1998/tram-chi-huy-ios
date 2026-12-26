import SwiftUI

struct ProductionStageView: View {
    @EnvironmentObject var store: HubStore
    let pal: GraphitePalette
    let wide: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Sản xuất & Kênh")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(pal.ink)
                    Spacer()
                    HubActionButton(title: "Chốt sổ hôm nay", bg: pal.primaryBg, fg: pal.primaryFg, fontSize: 12, padH: 12, padV: 6) {
                        store.openLedger()
                    }
                }

                if let prod = store.overview?.obj("production") {
                    if wide {
                        HStack(alignment: .top, spacing: 10) {
                            HyaminCardView(pal: pal, h: prod.obj("hyamin"))
                            PinXiuCardView(pal: pal, px: prod.obj("pinXiu"))
                        }
                    } else {
                        HyaminCardView(pal: pal, h: prod.obj("hyamin"))
                        PinXiuCardView(pal: pal, px: prod.obj("pinXiu"))
                    }

                    RadarCardView(pal: pal, rd: prod.obj("shortsRadar"))

                    if let sh = prod.obj("shorts"), !sh.arr("items").isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 8) {
                                ProjectLogoView(pal: pal, projectId: "shorts-crew-office", name: "Shorts", size: 22)
                                Text("Kho thành phẩm mới nhất · Shorts Crew")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundColor(pal.ink)
                            }
                            mediaStrip(items: sh.arr("items"), pathKey: "thumbPath", titleKey: "title", width: 148, height: 230, blurred: false, loadFullComfy: false, isComfy: false)
                        }
                    }

                    ComfyVaultSectionView(pal: pal, cf: prod.obj("comfy"))
                } else {
                    Text("Chưa có dữ liệu sản xuất.")
                        .font(.system(size: 13))
                        .foregroundColor(pal.ink3)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
        }
        .refreshable {
            await store.fetchOverview(force: true)
        }
    }

    private func buildEntries(items: [JSONObj], pathKey: String, titleKey: String) -> [GalleryEntry] {
        items.compactMap { it in
            let p = it.str(pathKey)
            guard !p.isEmpty else { return nil }
            let kb = it.double("sizeKb")
            let meta = kb > 0 ? String(format: "%.1f KB", kb) : it.str("approval")
            return GalleryEntry(
                path: p,
                title: it.str(titleKey),
                meta: meta,
                width: it.int("width"),
                height: it.int("height")
            )
        }
    }

    private func mediaStrip(items: [JSONObj], pathKey: String, titleKey: String, width: CGFloat, height: CGFloat, blurred: Bool, loadFullComfy: Bool, isComfy: Bool) -> some View {
        let entries = buildEntries(items: items, pathKey: pathKey, titleKey: titleKey)
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(Array(entries.enumerated()), id: \.offset) { idx, entry in
                    Button {
                        store.gallerySession = GalleryPreviewSession(
                            items: entries,
                            startIndex: idx,
                            loadFullComfy: loadFullComfy,
                            isComfy: isComfy
                        )
                    } label: {
                        VStack(alignment: .leading, spacing: 0) {
                            AuthenticatedMediaImage(api: store.api, path: entry.path, pal: pal, isBlurred: blurred, maxWidth: 360)
                                .frame(width: width, height: height)
                            Text(entry.title)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(pal.ink)
                                .lineLimit(2)
                                .padding(7)
                                .frame(width: width, alignment: .leading)
                        }
                        .graphiteCard(pal, radius: 9, border: pal.border)
                        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

private struct HyaminCardView: View {
    @EnvironmentObject var store: HubStore
    let pal: GraphitePalette
    let h: JSONObj?

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            if let h = h {
                HStack(spacing: 9) {
                    ProjectLogoView(pal: pal, projectId: "hyamin-factory-dashboard", name: "Hyamin", size: 28)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Xưởng Hyamin / KOC")
                            .font(.system(size: 13.8, weight: .bold))
                            .foregroundColor(pal.ink)
                        Text("\(h.str("batch")) · \(h.str("reportTag"))")
                            .font(.system(size: 11))
                            .foregroundColor(pal.ink3)
                    }
                    Spacer()
                    let st = h.str("state")
                    StatusPill(text: st == "completed" ? "Hoàn tất" : st, bg: pal.greenSoft, fg: pal.green)
                }
                let passed = h.int("passed")
                let target = h.int("target")
                let pct = target > 0 ? min(100.0, Double(passed) * 100.0 / Double(target)) : 0.0
                Text("Tiến độ: \(passed) / \(target) PASS (\(h.int("failed")) fail)")
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundColor(pal.ink2)
                MeterBarView(pal: pal, pct: pct)

                if let ks = h.obj("kocStats") {
                    HStack(spacing: 6) {
                        miniStat(pal, "KOC clip", "\(ks.int("totalClips"))")
                        miniStat(pal, "Đạt (keep)", "\(ks.int("keep"))")
                        miniStat(pal, "Mã OK", "\(ks.int("codesOk"))")
                    }
                }
                let ev = h.str("lastEvent")
                if !ev.isEmpty {
                    Text(ev)
                        .font(.system(size: 11.5))
                        .foregroundColor(pal.ink2)
                }
                let logTail = h.str("logTail")
                if !logTail.isEmpty {
                    HubActionButton(title: "Xem log xưởng", bg: pal.raised, fg: pal.ink, border: pal.border, fontSize: 11.4) {
                        store.monoDialog = MonoDialogContent(title: "factory_engine.log", text: logTail)
                    }
                }
            } else {
                Text("Xưởng Hyamin: chưa có dữ liệu")
                    .font(.system(size: 13))
                    .foregroundColor(pal.ink3)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .graphiteCard(pal, radius: 12, border: pal.border)
    }
}

private struct PinXiuCardView: View {
    let pal: GraphitePalette
    let px: JSONObj?

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            if let px = px {
                HStack(spacing: 9) {
                    ProjectLogoView(pal: pal, projectId: "pin-xiu-dashboard", name: "Pin Xỉu", size: 28)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Fanpage \(px.str("pageName", "Pin Xỉu"))")
                            .font(.system(size: 13.8, weight: .bold))
                            .foregroundColor(pal.ink)
                        Text("Đã đăng \(px.int("publishedCount")) · Hẹn lịch \(px.int("scheduledCount"))")
                            .font(.system(size: 11))
                            .foregroundColor(pal.ink3)
                    }
                    Spacer()
                    let ok = px.bool("tokenValid")
                    StatusPill(text: ok ? "Meta Live" : "Kiểm tra Token", bg: ok ? pal.greenSoft : pal.amberSoft, fg: ok ? pal.green : pal.amber)
                }
                HStack(spacing: 6) {
                    miniStat(pal, "Views 7d", "\(px.int("views7d"))")
                    miniStat(pal, "Reach 7d", "\(px.int("reach7d"))")
                    miniStat(pal, "Video Views", "\(px.int("videoViews7d"))")
                }
                let sched = Array(px.arr("scheduledPosts").prefix(3))
                ForEach(Array(sched.enumerated()), id: \.offset) { _, sp in
                    Text("• \(sp.str("preview"))")
                        .font(.system(size: 11.4))
                        .foregroundColor(pal.ink2)
                        .lineLimit(1)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 6).fill(pal.raised))
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(pal.border, lineWidth: 1))
                }
            } else {
                Text("Fanpage Pin Xỉu: chưa có dữ liệu")
                    .font(.system(size: 13))
                    .foregroundColor(pal.ink3)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .graphiteCard(pal, radius: 12, border: pal.border)
    }
}

private struct RadarCardView: View {
    @EnvironmentObject var store: HubStore
    let pal: GraphitePalette
    let rd: JSONObj?

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            if let rd = rd {
                HStack(spacing: 9) {
                    ProjectLogoView(pal: pal, projectId: "shorts-crew-office", name: "Shorts Crew", size: 28)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Radar Canh Kênh · Shorts Crew")
                            .font(.system(size: 13.8, weight: .bold))
                            .foregroundColor(pal.ink)
                        Text("Top \(rd.int("autoTopN", 5)) Auto A→Z · Lịch 09:00")
                            .font(.system(size: 11))
                            .foregroundColor(pal.ink3)
                    }
                    Spacer()
                    HubActionButton(
                        title: store.scanningRadar ? "Đang quét..." : "↻ Quét kênh",
                        bg: pal.raised,
                        fg: pal.ink,
                        border: pal.borderStrong,
                        fontSize: 11.4,
                        disabled: store.scanningRadar
                    ) {
                        store.triggerScanRadar()
                    }
                }
                let reason = rd.str("reasonVi")
                if !reason.isEmpty {
                    Text(reason)
                        .font(.system(size: 11.6))
                        .foregroundColor(pal.ink2)
                }
                ForEach(Array(rd.arr("streams").enumerated()), id: \.offset) { _, st in
                    HStack(spacing: 8) {
                        Text(st.str("title"))
                            .font(.system(size: 11.8))
                            .foregroundColor(pal.ink)
                            .lineLimit(1)
                        Spacer()
                        Text(st.str("duration_hms"))
                            .font(.system(size: 10.5, design: .monospaced))
                            .foregroundColor(pal.ink3)
                        let tag = st.str("state_tag")
                        if tag == "new_latest" || tag == "older_unprocessed" {
                            HubActionButton(title: "Cắt Shorts", bg: pal.primaryBg, fg: pal.primaryFg, fontSize: 10.5, padH: 8, padV: 3) {
                                let pr = "[Stream Shorts Crew · Lệnh Của Sếp Giao Quản Đốc]\nChế độ: Auto Trọn Gói A→Z (Top \(rd.int("autoTopN", 5)))\nLink VOD: \(st.str("url"))\nTiêu đề: \(st.str("title"))"
                                store.newThreadPrefill = NewThreadPrefill(
                                    hubProjectId: "shorts-crew-office",
                                    initTitle: "Shorts · \(st.str("title"))",
                                    initPrompt: pr
                                )
                            }
                        } else {
                            let lbl = tag == "completed" ? "Xong \(st.int("clips_count")) tập" : tag
                            StatusPill(text: lbl, bg: pal.greenSoft, fg: pal.green, fontSize: 10)
                        }
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 7).fill(pal.raised))
                    .overlay(RoundedRectangle(cornerRadius: 7).stroke(pal.border, lineWidth: 1))
                }
            } else {
                Text("Radar Shorts Crew: chưa có dữ liệu")
                    .font(.system(size: 13))
                    .foregroundColor(pal.ink3)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .graphiteCard(pal, radius: 12, border: pal.border)
    }
}

private struct ComfyVaultSectionView: View {
    @EnvironmentObject var store: HubStore
    let pal: GraphitePalette
    let cf: JSONObj?

    @State private var p1: String = ""
    @State private var p2: String = ""
    @State private var errMsg: String = ""
    @State private var confirmBatchDelete: Bool = false

    private var hasPass: Bool {
        cf?.bool("hasPasscode") ?? false
    }

    private var inVault: Bool {
        store.comfyFolder == "vault"
    }

    private var outDispCount: Int {
        store.comfyLoadedFolder.isEmpty ? (cf?.int("outputCount") ?? 0) : store.comfyOutputCount
    }

    private var vaultBtnLabel: String {
        if store.comfyVaultUnlocked && store.comfyVaultCount >= 0 {
            return "🔒 Bí Mật (\(store.comfyVaultCount))"
        }
        return "🔒 Bí Mật"
    }

    private var gridMinWidth: CGFloat {
        switch store.comfyGridSize {
        case "s": return 108
        case "l": return 220
        case "xl": return 300
        default: return 154
        }
    }

    private var thumbMaxWidth: Int {
        (store.comfyGridSize == "l" || store.comfyGridSize == "xl") ? 720 : 360
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                ProjectLogoView(pal: pal, projectId: "comfyui-moss", name: "ComfyUI", size: 22)
                Text(inVault ? (store.comfyVaultUnlocked ? "🔒 Kho Bí Mật (\(store.comfyItems.count))" : "🔒 Kho Bí Mật ẩn · Cần Pass") : "Kho ảnh · ComfyUI (\(outDispCount))")
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundColor(pal.ink)
                    .lineLimit(1)
                Spacer()
                if store.comfyVaultUnlocked {
                    HubActionButton(title: "Đổi Pass", bg: pal.raised, fg: pal.ink2, border: pal.border, fontSize: 11, padH: 8, padV: 4) {
                        store.showComfyChangePass = true
                    }
                    HubActionButton(title: "🔒 Khóa", bg: pal.raised, fg: pal.ink2, border: pal.border, fontSize: 11, padH: 8, padV: 4) {
                        store.lockComfyVault()
                    }
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 5) {
                    HubActionButton(
                        title: "Ảnh mới (\(outDispCount))",
                        bg: !inVault ? pal.primaryBg : pal.surface,
                        fg: !inVault ? pal.primaryFg : pal.ink2,
                        border: !inVault ? .clear : pal.border,
                        fontSize: 11, padH: 9, padV: 4
                    ) {
                        store.comfySelectMode = false
                        store.comfySelectedPaths.removeAll()
                        store.comfyShowAll = false
                        Task { await store.reloadComfyFolder("output") }
                    }
                    HubActionButton(
                        title: vaultBtnLabel,
                        bg: inVault ? pal.primaryBg : pal.surface,
                        fg: inVault ? pal.primaryFg : pal.ink2,
                        border: inVault ? .clear : pal.border,
                        fontSize: 11, padH: 9, padV: 4
                    ) {
                        store.comfySelectMode = false
                        store.comfySelectedPaths.removeAll()
                        store.comfyShowAll = false
                        store.comfyFolder = "vault"
                        if store.comfyVaultUnlocked {
                            Task { await store.reloadComfyFolder("vault") }
                        }
                    }

                    if (!inVault && store.comfyLoadError.isEmpty) || (inVault && store.comfyVaultUnlocked) {
                        ForEach(["s", "m", "l", "xl"], id: \.self) { sz in
                            let szAct = store.comfyGridSize == sz
                            HubActionButton(
                                title: sz.uppercased(),
                                bg: szAct ? pal.primaryBg : pal.surface,
                                fg: szAct ? pal.primaryFg : pal.ink2,
                                border: szAct ? .clear : pal.border,
                                fontSize: 10.6, padH: 7, padV: 4
                            ) {
                                store.setComfyGridSize(sz)
                            }
                        }
                        if !store.comfyItems.isEmpty {
                            HubActionButton(title: "▷ Lướt (\(store.comfyItems.count))", bg: pal.primaryBg, fg: pal.primaryFg, fontSize: 11, padH: 9, padV: 4) {
                                store.gallerySession = GalleryPreviewSession(items: store.comfyItems, startIndex: 0, loadFullComfy: true, isComfy: true, comfyFolder: store.comfyFolder)
                            }
                        }
                        HubActionButton(title: store.comfySelectMode ? "✓ Đang chọn" : "☑ Chọn", bg: pal.raised, fg: pal.ink, border: pal.borderStrong, fontSize: 11, padH: 9, padV: 4) {
                            store.comfySelectMode.toggle()
                            if !store.comfySelectMode { store.comfySelectedPaths.removeAll() }
                        }
                        HubActionButton(title: "Mờ: \(store.comfyBlurEnabled ? "Bật" : "Tắt")", bg: pal.raised, fg: pal.ink, border: pal.borderStrong, fontSize: 11, padH: 9, padV: 4) {
                            store.toggleComfyBlur()
                        }
                    }
                }
            }

            if !inVault && !store.comfyLoadError.isEmpty {
                errorCard
            } else if inVault && !store.comfyVaultUnlocked {
                vaultLockCard
            } else {
                galleryBody
            }
        }
        .onAppear {
            if !inVault && store.comfyLoadedFolder != "output" && store.comfyLoadError.isEmpty && !store.comfyLoading {
                Task { await store.reloadComfyFolder("output") }
            }
        }
        .alert("Xoá vĩnh viễn ảnh?", isPresented: $confirmBatchDelete) {
            Button("Xoá", role: .destructive) {
                Task { await store.deleteSelectedComfy() }
            }
            Button("Hủy", role: .cancel) {}
        } message: {
            Text("Xoá \(store.comfySelectedPaths.count) ảnh đã chọn khỏi ổ cứng?")
        }
    }

    private var errorCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text("Chưa tải được kho ảnh Output")
                .font(.system(size: 13.6, weight: .bold))
                .foregroundColor(pal.amber)
            Text(store.comfyLoadError)
                .font(.system(size: 11.6))
                .foregroundColor(pal.ink2)
            HStack(spacing: 8) {
                HubActionButton(title: "↻ Thử lại", bg: pal.raised, fg: pal.ink, border: pal.borderStrong, fontSize: 11.4, padH: 11, padV: 6) {
                    Task { await store.reloadComfyFolder("output") }
                }
                HubActionButton(title: "Nhập Pass mở tạm", bg: pal.primaryBg, fg: pal.primaryFg, fontSize: 11.4, padH: 11, padV: 6) {
                    store.showQuickVaultUnlock = true
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .graphiteCard(pal, radius: 12, border: pal.amberBorder)
    }

    private var vaultLockCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(hasPass ? "🔒 Kho Bí Mật đang khóa" : "🛡 Đặt Pass Bí Mật cho Kho ẩn")
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(pal.ink)
            Text(hasPass ? "Chỉ Kho Bí Mật mới cần Pass — ảnh mới tạo vẫn xem bình thường bên tab Ảnh mới." : "Mật khẩu riêng (tối thiểu 4 ký tự) chỉ bảo vệ Kho Bí Mật ẩn.")
                .font(.system(size: 11.8))
                .foregroundColor(pal.ink2)
            SecureField(hasPass ? "Nhập Pass Bí Mật..." : "Pass Bí Mật mới...", text: $p1)
                .font(.system(size: 15))
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 8).fill(pal.raised))
            if !hasPass {
                SecureField("Nhập lại Pass Bí Mật...", text: $p2)
                    .font(.system(size: 15))
                    .padding(10)
                    .background(RoundedRectangle(cornerRadius: 8).fill(pal.raised))
            }
            if !errMsg.isEmpty {
                Text(errMsg)
                    .font(.system(size: 11.6))
                    .foregroundColor(pal.red)
            }
            HubActionButton(title: hasPass ? "Mở Kho Bí Mật" : "Đặt Pass & Mở Kho ẩn", bg: pal.primaryBg, fg: pal.primaryFg, fontSize: 12.6, padH: 14, padV: 7) {
                Task {
                    errMsg = ""
                    let v1 = p1.trimmingCharacters(in: .whitespaces)
                    guard !v1.isEmpty else { return }
                    if !hasPass {
                        if v1.count < 4 { errMsg = "Pass phải tối thiểu 4 ký tự."; return }
                        if v1 != p2.trimmingCharacters(in: .whitespaces) { errMsg = "Hai ô nhập lại không khớp."; return }
                        if let e = await store.setupComfyPass(currentPass: "", newPass: v1) { errMsg = e }
                    } else {
                        if let e = await store.unlockComfy(v1) { errMsg = e }
                    }
                    p1 = ""
                    p2 = ""
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .graphiteCard(pal, radius: 12, border: pal.borderStrong)
    }

    @ViewBuilder
    private var galleryBody: some View {
        if store.comfySelectMode {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    Text("Đã chọn \(store.comfySelectedPaths.count)")
                        .font(.system(size: 11.6, weight: .bold))
                        .foregroundColor(pal.ink)
                    HubActionButton(title: "Chọn tất cả", bg: pal.raised, fg: pal.ink, border: pal.border, fontSize: 11, padH: 8, padV: 4) {
                        store.toggleSelectAllVisibleComfy()
                    }
                    HubActionButton(
                        title: inVault ? "↩ Output (\(store.comfySelectedPaths.count))" : "🔒 Cất (\(store.comfySelectedPaths.count))",
                        bg: pal.greenSoft, fg: pal.green, border: pal.greenBorder, fontSize: 11, padH: 8, padV: 4,
                        disabled: store.comfySelectedPaths.isEmpty
                    ) {
                        Task { await store.moveSelectedComfy() }
                    }
                    HubActionButton(
                        title: "🗑 Xoá (\(store.comfySelectedPaths.count))",
                        bg: pal.redSoft, fg: pal.red, border: pal.redBorder, fontSize: 11, padH: 8, padV: 4,
                        disabled: store.comfySelectedPaths.isEmpty
                    ) {
                        confirmBatchDelete = true
                    }
                    HubActionButton(title: "Hủy", bg: pal.raised, fg: pal.ink2, border: pal.border, fontSize: 11, padH: 8, padV: 4) {
                        store.comfySelectMode = false
                        store.comfySelectedPaths.removeAll()
                    }
                }
                .padding(8)
            }
            .graphiteCard(pal, radius: 8, border: pal.borderStrong)
        }

        if store.comfyLoading && store.comfyItems.isEmpty {
            HStack(spacing: 8) {
                ProgressView().tint(pal.ink3)
                Text("Đang tải kho ảnh...")
                    .font(.system(size: 12.2))
                    .foregroundColor(pal.ink3)
            }
            .padding(.vertical, 12)
        } else if store.comfyItems.isEmpty {
            Text(inVault ? "Kho Bí Mật đang trống." : "Không có ảnh nào trong Output.")
                .font(.system(size: 12.5))
                .foregroundColor(pal.ink3)
        } else {
            let total = store.comfyItems.count
            let shownCount = store.comfyShowAll ? total : min(24, total)
            let shown = Array(store.comfyItems.prefix(shownCount))
            let cols = [GridItem(.adaptive(minimum: gridMinWidth), spacing: 8, alignment: .top)]
            LazyVGrid(columns: cols, spacing: 8) {
                ForEach(Array(shown.enumerated()), id: \.offset) { idx, entry in
                    let isSel = store.comfySelectedPaths.contains(entry.path)
                    let ratio: CGFloat = (entry.width > 0 && entry.height > 0)
                        ? max(0.45, min(2.0, CGFloat(entry.width) / CGFloat(entry.height)))
                        : 0.8
                    Button {
                        if store.comfySelectMode {
                            if isSel { store.comfySelectedPaths.remove(entry.path) }
                            else { store.comfySelectedPaths.insert(entry.path) }
                            return
                        }
                        store.gallerySession = GalleryPreviewSession(items: store.comfyItems, startIndex: idx, loadFullComfy: true, isComfy: true, comfyFolder: store.comfyFolder)
                    } label: {
                        VStack(alignment: .leading, spacing: 0) {
                            ZStack(alignment: .topTrailing) {
                                AuthenticatedMediaImage(api: store.api, path: entry.path, pal: pal, isBlurred: store.comfyBlurEnabled, contentMode: .fit, maxWidth: thumbMaxWidth)
                                    .aspectRatio(ratio, contentMode: .fit)
                                    .frame(maxWidth: .infinity)
                                    .background(pal.raised)
                                if store.comfySelectMode || isSel {
                                    Text(isSel ? "✓" : "")
                                        .font(.system(size: 11.5, weight: .bold))
                                        .foregroundColor(pal.primaryFg)
                                        .frame(width: 22, height: 22)
                                        .background(
                                            RoundedRectangle(cornerRadius: 6)
                                                .fill(isSel ? pal.green : Color(argb: 0xCC111113))
                                        )
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 6)
                                                .stroke(isSel ? pal.green : Color(argb: 0x90FFFFFF), lineWidth: 1.5)
                                        )
                                        .padding(6)
                                }
                            }
                            Text(entry.title)
                                .font(.system(size: 10.6, weight: .semibold))
                                .foregroundColor(isSel ? pal.green : pal.ink)
                                .lineLimit(1)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 5)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .graphiteCard(pal, radius: 9, border: isSel ? pal.green : pal.border)
                        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }

            if total > 24 {
                HStack {
                    Spacer()
                    HubActionButton(
                        title: store.comfyShowAll ? "Thu gọn về 24 ảnh mới nhất" : "Xem tất cả \(total) ảnh",
                        bg: pal.raised,
                        fg: pal.ink,
                        border: pal.borderStrong,
                        fontSize: 11.6,
                        padH: 14,
                        padV: 6
                    ) {
                        store.comfyShowAll.toggle()
                    }
                    Spacer()
                }
                .padding(.top, 4)
            }
        }
    }
}

private func miniStat(_ pal: GraphitePalette, _ label: String, _ value: String) -> some View {
    VStack(alignment: .leading, spacing: 2) {
        Text(label)
            .font(.system(size: 10.2))
            .foregroundColor(pal.ink3)
        Text(value)
            .font(.system(size: 14.5, weight: .bold, design: .monospaced))
            .foregroundColor(pal.ink)
    }
    .padding(.horizontal, 8)
    .padding(.vertical, 6)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(RoundedRectangle(cornerRadius: 7).fill(pal.raised))
    .overlay(RoundedRectangle(cornerRadius: 7).stroke(pal.border, lineWidth: 1))
}

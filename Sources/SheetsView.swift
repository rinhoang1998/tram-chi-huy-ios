import SwiftUI
import AVKit
import UIKit

// MARK: - Server Picker Sheet

struct ServerPickerSheet: View {
    @EnvironmentObject var store: HubStore
    @Environment(\.dismiss) private var dismiss
    let pal: GraphitePalette
    @State private var customUrl: String = ""

    private var presets: [(String, String)] {
        let dynLan = store.api.dynamicLanUrl
        let lanHost = dynLan
            .replacingOccurrences(of: "https://", with: "")
            .replacingOccurrences(of: "http://", with: "")
        return [
            ("Tailscale HTTPS (company-pc.tail409fdf.ts.net)", HubApiClient.urlTsHttps),
            ("Tailscale DNS (company-pc.tail409fdf.ts.net:8090)", HubApiClient.urlTsDns),
            ("Tailscale IP (100.118.178.62:8090)", HubApiClient.urlTsIp),
            ("Wi-Fi / LAN (\(lanHost))", dynLan)
        ]
    }

    var body: some View {
        NavigationStack {
            List {
                Section("Máy chủ hiện tại") {
                    Text(store.api.serverUrl)
                        .font(.system(size: 12.5, design: .monospaced))
                }
                Section("Chọn nhanh") {
                    ForEach(presets, id: \.1) { label, url in
                        Button(label) {
                            store.api.serverUrl = url
                            dismiss()
                            store.startDiscovery()
                        }
                    }
                }
                Section("Địa chỉ tùy chỉnh") {
                    TextField("https://... hoặc http://192.168.x.x:8090", text: $customUrl)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Button("Kết nối tới địa chỉ này") {
                        let trimmed = customUrl.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmed.isEmpty else { return }
                        store.api.serverUrl = trimmed
                        dismiss()
                        store.startDiscovery()
                    }
                }
            }
            .navigationTitle("Chọn máy chủ")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Đóng") { dismiss() }
                }
            }
            .onAppear { customUrl = store.api.serverUrl }
        }
    }
}

// MARK: - Temp File Cleanup Sheet

struct TempCleanupSheet: View {
    @EnvironmentObject var store: HubStore
    @Environment(\.dismiss) private var dismiss
    let pal: GraphitePalette

    @State private var loading = true
    @State private var totalMb: Double = 0
    @State private var categories: [JSONObj] = []
    @State private var selectedIds: Set<String> = []
    @State private var cleaning = false

    var body: some View {
        NavigationStack {
            Group {
                if loading {
                    ProgressView("Đang quét file tạm...")
                } else if categories.isEmpty {
                    Text("Ổ đĩa đang gọn sạch.")
                        .foregroundColor(.secondary)
                } else {
                    List {
                        Section("Tổng cộng: \(String(format: "%.1f", totalMb)) MB") {
                            ForEach(Array(categories.enumerated()), id: \.offset) { _, cat in
                                let cid = cat.str("id")
                                let count = cat.int("fileCount")
                                Toggle(isOn: Binding(
                                    get: { selectedIds.contains(cid) },
                                    set: { on in
                                        if on { selectedIds.insert(cid) } else { selectedIds.remove(cid) }
                                    }
                                )) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(cat.str("name"))
                                            .font(.system(size: 13.5, weight: .semibold))
                                        Text("\(cat.double("sizeMb")) MB · \(count) file")
                                            .font(.system(size: 11.5))
                                            .foregroundColor(.secondary)
                                    }
                                }
                                .disabled(count <= 0)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Dọn file tạm")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Đóng") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(cleaning ? "Đang dọn..." : "Dọn đã chọn") {
                        performClean()
                    }
                    .disabled(loading || cleaning || selectedIds.isEmpty)
                }
            }
            .task {
                let res = await store.api.scanTemp()
                loading = false
                if res.statusCode == 200, let j = res.json {
                    totalMb = j.double("totalMb")
                    let cats = j.arr("categories")
                    categories = cats
                    selectedIds = Set(cats.filter { $0.int("fileCount") > 0 }.map { $0.str("id") })
                } else {
                    store.showToast("Lỗi quét file tạm: \(res.error ?? "không rõ")", isError: true)
                    dismiss()
                }
            }
        }
    }

    private func performClean() {
        cleaning = true
        let ids = Array(selectedIds)
        Task {
            let res = await store.api.cleanTemp(ids: ids)
            cleaning = false
            if res.statusCode == 200, let j = res.json {
                store.showToast("Đã dọn \(j.int("deletedFiles")) file, giải phóng \(j.double("freedMb")) MB")
            } else {
                store.showToast("Lỗi dọn: \(res.error ?? "không rõ")", isError: true)
            }
            await store.fetchOverview(force: true)
            dismiss()
        }
    }
}

// MARK: - Mono Log / Ledger / Output Sheet

struct MonoTextSheet: View {
    @EnvironmentObject var store: HubStore
    @Environment(\.dismiss) private var dismiss
    let pal: GraphitePalette
    let content: MonoDialogContent

    var body: some View {
        NavigationStack {
            ScrollView([.vertical, .horizontal]) {
                Text(content.text)
                    .font(.system(size: 11.4, design: .monospaced))
                    .foregroundColor(pal.ink)
                    .textSelection(.enabled)
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(pal.bg)
            .navigationTitle(content.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Đóng") { dismiss() }
                }
                if let pid = content.projectIdForClear {
                    ToolbarItem(placement: .destructiveAction) {
                        Button("Xóa log") {
                            store.clearLogs(projectId: pid)
                        }
                    }
                } else if content.showCopyMarkdown {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Copy MD") {
                            UIPasteboard.general.string = content.text
                            store.showToast("Đã copy báo cáo Markdown!")
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Swipe Gallery Lightbox Sheet (Paged TabView + Double-Tap Zoom + Filmstrip)

struct ImageLightboxSheet: View {
    @EnvironmentObject var store: HubStore
    @Environment(\.dismiss) private var dismiss
    let pal: GraphitePalette
    let session: GalleryPreviewSession

    @State private var items: [GalleryEntry] = []
    @State private var currentIndex: Int = 0
    @State private var isBlurred: Bool = false
    @State private var zoomScale: CGFloat = 1.0
    @State private var confirmDelete: Bool = false

    private var currentEntry: GalleryEntry? {
        guard currentIndex >= 0 && currentIndex < items.count else { return nil }
        return items[currentIndex]
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                HubActionButton(title: "← Đóng", bg: Color(argb: 0xFF202024), fg: Color(argb: 0xFFEDEDEF), border: Color(argb: 0x26FFFFFF), fontSize: 12, padH: 10, padV: 5) {
                    dismiss()
                }
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 6) {
                        StatusPill(text: "\(items.isEmpty ? 0 : currentIndex + 1) / \(items.count)", bg: Color(argb: 0xFF202024), fg: Color(argb: 0xFFEDEDEF), border: Color(argb: 0x26FFFFFF), fontSize: 10.6)
                        Text(currentEntry?.title ?? "Xem ảnh")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(Color(argb: 0xFFEDEDEF))
                            .lineLimit(1)
                    }
                    if let meta = currentEntry?.meta, !meta.isEmpty {
                        Text(meta)
                            .font(.system(size: 10.4, design: .monospaced))
                            .foregroundColor(Color(argb: 0xFFA1A1AA))
                    }
                }
                Spacer(minLength: 4)
                if session.isComfy {
                    let mvLbl = session.comfyFolder == "vault" ? "↩ Output" : "🔒 Bí mật"
                    HubActionButton(title: mvLbl, bg: Color(argb: 0x244CC38A), fg: Color(argb: 0xFF4CC38A), border: Color(argb: 0x554CC38A), fontSize: 11, padH: 8, padV: 5) {
                        Task { await mutateCurrent(isDelete: false) }
                    }
                    HubActionButton(title: "🗑", bg: Color(argb: 0x24E5484D), fg: Color(argb: 0xFFE5484D), border: Color(argb: 0x55E5484D), fontSize: 11, padH: 8, padV: 5) {
                        confirmDelete = true
                    }
                    HubActionButton(title: isBlurred ? "Hiện rõ" : "Làm mờ", bg: Color(argb: 0xFF202024), fg: Color(argb: 0xFFEDEDEF), border: Color(argb: 0x26FFFFFF), fontSize: 11.4, padH: 9, padV: 5) {
                        isBlurred.toggle()
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(Color(argb: 0xFF111113))

            ZStack {
                Color(argb: 0xFF09090B)
                if !items.isEmpty {
                    TabView(selection: $currentIndex) {
                        ForEach(Array(items.enumerated()), id: \.offset) { idx, entry in
                            AuthenticatedMediaImage(
                                api: store.api,
                                path: entry.path,
                                pal: pal,
                                isBlurred: session.isComfy && isBlurred,
                                contentMode: .fit,
                                maxWidth: session.isComfy ? 1440 : 1200
                            )
                            .scaleEffect(idx == currentIndex ? zoomScale : 1.0)
                            .onTapGesture(count: 2) {
                                withAnimation(.easeInOut(duration: 0.2)) {
                                    zoomScale = zoomScale > 1.2 ? 1.0 : 2.2
                                }
                            }
                            .padding(8)
                            .tag(idx)
                        }
                    }
                    .tabViewStyle(.page(indexDisplayMode: .never))
                    .onChange(of: currentIndex) { _ in
                        zoomScale = 1.0
                    }

                    HStack {
                        navButton("‹", enabled: currentIndex > 0) {
                            withAnimation { currentIndex = max(0, currentIndex - 1) }
                        }
                        Spacer()
                        navButton("›", enabled: currentIndex < items.count - 1) {
                            withAnimation { currentIndex = min(items.count - 1, currentIndex + 1) }
                        }
                    }
                    .padding(.horizontal, 10)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            if items.count > 1 {
                Rectangle().fill(Color(argb: 0xFF1F1F24)).frame(height: 1)
                ScrollViewReader { proxy in
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(Array(items.enumerated()), id: \.offset) { idx, entry in
                                Button {
                                    withAnimation { currentIndex = idx }
                                } label: {
                                    AuthenticatedMediaImage(
                                        api: store.api,
                                        path: entry.path,
                                        pal: pal,
                                        isBlurred: session.isComfy && isBlurred,
                                        maxWidth: 360
                                    )
                                    .frame(width: 54, height: 54)
                                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                                            .stroke(idx == currentIndex ? Color(argb: 0xFFEDEDEF) : Color.clear, lineWidth: 2)
                                    )
                                    .opacity(idx == currentIndex ? 1.0 : 0.58)
                                }
                                .buttonStyle(.plain)
                                .id(idx)
                            }
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                    }
                    .onChange(of: currentIndex) { newIdx in
                        withAnimation { proxy.scrollTo(newIdx, anchor: .center) }
                    }
                }
                .background(Color(argb: 0xFF111113))
            }
        }
        .background(Color(argb: 0xFF09090B))
        .alert("Xoá vĩnh viễn ảnh?", isPresented: $confirmDelete) {
            Button("Xoá", role: .destructive) {
                Task { await mutateCurrent(isDelete: true) }
            }
            Button("Hủy", role: .cancel) {}
        } message: {
            Text("Xoá \"\(currentEntry?.title ?? "ảnh")\" khỏi ổ cứng?")
        }
        .onAppear {
            items = session.items
            currentIndex = max(0, min(session.items.count - 1, session.startIndex))
            if session.loadFullComfy {
                Task { await expandFullComfy() }
            }
        }
    }

    private func navButton(_ sym: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(sym)
                .font(.system(size: 28))
                .foregroundColor(Color(argb: 0xFFEDEDEF))
                .frame(width: 42, height: 42)
                .background(RoundedRectangle(cornerRadius: 11).fill(Color(argb: 0xB818181B)))
                .overlay(RoundedRectangle(cornerRadius: 11).stroke(Color(argb: 0x38FFFFFF), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1.0 : 0.25)
    }

    private func mutateCurrent(isDelete: Bool) async {
        guard let cur = currentEntry else { return }
        if isDelete {
            let res = await store.api.deleteComfy(paths: [cur.path])
            guard res.statusCode == 200 else {
                store.showToast(res.error ?? "Lỗi xoá ảnh", isError: true)
                return
            }
            store.showToast("Đã xoá ảnh")
        } else {
            let tgt = session.comfyFolder == "vault" ? "output" : "vault"
            if !store.comfyVaultUnlocked {
                store.pendingMovePathsAfterUnlock = [cur.path]
                store.pendingMoveTargetAfterUnlock = tgt
                dismiss()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    store.showQuickVaultUnlock = true
                }
                return
            }
            let res = await store.api.moveComfy(paths: [cur.path], target: tgt)
            if res.statusCode == 403 {
                store.api.comfyVaultToken = ""
                store.comfyVaultUnlocked = false
                store.pendingMovePathsAfterUnlock = [cur.path]
                store.pendingMoveTargetAfterUnlock = tgt
                dismiss()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    store.showQuickVaultUnlock = true
                }
                return
            }
            guard res.statusCode == 200 else {
                store.showToast(res.error ?? "Lỗi chuyển ảnh", isError: true)
                return
            }
            store.showToast(tgt == "vault" ? "Đã cất vào Kho Bí Mật" : "Đã trả về Output")
        }
        items.removeAll { $0.path == cur.path }
        await store.reloadComfyFolder(session.comfyFolder)
        if items.isEmpty {
            dismiss()
        } else if currentIndex >= items.count {
            currentIndex = items.count - 1
        }
    }

    private func expandFullComfy() async {
        let anchorPath = currentEntry?.path ?? ""
        let res = await store.api.fetchComfyGallery(folder: session.comfyFolder, limit: 300)
        guard res.statusCode == 200, let j = res.json else { return }
        let arr = j.arr("items")
        guard arr.count > items.count else { return }
        let expanded: [GalleryEntry] = arr.compactMap { it in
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
        if expanded.count > items.count {
            items = expanded
            if let found = expanded.firstIndex(where: { $0.path == anchorPath }) {
                currentIndex = found
            }
        }
    }
}

// MARK: - Project Add / Edit / Delete Sheet

struct ProjectEditSheet: View {
    @EnvironmentObject var store: HubStore
    @Environment(\.dismiss) private var dismiss
    let pal: GraphitePalette
    let existing: JSONObj?

    @State private var name = ""
    @State private var group = "Sản xuất Nội dung & Kênh"
    @State private var portText = ""
    @State private var cwd = ""
    @State private var cmd = ""
    @State private var notes = ""
    @State private var confirmDelete = false
    @State private var saving = false

    private var isEdit: Bool { existing != nil && !(existing?.str("id").isEmpty ?? true) }

    var body: some View {
        NavigationStack {
            Form {
                Section("Thông tin dự án") {
                    TextField("Tên hiển thị *", text: $name)
                    TextField("Nhóm quản lý", text: $group)
                    TextField("Cổng (Port)", text: $portText)
                        .keyboardType(.numberPad)
                }
                Section("Khởi chạy") {
                    TextField("Thư mục làm việc (cwd)", text: $cwd)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField("Lệnh khởi chạy (startCommand)", text: $cmd)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField("Ghi chú ngắn", text: $notes)
                }
                if isEdit {
                    Section {
                        Button("Gỡ khỏi Trạm Chỉ Huy", role: .destructive) {
                            confirmDelete = true
                        }
                    }
                }
            }
            .navigationTitle(isEdit ? "Sửa: \(HubStore.shortName(existing?.str("name") ?? ""))" : "Thêm Project mới")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Hủy") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(saving ? "Đang lưu..." : "Lưu") { save() }
                        .disabled(saving)
                }
            }
            .onAppear {
                guard let ex = existing else { return }
                name = ex.str("name")
                group = ex.str("group", "Khác")
                let p = ex.int("port")
                portText = p > 0 ? "\(p)" : ""
                cwd = ex.str("cwd")
                cmd = ex.str("startCommand")
                notes = ex.str("notes")
            }
            .alert("Gỡ khỏi danh sách?", isPresented: $confirmDelete) {
                Button("Xác nhận gỡ", role: .destructive) { deleteProj() }
                Button("Giữ lại", role: .cancel) {}
            } message: {
                Text("Chỉ gỡ khỏi Trạm Chỉ Huy, mã nguồn trên PC không bị xóa.")
            }
        }
    }

    private func save() {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else {
            store.showToast("Tên không được để trống", isError: true)
            return
        }
        var payload: [String: Any] = [
            "name": trimmedName,
            "group": group.trimmingCharacters(in: .whitespacesAndNewlines),
            "cwd": cwd.trimmingCharacters(in: .whitespacesAndNewlines),
            "startCommand": cmd.trimmingCharacters(in: .whitespacesAndNewlines),
            "notes": notes.trimmingCharacters(in: .whitespacesAndNewlines)
        ]
        let portTrim = portText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !portTrim.isEmpty {
            guard let portVal = Int(portTrim), portVal > 0 && portVal <= 65535 else {
                store.showToast("Dữ liệu cổng không hợp lệ", isError: true)
                return
            }
            payload["port"] = portVal
        }
        if let ex = existing, isEdit {
            payload["id"] = ex.str("id")
            payload["type"] = ex.str("type", "webapp")
            payload["pinned"] = ex.bool("pinned")
        }
        saving = true
        Task {
            let res = await store.api.saveProject(payload: payload)
            saving = false
            store.showToast(res.statusCode == 200 ? "Đã lưu project!" : "Lỗi lưu: \(res.error ?? "không rõ")", isError: res.statusCode != 200)
            await store.fetchOverview(force: true)
            dismiss()
        }
    }

    private func deleteProj() {
        guard let pid = existing?.str("id"), !pid.isEmpty else { return }
        Task {
            let res = await store.api.deleteProject(id: pid)
            store.showToast(res.statusCode == 200 ? "Đã gỡ project" : (res.error ?? "Lỗi gỡ"), isError: res.statusCode != 200)
            await store.fetchOverview(force: true)
            dismiss()
        }
    }
}

// MARK: - New Clean Thread Sheet

struct NewThreadSheet: View {
    @EnvironmentObject var store: HubStore
    @Environment(\.dismiss) private var dismiss
    let pal: GraphitePalette
    let prefill: NewThreadPrefill

    @State private var title = ""
    @State private var prompt = ""
    @State private var model = "pro"
    @State private var sending = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Tiêu đề phiên (tùy chọn)") {
                    TextField("Tiêu đề ngắn...", text: $title)
                }
                Section("Nội dung giao việc (0 history cũ)") {
                    TextEditor(text: $prompt)
                        .frame(minHeight: 130)
                }
                Section("Model") {
                    Picker("Model", selection: $model) {
                        Text("Pro (Việc sâu / dựng)").tag("pro")
                        Text("Flash (Nhanh)").tag("flash")
                    }
                    .pickerStyle(.segmented)
                }
            }
            .navigationTitle("Giao luồng sạch mới")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Hủy") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(sending ? "Đang gửi..." : "Giao chạy ngay") { submit() }
                        .disabled(sending || prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .onAppear {
                title = prefill.initTitle
                prompt = prefill.initPrompt
            }
        }
    }

    private func submit() {
        let p = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !p.isEmpty else { return }
        sending = true
        store.sound.playSend()
        Task {
            let res = await store.api.dispatchThread(
                hubProjectId: prefill.hubProjectId,
                model: model,
                title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                prompt: p
            )
            sending = false
            if res.statusCode == 200, let j = res.json, !j.str("conversationId").isEmpty {
                let cid = j.str("conversationId")
                let item = ThreadItem(id: cid, isDraft: false, convId: cid, title: j.str("title", "Luồng mới"), model: model)
                store.ensureBoardInitialized(prefill.hubProjectId)
                store.boards[prefill.hubProjectId, default: []].insert(item, at: 0)
                store.activeKeyByBoard[prefill.hubProjectId] = cid
                store.openDuAnBoard(prefill.hubProjectId)
                dismiss()
            } else {
                store.showToast("Lỗi giao việc: \(res.error ?? "không rõ")", isError: true)
            }
        }
    }
}

// MARK: - Parallel Fan-Out Sheet

struct FanoutSheet: View {
    @EnvironmentObject var store: HubStore
    @Environment(\.dismiss) private var dismiss
    let pal: GraphitePalette
    let hubProjectId: String

    @State private var task1 = ""
    @State private var task2 = ""
    @State private var task3 = ""
    @State private var useFlash = false
    @State private var sending = false

    var body: some View {
        NavigationStack {
            Form {
                Section(footer: Text("Mỗi ô mở thành 1 luồng Agent độc lập (0 history cũ) chạy song song.")) {
                    TextField("Nhánh 1", text: $task1, axis: .vertical).lineLimit(2...4)
                    TextField("Nhánh 2", text: $task2, axis: .vertical).lineLimit(2...4)
                    TextField("Nhánh 3 (tùy chọn)", text: $task3, axis: .vertical).lineLimit(2...4)
                }
                Section {
                    Toggle("Dùng Flash (nhanh hơn, mặc định Pro)", isOn: $useFlash)
                }
            }
            .navigationTitle("Tách việc chạy song song")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Hủy") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(sending ? "Đang mở..." : "Mở song song") { submit() }
                        .disabled(sending)
                }
            }
        }
    }

    private func submit() {
        let model = useFlash ? "flash" : "pro"
        let tasks: [[String: Any]] = [task1, task2, task3]
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .map { ["hubProjectId": hubProjectId, "model": model, "prompt": $0] }

        guard !tasks.isEmpty else {
            store.showToast("Hãy nhập ít nhất 1 đầu việc", isError: true)
            return
        }
        sending = true
        store.sound.playSend()
        Task {
            let res = await store.api.dispatchBatch(tasks: tasks)
            sending = false
            if res.statusCode == 200, let j = res.json {
                let results = j.arr("results")
                store.ensureBoardInitialized(hubProjectId)
                var opened = 0
                for r in results where r.bool("ok") && !r.str("conversationId").isEmpty {
                    let cid = r.str("conversationId")
                    let item = ThreadItem(id: cid, isDraft: false, convId: cid, title: r.str("title", "Luồng mới"), model: model)
                    store.boards[hubProjectId, default: []].insert(item, at: 0)
                    store.activeKeyByBoard[hubProjectId] = cid
                    opened += 1
                }
                store.showToast("Đã mở \(opened) luồng sạch song song!")
                store.splitTwoCols = true
                store.openDuAnBoard(hubProjectId)
                dismiss()
            } else {
                store.showToast("Lỗi tách việc: \(res.error ?? "không rõ")", isError: true)
            }
        }
    }
}

// MARK: - Comfy Change Passcode Sheet

struct ComfyChangePassSheet: View {
    @EnvironmentObject var store: HubStore
    @Environment(\.dismiss) private var dismiss
    let pal: GraphitePalette

    @State private var currentPass = ""
    @State private var newPass = ""
    @State private var confirmPass = ""
    @State private var errMsg = ""
    @State private var saving = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Pass hiện tại") {
                    SecureField("Nhập pass đang dùng...", text: $currentPass)
                }
                Section("Pass mới (tối thiểu 4 ký tự)") {
                    SecureField("Pass mới...", text: $newPass)
                    SecureField("Nhập lại pass mới...", text: $confirmPass)
                }
                if !errMsg.isEmpty {
                    Section {
                        Text(errMsg).foregroundColor(.red)
                    }
                }
            }
            .navigationTitle("Đổi Pass Kho ComfyUI")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Hủy") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(saving ? "Đang lưu..." : "Lưu") {
                        let p1 = newPass.trimmingCharacters(in: .whitespaces)
                        if p1.count < 4 { errMsg = "Pass mới phải tối thiểu 4 ký tự."; return }
                        if p1 != confirmPass.trimmingCharacters(in: .whitespaces) { errMsg = "Hai ô nhập lại không khớp."; return }
                        errMsg = ""
                        saving = true
                        Task {
                            if let e = await store.setupComfyPass(currentPass: currentPass, newPass: p1) {
                                errMsg = e
                            } else {
                                dismiss()
                            }
                            saving = false
                        }
                    }
                    .disabled(saving)
                }
            }
        }
    }
}

// MARK: - History Picker Sheet

struct HistoryPickerSheet: View {
    @EnvironmentObject var store: HubStore
    @Environment(\.dismiss) private var dismiss
    let pal: GraphitePalette
    let hubProjectId: String

    private var list: [JSONObj] {
        (store.overview?.arr("recentConversations") ?? []).filter { $0.str("hubProjectId") == hubProjectId }
    }

    var body: some View {
        NavigationStack {
            Group {
                if list.isEmpty {
                    Text("Chưa có phiên cũ nào trong dự án này.")
                        .foregroundColor(.secondary)
                        .padding()
                } else {
                    List(Array(list.enumerated()), id: \.offset) { _, c in
                        Button {
                            store.openExistingThread(duAnId: hubProjectId, conv: c)
                            dismiss()
                        } label: {
                            HStack {
                                if c.bool("isRunning") {
                                    Circle().fill(pal.green).frame(width: 8, height: 8)
                                }
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(c.str("title"))
                                        .font(.system(size: 13.5, weight: .semibold))
                                        .foregroundColor(.primary)
                                        .lineLimit(2)
                                    Text("\(c.int("stepCount")) bước")
                                        .font(.system(size: 11))
                                        .foregroundColor(.secondary)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Phiên đã có của dự án")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Đóng") { dismiss() }
                }
            }
        }
    }
}

// MARK: - Quick Vault Unlock Sheet

struct QuickVaultUnlockSheet: View {
    @EnvironmentObject var store: HubStore
    @Environment(\.dismiss) private var dismiss
    let pal: GraphitePalette

    @State private var p1 = ""
    @State private var p2 = ""
    @State private var errMsg = ""
    @State private var working = false

    private var hasPass: Bool {
        store.overview?.obj("production")?.obj("comfy")?.bool("hasPasscode") ?? false
    }

    var body: some View {
        NavigationStack {
            Form {
                Section(footer: Text(hasPass ? "Chỉ Kho Bí Mật mới cần Pass — nhập để mở kho hoặc cất ảnh." : "Thiết lập Pass (tối thiểu 4 ký tự) cho Kho Bí Mật ẩn.")) {
                    SecureField(hasPass ? "Pass Bí Mật..." : "Pass Bí Mật mới...", text: $p1)
                    if !hasPass {
                        SecureField("Nhập lại Pass mới...", text: $p2)
                    }
                }
                if !errMsg.isEmpty {
                    Section {
                        Text(errMsg).foregroundColor(.red)
                    }
                }
            }
            .navigationTitle(hasPass ? "Mở khóa Kho Bí Mật" : "Đặt Pass Bí Mật")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Hủy") {
                        store.pendingMovePathsAfterUnlock = nil
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(working ? "Đang mở..." : "Tiếp tục") {
                        submit()
                    }
                    .disabled(working || p1.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }

    private func submit() {
        errMsg = ""
        let v1 = p1.trimmingCharacters(in: .whitespaces)
        guard !v1.isEmpty else { return }
        if !hasPass {
            if v1.count < 4 { errMsg = "Pass phải tối thiểu 4 ký tự."; return }
            if v1 != p2.trimmingCharacters(in: .whitespaces) { errMsg = "Hai ô nhập lại không khớp."; return }
        }
        working = true
        Task {
            let err: String?
            if hasPass {
                err = await store.unlockComfy(v1)
            } else {
                err = await store.setupComfyPass(currentPass: "", newPass: v1)
            }
            working = false
            if let err = err {
                errMsg = err
            } else {
                dismiss()
            }
        }
    }
}

// MARK: - Markdown / Text Artifact Viewer Sheet

struct VideoPlayerSheet: View {
    @EnvironmentObject var store: HubStore
    @Environment(\.dismiss) private var dismiss
    let pal: GraphitePalette
    let target: VideoPreviewTarget
    @State private var player: AVPlayer? = nil

    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()
                if let player = player {
                    VideoPlayer(player: player)
                        .ignoresSafeArea(edges: .bottom)
                } else {
                    Text("Không tạo được luồng phát video.")
                        .foregroundColor(pal.ink2)
                }
            }
            .navigationTitle(target.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Đóng") { dismiss() }
                }
            }
            .onAppear {
                if let url = store.api.authedMediaURL(path: target.path) {
                    let p = AVPlayer(url: url)
                    self.player = p
                    p.play()
                }
            }
            .onDisappear {
                player?.pause()
                player = nil
            }
        }
    }
}

struct MarkdownDocSheet: View {
    @EnvironmentObject var store: HubStore
    @Environment(\.dismiss) private var dismiss
    let pal: GraphitePalette
    let target: MarkdownDocTarget

    @State private var loading = true
    @State private var docTitle = ""
    @State private var docMeta = ""
    @State private var docDir = ""
    @State private var rawContent = ""
    @State private var errorMsg = ""
    @State private var nestedGallery: GalleryPreviewSession? = nil

    var body: some View {
        NavigationStack {
            Group {
                if loading {
                    ProgressView("Đang đọc file từ máy chủ...")
                } else if !errorMsg.isEmpty {
                    Text(errorMsg)
                        .font(.system(size: 13))
                        .foregroundColor(pal.red)
                        .padding(16)
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 10) {
                            if !docMeta.isEmpty {
                                Text(docMeta)
                                    .font(.system(size: 10.6, design: .monospaced))
                                    .foregroundColor(pal.ink3)
                                    .textSelection(.enabled)
                            }
                            MarkdownBlockView(
                                pal: pal,
                                text: rawContent,
                                baseSize: 13.2,
                                api: store.api,
                                baseDir: docDir,
                                showCopyButton: false,
                                onOpenMd: { subPath in
                                    store.markdownDocTarget = MarkdownDocTarget(path: subPath)
                                },
                                onOpenImages: { imgs, idx in
                                    nestedGallery = GalleryPreviewSession(items: imgs, startIndex: idx, loadFullComfy: false, isComfy: false)
                                }
                            )
                        }
                        .padding(14)
                    }
                    .background(pal.surface)
                }
            }
            .navigationTitle(docTitle.isEmpty ? (target.path as NSString).lastPathComponent : docTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Đóng") { dismiss() }
                }
                if !rawContent.isEmpty {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Copy MD") {
                            UIPasteboard.general.string = rawContent
                            store.showToast("Đã copy nội dung!")
                        }
                    }
                }
            }
            .task(id: target.path) {
                loading = true
                errorMsg = ""
                let res = await store.api.fetchAgentFile(path: target.path)
                loading = false
                if res.statusCode == 200, let j = res.json, j.bool("ok") {
                    docTitle = j.str("name", (target.path as NSString).lastPathComponent)
                    let kb = String(format: "%.1f", j.double("sizeKb"))
                    docMeta = "\(j.str("path")) · \(kb) KB"
                    docDir = j.str("dir")
                    rawContent = j.str("content")
                } else {
                    errorMsg = res.error ?? "Không đọc được file."
                }
            }
            .sheet(item: $nestedGallery) { sess in
                ImageLightboxSheet(pal: pal, session: sess)
            }
        }
    }
}

import SwiftUI

struct SystemStageView: View {
    @EnvironmentObject var store: HubStore
    let pal: GraphitePalette

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("Hạn mức & Hệ thống")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(pal.ink)

                if let quotas = store.overview?.obj("quotas") {
                    if let ag = quotas.obj("antigravity") {
                        quotaAntigravityCard(ag)
                    }
                    if let sb = quotas.obj("supabase") {
                        quotaSupabaseCard(sb)
                    }
                    let authList = quotas.arr("auth")
                    if !authList.isEmpty {
                        authReadinessCard(authList)
                    }
                }

                let watchers = store.overview?.arr("watchers") ?? []
                if !watchers.isEmpty {
                    Text("Báo cáo & Dây chuyền đồng bộ (\(watchers.count))")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(pal.ink)
                        .padding(.top, 4)

                    ForEach(Array(watchers.enumerated()), id: \.offset) { _, w in
                        let fresh = w.str("status") == "fresh"
                        VStack(alignment: .leading, spacing: 5) {
                            HStack {
                                Text(w.str("name"))
                                    .font(.system(size: 12.8, weight: .bold))
                                    .foregroundColor(pal.ink)
                                Spacer()
                                StatusPill(
                                    text: fresh ? "Mới" : w.str("status"),
                                    bg: fresh ? pal.greenSoft : pal.amberSoft,
                                    fg: fresh ? pal.green : pal.amber,
                                    fontSize: 10
                                )
                            }
                            Text(w.str("summary"))
                                .font(.system(size: 11.4))
                                .foregroundColor(pal.ink2)
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .graphiteCard(pal, radius: 10, border: pal.border)
                    }
                }

                let autos = store.overview?.arr("automations") ?? []
                if !autos.isEmpty {
                    Text("Lịch Tự Động & Sidecar (\(autos.count))")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(pal.ink)
                        .padding(.top, 4)

                    ForEach(Array(autos.enumerated()), id: \.offset) { _, a in
                        let st = a.str("runtimeStatus", a.str("status", "—"))
                        let running = st == "running"
                        VStack(alignment: .leading, spacing: 5) {
                            HStack {
                                Text(a.str("name", a.str("id")))
                                    .font(.system(size: 12.6, weight: .bold))
                                    .foregroundColor(pal.ink)
                                Spacer()
                                StatusPill(text: st, bg: running ? pal.greenSoft : pal.raised, fg: running ? pal.green : pal.ink3, fontSize: 10)
                            }
                            let sched = a.str("schedule", a.str("cron", a.str("description")))
                            if !sched.isEmpty {
                                Text(sched)
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundColor(pal.ink3)
                            }
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .graphiteCard(pal, radius: 10, border: pal.border)
                    }
                }
                appVersionCard()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
        }
        .task {
            if store.appVersionInfo == nil {
                await store.refreshAppVersion()
            }
        }
        .refreshable {
            await store.fetchOverview(force: true)
            await store.refreshAppVersion()
        }
    }

    private func appVersionCard() -> some View {
        let installedVer = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "3.7.2"
        let installedBuild = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "14"
        let ipaReady = store.appVersionInfo?.bool("iosIpaAvailable") ?? false
        let ipaSizeKb = (store.appVersionInfo?.int("iosIpaSize") ?? 0) / 1024
        return VStack(alignment: .leading, spacing: 6) {
            Text("Phiên bản ứng dụng")
                .font(.system(size: 13.5, weight: .bold))
                .foregroundColor(pal.ink)
            Text("Đang cài: v\(installedVer) (build \(installedBuild))")
                .font(.system(size: 11.6, design: .monospaced))
                .foregroundColor(pal.ink2)
            Text(ipaReady ? "Bản .IPA trên máy chủ: Sẵn sàng (\(ipaSizeKb) KB)" : "Bản .IPA trên máy chủ: Chưa có / chưa kiểm tra")
                .font(.system(size: 11.2))
                .foregroundColor(ipaReady ? pal.green : pal.ink3)
            HubActionButton(
                title: "↻ Kiểm tra bản mới",
                bg: pal.raised,
                fg: pal.ink,
                border: pal.border,
                fontSize: 11.4
            ) {
                Task { await store.refreshAppVersion() }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .graphiteCard(pal, radius: 12, border: pal.border)
    }

    private func quotaAntigravityCard(_ ag: JSONObj) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Quota AI Antigravity · \(ag.str("account"))")
                .font(.system(size: 13.5, weight: .bold))
                .foregroundColor(pal.ink)
            ForEach(Array(ag.arr("buckets").enumerated()), id: \.offset) { _, b in
                let rem = b.int("remainingPercent", 100)
                VStack(alignment: .leading, spacing: 3) {
                    HStack {
                        Text("\(b.str("groupName")) (\(b.str("window")))")
                            .font(.system(size: 11.6, weight: .semibold))
                            .foregroundColor(pal.ink)
                        Spacer()
                        Text("còn \(rem)%")
                            .font(.system(size: 10.6, design: .monospaced))
                            .foregroundColor(pal.ink2)
                    }
                    MeterBarView(pal: pal, pct: Double(100 - rem))
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .graphiteCard(pal, radius: 12, border: pal.border)
    }

    private func quotaSupabaseCard(_ sb: JSONObj) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Supabase Free Plan 5 GB")
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundColor(pal.ink)
                Spacer()
                StatusPill(text: sb.str("alertLevel", "—"), bg: pal.amberSoft, fg: pal.amber, fontSize: 10.6)
            }
            if sb.bool("available") {
                HStack {
                    Text("Dự báo 30 ngày")
                        .font(.system(size: 11.6, weight: .semibold))
                        .foregroundColor(pal.ink)
                    Spacer()
                    Text("\(sb.double("projected30DayGb")) / \(sb.double("freeQuotaGb")) GB (\(sb.double("projectedPct"))%)")
                        .font(.system(size: 10.6, design: .monospaced))
                        .foregroundColor(pal.ink2)
                }
                MeterBarView(pal: pal, pct: sb.double("projectedPct"))
                Text("24h qua: \(sb.double("window24hWireMb")) MB · DB: \(sb.double("dbMb")) MB")
                    .font(.system(size: 11.4, design: .monospaced))
                    .foregroundColor(pal.ink3)
            }
            HubActionButton(
                title: store.refreshingSupabase ? "Đang đo..." : "↻ Đo lại Supabase",
                bg: pal.raised,
                fg: pal.ink,
                border: pal.border,
                fontSize: 11.4,
                disabled: store.refreshingSupabase
            ) {
                store.triggerRefreshSupabase()
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .graphiteCard(pal, radius: 12, border: pal.border)
    }

    private func authReadinessCard(_ items: [JSONObj]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Sức khỏe Token & Kết nối")
                .font(.system(size: 13.5, weight: .bold))
                .foregroundColor(pal.ink)
            ForEach(Array(items.enumerated()), id: \.offset) { _, a in
                let ok = a.bool("ok")
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(a.str("name"))
                            .font(.system(size: 12.2, weight: .semibold))
                            .foregroundColor(pal.ink)
                        Text(a.str("detail"))
                            .font(.system(size: 10.6))
                            .foregroundColor(pal.ink3)
                    }
                    Spacer()
                    StatusPill(
                        text: ok ? "Sẵn sàng" : "Chưa gắn",
                        bg: ok ? pal.greenSoft : pal.raised,
                        fg: ok ? pal.green : pal.ink3,
                        fontSize: 10
                    )
                }
                .padding(.vertical, 3)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .graphiteCard(pal, radius: 12, border: pal.border)
    }
}

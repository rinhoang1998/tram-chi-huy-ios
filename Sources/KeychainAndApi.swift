import Foundation
import Security

enum KeychainHelper {
    private static let service = "vn.projecthub.tramchihuy"
    private static let account = "remote_session_token"

    static func saveToken(_ token: String) {
        if token.isEmpty {
            clearToken()
            return
        }
        let data = Data(token.utf8)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
        var attrs = query
        attrs[kSecValueData as String] = data
        attrs[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        SecItemAdd(attrs as CFDictionary, nil)
    }

    static func readToken() -> String {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: kCFBooleanTrue as Any,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess, let data = result as? Data else { return "" }
        return String(data: data, encoding: .utf8) ?? ""
    }

    static func clearToken() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
    }
}

struct HubApiResponse {
    let statusCode: Int
    let json: JSONObj?
    let error: String?
}

struct DiscoveryResult {
    let url: String
    let remoteEnabled: Bool
    let authenticated: Bool
}

final class HubApiClient {
    static let urlTsHttps = "https://company-pc.tail409fdf.ts.net"
    static let urlTsDns = "http://company-pc.tail409fdf.ts.net:8090"
    static let urlTsIp = "http://100.118.178.62:8090"
    static let urlLan = "http://192.168.1.18:8090"

    private static let kUrl = "server_url"
    private static let kTheme = "theme_mode"
    private static let kSound = "sound_enabled"
    private static let kComfyBlur = "comfy_blur"
    private static let kComfyGridSize = "comfy_grid_size"
    private static let kDynamicLan = "dynamic_lan_url"

    private let defaults = UserDefaults.standard
    private let session: URLSession
    // In-memory only so closing the app auto-locks ComfyUI Vault
    var comfyVaultToken: String = ""

    init() {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 15
        cfg.timeoutIntervalForResource = 70
        cfg.requestCachePolicy = .reloadIgnoringLocalCacheData
        self.session = URLSession(configuration: cfg)
    }

    var serverUrl: String {
        get {
            let s = (defaults.string(forKey: Self.kUrl) ?? Self.urlTsHttps).trimmingCharacters(in: .whitespacesAndNewlines)
            return s.isEmpty ? Self.urlTsHttps : s
        }
        set {
            var clean = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
            if clean.isEmpty { return }
            if !clean.hasPrefix("http://") && !clean.hasPrefix("https://") {
                clean = "http://" + clean
            }
            while clean.hasSuffix("/") {
                clean.removeLast()
            }
            defaults.set(clean, forKey: Self.kUrl)
        }
    }

    var token: String {
        get { KeychainHelper.readToken() }
        set { KeychainHelper.saveToken(newValue) }
    }

    var themeMode: String {
        get { defaults.string(forKey: Self.kTheme) ?? "auto" }
        set { defaults.set(newValue, forKey: Self.kTheme) }
    }

    var isSoundEnabled: Bool {
        get {
            if defaults.object(forKey: Self.kSound) == nil { return true }
            return defaults.bool(forKey: Self.kSound)
        }
        set { defaults.set(newValue, forKey: Self.kSound) }
    }

    var isComfyBlurEnabled: Bool {
        get {
            if defaults.object(forKey: Self.kComfyBlur) == nil { return true }
            return defaults.bool(forKey: Self.kComfyBlur)
        }
        set { defaults.set(newValue, forKey: Self.kComfyBlur) }
    }

    var comfyGridSize: String {
        get {
            let v = defaults.string(forKey: Self.kComfyGridSize) ?? "m"
            return ["s", "m", "l", "xl"].contains(v) ? v : "m"
        }
        set {
            let clean = ["s", "m", "l", "xl"].contains(newValue) ? newValue : "m"
            defaults.set(clean, forKey: Self.kComfyGridSize)
        }
    }

    var dynamicLanUrl: String {
        get { defaults.string(forKey: Self.kDynamicLan) ?? Self.urlLan }
        set { defaults.set(newValue, forKey: Self.kDynamicLan) }
    }

    func updateNetworkHints(_ hints: JSONObj?) {
        guard let hints = hints else { return }
        let lanUrls = hints.strArr("lanUrls")
        if let first = lanUrls.first?.trimmingCharacters(in: .whitespacesAndNewlines), first.hasPrefix("http") {
            dynamicLanUrl = first
        }
    }

    func autoDiscover() async -> DiscoveryResult? {
        var candidates: [String] = []
        func addUnique(_ u: String) {
            let trimmed = u.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty && !candidates.contains(trimmed) {
                candidates.append(trimmed)
            }
        }
        addUnique(serverUrl)
        addUnique(Self.urlTsHttps)
        addUnique(Self.urlTsDns)
        addUnique(Self.urlTsIp)
        addUnique(dynamicLanUrl)
        addUnique(Self.urlLan)

        let tok = token
        let winner = await withTaskGroup(of: DiscoveryResult?.self) { group -> DiscoveryResult? in
            for candidate in candidates {
                group.addTask {
                    return await self.pingCandidate(candidate, token: tok)
                }
            }
            for await res in group {
                if let found = res {
                    group.cancelAll()
                    return found
                }
            }
            return nil
        }

        if let found = winner {
            serverUrl = found.url
        }
        return winner
    }

    private func pingCandidate(_ baseUrl: String, token: String) async -> DiscoveryResult? {
        guard let url = URL(string: baseUrl + "/api/remote-auth/ping") else { return nil }
        var req = URLRequest(url: url, timeoutInterval: 2.8)
        req.httpMethod = "GET"
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        if !token.isEmpty {
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        do {
            let (data, resp) = try await session.data(for: req)
            guard let http = resp as? HTTPURLResponse, http.statusCode == 200,
                  let json = JSONObj.parse(data: data),
                  json.bool("ok"),
                  json.str("app") == "project-hub" else {
                return nil
            }
            return DiscoveryResult(
                url: baseUrl,
                remoteEnabled: json.bool("remoteEnabled"),
                authenticated: json.bool("authenticated")
            )
        } catch {
            return nil
        }
    }

    func login(pin: String) async -> HubApiResponse {
        await request("POST", "/api/remote-auth/login", body: ["pin": pin])
    }

    func logout() async -> HubApiResponse {
        await request("POST", "/api/remote-auth/logout", body: [:])
    }

    func fetchOverview(force: Bool) async -> HubApiResponse {
        await request("GET", force ? "/api/overview?force=1" : "/api/overview")
    }

    func projectAction(id: String, action: String) async -> HubApiResponse {
        await request("POST", "/api/projects/\(action)", body: ["id": id])
    }

    func saveProject(payload: [String: Any]) async -> HubApiResponse {
        await request("POST", "/api/projects/save", body: payload)
    }

    func deleteProject(id: String) async -> HubApiResponse {
        await request("POST", "/api/projects/delete", body: ["id": id])
    }

    func runMacro(projectId: String, actionId: String) async -> HubApiResponse {
        await request("POST", "/api/projects/run-action", body: [
            "projectId": projectId,
            "actionId": actionId
        ])
    }

    func fetchLogs(projectId: String) async -> HubApiResponse {
        let encoded = projectId.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? projectId
        return await request("GET", "/api/projects/logs?id=\(encoded)")
    }

    func clearLogs(projectId: String) async -> HubApiResponse {
        await request("POST", "/api/projects/clear-log", body: ["id": projectId])
    }

    func scanTemp() async -> HubApiResponse {
        await request("GET", "/api/system/temp-scan")
    }

    func cleanTemp(ids: [String]) async -> HubApiResponse {
        await request("POST", "/api/system/temp-clean", body: ["categoryIds": ids])
    }

    func fetchThread(convId: String) async -> HubApiResponse {
        let encoded = convId.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? convId
        return await request("GET", "/api/agent/thread?id=\(encoded)")
    }

    func fetchAgentFile(path: String) async -> HubApiResponse {
        var comps = URLComponents()
        comps.queryItems = [URLQueryItem(name: "path", value: path)]
        let q = comps.percentEncodedQuery ?? ""
        return await request("GET", "/api/agent/file?\(q)")
    }

    func dispatchThread(hubProjectId: String, model: String, title: String, prompt: String) async -> HubApiResponse {
        await request("POST", "/api/agent/dispatch", body: [
            "hubProjectId": hubProjectId,
            "model": model,
            "title": title,
            "prompt": prompt
        ])
    }

    func sendMessage(convId: String, model: String, message: String) async -> HubApiResponse {
        await request("POST", "/api/agent/send-message", body: [
            "conversationId": convId,
            "model": model,
            "message": message
        ])
    }

    func dispatchBatch(tasks: [[String: Any]]) async -> HubApiResponse {
        await request("POST", "/api/agent/dispatch-batch", body: ["tasks": tasks])
    }

    func saveBoard(hubProjectId: String, openConvIds: [String], cols: Int) async -> HubApiResponse {
        await request("POST", "/api/agent/save-board", body: [
            "activeHubProjectId": hubProjectId,
            "hubProjectId": hubProjectId,
            "cols": cols,
            "openConvIds": openConvIds
        ])
    }

    func fetchAppVersion() async -> HubApiResponse {
        await request("GET", "/api/app-version")
    }

    func scanRadar() async -> HubApiResponse {
        await request("POST", "/api/integrations/scan-shorts-radar", body: [:])
    }

    func refreshSupabase() async -> HubApiResponse {
        await request("POST", "/api/integrations/refresh-supabase", body: [:])
    }

    func recordLedger() async -> HubApiResponse {
        await request("POST", "/api/integrations/record-ledger", body: [:])
    }

    func fetchComfyGallery(folder: String = "output", limit: Int = 300) async -> HubApiResponse {
        let f = folder == "vault" ? "vault" : "output"
        if comfyVaultToken.isEmpty {
            return await request("GET", "/api/production/comfy-gallery?folder=\(f)&limit=\(max(1, limit))")
        }
        let vt = comfyVaultToken.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        return await request("GET", "/api/production/comfy-gallery?folder=\(f)&limit=\(max(1, limit))&vt=\(vt)")
    }

    func setupComfyPass(currentPass: String, newPass: String) async -> HubApiResponse {
        await request("POST", "/api/comfy/setup-pass", body: ["currentPass": currentPass, "newPass": newPass])
    }

    func unlockComfy(pass: String) async -> HubApiResponse {
        await request("POST", "/api/comfy/unlock", body: ["pass": pass])
    }

    func moveComfy(paths: [String], target: String) async -> HubApiResponse {
        await request("POST", "/api/comfy/move", body: ["paths": paths, "target": target, "vaultToken": comfyVaultToken])
    }

    func deleteComfy(paths: [String]) async -> HubApiResponse {
        await request("POST", "/api/comfy/delete", body: ["paths": paths, "vaultToken": comfyVaultToken])
    }

    func authedMediaURL(path: String) -> URL? {
        var comps = URLComponents(string: serverUrl + "/api/media")
        var qItems = [URLQueryItem(name: "path", value: path)]
        if !token.isEmpty {
            qItems.append(URLQueryItem(name: "ht", value: token))
        }
        if !comfyVaultToken.isEmpty {
            qItems.append(URLQueryItem(name: "vt", value: comfyVaultToken))
        }
        comps?.queryItems = qItems
        return comps?.url
    }

    func fetchMediaData(path: String, maxWidth: Int = 0) async -> Data? {
        var comps = URLComponents(string: serverUrl + "/api/media")
        var qItems = [URLQueryItem(name: "path", value: path)]
        if maxWidth > 0 {
            qItems.append(URLQueryItem(name: "w", value: "\(maxWidth)"))
        }
        if !comfyVaultToken.isEmpty {
            qItems.append(URLQueryItem(name: "vt", value: comfyVaultToken))
        }
        comps?.queryItems = qItems
        guard let url = comps?.url else { return nil }
        var req = URLRequest(url: url, timeoutInterval: 15)
        let tok = token
        if !tok.isEmpty {
            req.setValue("Bearer \(tok)", forHTTPHeaderField: "Authorization")
        }
        if !comfyVaultToken.isEmpty {
            req.setValue(comfyVaultToken, forHTTPHeaderField: "X-Comfy-Vault")
        }
        do {
            let (data, resp) = try await session.data(for: req)
            guard let http = resp as? HTTPURLResponse, http.statusCode == 200 else { return nil }
            return data
        } catch {
            return nil
        }
    }

    func proxyUrl(for projectId: String) -> URL? {
        let encoded = projectId.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? projectId
        return URL(string: "\(serverUrl)/proxy/\(encoded)/")
    }

    func request(_ method: String, _ path: String, body: [String: Any]? = nil) async -> HubApiResponse {
        guard let url = URL(string: serverUrl + path) else {
            return HubApiResponse(statusCode: 0, json: nil, error: "URL máy chủ không hợp lệ")
        }
        let isLong = path.contains("scan-shorts-radar") || path.contains("run-action")
        var req = URLRequest(url: url, timeoutInterval: isLong ? 65 : 15)
        req.httpMethod = method
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        let tok = token
        if !tok.isEmpty {
            req.setValue("Bearer \(tok)", forHTTPHeaderField: "Authorization")
        }
        if !comfyVaultToken.isEmpty {
            req.setValue(comfyVaultToken, forHTTPHeaderField: "X-Comfy-Vault")
        }
        if method == "POST" {
            req.setValue("application/json; charset=utf-8", forHTTPHeaderField: "Content-Type")
            let payload = body ?? [:]
            req.httpBody = try? JSONSerialization.data(withJSONObject: payload, options: [])
        }
        do {
            let (data, resp) = try await session.data(for: req)
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            let json = JSONObj.parse(data: data)
            var err: String? = nil
            if code >= 400 {
                if let j = json {
                    let msg = j.str("error")
                    err = msg.isEmpty ? "HTTP \(code)" : msg
                } else {
                    err = String(data: data, encoding: .utf8) ?? "HTTP \(code)"
                }
            }
            return HubApiResponse(statusCode: code, json: json, error: err)
        } catch {
            return HubApiResponse(statusCode: 0, json: nil, error: error.localizedDescription)
        }
    }
}

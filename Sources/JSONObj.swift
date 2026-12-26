import Foundation

/// Tolerant dynamic JSON wrapper mirroring Android's JSONObject behavior.
struct JSONObj {
    let raw: [String: Any]

    init(_ raw: [String: Any] = [:]) {
        self.raw = raw
    }

    static func parse(data: Data) -> JSONObj? {
        guard !data.isEmpty,
              let obj = try? JSONSerialization.jsonObject(with: data, options: []),
              let dict = obj as? [String: Any] else {
            return nil
        }
        return JSONObj(dict)
    }

    func str(_ key: String, _ fallback: String = "") -> String {
        guard let val = raw[key], !(val is NSNull) else { return fallback }
        if let s = val as? String { return s }
        if let n = val as? NSNumber {
            if CFGetTypeID(n) == CFBooleanGetTypeID() {
                return n.boolValue ? "true" : "false"
            }
            return n.stringValue
        }
        return String(describing: val)
    }

    func int(_ key: String, _ fallback: Int = 0) -> Int {
        guard let val = raw[key], !(val is NSNull) else { return fallback }
        if let n = val as? NSNumber { return n.intValue }
        if let s = val as? String, let parsed = Int(s.trimmingCharacters(in: .whitespaces)) {
            return parsed
        }
        if let d = val as? Double { return Int(d) }
        return fallback
    }

    func double(_ key: String, _ fallback: Double = 0.0) -> Double {
        guard let val = raw[key], !(val is NSNull) else { return fallback }
        if let n = val as? NSNumber { return n.doubleValue }
        if let s = val as? String, let parsed = Double(s.trimmingCharacters(in: .whitespaces)) {
            return parsed
        }
        return fallback
    }

    func bool(_ key: String, _ fallback: Bool = false) -> Bool {
        guard let val = raw[key], !(val is NSNull) else { return fallback }
        if let b = val as? Bool { return b }
        if let n = val as? NSNumber { return n.boolValue }
        if let s = val as? String {
            let low = s.lowercased()
            if low == "true" || low == "1" { return true }
            if low == "false" || low == "0" { return false }
        }
        return fallback
    }

    func obj(_ key: String) -> JSONObj? {
        guard let dict = raw[key] as? [String: Any] else { return nil }
        return JSONObj(dict)
    }

    func arr(_ key: String) -> [JSONObj] {
        guard let list = raw[key] as? [Any] else { return [] }
        return list.compactMap { item in
            if let d = item as? [String: Any] { return JSONObj(d) }
            return nil
        }
    }

    func strArr(_ key: String) -> [String] {
        guard let list = raw[key] as? [Any] else { return [] }
        return list.compactMap { item in
            if let s = item as? String { return s }
            if item is NSNull { return nil }
            return String(describing: item)
        }
    }

    var rawJSONString: String {
        guard JSONSerialization.isValidJSONObject(raw),
              let data = try? JSONSerialization.data(withJSONObject: raw, options: [.sortedKeys]),
              let s = String(data: data, encoding: .utf8) else {
            return ""
        }
        return s
    }
}

import SwiftUI
import UIKit

private enum MarkdownBlock: Identifiable {
    case code(id: Int, lang: String, content: String)
    case table(id: Int, headers: [String], rows: [[String]])
    case carousel(id: Int, entries: [GalleryEntry])
    case image(id: Int, entry: GalleryEntry)
    case heading(id: Int, level: Int, text: String)
    case blockquote(id: Int, text: String)
    case divider(id: Int)
    case bullet(id: Int, text: String)
    case ordered(id: Int, text: String)
    case paragraph(id: Int, text: String)

    var id: Int {
        switch self {
        case .code(let id, _, _): return id
        case .table(let id, _, _): return id
        case .carousel(let id, _): return id
        case .image(let id, _): return id
        case .heading(let id, _, _): return id
        case .blockquote(let id, _): return id
        case .divider(let id): return id
        case .bullet(let id, _): return id
        case .ordered(let id, _): return id
        case .paragraph(let id, _): return id
        }
    }
}

struct MarkdownBlockView: View {
    let pal: GraphitePalette
    let text: String
    var baseSize: CGFloat = 13.4
    var api: HubApiClient? = nil
    var baseDir: String = ""
    var showCopyButton: Bool = false
    var onOpenMd: ((String) -> Void)? = nil
    var onOpenImages: (([GalleryEntry], Int) -> Void)? = nil
    var onOpenVideo: ((String, String) -> Void)? = nil

    @State private var copiedAll = false

    private var parsed: (blocks: [MarkdownBlock], allImages: [GalleryEntry]) {
        Self.parseBlocks(text, baseDir: baseDir)
    }

    var body: some View {
        let content = parsed
        VStack(alignment: .leading, spacing: 6) {
            ForEach(content.blocks) { block in
                blockView(block, allImages: content.allImages)
            }
            if showCopyButton && !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Button {
                    UIPasteboard.general.string = text
                    copiedAll = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
                        copiedAll = false
                    }
                } label: {
                    Text(copiedAll ? "Đã copy" : "Copy")
                        .font(.system(size: 10.6, weight: .semibold))
                        .foregroundColor(copiedAll ? pal.green : pal.ink3)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 3)
                        .background(RoundedRectangle(cornerRadius: 6).fill(Color.clear))
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(pal.border, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .padding(.top, 2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func blockView(_ block: MarkdownBlock, allImages: [GalleryEntry]) -> some View {
        switch block {
        case .code(_, let lang, let code):
            CodeBlockCard(pal: pal, lang: lang, code: code)
        case .table(_, let headers, let rows):
            TableBlockCard(pal: pal, headers: headers, rows: rows, fontSize: baseSize - 1.2)
        case .carousel(_, let entries):
            if let api = api, !entries.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(Array(entries.enumerated()), id: \.offset) { idx, entry in
                            Button {
                                onOpenImages?(entries, idx)
                            } label: {
                                VStack(alignment: .leading, spacing: 0) {
                                    AuthenticatedMediaImage(api: api, path: entry.path, pal: pal, isBlurred: false, contentMode: .fill, maxWidth: 480)
                                        .frame(width: 196, height: 148)
                                    Text(entry.title)
                                        .font(.system(size: 10.5, weight: .medium))
                                        .foregroundColor(pal.ink2)
                                        .lineLimit(1)
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 5)
                                        .frame(width: 196, alignment: .leading)
                                }
                                .graphiteCard(pal, radius: 8, border: pal.borderStrong)
                                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.vertical, 2)
            }
        case .image(_, let entry):
            if let api = api {
                let startIdx = allImages.firstIndex(where: { $0.path == entry.path }) ?? 0
                Button {
                    onOpenImages?(allImages.isEmpty ? [entry] : allImages, startIdx)
                } label: {
                    VStack(alignment: .leading, spacing: 0) {
                        AuthenticatedMediaImage(api: api, path: entry.path, pal: pal, isBlurred: false, contentMode: .fit, maxWidth: 720)
                            .frame(maxWidth: 320, maxHeight: 240)
                        if !entry.title.isEmpty {
                            Text(entry.title)
                                .font(.system(size: 10.6))
                                .foregroundColor(pal.ink3)
                                .lineLimit(1)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 5)
                        }
                    }
                    .graphiteCard(pal, radius: 8, border: pal.borderStrong)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)
                .padding(.vertical, 2)
            } else {
                inlineText("[\(entry.title)]", size: baseSize - 0.6, color: pal.ink3, bold: false)
            }
        case .heading(_, let level, let content):
            let extra: CGFloat = level == 1 ? 2.6 : (level == 2 ? 2.0 : 1.0)
            inlineText(content, size: baseSize + extra, color: pal.ink, bold: true)
                .padding(.top, 6)
        case .blockquote(_, let content):
            inlineText(content, size: baseSize - 0.8, color: pal.ink2, bold: false)
                .padding(.horizontal, 11)
                .padding(.vertical, 7)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(pal.raised)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .stroke(pal.borderStrong, lineWidth: 1)
                )
        case .divider:
            Rectangle()
                .fill(pal.borderStrong)
                .frame(height: 1)
                .padding(.vertical, 4)
        case .bullet(_, let content):
            HStack(alignment: .top, spacing: 7) {
                Text("•")
                    .font(.system(size: baseSize, weight: .bold))
                    .foregroundColor(pal.ink2)
                inlineText(content, size: baseSize, color: pal.ink, bold: false)
            }
            .padding(.leading, 4)
        case .ordered(_, let content):
            inlineText(content, size: baseSize, color: pal.ink, bold: false)
                .padding(.leading, 4)
        case .paragraph(_, let content):
            inlineText(content, size: baseSize, color: pal.ink, bold: false)
        }
    }

    @ViewBuilder
    private func inlineText(_ raw: String, size: CGFloat, color: Color, bold: Bool) -> some View {
        let opts = AttributedString.MarkdownParsingOptions(
            interpretedSyntax: .inlineOnlyPreservingWhitespace
        )
        if let attr = try? AttributedString(markdown: raw, options: opts) {
            Text(attr)
                .font(.system(size: size, weight: bold ? .bold : .regular))
                .foregroundColor(color)
                .tint(pal.green)
                .textSelection(.enabled)
                .environment(\.openURL, OpenURLAction { url in
                    return handleLink(url)
                })
        } else {
            Text(raw)
                .font(.system(size: size, weight: bold ? .bold : .regular))
                .foregroundColor(color)
                .textSelection(.enabled)
        }
    }

    private func handleLink(_ url: URL) -> OpenURLAction.Result {
        let scheme = url.scheme?.lowercased() ?? ""
        if scheme == "http" || scheme == "https" {
            return .systemAction
        }
        let resolved = Self.resolveLocalRef(url.absoluteString, baseDir: baseDir)
        guard !resolved.isEmpty else { return .handled }
        let ext = (resolved as NSString).pathExtension.lowercased()
        if ["mp4", "webm", "mov", "m4v"].contains(ext), let onOpenVideo = onOpenVideo {
            let name = (resolved as NSString).lastPathComponent
            onOpenVideo(resolved, name)
            return .handled
        }
        if ["md", "markdown", "txt"].contains(ext), let onOpenMd = onOpenMd {
            onOpenMd(resolved)
            return .handled
        }
        if ["png", "jpg", "jpeg", "webp", "gif", "bmp"].contains(ext), let onOpenImages = onOpenImages {
            let name = (resolved as NSString).lastPathComponent
            onOpenImages([GalleryEntry(path: resolved, title: name, meta: "")], 0)
            return .handled
        }
        return .discarded
    }

    static func resolveLocalRef(_ rawRef: String, baseDir: String) -> String {
        var clean = rawRef.trimmingCharacters(in: .whitespacesAndNewlines)
        if let hashIdx = clean.firstIndex(of: "#") {
            clean = String(clean[..<hashIdx])
        }
        if clean.isEmpty { return "" }
        if clean.lowercased().hasPrefix("file://") {
            clean = String(clean.dropFirst(7))
            while clean.hasPrefix("/") {
                clean.removeFirst()
            }
            if let decoded = clean.removingPercentEncoding {
                clean = decoded
            }
            // Convert Windows drive paths like C:/foo/bar -> C:\foo\bar
            if clean.count >= 2, clean[clean.index(clean.startIndex, offsetBy: 1)] == ":" {
                clean = clean.replacingOccurrences(of: "/", with: "\\")
            } else if !clean.hasPrefix("/") {
                clean = "/" + clean
            }
            return clean
        }
        if let decoded = clean.removingPercentEncoding {
            clean = decoded
        }
        // Already absolute Windows path (C:\ or C:/)
        if clean.count >= 2, clean[clean.index(clean.startIndex, offsetBy: 1)] == ":" {
            return clean.replacingOccurrences(of: "/", with: "\\")
        }
        if clean.hasPrefix("\\\\") {
            return clean
        }
        if !baseDir.isEmpty {
            let sep = baseDir.contains("\\") ? "\\" : "/"
            var trimmedBase = baseDir
            while trimmedBase.hasSuffix("\\") || trimmedBase.hasSuffix("/") {
                trimmedBase.removeLast()
            }
            let rel = clean.hasPrefix("/") || clean.hasPrefix("\\") ? String(clean.dropFirst()) : clean
            let joined = trimmedBase + sep + rel
            return baseDir.contains("\\") ? joined.replacingOccurrences(of: "/", with: "\\") : joined
        }
        return clean
    }

    private static func parseImageLine(_ trimmed: String, baseDir: String) -> GalleryEntry? {
        guard trimmed.hasPrefix("!["), trimmed.hasSuffix(")"),
              let midRange = trimmed.range(of: "](") else {
            return nil
        }
        let altStart = trimmed.index(trimmed.startIndex, offsetBy: 2)
        let alt = String(trimmed[altStart..<midRange.lowerBound])
        let pathStart = midRange.upperBound
        let pathEnd = trimmed.index(before: trimmed.endIndex)
        guard pathStart < pathEnd else { return nil }
        let rawPath = String(trimmed[pathStart..<pathEnd]).trimmingCharacters(in: .whitespaces)
        if rawPath.isEmpty || rawPath.lowercased().hasPrefix("http://") || rawPath.lowercased().hasPrefix("https://") {
            return nil
        }
        let resolved = resolveLocalRef(rawPath, baseDir: baseDir)
        guard !resolved.isEmpty else { return nil }
        let title = alt.isEmpty ? (resolved as NSString).lastPathComponent : alt
        return GalleryEntry(path: resolved, title: title, meta: "")
    }

    private static func parseBlocks(_ raw: String, baseDir: String) -> (blocks: [MarkdownBlock], allImages: [GalleryEntry]) {
        var result: [MarkdownBlock] = []
        var allImages: [GalleryEntry] = []
        var nextId = 0
        let lines = raw.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
        var i = 0

        while i < lines.count {
            let line = lines[i]
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            if trimmed.lowercased().hasPrefix("````carousel") {
                var entries: [GalleryEntry] = []
                i += 1
                while i < lines.count && !lines[i].trimmingCharacters(in: .whitespaces).hasPrefix("````") {
                    let cl = lines[i].trimmingCharacters(in: .whitespaces)
                    if let img = parseImageLine(cl, baseDir: baseDir) {
                        entries.append(img)
                        allImages.append(img)
                    }
                    i += 1
                }
                if !entries.isEmpty {
                    result.append(.carousel(id: nextId, entries: entries))
                    nextId += 1
                }
                i += 1
                continue
            }

            if trimmed.hasPrefix("```") {
                let lang = String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespaces)
                var codeLines: [String] = []
                i += 1
                while i < lines.count && !lines[i].trimmingCharacters(in: .whitespaces).hasPrefix("```") {
                    codeLines.append(lines[i])
                    i += 1
                }
                result.append(.code(id: nextId, lang: lang.isEmpty ? "code" : lang, content: codeLines.joined(separator: "\n")))
                nextId += 1
                i += 1
                continue
            }

            if trimmed.isEmpty {
                i += 1
                continue
            }

            if let img = parseImageLine(trimmed, baseDir: baseDir) {
                allImages.append(img)
                result.append(.image(id: nextId, entry: img))
                nextId += 1
                i += 1
                continue
            }

            if trimmed.contains("|"), i + 1 < lines.count, isTableSeparator(lines[i + 1]) {
                let headers = parseTableCells(trimmed)
                var rows: [[String]] = []
                i += 2
                while i < lines.count {
                    let rl = lines[i].trimmingCharacters(in: .whitespaces)
                    if rl.isEmpty || !rl.contains("|") { break }
                    rows.append(parseTableCells(rl))
                    i += 1
                }
                result.append(.table(id: nextId, headers: headers, rows: rows))
                nextId += 1
                continue
            }

            if isHorizontalRule(trimmed) {
                result.append(.divider(id: nextId))
                nextId += 1
                i += 1
                continue
            }

            if trimmed.hasPrefix(">") {
                var qLines: [String] = []
                while i < lines.count && lines[i].trimmingCharacters(in: .whitespaces).hasPrefix(">") {
                    var q = lines[i].trimmingCharacters(in: .whitespaces)
                    q.removeFirst()
                    qLines.append(q.trimmingCharacters(in: .whitespaces))
                    i += 1
                }
                result.append(.blockquote(id: nextId, text: qLines.joined(separator: "\n")))
                nextId += 1
                continue
            }

            if let heading = parseHeading(trimmed) {
                result.append(.heading(id: nextId, level: heading.0, text: heading.1))
                nextId += 1
                i += 1
                continue
            }

            if trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ") {
                result.append(.bullet(id: nextId, text: String(trimmed.dropFirst(2))))
                nextId += 1
                i += 1
                continue
            }

            if trimmed.range(of: #"^\d+\.\s+"#, options: .regularExpression) != nil {
                result.append(.ordered(id: nextId, text: trimmed))
                nextId += 1
                i += 1
                continue
            }

            result.append(.paragraph(id: nextId, text: trimmed))
            nextId += 1
            i += 1
        }
        return (result, allImages)
    }

    private static func isTableSeparator(_ line: String) -> Bool {
        let t = line.trimmingCharacters(in: .whitespaces)
        guard t.contains("-") && t.contains("|") else { return false }
        return t.range(of: #"^\|?[\s:\-|]+\|?$"#, options: .regularExpression) != nil
    }

    private static func parseTableCells(_ line: String) -> [String] {
        var s = line.trimmingCharacters(in: .whitespaces)
        if s.hasPrefix("|") { s.removeFirst() }
        if s.hasSuffix("|") { s.removeLast() }
        return s.components(separatedBy: "|").map { $0.trimmingCharacters(in: .whitespaces) }
    }

    private static func isHorizontalRule(_ t: String) -> Bool {
        t.range(of: #"^(---+|\*\*\*+|___+)$"#, options: .regularExpression) != nil
    }

    private static func parseHeading(_ t: String) -> (Int, String)? {
        for level in [4, 3, 2, 1] {
            let prefix = String(repeating: "#", count: level) + " "
            if t.hasPrefix(prefix) {
                return (level, String(t.dropFirst(prefix.count)).trimmingCharacters(in: .whitespaces))
            }
        }
        return nil
    }
}

private struct CodeBlockCard: View {
    let pal: GraphitePalette
    let lang: String
    let code: String
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(lang)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundColor(pal.ink3)
                Spacer()
                Button {
                    UIPasteboard.general.string = code
                    copied = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
                        copied = false
                    }
                } label: {
                    Text(copied ? "Đã copy" : "Copy")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(copied ? pal.green : pal.ink2)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)

            Rectangle()
                .fill(pal.border)
                .frame(height: 1)

            ScrollView(.horizontal, showsIndicators: true) {
                Text(code)
                    .font(.system(size: 11.8, design: .monospaced))
                    .foregroundColor(pal.ink)
                    .textSelection(.enabled)
                    .padding(10)
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(pal.raised)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(pal.borderStrong, lineWidth: 1)
        )
    }
}

private struct TableBlockCard: View {
    let pal: GraphitePalette
    let headers: [String]
    let rows: [[String]]
    let fontSize: CGFloat

    var body: some View {
        ScrollView(.horizontal, showsIndicators: true) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 0) {
                    ForEach(0..<headers.count, id: \.self) { c in
                        Text(headers[c])
                            .font(.system(size: fontSize, weight: .bold))
                            .foregroundColor(pal.ink)
                            .frame(minWidth: 96, maxWidth: 220, alignment: .leading)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                    }
                }
                .background(pal.raised)

                ForEach(0..<rows.count, id: \.self) { r in
                    Rectangle()
                        .fill(pal.border)
                        .frame(height: 1)
                    HStack(spacing: 0) {
                        ForEach(0..<headers.count, id: \.self) { c in
                            let val = c < rows[r].count ? rows[r][c] : ""
                            Text(val)
                                .font(.system(size: fontSize))
                                .foregroundColor(pal.ink)
                                .textSelection(.enabled)
                                .frame(minWidth: 96, maxWidth: 220, alignment: .leading)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                        }
                    }
                    .background(r % 2 == 1 ? (pal.dark ? Color(argb: 0x0AFFFFFF) : Color(argb: 0x08000000)) : Color.clear)
                }
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(pal.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(pal.borderStrong, lineWidth: 1)
        )
    }
}

import SwiftUI
import UIKit

extension Color {
    init(argb: UInt32) {
        let a = Double((argb >> 24) & 0xFF) / 255.0
        let r = Double((argb >> 16) & 0xFF) / 255.0
        let g = Double((argb >> 8) & 0xFF) / 255.0
        let b = Double(argb & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: a)
    }
}

struct GraphitePalette {
    let dark: Bool
    let sidebarBg: Color
    let bg: Color
    let surface: Color
    let raised: Color
    let hover: Color
    let border: Color
    let borderStrong: Color
    let ink: Color
    let ink2: Color
    let ink3: Color
    let primaryBg: Color
    let primaryFg: Color
    let green: Color
    let greenSoft: Color
    let greenBorder: Color
    let amber: Color
    let amberSoft: Color
    let amberBorder: Color
    let red: Color
    let redSoft: Color
    let redBorder: Color

    static let darkPalette = GraphitePalette(
        dark: true,
        sidebarBg: Color(argb: 0xFF0C0C0E),
        bg: Color(argb: 0xFF111113),
        surface: Color(argb: 0xFF18181B),
        raised: Color(argb: 0xFF202024),
        hover: Color(argb: 0xFF2A2A30),
        border: Color(argb: 0x14FFFFFF),
        borderStrong: Color(argb: 0x26FFFFFF),
        ink: Color(argb: 0xFFEDEDEF),
        ink2: Color(argb: 0xFFA1A1AA),
        ink3: Color(argb: 0xFF7E7E86),
        primaryBg: Color(argb: 0xFFEDEDEF),
        primaryFg: Color(argb: 0xFF111113),
        green: Color(argb: 0xFF4CC38A),
        greenSoft: Color(argb: 0x1C4CC38A),
        greenBorder: Color(argb: 0x444CC38A),
        amber: Color(argb: 0xFFF59E0B),
        amberSoft: Color(argb: 0x1EF59E0B),
        amberBorder: Color(argb: 0x47F59E0B),
        red: Color(argb: 0xFFE5484D),
        redSoft: Color(argb: 0x22E5484D),
        redBorder: Color(argb: 0x4CE5484D)
    )

    static let lightPalette = GraphitePalette(
        dark: false,
        sidebarBg: Color(argb: 0xFFF1F2F4),
        bg: Color(argb: 0xFFF7F7F8),
        surface: Color(argb: 0xFFFFFFFF),
        raised: Color(argb: 0xFFF0F1F3),
        hover: Color(argb: 0xFFE5E6EA),
        border: Color(argb: 0x1418181B),
        borderStrong: Color(argb: 0x2918181B),
        ink: Color(argb: 0xFF18181B),
        ink2: Color(argb: 0xFF52525B),
        ink3: Color(argb: 0xFF71717A),
        primaryBg: Color(argb: 0xFF18181B),
        primaryFg: Color(argb: 0xFFFFFFFF),
        green: Color(argb: 0xFF15803D),
        greenSoft: Color(argb: 0x1716A34A),
        greenBorder: Color(argb: 0x3D16A34A),
        amber: Color(argb: 0xFFB45309),
        amberSoft: Color(argb: 0x1AD97706),
        amberBorder: Color(argb: 0x47D97706),
        red: Color(argb: 0xFFB91C1C),
        redSoft: Color(argb: 0x17DC2626),
        redBorder: Color(argb: 0x47DC2626)
    )

    static func resolve(themeMode: String, systemScheme: ColorScheme) -> GraphitePalette {
        if themeMode == "dark" { return darkPalette }
        if themeMode == "light" { return lightPalette }
        return systemScheme == .light ? lightPalette : darkPalette
    }
}

struct GraphiteCardModifier: ViewModifier {
    let pal: GraphitePalette
    var radius: CGFloat = 12
    var borderColor: Color? = nil

    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(pal.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .stroke(borderColor ?? pal.border, lineWidth: 1)
            )
    }
}

extension View {
    func graphiteCard(_ pal: GraphitePalette, radius: CGFloat = 12, border: Color? = nil) -> some View {
        modifier(GraphiteCardModifier(pal: pal, radius: radius, borderColor: border))
    }
}

struct StatusPill: View {
    let text: String
    let bg: Color
    let fg: Color
    var border: Color = .clear
    var fontSize: CGFloat = 10.6

    var body: some View {
        Text(text)
            .font(.system(size: fontSize, weight: .semibold))
            .foregroundColor(fg)
            .lineLimit(1)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(bg)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .stroke(border, lineWidth: 1)
            )
    }
}

struct HubActionButton: View {
    let title: String
    let bg: Color
    let fg: Color
    var border: Color = .clear
    var fontSize: CGFloat = 11.6
    var padH: CGFloat = 10
    var padV: CGFloat = 6
    var disabled: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: fontSize, weight: .semibold))
                .foregroundColor(fg)
                .lineLimit(1)
                .padding(.horizontal, padH)
                .padding(.vertical, padV)
                .frame(minHeight: 30)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(bg)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(border, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .opacity(disabled ? 0.55 : 1.0)
    }
}

struct MeterBarView: View {
    let pal: GraphitePalette
    let pct: Double
    var height: CGFloat = 5

    private var clamped: CGFloat {
        CGFloat(max(0.0, min(100.0, pct)))
    }

    private var fillColor: Color {
        if clamped >= 88 { return pal.red }
        if clamped >= 70 { return pal.amber }
        return pal.ink2
    }

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(pal.raised)
                    .frame(height: height)
                if clamped > 0 {
                    Capsule()
                        .fill(fillColor)
                        .frame(width: min(geo.size.width, max(height, geo.size.width * (clamped / 100.0))), height: height)
                }
            }
        }
        .frame(height: height)
    }
}

struct ProjectLogoView: View {
    let pal: GraphitePalette
    let projectId: String
    let name: String
    var size: CGFloat = 32
    var showLiveDot: Bool = false

    private static let fallbackColors: [UInt32] = [
        0xFF3B82F6, 0xFF8B5CF6, 0xFF10B981,
        0xFFF59E0B, 0xFF06B6D4, 0xFF64748B
    ]

    private var assetName: String? {
        switch projectId {
        case "pin-xiu-dashboard": return "logo_pin_xiu"
        case "shorts-crew-office": return "logo_shorts_crew"
        case "hyamin-factory-dashboard": return "logo_hyamin"
        case "comfyui-moss": return "logo_comfyui"
        case "tproduction-v2-staging": return "logo_tproduction"
        default: return nil
        }
    }

    private var initials: String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let raw = trimmed.isEmpty ? projectId : trimmed
        let parts = raw.split { $0 == " " || $0 == "·" || $0 == "_" || $0 == "-" }.map(String.init)
        if parts.count >= 2, let a = parts[0].first, let b = parts[1].first {
            return "\(a)\(b)".uppercased()
        }
        return String(raw.prefix(2)).uppercased()
    }

    private var fallbackBg: Color {
        var hash = 0
        for scalar in projectId.unicodeScalars {
            hash = (hash &* 31) &+ Int(scalar.value)
        }
        let idx = abs(hash) % Self.fallbackColors.count
        return Color(argb: Self.fallbackColors[idx])
    }

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            if let asset = assetName, let uiImg = UIImage(named: asset) {
                Image(uiImage: uiImg)
                    .resizable()
                    .scaledToFit()
                    .frame(width: size, height: size)
                    .clipShape(RoundedRectangle(cornerRadius: size * 0.24, style: .continuous))
            } else if projectId == "__general__" {
                Text("CH")
                    .font(.system(size: max(8, size * 0.36), weight: .bold))
                    .foregroundColor(pal.ink2)
                    .frame(width: size, height: size)
                    .background(
                        RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                            .fill(pal.raised)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                            .stroke(pal.borderStrong, lineWidth: 1)
                    )
            } else {
                Text(initials)
                    .font(.system(size: max(9, size * 0.38), weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: size, height: size)
                    .background(
                        RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                            .fill(fallbackBg)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                            .stroke(Color(argb: 0x26FFFFFF), lineWidth: 1)
                    )
            }

            if showLiveDot {
                let d = max(7, size * 0.32)
                Circle()
                    .fill(pal.green)
                    .frame(width: d, height: d)
                    .overlay(Circle().stroke(pal.sidebarBg, lineWidth: 1.5))
            }
        }
        .frame(width: size, height: size)
    }
}

final class MediaCache {
    static let shared = MediaCache()
    private let cache = NSCache<NSString, UIImage>()

    private init() {
        cache.countLimit = 80
        cache.totalCostLimit = 28 * 1024 * 1024
    }

    func image(for key: String) -> UIImage? {
        cache.object(forKey: key as NSString)
    }

    func set(_ image: UIImage, for key: String) {
        let cost = Int(image.size.width * image.size.height * 4)
        cache.setObject(image, forKey: key as NSString, cost: max(1, cost))
    }

    func removeAll() {
        cache.removeAllObjects()
    }
}

struct AuthenticatedMediaImage: View {
    let api: HubApiClient
    let path: String
    let pal: GraphitePalette
    var isBlurred: Bool = false
    var contentMode: ContentMode = .fill
    var maxWidth: Int = 360

    @State private var loadedImage: UIImage? = nil
    @State private var failed = false

    private var cacheKey: String {
        maxWidth > 0 ? "\(path)|w=\(maxWidth)" : path
    }

    var body: some View {
        ZStack {
            pal.raised
            if let img = loadedImage {
                Image(uiImage: img)
                    .resizable()
                    .aspectRatio(contentMode: contentMode)
                    .blur(radius: isBlurred ? 14 : 0)
            } else if failed {
                Image(systemName: "photo")
                    .foregroundColor(pal.ink3)
            } else {
                ProgressView()
                    .tint(pal.ink3)
            }
        }
        .clipped()
        .task(id: cacheKey) {
            await load()
        }
    }

    private func load() async {
        guard !path.isEmpty else {
            failed = true
            return
        }
        if let cached = MediaCache.shared.image(for: cacheKey) {
            loadedImage = cached
            failed = false
            return
        }
        if let data = await api.fetchMediaData(path: path, maxWidth: maxWidth),
           let uiImg = UIImage(data: data) {
            MediaCache.shared.set(uiImg, for: cacheKey)
            loadedImage = uiImg
            failed = false
        } else {
            failed = true
        }
    }
}

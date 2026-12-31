import SwiftUI

enum AppTheme: String, CaseIterable {
    case mint, indigo, sunset, ocean

    var name: LocalizedStringKey {
        switch self {
        case .mint: "Mint"
        case .indigo: "Indigo"
        case .sunset: "Sunset"
        case .ocean: "Ocean"
        }
    }

    var glow: Color {
        switch self {
        case .mint: Color(red: 0.082, green: 0.839, blue: 0.627)
        case .indigo: Color(red: 0.68, green: 0.60, blue: 1)
        case .sunset: Color(red: 1, green: 0.52, blue: 0.36)
        case .ocean: Color(red: 0.22, green: 0.80, blue: 1)
        }
    }

    var accent: Color {
        Color(uiColor: UIColor { traits in
            if traits.userInterfaceStyle == .dark { return UIColor(self.glow) }
            switch self {
            case .mint: return UIColor(red: 0, green: 0.44, blue: 0.33, alpha: 1)
            case .indigo: return UIColor(red: 0.34, green: 0.24, blue: 0.82, alpha: 1)
            case .sunset: return UIColor(red: 0.74, green: 0.22, blue: 0.10, alpha: 1)
            case .ocean: return UIColor(red: 0.02, green: 0.38, blue: 0.67, alpha: 1)
            }
        })
    }

    var companion: Color {
        switch self {
        case .mint: Color(red: 0.47, green: 0.40, blue: 1)
        case .indigo: AppTheme.mint.glow
        case .sunset: Color.pink
        case .ocean: Color.indigo
        }
    }
}

extension EnvironmentValues {
    @Entry var appTheme: AppTheme = .mint
}

/// Relayouts existing views without replacing the subtree or resetting chart selections.
struct ActivityColumns<Content: View>: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var isWide = false
    @ViewBuilder let content: Content

    var body: some View {
        let layout = isWide && typeSize <= .xxLarge
            ? AnyLayout(HStackLayout(alignment: .top, spacing: 16))
            : AnyLayout(VStackLayout(alignment: .leading, spacing: 16))
        layout { content }
            .frame(maxWidth: .infinity)
            .onGeometryChange(for: Bool.self) { $0.size.width >= 610 } action: { isWide = $0 }
    }
}

extension View {
    func activityPanel() -> some View {
        padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 24))
    }
}

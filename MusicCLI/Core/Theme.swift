import SwiftUI

enum AccentColorOption: String, CaseIterable, Identifiable {
    case violet
    case mint
    case amber
    case coral
    case ice

    var id: String { rawValue }

    var title: String {
        switch self {
        case .violet: return "Фиолетовый"
        case .mint: return "Мята"
        case .amber: return "Янтарь"
        case .coral: return "Коралл"
        case .ice: return "Лёд"
        }
    }

    var color: Color {
        switch self {
        case .violet: return Color(red: 0.64, green: 0.45, blue: 1.0)
        case .mint: return Color(red: 0.22, green: 0.86, blue: 0.66)
        case .amber: return Color(red: 1.0, green: 0.73, blue: 0.28)
        case .coral: return Color(red: 1.0, green: 0.47, blue: 0.43)
        case .ice: return Color(red: 0.38, green: 0.76, blue: 1.0)
        }
    }

    var glow: Color {
        switch self {
        case .violet: return Color(red: 0.33, green: 0.15, blue: 0.72)
        case .mint: return Color(red: 0.03, green: 0.43, blue: 0.32)
        case .amber: return Color(red: 0.52, green: 0.31, blue: 0.02)
        case .coral: return Color(red: 0.55, green: 0.13, blue: 0.11)
        case .ice: return Color(red: 0.02, green: 0.30, blue: 0.52)
        }
    }
}

enum Theme {
    static let background = Color(red: 0.043, green: 0.043, blue: 0.058)
    static let surface = Color.white.opacity(0.06)
    static let surfaceStrong = Color.white.opacity(0.11)
    static let textSecondary = Color.white.opacity(0.58)
    static let separator = Color.white.opacity(0.08)
    static let corner: CGFloat = 18
}

extension View {
    func cardBackground() -> some View {
        self.background(
            RoundedRectangle(cornerRadius: Theme.corner, style: .continuous)
                .fill(Theme.surface)
        )
    }
}

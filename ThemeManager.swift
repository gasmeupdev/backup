import SwiftUI
import Combine

enum GMUTheme {
    case light
    case dark
}

struct GMUPalette {
    let background: Color
    let cardBackground: Color
    let navBarBackground: Color
    let textPrimary: Color
    let textSecondary: Color
    let accent: Color

    static let dark = GMUPalette(
        background: Color(red: 15/255, green: 15/255, blue: 17/255),
        cardBackground: Color(red: 28/255, green: 28/255, blue: 32/255),
        navBarBackground: .black,
        textPrimary: .white,
        textSecondary: Color(red: 190/255, green: 190/255, blue: 195/255),
        accent: Color(red: 56/255, green: 182/255, blue: 255/255) // gmuBlue
    )

    static let light = GMUPalette(
        background: .white,
        cardBackground: Color(.systemBackground),
        navBarBackground: Color(.systemBackground),
        textPrimary: .primary,
        textSecondary: .secondary,
        accent: Color(red: 56/255, green: 182/255, blue: 255/255)
    )
}

final class ThemeManager: ObservableObject {
    @Published var currentTheme: GMUTheme = .dark   // default to dark like now

    var palette: GMUPalette {
        switch currentTheme {
        case .dark:  return .dark
        case .light: return .light
        }
    }

    var colorScheme: ColorScheme {
        switch currentTheme {
        case .dark:  return .dark
        case .light: return .light
        }
    }
}

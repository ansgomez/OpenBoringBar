import Foundation

enum BarDensity: String, CaseIterable {
    case normal
    case compact
    case stacked

    var menuTitle: String {
        switch self {
        case .normal:
            return "Normal"
        case .compact:
            return "Compact"
        case .stacked:
            return "Stacked"
        }
    }
}

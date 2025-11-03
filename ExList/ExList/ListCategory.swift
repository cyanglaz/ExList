import SwiftUI

public enum ListCategory: String, CaseIterable, Codable {
    case todo
    case shopping
    case travel

    public var iconName: String {
        switch self {
        case .todo:
            return "briefcase.fill"
        case .shopping:
            return "cart.fill"
        case .travel:
            return "airplane"
        }
    }

    public var color: Color {
        switch self {
        case .todo:
            return Color.blue
        case .shopping:
            return Color.orange
        case .travel:
            return Color.purple
        }
    }
}

import SwiftUI
import SwiftData

enum ListCategory: String, CaseIterable, Codable, Hashable, Identifiable {
    case travel = "Travel"
    case shopping = "Shopping"
    case todo = "Todo"

    var id: String { rawValue }

    var iconName: String {
        switch self {
        case .travel: return "airplane"
        case .shopping: return "cart"
        case .todo: return "checklist"
        }
    }

    var color: Color {
        switch self {
        case .travel: return .blue
        case .shopping: return .green
        case .todo: return .orange
        }
    }
}

@Model
final class TodoList {
    @Attribute(.unique) var id: UUID
    var name: String
    var createdAt: Date
    var sortOrder: Int
    var category: ListCategory

    // Relationship to items
    @Relationship(deleteRule: .cascade, inverse: \TodoItem.list)
    var items: [TodoItem] = []

    init(id: UUID = UUID(), name: String, createdAt: Date = Date(), sortOrder: Int = 0, category: ListCategory = .todo) {
        self.id = id
        self.name = name
        self.createdAt = createdAt
        self.sortOrder = sortOrder
        self.category = category
    }
}

@Model
final class TodoItem {
    @Attribute(.unique) var id: UUID
    var text: String
    var isDone: Bool
    var createdAt: Date
    var order: Int

    // Parent relationship
    var list: TodoList?

    init(id: UUID = UUID(), text: String = "", isDone: Bool = false, createdAt: Date = Date(), order: Int = 0, list: TodoList? = nil) {
        self.id = id
        self.text = text
        self.isDone = isDone
        self.createdAt = createdAt
        self.order = order
        self.list = list
    }
}

import SwiftUI
import SwiftData

@Model final class TodoList {
  @Attribute(.unique) var id: UUID
  var name: String
  var createdAt: Date
  var sortOrder: Int
  var category: ListCategory
  @Relationship(deleteRule: .cascade) var items: [TodoItem]

  init(
    id: UUID = UUID(),
    name: String,
    createdAt: Date = Date(),
    sortOrder: Int,
    category: ListCategory,
    items: [TodoItem] = []
  ) {
    self.id = id
    self.name = name
    self.createdAt = createdAt
    self.sortOrder = sortOrder
    self.category = category
    self.items = items
  }
}

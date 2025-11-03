import SwiftData
import Foundation

@Model final class TodoGroup {
  @Attribute(.unique) var id: UUID
  var name: String
  var createdAt: Date
  var order: Int
  @Relationship(inverse: \TodoList.groups) var list: TodoList?
  @Relationship(deleteRule: .cascade) var items: [TodoItem]

  init(
    id: UUID = UUID(),
    name: String = "",
    createdAt: Date = Date(),
    order: Int = 0,
    list: TodoList? = nil,
    items: [TodoItem] = []
  ) {
    self.id = id
    self.name = name
    self.createdAt = createdAt
    self.order = order
    self.list = list
    self.items = items
  }
}

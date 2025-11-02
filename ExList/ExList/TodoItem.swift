import SwiftData
import SwiftUI

@Model final class TodoItem {
  @Attribute(.unique) var id: UUID
  var text: String
  var isDone: Bool
  var createdAt: Date
  var order: Int
  @Relationship(inverse: \TodoList.items) var list: TodoList?

  init(
    id: UUID = UUID(),
    text: String,
    isDone: Bool = false,
    createdAt: Date = Date(),
    order: Int = 0,
    list: TodoList? = nil
  ) {
    self.id = id
    self.text = text
    self.isDone = isDone
    self.createdAt = createdAt
    self.order = order
    self.list = list
  }
}

import SwiftData
import SwiftUI

@Model final class TodoItem {
  @Attribute(.unique) var id: UUID
  var text: String
  var isDone: Bool
  var createdAt: Date
  var order: Int
  @Relationship(inverse: \TodoGroup.items) var group: TodoGroup?

  init(
    id: UUID = UUID(),
    text: String,
    isDone: Bool = false,
    createdAt: Date = Date(),
    order: Int = 0,
    group: TodoGroup? = nil
  ) {
    self.id = id
    self.text = text
    self.isDone = isDone
    self.createdAt = createdAt
    self.order = order
    self.group = group
  }
}

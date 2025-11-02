import SwiftUI
import SwiftData


struct TodoListDetailView: View {
  @Environment(\.modelContext) private var modelContext
  @Bindable var list: TodoList

  @FocusState private var focusedItemID: UUID?

  var body: some View {
    // Compute once to keep the List builder simple for the type-checker
    let sortedItems = list.items.sorted { $0.order < $1.order }
    return ScrollView {
      LazyVStack(spacing: 0, pinnedViews: []) {
        ForEach(sortedItems, id: \.id) { item in
          // Create explicit bindings to reduce closure complexity
          let isDoneBinding = Binding<Bool>(
            get: { item.isDone },
            set: { newValue in item.isDone = newValue }
          )
          let textBinding = Binding<String>(
            get: { item.text },
            set: { newText in item.text = newText }
          )
          HStack {
  #if os(macOS)
            HStack(spacing: 8) {
              Toggle(isOn: isDoneBinding) {
                TextField("Todo item", text: textBinding)
                  .textFieldStyle(.plain)
                  .controlSize(.small)
                  .font(.caption2)
                  .disableAutocorrection(true)
                  .onSubmit { addNewItemAndFocus() }
                  .focused($focusedItemID, equals: item.id)
              }
              .toggleStyle(.checkbox)
              .controlSize(.mini)

              Spacer(minLength: 4)
              Button {
                deleteItemAndFocusPrevious(item)
              } label: {
                Image(systemName: "trash")
                  .foregroundStyle(.secondary)
              }
              .buttonStyle(.plain)
              .accessibilityLabel("Delete item")
            }
  #else
            HStack(spacing: 8) {
              Checkbox(isOn: isDoneBinding)
                .controlSize(.mini)
              TextField("Todo item", text: textBinding)
                .font(.default)
                .disableAutocorrection(true)
                .focused($focusedItemID, equals: item.id)
                .onSubmit { addNewItemAndFocus() }
                .textFieldStyle(.plain)
                .controlSize(.mini)
              Spacer(minLength: 4)
              Button {
                deleteItemAndFocusPrevious(item)
              } label: {
                Image(systemName: "trash")
                  .foregroundStyle(.secondary)
              }
              .buttonStyle(.plain)
              .accessibilityLabel("Delete item")
            }
  #endif
          }
          .frame(height: 20)
          .frame(maxWidth: 500, alignment: .leading)
          .padding(.vertical, 8)
          .padding(.horizontal, 20)
        }
      }
    }
    .toolbar {
      ToolbarItem(placement: .primaryAction) {
        Button {
          addNewItemAndFocus()
        } label: {
          Image(systemName: "plus")
        }
        .accessibilityLabel("Add item")
      }
    }
    .onAppear {
      if list.items.isEmpty {
        addNewItemAndFocus()
      }
    }
  }

  private func addNewItemAndFocus() {
    let newItem = TodoItem(text: "", order: list.items.count, list: list)
    modelContext.insert(newItem)
    list.items.append(newItem)
    focusedItemID = newItem.id
  }

  private func deleteItemAndFocusPrevious(_ item: TodoItem) {
    // Prevent deleting the last remaining item
    guard list.items.count > 1 else { return }
    // Determine sorted order
    let sorted = list.items.sorted { $0.order < $1.order }
    guard let idx = sorted.firstIndex(where: { $0.id == item.id }) else { return }
    // Compute previous focus target before mutation
    let previousTargetID: UUID? = idx > 0 ? sorted[sorted.index(before: idx)].id : nil
    // Delete from context and list
    modelContext.delete(item)
    list.items.removeAll { $0.id == item.id }
    // Normalize order
    for (i, it) in list.items.sorted(by: { $0.order < $1.order }).enumerated() { it.order = i }
    // Focus previous if available
    focusedItemID = previousTargetID
  }
}

#Preview {
  // Build an in-memory container and seed data inside a closure so the preview returns a View
  let container: ModelContainer = {
    // Use the convenience initializer and keep storage in-memory for previews
      let container = try! ModelContainer(for: TodoList.self, TodoItem.self)

    let modelContext = container.mainContext

      let sampleList = TodoList(name: "Sample List", sortOrder: 0, category: .todo)
    modelContext.insert(sampleList)

    let item1 = TodoItem(text: "Buy groceries", order: 0, list: sampleList)
    let item2 = TodoItem(text: "Walk the dog", order: 1, list: sampleList)
    modelContext.insert(item1)
    modelContext.insert(item2)
    sampleList.items.append(contentsOf: [item1, item2])

    return container
  }()

  NavigationStack {
    // Fetch the seeded list from the context to ensure we use the instance in the container
    if let list = try? container.mainContext.fetch(FetchDescriptor<TodoList>()).first {
      Group {
        TodoListDetailView(list: list)
          .modelContainer(container)
      }
    } else {
      // Create a fallback list outside of the ViewBuilder context
      let fallbackList: TodoList = {
        let fallback = TodoList(name: "Empty", sortOrder: 0, category: .todo)
        container.mainContext.insert(fallback)
        return fallback
      }()
      Group {
        TodoListDetailView(list: fallbackList)
          .modelContainer(container)
      }
    }
  }
}


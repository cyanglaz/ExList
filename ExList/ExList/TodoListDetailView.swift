import SwiftUI
import SwiftData

#if os(iOS)
private struct Checkbox: View {
  @Binding var isOn: Bool
  var size: CGFloat = 22
  var body: some View {
    Button(action: { isOn.toggle() }) {
      ZStack {
        RoundedRectangle(cornerRadius: 6, style: .continuous)
          .strokeBorder(isOn ? Color.accentColor : Color.secondary.opacity(0.6), lineWidth: 2)
          .background(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
              .fill(isOn ? Color.accentColor.opacity(0.15) : Color.clear)
          )
          .frame(width: size, height: size)
        if isOn {
          Image(systemName: "checkmark")
            .font(.system(size: size * 0.6, weight: .bold))
            .foregroundStyle(Color.accentColor)
        }
      }
    }
    .buttonStyle(.plain)
    .accessibilityLabel("Checkbox")
    .accessibilityValue(isOn ? "Checked" : "Unchecked")
    .accessibilityAddTraits(.isButton)
  }
}
#endif


struct TodoListDetailView: View {
  @Environment(\.modelContext) private var modelContext
  @Bindable var list: TodoList

  @FocusState private var focusedItemID: UUID?

  var body: some View {
    // Compute once to keep the List builder simple for the type-checker
    let sortedItems = list.items.sorted { $0.order < $1.order }
    return List {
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
          Toggle(isOn: isDoneBinding) {
            TextField("Todo item", text: textBinding)
              .disableAutocorrection(true)
              .onSubmit { addNewItemAndFocus() }
              .focused($focusedItemID, equals: item.id)
          }
          .toggleStyle(.checkbox)
#else
          HStack(spacing: 12) {
            Checkbox(isOn: isDoneBinding)
            TextField("Todo item", text: textBinding)
              .disableAutocorrection(true)
              .focused($focusedItemID, equals: item.id)
              .onSubmit { addNewItemAndFocus() }

            if item.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
              Spacer(minLength: 8)
              Button {
                deleteItemAndFocusPrevious(item)
              } label: {
                Image(systemName: "trash")
                  .foregroundStyle(.secondary)
              }
              .buttonStyle(.plain)
              .accessibilityLabel("Delete empty item")
            }
          }
#endif
        }
        .padding(.vertical, 4)
      }
      .onDelete { indexSet in
        let sorted = list.items.sorted { $0.order < $1.order }
        for index in indexSet {
          let item = sorted[index]
          modelContext.delete(item)
          list.items.removeAll { $0.id == item.id }
        }
        // Reassign orders
        for (i, it) in list.items.enumerated() { it.order = i }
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
    let schema = Schema([TodoList.self, TodoItem.self])
    let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try! ModelContainer(for: schema, configurations: [configuration])

    let modelContext = container.mainContext

    let sampleList = TodoList(name: "Sample List")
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
        let fallback = TodoList(name: "Empty")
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

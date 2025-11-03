import SwiftUI
import SwiftData


struct TodoListDetailView: View {
  @Environment(\.modelContext) private var modelContext
  @Bindable var list: TodoList

  @FocusState private var focusedItemID: UUID?
  @FocusState private var focusedGroupID: UUID?

  @State private var isShowingDeleteGroupAlert = false
  @State private var pendingGroupDeletion: TodoGroup? = nil
  @State private var isPresentingShare = false
  @State private var shareErrorMessage: String? = nil

  var body: some View {
    // Compute once to keep the List builder simple for the type-checker
    let sortedGroups = list.groups.sorted { $0.order < $1.order }
    return ScrollView {
      LazyVStack(spacing: 0, pinnedViews: []) {
        ForEach(sortedGroups, id: \.id) { group in
          // Group header with editable name and delete button
          HStack(spacing: 8) {
            TextField("Group name", text: Binding(
              get: { group.name },
              set: { group.name = $0 }
            ))
            .font(.title3)
            .textFieldStyle(.plain)
            .textContentType(.none)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled(true)
            .focused($focusedGroupID, equals: group.id)
            .onSubmit { addNewItemAndFocus(in: group) }

            Spacer(minLength: 4)

            Button(role: .destructive) {
              pendingGroupDeletion = group
              isShowingDeleteGroupAlert = true
            } label: {
              Image(systemName: "trash")
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Delete group")
          }
          .padding(.vertical, 6)
          .padding(.horizontal, 20)

          // Group items
          let sortedItems = group.items.sorted { lhs, rhs in
            (lhs.isDone ? 1 : 0, lhs.order) < (rhs.isDone ? 1 : 0, rhs.order)
          }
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
                    .textContentType(.none)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled(true)
                    .onSubmit { addNewItem(after: item, in: group) }
                    .focused($focusedItemID, equals: item.id)
                }
                .toggleStyle(.checkbox)
                .controlSize(.mini)

                Spacer(minLength: 4)
                Button {
                  deleteItemAndFocusPrevious(item, in: group)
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
                  .textContentType(.none)
                  .textInputAutocapitalization(.never)
                  .autocorrectionDisabled(true)
                  .focused($focusedItemID, equals: item.id)
                  .onSubmit { addNewItem(after: item, in: group) }
                  .textFieldStyle(.plain)
                  .controlSize(.mini)
                Spacer(minLength: 4)
                Button {
                  deleteItemAndFocusPrevious(item, in: group)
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
    }
    .toolbar {
      ToolbarItemGroup(placement: .primaryAction) {
        Button {
          startSharing()
        } label: {
          Image(systemName: "square.and.arrow.up")
        }
        .accessibilityLabel("Share list")

        Button {
          addNewGroupAndFocus()
        } label: {
          Image(systemName: "plus")
        }
        .accessibilityLabel("Add item")
      }
    }
    .navigationTitle(list.name)
    .onAppear {
      if list.groups.isEmpty { addNewGroupAndFocus() }
    }
    .alert("Delete Group?", isPresented: $isShowingDeleteGroupAlert, presenting: pendingGroupDeletion) { group in
      Button("Cancel", role: .cancel) { pendingGroupDeletion = nil }
      Button("Delete", role: .destructive) {
        if let group = pendingGroupDeletion { deleteGroup(group) }
        pendingGroupDeletion = nil
      }
    } message: { group in
      Text("This will delete the group \"\(group.name.isEmpty ? "Untitled" : group.name)\" and all its items. This action cannot be undone.")
    }
    .alert("Sharing Error", isPresented: Binding(get: { shareErrorMessage != nil }, set: { if !$0 { shareErrorMessage = nil } })) {
      Button("OK", role: .cancel) {}
    } message: {
      Text(shareErrorMessage ?? "An unknown error occurred while preparing the share.")
    }
  }

  private func addNewGroupAndFocus() {
    let newGroup = TodoGroup(name: "", order: list.groups.count, list: list)
    modelContext.insert(newGroup)
    list.groups.append(newGroup)
    focusedGroupID = newGroup.id
  }

  private func deleteGroup(_ group: TodoGroup) {
    // Delete group and its items (cascade via model)
    modelContext.delete(group)
    list.groups.removeAll { $0.id == group.id }
    // Normalize group order
    for (i, g) in list.groups.sorted(by: { $0.order < $1.order }).enumerated() { g.order = i }
  }

  private func addNewItemAndFocus(in group: TodoGroup) {
    // Insert new item at the front of the group
    let newItem = TodoItem(text: "", order: 0, group: group)
    modelContext.insert(newItem)
    
    // Prepend and normalize orders so sorting by `order` puts the new item first
    group.items.insert(newItem, at: 0)
    for (i, it) in group.items.enumerated() { it.order = i }
    
    focusedItemID = newItem.id
  }

  private func addNewItem(after anchor: TodoItem, in group: TodoGroup) {
    // Determine insertion index based on current sorted order
    let sorted = group.items.sorted { $0.order < $1.order }
    guard let anchorIdx = sorted.firstIndex(where: { $0.id == anchor.id }) else {
      // Fallback: append to end if anchor not found
      let fallback = TodoItem(text: "", order: group.items.count, group: group)
      modelContext.insert(fallback)
      group.items.append(fallback)
      focusedItemID = fallback.id
      return
    }

    // Create new item with temporary order; we'll normalize after inserting
    let newItem = TodoItem(text: "", order: 0, group: group)
    modelContext.insert(newItem)

    // Insert into the underlying items array after the anchor's position
    // We need the corresponding index in the group's array; compute by id
    if let concreteIdx = group.items.firstIndex(where: { $0.id == sorted[anchorIdx].id }) {
      let insertIdx = min(concreteIdx + 1, group.items.count)
      group.items.insert(newItem, at: insertIdx)
    } else {
      // If mapping fails, append as a safe fallback
      group.items.append(newItem)
    }

    // Normalize orders to preserve the visual order
    for (i, it) in group.items.enumerated() { it.order = i }

    // Focus the newly created item
    focusedItemID = newItem.id
  }

  private func deleteItemAndFocusPrevious(_ item: TodoItem, in group: TodoGroup) {
    // Prevent deleting the last remaining item in the group if you want at least one item
    // Here we allow empty groups, so no guard
    let sorted = group.items.sorted { $0.order < $1.order }
    guard let idx = sorted.firstIndex(where: { $0.id == item.id }) else { return }
    let previousTargetID: UUID? = idx > 0 ? sorted[sorted.index(before: idx)].id : nil
    modelContext.delete(item)
    group.items.removeAll { $0.id == item.id }
    for (i, it) in group.items.sorted(by: { $0.order < $1.order }).enumerated() { it.order = i }
    focusedItemID = previousTargetID
  }

  private func startSharing() {
    #if os(iOS)
    // Attempt to present the CloudKit sharing UI for this list.
    Task { @MainActor in
      do {
        guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let root = scene.keyWindow?.rootViewController else {
          shareErrorMessage = "Unable to find a window to present sharing UI."
          return
        }
        try await ShareController.presentShare(for: list, in: modelContext, from: root)
      } catch {
        shareErrorMessage = error.localizedDescription
      }
    }
    #else
    // TODO: Implement macOS sharing presenter.
    shareErrorMessage = "Sharing UI is not yet implemented on this platform."
    #endif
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

    // Create a sample group and items (TodoList has groups, not direct items)
    let group = TodoGroup(name: "Today", order: 0, list: sampleList)
    modelContext.insert(group)
    sampleList.groups.append(group)

    let item1 = TodoItem(text: "Buy groceries", order: 0, group: group)
    let item2 = TodoItem(text: "Walk the dog", order: 1, group: group)
    modelContext.insert(item1)
    modelContext.insert(item2)
    group.items.append(contentsOf: [item1, item2])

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

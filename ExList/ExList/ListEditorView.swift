import SwiftUI

public enum ListEditorMode {
    case new
    case edit
}

public struct ListEditorView: View {
    public let mode: ListEditorMode
    @Binding public var name: String
    @Binding public var category: ListCategory
    public let onCancel: () -> Void
    public let onConfirm: () -> Void

    public init(
        mode: ListEditorMode,
        name: Binding<String>,
        category: Binding<ListCategory>,
        onCancel: @escaping () -> Void,
        onConfirm: @escaping () -> Void
    ) {
        self.mode = mode
        self._name = name
        self._category = category
        self.onCancel = onCancel
        self.onConfirm = onConfirm
    }

    public var body: some View {
        NavigationStack {
            Form {
                Section(header: Text("Name")) {
                    TextField("List name", text: $name)
                        .textInputAutocapitalization(.words)
                        .submitLabel(.done)
                        .onSubmit {
                            onConfirm()
                        }
                }
                Section(header: Text("Category")) {
                    Picker("Category", selection: $category) {
                        ForEach(ListCategory.allCases, id: \.self) { cat in
                            HStack {
                                Image(systemName: cat.iconName)
                                Text(cat.rawValue)
                            }
                            .tag(cat)
                        }
                    }
                }
            }
            .navigationTitle(mode == .new ? "New List" : "Edit List")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", action: onCancel)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(mode == .new ? "Create" : "Save", action: onConfirm)
                        .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}

struct PreviewWrapper: View {
    @State private var newName = ""
    @State private var newCategory: ListCategory = .shopping

    @State private var editName = "Grocery"
    @State private var editCategory: ListCategory = .shopping

    var body: some View {
        VStack {
            ListEditorView(
                mode: .new,
                name: $newName,
                category: $newCategory,
                onCancel: { },
                onConfirm: { }
            )
            Divider()
                .padding()
            ListEditorView(
                mode: .edit,
                name: $editName,
                category: $editCategory,
                onCancel: { },
                onConfirm: { }
            )
        }
    }
}

#Preview {
    PreviewWrapper()
}

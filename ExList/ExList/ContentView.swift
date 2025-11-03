//
//  ContentView.swift
//  ExList
//
//  Created by Chris Yang on 11/1/25.
//

import SwiftUI
import SwiftData

struct ContentView: View {
    init() {}

    @Environment(\.modelContext) private var modelContext
    // Query all todo lists, sorted by sortOrder then creation date for stability
    @Query(sort: [
        SortDescriptor(\TodoList.sortOrder, order: .forward),
        SortDescriptor(\TodoList.createdAt, order: .forward)
    ]) private var lists: [TodoList]

    @State private var isPresentingEditor = false
    @State private var editorMode: ListEditorMode = .new
    @State private var editorName: String = ""
    @State private var editorCategory: ListCategory = .todo
    @State private var listBeingEdited: TodoList? = nil

    var body: some View {
        NavigationStack {
            List {
                ForEach(ListCategory.allCases, id: \.self) { category in
                    let sectionLists: [TodoList] = lists.filter { $0.category == category }
                    Section {
                        ForEach(sectionLists) { list in
                            NavigationLink(destination: TodoListDetailView(list: list)) {
                                HStack {
                                    Text(list.name).lineLimit(1)
                                    Spacer()
                                }
                            }
                            .contentShape(Rectangle())
                            .contextMenu {
                                Button("Edit") {
                                    listBeingEdited = list
                                    editorName = list.name
                                    editorCategory = list.category
                                    editorMode = .edit
                                    isPresentingEditor = true
                                }
                                Button(role: .destructive) { delete(list) } label: { Label("Delete", systemImage: "trash") }
                            }
                            .swipeActions {
                                Button {
                                    listBeingEdited = list
                                    editorName = list.name
                                    editorCategory = list.category
                                    editorMode = .edit
                                    isPresentingEditor = true
                                } label: { Label("Edit", systemImage: "pencil") }
                                Button(role: .destructive) { delete(list) } label: { Label("Delete", systemImage: "trash") }
                            }
                        }
                        .onDelete { indexSet in
                            // Map indexSet within the filtered array back to global indices
                            let filteredEnumerated = lists.enumerated().filter { $0.element.category == category }
                            let global = IndexSet(indexSet.compactMap { filteredEnumerated[$0].offset })
                            deleteLists(offsets: global)
                        }
                        .onMove { from, to in
                            // Move only within this section by translating indexes
                            let filteredEnumerated = lists.enumerated().filter { $0.element.category == category }
                            let indices = filteredEnumerated.map { $0.offset }
                            let fromGlobal = IndexSet(from.map { indices[$0] })
                            // Compute destination in global by inserting at mapped position
                            let toGlobal = to < indices.count ? indices[to] : lists.endIndex
                            moveLists(from: fromGlobal, to: toGlobal)
                        }
                    } header: {
                        HStack(spacing: 32) {
                            Image(systemName: category.iconName)
                                .foregroundStyle(category.color).frame(width: 16)
                            Text(category.rawValue).font(.headline)
                        }
                    }
                }
            }
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) { EditButton() }
                ToolbarItem(placement: .primaryAction) {
                    Button(action: addList) {
                        Label("New List", systemImage: "plus")
                    }
                    .keyboardShortcut(.init("n"), modifiers: [.command])
                }
            }
        }
        .sheet(isPresented: $isPresentingEditor) {
            ListEditorView(
                mode: editorMode,
                name: $editorName,
                category: $editorCategory,
                onCancel: {
                    isPresentingEditor = false
                    listBeingEdited = nil
                },
                onConfirm: {
                    switch editorMode {
                    case .new:
                        commitNewList()
                    case .edit:
                        if let list = listBeingEdited { commitEdit(list) }
                    }
                }
            )
        }
        .navigationSplitViewStyle(.balanced)
    }

    // MARK: - Actions

    private func addList() {
        withAnimation {
            editorName = ""
            editorCategory = .todo
            editorMode = .new
            isPresentingEditor = true
        }
    }

    private func commitNewList() {
        let name = editorName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        withAnimation {
            let nextOrder = (lists.map { $0.sortOrder }.max() ?? -1) + 1
            let list = TodoList(name: name, sortOrder: nextOrder, category: editorCategory)
            modelContext.insert(list)
        }
        isPresentingEditor = false
        editorName = ""
    }

    private func commitEdit(_ list: TodoList) {
        let name = editorName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        list.name = name
        list.category = editorCategory
        isPresentingEditor = false
        listBeingEdited = nil
        editorName = ""
    }

    private func deleteLists(offsets: IndexSet) {
        withAnimation {
            for index in offsets { modelContext.delete(lists[index]) }
            normalizeSortOrder()
        }
    }

    private func moveLists(from source: IndexSet, to destination: Int) {
        // Reorder by adjusting sortOrder to match the visual order
        var working = lists
        working.move(fromOffsets: source, toOffset: destination)
        for (index, item) in working.enumerated() { item.sortOrder = index }
    }

    private func edit(_ list: TodoList) {
        listBeingEdited = list
        editorName = list.name
        editorCategory = list.category
        editorMode = .edit
        isPresentingEditor = true
    }

    private func delete(_ list: TodoList) {
        withAnimation { modelContext.delete(list) }
        normalizeSortOrder()
    }

    private func normalizeSortOrder() {
        // Ensure sortOrder is contiguous starting from 0
        let sorted = lists.sorted { ($0.sortOrder, $0.createdAt) < ($1.sortOrder, $1.createdAt) }
        for (idx, item) in sorted.enumerated() { item.sortOrder = idx }
    }

    // MARK: - Helpers

    private func defaultNewListName() -> String {
        // Generate names like "List", "List 2", "List 3" avoiding duplicates
        let base = "List"
        let existing = Set(lists.map { $0.name })
        if !existing.contains(base) { return base }
        var i = 2
        while existing.contains("\(base) \(i)") { i += 1 }
        return "\(base) \(i)"
    }

    private func suggestEditd(from current: String) -> String {
        // Very simple edit suggestion to illustrate; replace with real UI later
        let trimmed = current.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return defaultNewListName() }
        if let lastSpace = trimmed.lastIndex(of: " "), let num = Int(trimmed[trimmed.index(after: lastSpace)...]) {
            return "\(trimmed[..<lastSpace]) \(num + 1)"
        }
        return trimmed + " Copy"
    }
}

#Preview {
    ContentView()
        .modelContainer(for: TodoList.self, inMemory: true)
}

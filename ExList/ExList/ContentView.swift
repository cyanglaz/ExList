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

    @State private var isPresentingNewListSheet = false
    @State private var pendingListName: String = ""
    @State private var listToRename: TodoList? = nil
    @State private var renameText: String = ""
    @State private var pendingCategory: ListCategory = .todo
    @State private var renameCategory: ListCategory = .todo

    var body: some View {
        NavigationStack {
            List {
                ForEach(ListCategory.allCases, id: \.self) { category in
                    Section {
                        ForEach(lists.filter { $0.category == category }) { list in
                            NavigationLink(destination: TodoListDetailView(list: list)) {
                                HStack {
                                    Text(list.name).lineLimit(1)
                                    Spacer()
                                }
                            }
                            .contentShape(Rectangle())
                            .contextMenu {
                                Button("Edit") {
                                    listToRename = list
                                    renameText = list.name
                                    renameCategory = list.category
                                }
                                Button(role: .destructive) { delete(list) } label: { Label("Delete", systemImage: "trash") }
                            }
                            .swipeActions {
                                Button {
                                    listToRename = list
                                    renameText = list.name
                                    renameCategory = list.category
                                } label: { Label("Edit", systemImage: "pencil") }
                                Button(role: .destructive) { delete(list) } label: { Label("Delete", systemImage: "trash") }
                            }
                        }
                        .onDelete { indexSet in
                            // Map indexSet within the filtered array back to global indices
                            let filtered = lists.enumerated().filter { $0.element.category == category }
                            let global = IndexSet(indexSet.compactMap { filtered[$0].offset })
                            deleteLists(offsets: global)
                        }
                        .onMove { from, to in
                            // Move only within this section by translating indexes
                            let indices = lists.enumerated().filter { $0.element.category == category }.map { $0.offset }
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
        .sheet(isPresented: $isPresentingNewListSheet) {
            NavigationStack {
                Form {
                    Section(header: Text("Name")) {
                        TextField("List name", text: $pendingListName)
                            .textInputAutocapitalization(.words)
                            .submitLabel(.done)
                            .onSubmit { commitNewList() }
                    }
                    Section(header: Text("Category")) {
                        Picker("Category", selection: $pendingCategory) {
                            ForEach(ListCategory.allCases) { cat in
                                HStack { Image(systemName: cat.iconName); Text(cat.rawValue) }
                                    .tag(cat)
                            }
                        }
                    }
                }
                .navigationTitle("New List")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { isPresentingNewListSheet = false } }
                    ToolbarItem(placement: .confirmationAction) { Button("Create") { commitNewList() }.disabled(pendingListName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) }
                }
            }
        }
        .sheet(item: $listToRename) { list in
            NavigationStack {
                Form {
                    Section(header: Text("Name")) {
                        TextField("List name", text: $renameText)
                            .textInputAutocapitalization(.words)
                            .submitLabel(.done)
                            .onSubmit { commitRename(list) }
                    }
                    Section(header: Text("Category")) {
                        Picker("Category", selection: $renameCategory) {
                            ForEach(ListCategory.allCases) { cat in
                                HStack { Image(systemName: cat.iconName); Text(cat.rawValue) }
                                    .tag(cat)
                            }
                        }
                    }
                }
                .navigationTitle("Edit List")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { listToRename = nil } }
                    ToolbarItem(placement: .confirmationAction) { Button("Save") { commitRename(list) }.disabled(renameText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) }
                }
            }
        }
        .navigationSplitViewStyle(.balanced)
    }

    // MARK: - Actions

    private func addList() {
        withAnimation {
            pendingListName = ""
            pendingCategory = .todo
            isPresentingNewListSheet = true
        }
    }

    private func commitNewList() {
        let name = pendingListName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        withAnimation {
            let nextOrder = (lists.map { $0.sortOrder }.max() ?? -1) + 1
            let list = TodoList(name: name, sortOrder: nextOrder, category: pendingCategory)
            modelContext.insert(list)
        }
        isPresentingNewListSheet = false
        pendingListName = ""
    }

    private func commitRename(_ list: TodoList) {
        let name = renameText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        list.name = name
        list.category = renameCategory
        listToRename = nil
        renameText = ""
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

    private func rename(_ list: TodoList) {
        listToRename = list
        renameText = list.name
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

    private func suggestRenamed(from current: String) -> String {
        // Very simple rename suggestion to illustrate; replace with real UI later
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

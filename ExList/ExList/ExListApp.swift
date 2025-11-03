//
//  ExListApp.swift
//  ExList
//
//  Created by Chris Yang on 11/1/25.
//

import SwiftUI
import SwiftData

@main
struct ExListApp: App {
    var sharedModelContainer: ModelContainer = {
        let schema = Schema([
            TodoList.self,
            TodoGroup.self,
            TodoItem.self
        ])
        // Enable CloudKit backing for SwiftData. Use the default container.
        var config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false, cloudKitDatabase: .automatic)
        do {
            return try ModelContainer(for: schema, configurations: [config])
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(sharedModelContainer)
    }
}


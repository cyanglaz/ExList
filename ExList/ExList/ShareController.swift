//
//  ShareController.swift
//  TodoListSharing
//
//  Created by OpenAI on 2025-11-03.
//

import SwiftUI
import SwiftData

#if canImport(CloudKit)
import CloudKit
#endif

/// A reusable share controller utility to create or fetch CKShare for a TodoList and present sharing UI.
///
/// This class abstracts the sharing mechanism using SwiftData's modelContext.share(_:to:completion:) where available,
/// and presents UICloudSharingController on iOS. On macOS, a placeholder view is shown with a note for future improvements.
final class ShareController {
    
    enum ShareError: Error {
        case shareCreationUnsupported
        case shareNotFound
        case cloudKitUnavailable
        case presentationFailed
    }
    
    /// Attempts to create or fetch a CKShare for the given TodoList using the provided ModelContext.
    ///
    /// - Parameters:
    ///   - list: The TodoList model object to share.
    ///   - context: The ModelContext managing the object.
    /// - Returns: A CKShare representing the shared container for the list.
    /// - Throws: Throws if sharing is not supported, or if CKShare creation/fetching fails.
    @available(iOS 18, macOS 15, *)
    static func createOrFetchShare(for list: TodoList, context: ModelContext) async throws -> CKShare {
        // Ensure CloudKit is available
        #if canImport(CloudKit)
        // Use the default container and private database
        let container = CKContainer.default()
        let database = container.privateCloudDatabase
        // We will use system share record type for query
        
        // Build a record ID for the list using its persistent identifier string
        let recordID = CKRecord.ID(recordName: String(describing: list.id))

        // Try to find an existing CKShare whose rootRecordID matches this recordID
        do {
            // Query the special CloudKit system share record type. On current SDKs, use the literal "cloudkit.share".
            let predicate = NSPredicate(format: "rootRecordID == %@", recordID)
            let query = CKQuery(recordType: "cloudkit.share", predicate: predicate)
            let (matchedShares, _) = try await database.records(matching: query)
            if let first = matchedShares.first {
                if case let .success(record) = first.1, let existingShare = record as? CKShare {
                    return existingShare
                }
            }
        } catch {
            // If query fails, continue to create a new share below
        }

        // Ensure the root record exists; if not, create it. We assume a simple placeholder record for sharing root.
        let rootRecord = CKRecord(recordType: "TodoList", recordID: recordID)

        // Create a new share and save it with the root record in a single modify operation
        let share = CKShare(rootRecord: rootRecord)
        share[CKShare.SystemFieldKey.title] = "Todo List" as CKRecordValue

        let modifyOp = CKModifyRecordsOperation(recordsToSave: [rootRecord, share], recordIDsToDelete: nil)
        modifyOp.savePolicy = .allKeys

        return try await withCheckedThrowingContinuation { continuation in
            modifyOp.modifyRecordsResultBlock = { result in
                switch result {
                case .success:
                    continuation.resume(returning: share)
                case .failure(let error):
                    continuation.resume(throwing: error)
                }
            }
            database.add(modifyOp)
        }
        #else
        throw ShareError.cloudKitUnavailable
        #endif
    }
    
    #if os(iOS)
    /// Presents the share UI for a given TodoList from the specified presenter UIViewController.
    ///
    /// This function creates or fetches the share and then presents a UICloudSharingController to manage sharing.
    ///
    /// - Parameters:
    ///   - list: The TodoList to share.
    ///   - context: The ModelContext managing the list.
    ///   - presenter: The UIViewController which will present the sharing UI.
    /// - Throws: Throws if share creation or presentation fails.
    @available(iOS 18, *)
    static func presentShare(for list: TodoList, in context: ModelContext, from presenter: UIViewController) async throws {
        
        // Create or fetch CKShare for the TodoList
        let ckShare = try await createOrFetchShare(for: list, context: context)
        
        // Create CloudKit container
        let container = CKContainer.default()
        
        // Prepare the sharing controller
        let sharingController = UICloudSharingController(share: ckShare, container: container)
        sharingController.availablePermissions = [.allowPublic, .allowPrivate, .allowReadWrite]
        sharingController.delegate = CloudSharingDelegate()
        
        // Present the sharing UI on main thread
        DispatchQueue.main.async {
            presenter.present(sharingController, animated: true)
        }
    }
    
    /// A SwiftUI convenience button that presents the share UI for the provided TodoList.
    ///
    /// This view modifier obtains the current UIWindowScene and presents the share UI using ShareController.presentShare.
    struct SharePresenterButton: View {
        @Environment(\.modelContext) private var context
        @State private var isPresentingShare = false
        @State private var errorMessage: String?
        
        let list: TodoList
        
        var body: some View {
            Button {
                Task {
                    do {
                        guard let scene = UIApplication.shared.connectedScenes.first(where: { $0.activationState == .foregroundActive }) as? UIWindowScene,
                              let rootVC = scene.windows.first(where: \.isKeyWindow)?.rootViewController
                        else {
                            errorMessage = "Unable to find a valid presenter window."
                            return
                        }
                        
                        try await ShareController.presentShare(for: list, in: context, from: rootVC)
                    } catch {
                        errorMessage = "Failed to present share UI: \(error.localizedDescription)"
                    }
                }
            } label: {
                Text("Share List")
            }
            .alert("Error", isPresented: Binding<Bool>(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "Unknown error")
            }
        }
    }
    
    /// Internal delegate for UICloudSharingController to update the title dynamically.
    final class CloudSharingDelegate: NSObject, UICloudSharingControllerDelegate {
        func cloudSharingController(_ csc: UICloudSharingController, failedToSaveShareWithError error: Error) {
            // TODO: Handle error appropriately, e.g. logging or user alert.
            // Currently no-op.
        }
        
        func itemTitle(for csc: UICloudSharingController) -> String? {
            // Provide a title for the sharing UI, could be based on the shared object's name.
            return "Share Todo List"
        }
        
        func cloudSharingControllerDidSaveShare(_ csc: UICloudSharingController) {
            // TODO: Optional: React to successful share save, e.g. refresh UI or notify user.
        }
        
        func cloudSharingControllerDidStopSharing(_ csc: UICloudSharingController) {
            // TODO: Optional: Handle share stopped event.
        }
    }
    
    /// A SwiftUI view wrapper that presents UICloudSharingController for a given TodoList.
    ///
    /// This view can be used as a sheet or full screen cover.
    @available(iOS 18, *)
    struct ShareSheet: UIViewControllerRepresentable {
        @Environment(\.modelContext) private var context
        let list: TodoList
        
        func makeUIViewController(context: Context) -> UIViewController {
            let vc = UIViewController()
            vc.view.backgroundColor = .clear
            
            Task {
                do {
                    let share = try await ShareController.createOrFetchShare(for: list, context: self.context)
                    let container = CKContainer.default()
                    let sharingController = UICloudSharingController(share: share, container: container)
                    sharingController.availablePermissions = [.allowPublic, .allowPrivate, .allowReadWrite]
                    sharingController.delegate = makeCoordinator()
                    
                    DispatchQueue.main.async {
                        vc.present(sharingController, animated: true)
                    }
                } catch {
                    // TODO: Handle error by showing an alert or fallback UI
                }
            }
            
            return vc
        }
        
        func updateUIViewController(_ uiViewController: UIViewController, context: Context) {
            // No update logic required.
        }
        
        func makeCoordinator() -> CloudSharingDelegate {
            CloudSharingDelegate()
        }
    }
    #endif
    
    #if os(macOS)
    /// A SwiftUI placeholder view shown on macOS until native sharing UI is implemented.
    ///
    /// Attempts to create or fetch the share but does not present any sharing UI yet.
    @available(macOS 15, *)
    struct ShareSheet: View {
        @Environment(\.modelContext) private var context
        let list: TodoList
        
        @State private var isCreatingShare = false
        @State private var errorMessage: String?
        
        var body: some View {
            VStack(spacing: 20) {
                if isCreatingShare {
                    ProgressView("Preparing Share...")
                } else if let errorMessage {
                    Text("Error: \(errorMessage)")
                        .foregroundColor(.red)
                } else {
                    Text("Sharing UI for macOS is coming soon.")
                        .font(.headline)
                    Text("You can share this TodoList via CloudKit after native UI is implemented.")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
            }
            .padding()
            .task {
                await createShare()
            }
        }
        
        private func createShare() async {
            isCreatingShare = true
            defer { isCreatingShare = false }
            
            do {
                // Attempt to create or fetch share to prepare for future sharing UI.
                _ = try await ShareController.createOrFetchShare(for: list, context: context)
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
    #endif
}


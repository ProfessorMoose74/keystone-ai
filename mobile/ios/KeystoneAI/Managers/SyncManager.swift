import Foundation
import Network

@MainActor
class SyncManager: ObservableObject {
    @Published var isSyncing = false
    @Published var lastSyncDate: Date?
    @Published var syncStatus = "Ready"

    private let apiService = APIService.shared
    private let coreDataManager = CoreDataManager.shared
    private var syncTimer: Timer?

    init() {
        loadLastSyncDate()
        setupPeriodicSync()
    }

    private func loadLastSyncDate() {
        lastSyncDate = UserDefaults.standard.object(forKey: "last_sync_date") as? Date
    }

    private func saveLastSyncDate(_ date: Date) {
        lastSyncDate = date
        UserDefaults.standard.set(date, forKey: "last_sync_date")
    }

    private func setupPeriodicSync() {
        // Sync every 5 minutes when connected
        syncTimer = Timer.scheduledTimer(withTimeInterval: 300, repeats: true) { [weak self] _ in
            Task {
                await self?.syncIfNeeded()
            }
        }
    }

    func syncIfNeeded() async {
        guard NetworkMonitor.shared.isConnected else { return }

        let lastSync = lastSyncDate ?? Date.distantPast
        let timeSinceLastSync = Date().timeIntervalSince(lastSync)

        // Sync if more than 5 minutes since last sync
        if timeSinceLastSync > 300 {
            await performSync()
        }
    }

    func performSync() async {
        guard !isSyncing else { return }

        isSyncing = true
        syncStatus = "Syncing..."

        do {
            // Sync conversations first
            await syncConversations()

            // Sync pending messages
            await syncPendingMessages()

            // Sync bookmarks
            await syncBookmarks()

            // Update sync date
            saveLastSyncDate(Date())
            syncStatus = "Synced"

        } catch {
            syncStatus = "Sync failed: \(error.localizedDescription)"
        }

        isSyncing = false

        // Reset status after 3 seconds
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
            if self.syncStatus.contains("Synced") || self.syncStatus.contains("failed") {
                self.syncStatus = "Ready"
            }
        }
    }

    private func syncConversations() async {
        do {
            // Get server conversations
            let serverConversations: [Conversation] = try await apiService.request(
                endpoint: "/chat/conversations",
                method: .GET
            )

            // Get local conversations
            let localConversations = await coreDataManager.getAllConversations()

            // Merge conversations
            for serverConv in serverConversations {
                if !localConversations.contains(where: { $0.id == serverConv.id }) {
                    await coreDataManager.saveConversation(serverConv)
                }
            }

            // Upload local-only conversations
            for localConv in localConversations {
                if localConv.id < 0 { // Negative IDs indicate local-only
                    // TODO: Upload to server
                }
            }

        } catch {
            print("Failed to sync conversations: \(error)")
        }
    }

    private func syncPendingMessages() async {
        let pendingMessages = await coreDataManager.getPendingMessages()

        for message in pendingMessages {
            do {
                // TODO: Upload message to server
                await coreDataManager.markMessageSynced(message.id)
            } catch {
                print("Failed to sync message \(message.id): \(error)")
            }
        }
    }

    private func syncBookmarks() async {
        do {
            // Get server bookmarks
            // let serverBookmarks: [Bookmark] = try await apiService.request(
            //     endpoint: "/bookmarks",
            //     method: .GET
            // )

            // Get local bookmarks
            let localBookmarks = await coreDataManager.getAllBookmarks()

            // Upload local bookmarks that aren't synced
            for bookmark in localBookmarks {
                if !bookmark.isSynced {
                    // TODO: Upload to server
                }
            }

        } catch {
            print("Failed to sync bookmarks: \(error)")
        }
    }

    func forcSync() async {
        await performSync()
    }

    deinit {
        syncTimer?.invalidate()
    }
}

// MARK: - Core Data Manager for Offline Storage
class CoreDataManager {
    static let shared = CoreDataManager()

    private init() {}

    // TODO: Implement Core Data stack for offline storage

    func getAllConversations() async -> [Conversation] {
        // TODO: Fetch from Core Data
        return []
    }

    func saveConversation(_ conversation: Conversation) async {
        // TODO: Save to Core Data
    }

    func getPendingMessages() async -> [Message] {
        // TODO: Get messages that need syncing
        return []
    }

    func markMessageSynced(_ messageId: Int) async {
        // TODO: Mark message as synced
    }

    func getAllBookmarks() async -> [Bookmark] {
        // TODO: Get all bookmarks
        return []
    }

    func saveBookmark(_ bookmark: Bookmark) async {
        // TODO: Save bookmark
    }
}

// MARK: - Bookmark Model
struct Bookmark: Identifiable {
    let id: Int
    let messageId: Int
    let conversationId: Int
    let title: String
    let content: String
    let tags: [String]
    let createdAt: Date
    let isSynced: Bool
}
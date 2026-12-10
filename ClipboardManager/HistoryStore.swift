import Foundation
import SwiftData

@Model
final class HistoryEntry {
    private(set) var id: UUID
    private(set) var text: String
    fileprivate var recency: Int64
    private var snapshotData: Data?

    var snapshot: ClipboardSnapshot {
        // Text histories created before snapshots have no stored representation data.
        guard let snapshotData else { return ClipboardSnapshot(text: text) }
        return (try? PropertyListDecoder().decode(ClipboardSnapshot.self, from: snapshotData))
            ?? ClipboardSnapshot(items: [])
    }

    fileprivate init(text: String, recency: Int64, snapshotData: Data) {
        id = UUID()
        self.text = text
        self.recency = recency
        self.snapshotData = snapshotData
    }
}

@MainActor
final class HistoryStore {
    private enum LimitError: Error {
        case unsupportedLimit
    }

    static let supportedLimits = [10, 100, 200]
    private static let limitKey = "historyLimit"

    private let context: ModelContext
    private let defaults: UserDefaults
    private(set) var limit: Int

    init(directory: URL, defaults: UserDefaults = .standard) throws {
        self.defaults = defaults
        let savedLimit = defaults.integer(forKey: Self.limitKey)
        limit = Self.supportedLimits.contains(savedLimit) ? savedLimit : 200
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let configuration = ModelConfiguration(
            url: directory.appendingPathComponent("History.store"),
            cloudKitDatabase: .none
        )
        let container = try ModelContainer(for: HistoryEntry.self, configurations: configuration)
        context = ModelContext(container)
        context.autosaveEnabled = false
    }

    func setLimit(_ limit: Int) throws {
        guard Self.supportedLimits.contains(limit) else {
            throw LimitError.unsupportedLimit
        }
        let excess = try entries().dropFirst(limit)
        if !excess.isEmpty {
            for entry in excess {
                context.delete(entry)
            }
            try saveChanges()
        }
        defaults.set(limit, forKey: Self.limitKey)
        self.limit = limit
    }

    func entries() throws -> [HistoryEntry] {
        try context.fetch(FetchDescriptor<HistoryEntry>(sortBy: [
            SortDescriptor(\.recency, order: .reverse)
        ]))
    }

    func capture(_ text: String) throws {
        try capture(ClipboardSnapshot(text: text))
    }

    func capture(_ snapshot: ClipboardSnapshot) throws {
        guard !snapshot.items.isEmpty else { return }
        let preview = snapshot.preview
        var ordered = try entries()
        let recency = (ordered.first?.recency ?? 0) + 1
        if let index = ordered.firstIndex(where: { $0.text == preview && $0.snapshot == snapshot }) {
            let existing = ordered.remove(at: index)
            existing.recency = recency
            ordered.insert(existing, at: 0)
        } else {
            let data = try PropertyListEncoder().encode(snapshot)
            let entry = HistoryEntry(text: preview, recency: recency, snapshotData: data)
            context.insert(entry)
            ordered.insert(entry, at: 0)
        }

        for entry in ordered.dropFirst(limit) {
            context.delete(entry)
        }
        try saveChanges()
    }

    private func saveChanges() throws {
        do {
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }
}

import Foundation
import SwiftUI
import AppKit
import Combine
import PDFKit

public struct RecentPdfItem: Identifiable, Codable, Equatable {
    public let id: UUID
    public let path: String
    public let name: String
    public let fileSizeString: String
    public var lastOpened: Date
    public var isStarred: Bool

    public var url: URL {
        URL(fileURLWithPath: path)
    }

    public var relativeTime: String {
        let seconds = Date().timeIntervalSince(lastOpened)
        if seconds < 60 {
            return "Just now"
        } else if seconds < 3600 {
            let minutes = Int(seconds / 60)
            return "\(minutes)m ago"
        } else if seconds < 86400 {
            let hours = Int(seconds / 3600)
            return "\(hours)h ago"
        } else {
            let formatter = DateFormatter()
            formatter.dateStyle = .medium
            formatter.timeStyle = .none
            return formatter.string(from: lastOpened)
        }
    }
}

public final class RecentFilesManager: ObservableObject {
    public static let shared = RecentFilesManager()

    private let storageKey = "offline_pdf_recent_files_v1"
    @Published public var recents: [RecentPdfItem] = []

    private init() {
        loadRecents()
        if recents.isEmpty {
            seedSampleRecents()
        }
    }

    public func loadRecents() {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let items = try? JSONDecoder().decode([RecentPdfItem].self, from: data) else {
            return
        }
        // Filter out files that no longer exist on disk
        self.recents = items.filter { FileManager.default.fileExists(atPath: $0.path) }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(recents) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }

    public func recordOpenedDocument(url: URL) {
        let path = url.path
        let name = url.deletingPathExtension().lastPathComponent

        // Compute file size
        var sizeStr = "Unknown"
        if let attrs = try? FileManager.default.attributesOfItem(atPath: path),
           let size = attrs[.size] as? Int64 {
            sizeStr = ByteCountFormatter.string(fromByteCount: size, countStyle: .file)
        }

        // Remove if existing
        var updated = recents.filter { $0.path != path }
        let existingStar = recents.first(where: { $0.path == path })?.isStarred ?? false

        let newItem = RecentPdfItem(
            id: UUID(),
            path: path,
            name: name,
            fileSizeString: sizeStr,
            lastOpened: Date(),
            isStarred: existingStar
        )

        // Insert at beginning
        updated.insert(newItem, at: 0)

        // Keep maximum configured recents (0–50, default 30)
        let maxRecents: Int
        if let configured = UserDefaults.standard.object(forKey: "emdoc_max_recent_files") as? Int {
            maxRecents = max(0, min(50, configured))
        } else {
            maxRecents = 30
        }
        if maxRecents == 0 {
            updated.removeAll()
        } else if updated.count > maxRecents {
            updated = Array(updated.prefix(maxRecents))
        }

        self.recents = updated
        save()
    }

    public func toggleStar(id: UUID) {
        if let idx = recents.firstIndex(where: { $0.id == id }) {
            recents[idx].isStarred.toggle()
            save()
        }
    }

    public func removeRecent(id: UUID) {
        recents.removeAll(where: { $0.id == id })
        save()
    }

    public func clearAllRecents() {
        recents.removeAll()
        save()
    }

    private func seedSampleRecents() {
        // Clean initial state for enterprise deployments; no hardcoded developer paths.
    }
}

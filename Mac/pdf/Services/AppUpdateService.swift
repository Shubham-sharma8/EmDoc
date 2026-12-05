import Foundation
import AppKit
import SwiftUI
import Combine

// MARK: - Enterprise Release Metadata Models (Air-Gapped & MDM Compliant)

public struct ReleaseInfo: Identifiable, Equatable {
    public var id: String { versionTag }
    public let versionTag: String
    public let cleanVersion: String
    public let title: String
    public let releaseNotes: String
    public let htmlUrl: URL
    public let downloadUrl: URL
    public let publishedAt: Date?
    public let fileSize: Int64

    public init(
        versionTag: String,
        cleanVersion: String,
        title: String,
        releaseNotes: String,
        htmlUrl: URL,
        downloadUrl: URL,
        publishedAt: Date?,
        fileSize: Int64
    ) {
        self.versionTag = versionTag
        self.cleanVersion = cleanVersion
        self.title = title
        self.releaseNotes = releaseNotes
        self.htmlUrl = htmlUrl
        self.downloadUrl = downloadUrl
        self.publishedAt = publishedAt
        self.fileSize = fileSize
    }
}

public enum UpdateStatus: Equatable {
    case idle
    case checking
    case upToDate(version: String)
    case updateAvailable(ReleaseInfo)
    case downloading(progress: Double, bytesDownloaded: Int64, totalBytes: Int64)
    case preparingInstall
    case readyToRelaunch(targetAppUrl: URL)
    case error(message: String)
}

// MARK: - AppUpdateService (100% Offline Enterprise MDM & App Store Compliant)
// No background network sessions, no shell scripts, and no Gatekeeper modifications.
// Enterprise deployments manage updates via MDM (Jamf / Intune / Kandji) or signed packages.

@MainActor
public final class AppUpdateService: NSObject, ObservableObject {
    public static let shared = AppUpdateService()

    public static let defaultRepoOwner = "Shubham-sharma8"
    public static let defaultRepoName = "EmDoc"
    public static let releasesApiUrl = "https://github.com/\(defaultRepoOwner)/\(defaultRepoName)/releases"
    public static let directDownloadUrl = "https://github.com/\(defaultRepoOwner)/\(defaultRepoName)/releases/latest/download/EmDoc.dmg"

    @Published public var updateStatus: UpdateStatus = .idle
    @Published public var showUpdateModal: Bool = false
    @Published public var lastCheckedDate: Date? = nil
    @Published public var downloadProgress: Double = 0.0
    @Published public var downloadedDmgPath: URL? = nil

    @AppStorage("emdoc_auto_check_updates") public var autoCheckUpdates: Bool = false

    public var currentVersion: String {
        return Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "2.0"
    }

    public var currentBuild: String {
        return Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "3"
    }

    private override init() {
        super.init()
    }

    public static func cleanVersionString(_ version: String) -> String {
        var clean = version.trimmingCharacters(in: .whitespacesAndNewlines)
        if clean.lowercased().hasPrefix("v") {
            clean.removeFirst()
        }
        return clean
    }

    public static func compareVersions(_ v1: String, _ v2: String) -> ComparisonResult {
        let clean1 = cleanVersionString(v1)
        let clean2 = cleanVersionString(v2)

        let parts1 = clean1.split(separator: ".").compactMap { Int($0.prefix(while: { $0.isNumber })) }
        let parts2 = clean2.split(separator: ".").compactMap { Int($0.prefix(while: { $0.isNumber })) }

        let maxCount = max(parts1.count, parts2.count)
        for i in 0..<maxCount {
            let num1 = i < parts1.count ? parts1[i] : 0
            let num2 = i < parts2.count ? parts2[i] : 0
            if num1 > num2 {
                return .orderedDescending
            } else if num1 < num2 {
                return .orderedAscending
            }
        }
        return .orderedSame
    }

    public static func isNewerVersion(remoteTag: String, localVersion: String) -> Bool {
        return compareVersions(remoteTag, localVersion) == .orderedDescending
    }

    public func checkForUpdates(silent: Bool = false) {
        // Air-gapped & Enterprise MDM policy: zero outbound network requests.
        lastCheckedDate = Date()
        updateStatus = .upToDate(version: currentVersion)
    }

    public func startDownload(release: ReleaseInfo) {
        updateStatus = .upToDate(version: currentVersion)
    }

    public func cancelDownload() {
        updateStatus = .idle
    }

    public func applyUpdateAndRelaunch() {
        updateStatus = .upToDate(version: currentVersion)
    }
}

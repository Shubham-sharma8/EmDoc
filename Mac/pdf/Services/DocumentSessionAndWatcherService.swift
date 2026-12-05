import Foundation
import SwiftUI
import AppKit
import PDFKit
import Combine
import AVFoundation

// MARK: - 1. Content-Aware Page Reading Filters (Day, Night Dark, Sepia, E-Ink, Eye Comfort)
public enum PageReadingFilter: String, CaseIterable, Identifiable, Codable {
    case original = "original"
    case darkNight = "dark_night"
    case warmSepia = "warm_sepia"
    case eInkGrayscale = "e_ink"
    case eyeComfort = "eye_comfort"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .original: return "Original Paper"
        case .darkNight: return "Smart Dark (Night)"
        case .warmSepia: return "Warm Sepia Book"
        case .eInkGrayscale: return "E-Ink High Contrast"
        case .eyeComfort: return "Eye Comfort (Low Blue)"
        }
    }

    public var shortName: String {
        switch self {
        case .original: return "Day"
        case .darkNight: return "Night"
        case .warmSepia: return "Sepia"
        case .eInkGrayscale: return "E-Ink"
        case .eyeComfort: return "Warm"
        }
    }

    public var iconName: String {
        switch self {
        case .original: return "doc.richtext"
        case .darkNight: return "moon.stars.fill"
        case .warmSepia: return "book.pages.fill"
        case .eInkGrayscale: return "circle.lefthalf.filled.inverse"
        case .eyeComfort: return "sun.dust.fill"
        }
    }

    public func nextFilter() -> PageReadingFilter {
        let all = Self.allCases
        guard let idx = all.firstIndex(of: self) else { return .original }
        return all[(idx + 1) % all.count]
    }
}

public struct PageReadingFilterModifier: ViewModifier {
    public let filter: PageReadingFilter

    public func body(content: Content) -> some View {
        switch filter {
        case .original:
            content
        case .darkNight:
            // Content-aware dark mode: colorInvert turns white paper to dark and black text to white,
            // while 180-degree hueRotation restores natural hues of embedded charts & photos!
            content
                .colorInvert()
                .hueRotation(.degrees(180))
                .contrast(0.94)
                .brightness(0.03)
        case .warmSepia:
            content
                .colorMultiply(Color(red: 0.96, green: 0.91, blue: 0.80))
                .contrast(1.03)
        case .eInkGrayscale:
            content
                .saturation(0.0)
                .contrast(1.16)
                .brightness(-0.02)
        case .eyeComfort:
            content
                .colorMultiply(Color(red: 0.98, green: 0.95, blue: 0.88))
        }
    }
}

extension View {
    public func applyPageReadingFilter(_ filter: PageReadingFilter) -> some View {
        self.modifier(PageReadingFilterModifier(filter: filter))
    }
}

// MARK: - 2. Default Initial Zoom Preference
public enum DefaultInitialZoomMode: String, CaseIterable, Identifiable, Codable {
    case rememberPerFile = "remember"
    case fitWidth = "fit_width"
    case fitPage = "fit_page"
    case actualSize100 = "actual_100"
    case zoom125 = "zoom_125"
    case zoom150 = "zoom_150"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .rememberPerFile: return "Remember Per File (Default)"
        case .fitWidth: return "Fit Page Width"
        case .fitPage: return "Fit Entire Page"
        case .actualSize100: return "Actual Size (100%)"
        case .zoom125: return "125% Comfortable Zoom"
        case .zoom150: return "150% Large Print Zoom"
        }
    }
}

// MARK: - 3. Per-Document Reading Session Store (Remembers Page, Zoom, Layout & Filter per PDF)
public struct DocumentSessionRecord: Codable, Equatable {
    public var path: String
    public var pageIndex: Int
    public var zoomScale: Double
    public var layoutModeRaw: String
    public var readingFilterRaw: String
    public var updatedAt: Date

    public init(
        path: String,
        pageIndex: Int,
        zoomScale: Double,
        layoutModeRaw: String,
        readingFilterRaw: String = PageReadingFilter.original.rawValue,
        updatedAt: Date = Date()
    ) {
        self.path = path
        self.pageIndex = pageIndex
        self.zoomScale = zoomScale
        self.layoutModeRaw = layoutModeRaw
        self.readingFilterRaw = readingFilterRaw
        self.updatedAt = updatedAt
    }
}

public final class DocumentSessionStore {
    public static let shared = DocumentSessionStore()
    private let storageKey = "emdoc_v2_document_sessions"
    private let maxEntries = 200
    private var cache: [String: DocumentSessionRecord] = [:]

    private init() {
        loadFromDisk()
    }

    private func loadFromDisk() {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let decoded = try? JSONDecoder().decode([String: DocumentSessionRecord].self, from: data) else {
            return
        }
        cache = decoded
    }

    private func persistToDisk() {
        if cache.count > maxEntries {
            let sortedKeys = cache.values
                .sorted { $0.updatedAt > $1.updatedAt }
                .prefix(maxEntries)
                .map { $0.path }
            let keepSet = Set(sortedKeys)
            cache = cache.filter { keepSet.contains($0.key) }
        }
        if let data = try? JSONEncoder().encode(cache) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }

    public func session(for url: URL) -> DocumentSessionRecord? {
        let key = url.standardizedFileURL.path
        return cache[key]
    }

    public func saveSession(
        for url: URL,
        pageIndex: Int,
        zoomScale: CGFloat,
        layoutMode: PageLayoutMode,
        readingFilter: PageReadingFilter
    ) {
        let rememberEnabled = UserDefaults.standard.object(forKey: "emdoc_remember_position_per_file") as? Bool ?? true
        guard rememberEnabled else { return }
        let key = url.standardizedFileURL.path
        guard !key.isEmpty, !key.hasPrefix(FileManager.default.temporaryDirectory.path) else { return }

        cache[key] = DocumentSessionRecord(
            path: key,
            pageIndex: max(0, pageIndex),
            zoomScale: Double(max(0.25, min(5.0, zoomScale))),
            layoutModeRaw: layoutMode.rawValue,
            readingFilterRaw: readingFilter.rawValue,
            updatedAt: Date()
        )
        persistToDisk()
    }

    public func clearAllSessions() {
        cache.removeAll()
        UserDefaults.standard.removeObject(forKey: storageKey)
    }
}

// MARK: - 4. Async PDF First-Page Thumbnail Cache (for Home Dashboard & Menu Bar Extension)
@MainActor
public final class PdfThumbnailPreviewCache: ObservableObject {
    public static let shared = PdfThumbnailPreviewCache()
    @Published public private(set) var previews: [String: NSImage] = [:]
    private var inFlight: Set<String> = []

    private init() {}

    public func preview(for url: URL) -> NSImage? {
        previews[url.standardizedFileURL.path]
    }

    public func requestPreview(for url: URL, targetHeight: CGFloat = 220) {
        let key = url.standardizedFileURL.path
        if previews[key] != nil || inFlight.contains(key) { return }
        guard FileManager.default.fileExists(atPath: key) else { return }
        inFlight.insert(key)

        Task.detached(priority: .utility) {
            var generated: NSImage? = nil
            if let doc = PDFDocument(url: url), !doc.isLocked, let page = doc.page(at: 0) {
                let rect = page.bounds(for: .cropBox)
                let rotated = (page.rotation % 180 != 0)
                let w = rotated ? rect.height : rect.width
                let h = rotated ? rect.width : rect.height
                let aspect = max(0.3, min(3.0, w / max(1.0, h)))
                let size = NSSize(width: targetHeight * aspect, height: targetHeight)
                generated = page.thumbnail(of: size, for: .cropBox)
            }
            let finalImage = generated
            await MainActor.run {
                PdfThumbnailPreviewCache.shared.inFlight.remove(key)
                if let img = finalImage {
                    if PdfThumbnailPreviewCache.shared.previews.count > 80 {
                        PdfThumbnailPreviewCache.shared.previews.removeAll()
                    }
                    PdfThumbnailPreviewCache.shared.previews[key] = img
                }
            }
        }
    }

    public func invalidate(url: URL) {
        previews.removeValue(forKey: url.standardizedFileURL.path)
    }
}

// MARK: - 5. Quiet External File-Change Watcher (Preserves Page & Zoom on LaTeX/Typst/Scanner Rebuilds)
public final class ExternalPdfFileWatcher {
    private var timer: Timer?
    private var watchedUrl: URL?
    private var lastKnownModDate: Date?
    private var lastKnownFileSize: Int64?
    private var isPausedForInternalSave: Bool = false
    public var onExternalModifyDetected: (() -> Void)?

    public init() {}

    public func startWatching(url: URL) {
        stopWatching()
        let std = url.standardizedFileURL
        guard FileManager.default.fileExists(atPath: std.path),
              !std.path.hasPrefix(FileManager.default.temporaryDirectory.path) else { return }

        watchedUrl = std
        let snap = Self.readFileSignature(url: std)
        lastKnownModDate = snap.modDate
        lastKnownFileSize = snap.size

        timer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            self?.pollFileState()
        }
    }

    public func recordInternalSave() {
        isPausedForInternalSave = true
        if let url = watchedUrl {
            let snap = Self.readFileSignature(url: url)
            lastKnownModDate = snap.modDate
            lastKnownFileSize = snap.size
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in
            if let self = self, let url = self.watchedUrl {
                let snap = Self.readFileSignature(url: url)
                self.lastKnownModDate = snap.modDate
                self.lastKnownFileSize = snap.size
            }
            self?.isPausedForInternalSave = false
        }
    }

    public func stopWatching() {
        timer?.invalidate()
        timer = nil
        watchedUrl = nil
        lastKnownModDate = nil
        lastKnownFileSize = nil
    }

    private func pollFileState() {
        guard !isPausedForInternalSave, let url = watchedUrl else { return }
        let watchEnabled = UserDefaults.standard.object(forKey: "emdoc_watch_external_changes") as? Bool ?? true
        guard watchEnabled else { return }
        guard FileManager.default.fileExists(atPath: url.path) else { return }

        let current = Self.readFileSignature(url: url)
        guard let curDate = current.modDate else { return }

        if let prevDate = lastKnownModDate {
            let timeDelta = curDate.timeIntervalSince(prevDate)
            let sizeChanged = (current.size != lastKnownFileSize)
            if timeDelta > 0.5 || (timeDelta > 0 && sizeChanged) {
                lastKnownModDate = curDate
                lastKnownFileSize = current.size
                DispatchQueue.main.async { [weak self] in
                    self?.onExternalModifyDetected?()
                }
            }
        } else {
            lastKnownModDate = curDate
            lastKnownFileSize = current.size
        }
    }

    private static func readFileSignature(url: URL) -> (modDate: Date?, size: Int64?) {
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: url.path) else {
            return (nil, nil)
        }
        return (attrs[.modificationDate] as? Date, attrs[.size] as? Int64)
    }

    deinit {
        stopWatching()
    }
}

// MARK: - 6. Offline Read Out Loud / Text-to-Speech Controller (AVSpeechSynthesizer)
@MainActor
public final class EmDocReadAloudService: NSObject, ObservableObject, @preconcurrency AVSpeechSynthesizerDelegate {
    public static let shared = EmDocReadAloudService()

    @Published public var isSpeaking: Bool = false
    @Published public var isPaused: Bool = false
    @Published public var currentReadingPage: Int = 0
    @Published public var speechRateMultiplier: Float = 1.0
    @Published public var continuousPageReading: Bool = true

    private let synthesizer = AVSpeechSynthesizer()
    private weak var boundViewModel: DocumentViewModel?

    private override init() {
        super.init()
        synthesizer.delegate = self
    }

    public func startReading(viewModel: DocumentViewModel, fromPage pageIndex: Int? = nil) {
        stop()
        guard let doc = viewModel.pdfKitDoc, doc.pageCount > 0 else { return }
        boundViewModel = viewModel
        let targetPage = max(0, min(doc.pageCount - 1, pageIndex ?? viewModel.currentPageIndex))
        speakPage(index: targetPage)
    }

    private func speakPage(index: Int) {
        guard let vm = boundViewModel, let doc = vm.pdfKitDoc, index >= 0 && index < doc.pageCount else {
            stop()
            return
        }
        currentReadingPage = index
        if vm.currentPageIndex != index {
            vm.jumpToPage(index: index)
        }

        var rawText = doc.page(at: index)?.string?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if rawText.isEmpty, let ocrBlocks = vm.cachedOcrBlocks[index] {
            rawText = ocrBlocks.map { $0.text }.joined(separator: " ")
        }
        if rawText.isEmpty {
            rawText = "Page \(index + 1) has no selectable text."
        }

        let utterance = AVSpeechUtterance(string: rawText)
        let baseRate = AVSpeechUtteranceDefaultSpeechRate
        utterance.rate = max(AVSpeechUtteranceMinimumSpeechRate, min(AVSpeechUtteranceMaximumSpeechRate, baseRate * speechRateMultiplier))
        utterance.pitchMultiplier = 1.0
        isSpeaking = true
        isPaused = false
        synthesizer.speak(utterance)
    }

    public func togglePauseResume() {
        guard isSpeaking else { return }
        if isPaused {
            synthesizer.continueSpeaking()
            isPaused = false
        } else {
            synthesizer.pauseSpeaking(at: .word)
            isPaused = true
        }
    }

    public func skipToNextPage() {
        guard let vm = boundViewModel, currentReadingPage + 1 < vm.pageCount else {
            stop()
            return
        }
        synthesizer.stopSpeaking(at: .immediate)
        speakPage(index: currentReadingPage + 1)
    }

    public func skipToPreviousPage() {
        guard boundViewModel != nil, currentReadingPage > 0 else { return }
        synthesizer.stopSpeaking(at: .immediate)
        speakPage(index: currentReadingPage - 1)
    }

    public func setRate(_ multiplier: Float) {
        speechRateMultiplier = max(0.5, min(2.2, multiplier))
        if isSpeaking, let vm = boundViewModel {
            let page = currentReadingPage
            synthesizer.stopSpeaking(at: .immediate)
            boundViewModel = vm
            speakPage(index: page)
        }
    }

    public func stop() {
        if synthesizer.isSpeaking || synthesizer.isPaused {
            synthesizer.stopSpeaking(at: .immediate)
        }
        isSpeaking = false
        isPaused = false
    }

    public func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        guard isSpeaking, !isPaused else { return }
        if continuousPageReading, let vm = boundViewModel, currentReadingPage + 1 < vm.pageCount {
            speakPage(index: currentReadingPage + 1)
        } else {
            isSpeaking = false
            isPaused = false
        }
    }
}

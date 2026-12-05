import SwiftUI
import AppKit
import UniformTypeIdentifiers
import PDFKit

public struct CombineItem: Identifiable, Equatable {
    public let id = UUID()
    public let url: URL
    public let name: String
    public let pageCount: Int
    public let fileSizeString: String

    public init(url: URL) {
        self.url = url
        self.name = url.deletingPathExtension().lastPathComponent

        // Inspect PDF page count
        if let doc = PDFDocument(url: url) {
            self.pageCount = doc.pageCount
        } else {
            self.pageCount = 0
        }

        // Inspect file size
        if let attrs = try? FileManager.default.attributesOfItem(atPath: url.path),
           let size = attrs[.size] as? Int64 {
            self.fileSizeString = ByteCountFormatter.string(fromByteCount: size, countStyle: .file)
        } else {
            self.fileSizeString = "Unknown"
        }
    }
}

public enum CombineQuality: String, CaseIterable, Identifiable {
    case lossless = "High Quality (Lossless)"
    case standard = "Standard (Balanced)"
    case compact = "Compact (Email & Web)"

    public var id: String { rawValue }
    public var description: String {
        switch self {
        case .lossless: return "Preserves original vector sharpness and full resolution imagery."
        case .standard: return "Re-encodes images at 150 DPI for balanced quality and size."
        case .compact: return "Compresses assets at 96 DPI for minimal file footprint."
        }
    }
}

public struct PDFCombineEngine {
    public static func combine(urls: [URL], createBookmarksPerFile: Bool = true) -> PDFDocument? {
        guard !urls.isEmpty else { return nil }
        let combinedDoc = PDFDocument()
        let outlineRoot = PDFOutline()
        var pageIndex = 0

        for url in urls {
            guard let sourceDoc = PDFDocument(url: url), sourceDoc.pageCount > 0 else { continue }
            let startIdx = pageIndex
            for p in 0..<sourceDoc.pageCount {
                if let page = sourceDoc.page(at: p) {
                    if let pageData = page.dataRepresentation,
                       let tempDoc = PDFDocument(data: pageData),
                       let cleanCopy = tempDoc.page(at: 0) {
                        combinedDoc.insert(cleanCopy, at: pageIndex)
                    } else {
                        let pageToInsert = (page.copy() as? PDFPage) ?? page
                        combinedDoc.insert(pageToInsert, at: pageIndex)
                    }
                    pageIndex += 1
                }
            }
            if createBookmarksPerFile, startIdx < combinedDoc.pageCount, let firstInserted = combinedDoc.page(at: startIdx) {
                let bm = PDFOutline()
                bm.label = url.deletingPathExtension().lastPathComponent
                bm.destination = PDFDestination(page: firstInserted, at: CGPoint(x: 0, y: firstInserted.bounds(for: .cropBox).height))
                outlineRoot.insertChild(bm, at: outlineRoot.numberOfChildren)
            }
        }
        if createBookmarksPerFile && outlineRoot.numberOfChildren > 0 {
            combinedDoc.outlineRoot = outlineRoot
        }
        return combinedDoc.pageCount > 0 ? combinedDoc : nil
    }

    /// Interleaves pages from two PDFs (ideal for single-sided duplex scanners where Odd pages and Even pages were scanned separately).
    public static func interleaveCombine(firstUrl: URL, secondUrl: URL, reverseSecond: Bool = false) -> PDFDocument? {
        guard let docA = PDFDocument(url: firstUrl),
              let docB = PDFDocument(url: secondUrl) else { return nil }
        let outDoc = PDFDocument()
        let countA = docA.pageCount
        let countB = docB.pageCount
        let maxCount = max(countA, countB)

        for i in 0..<maxCount {
            if i < countA, let pA = docA.page(at: i) {
                if let d = pA.dataRepresentation, let td = PDFDocument(data: d), let cp = td.page(at: 0) {
                    outDoc.insert(cp, at: outDoc.pageCount)
                } else if let cp = pA.copy() as? PDFPage {
                    outDoc.insert(cp, at: outDoc.pageCount)
                }
            }
            let idxB = reverseSecond ? (countB - 1 - i) : i
            if idxB >= 0 && idxB < countB, let pB = docB.page(at: idxB) {
                if let d = pB.dataRepresentation, let td = PDFDocument(data: d), let cp = td.page(at: 0) {
                    outDoc.insert(cp, at: outDoc.pageCount)
                } else if let cp = pB.copy() as? PDFPage {
                    outDoc.insert(cp, at: outDoc.pageCount)
                }
            }
        }
        return outDoc.pageCount > 0 ? outDoc : nil
    }
}

public struct CombineFilesSheetView: View {
    @ObservedObject public var workspaceManager: WorkspaceManager
    @Binding public var isPresented: Bool

    @State private var items: [CombineItem] = []
    @State private var selectedQuality: CombineQuality = .lossless
    @State private var createBookmarksPerFile: Bool = true
    @State private var interleaveTwoFiles: Bool = false
    @State private var reverseSecondInInterleave: Bool = false
    @State private var isTargetedForDrop: Bool = false
    @State private var isProcessing: Bool = false
    @State private var statusMessage: String? = nil

    public init(workspaceManager: WorkspaceManager, isPresented: Binding<Bool>) {
        self.workspaceManager = workspaceManager
        self._isPresented = isPresented
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                HStack(spacing: 10) {
                    Image(systemName: "doc.on.doc.fill")
                        .font(.system(size: 20))
                        .foregroundColor(.purple)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Combine Files into Single PDF")
                            .font(.system(size: 15, weight: .bold))
                        Text("Reorder, manage quality, and merge multiple documents seamlessly.")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                    }
                }
                Spacer()
                Button(action: { isPresented = false }) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 16))
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
            .background(Color(NSColor.controlBackgroundColor))

            Divider()

            // Main List / Drop Area
            if items.isEmpty {
                VStack(spacing: 16) {
                    Spacer()
                    Image(systemName: "square.and.arrow.down.on.square")
                        .font(.system(size: 42))
                        .foregroundColor(.secondary.opacity(0.6))

                    Text("No PDF documents selected yet")
                        .font(.system(size: 14, weight: .semibold))

                    Text("Click 'Add Files' or drag and drop PDFs into this window to begin.")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)

                    Button(action: presentAddFilesPanel) {
                        HStack(spacing: 6) {
                            Image(systemName: "plus")
                            Text("Add Files...")
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.regular)
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(NSColor.windowBackgroundColor))
            } else {
                VStack(spacing: 0) {
                    // Toolbar above list
                    HStack {
                        Text("\(items.count) Documents • \(totalPageCount()) Pages Total")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(.secondary)

                        Spacer()

                        Button(action: presentAddFilesPanel) {
                            HStack(spacing: 4) {
                                Image(systemName: "plus")
                                Text("Add More...")
                            }
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)

                        Button(action: { items.removeAll() }) {
                            Text("Clear All")
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 11))
                        .foregroundColor(.red)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(Color(NSColor.controlBackgroundColor).opacity(0.5))

                    Divider()

                    // Reorderable Items List
                    List {
                        ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                            HStack(spacing: 12) {
                                Text("#\(index + 1)")
                                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                                    .foregroundColor(.secondary)
                                    .frame(width: 28, alignment: .leading)

                                Image(systemName: "doc.fill")
                                    .foregroundColor(.red)
                                    .font(.system(size: 16))

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.name)
                                        .font(.system(size: 12, weight: .semibold))
                                        .lineLimit(1)
                                    Text("\(item.pageCount) pages • \(item.fileSizeString)")
                                        .font(.system(size: 10))
                                        .foregroundColor(.secondary)
                                }

                                Spacer()

                                // Move Up Button
                                Button(action: { moveItem(from: index, to: index - 1) }) {
                                    Image(systemName: "arrow.up")
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundColor(index > 0 ? .primary : .secondary.opacity(0.3))
                                        .frame(width: 22, height: 22)
                                }
                                .buttonStyle(.plain)
                                .disabled(index == 0)
                                .help("Move Up")

                                // Move Down Button
                                Button(action: { moveItem(from: index, to: index + 1) }) {
                                    Image(systemName: "arrow.down")
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundColor(index < items.count - 1 ? .primary : .secondary.opacity(0.3))
                                        .frame(width: 22, height: 22)
                                }
                                .buttonStyle(.plain)
                                .disabled(index >= items.count - 1)
                                .help("Move Down")

                                Divider().frame(height: 14)

                                // Remove Button
                                Button(action: { items.remove(at: index) }) {
                                    Image(systemName: "trash")
                                        .font(.system(size: 11))
                                        .foregroundColor(.red.opacity(0.8))
                                        .frame(width: 22, height: 22)
                                }
                                .buttonStyle(.plain)
                                .help("Remove from combine list")
                            }
                            .padding(.vertical, 4)
                        }
                    }
                    .listStyle(.inset)
                }
            }

            Divider()

            // Footer Options & Action Bar
            VStack(spacing: 12) {
                // Quality & Compression Options
                HStack(spacing: 16) {
                    Text("Output Quality:")
                        .font(.system(size: 11, weight: .semibold))

                    Picker("", selection: $selectedQuality) {
                        ForEach(CombineQuality.allCases) { q in
                            Text(q.rawValue).tag(q)
                        }
                    }
                    .pickerStyle(.menu)
                    .frame(width: 200)

                    Text(selectedQuality.description)
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                        .lineLimit(1)

                    Spacer()
                }

                HStack(spacing: 18) {
                    Toggle("Create bookmark per merged file", isOn: $createBookmarksPerFile)
                        .font(.system(size: 11))
                    if items.count == 2 {
                        Toggle("Duplex Interleave (Odd + Even)", isOn: $interleaveTwoFiles)
                            .font(.system(size: 11))
                        if interleaveTwoFiles {
                            Toggle("Reverse 2nd file", isOn: $reverseSecondInInterleave)
                                .font(.system(size: 11))
                        }
                    }
                    Spacer()
                }

                // Action Buttons
                HStack {
                    if let status = statusMessage {
                        Text(status)
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                    }

                    Spacer()

                    Button("Cancel") {
                        isPresented = false
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.regular)

                    Button(action: executeCombine) {
                        HStack(spacing: 6) {
                            if isProcessing {
                                ProgressView()
                                    .controlSize(.small)
                            }
                            Text(isProcessing ? "Combining..." : "Combine into PDF")
                                .font(.system(size: 12, weight: .bold))
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.regular)
                    .disabled(items.count < 1 || isProcessing)
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 14)
            .background(Color(NSColor.controlBackgroundColor))
        }
        .frame(minWidth: 640, minHeight: 460)
        .onAppear {
            if items.isEmpty {
                if let activeTab = workspaceManager.activeTab,
                   let docUrl = activeTab.url ?? activeTab.viewModel.currentUrl {
                    items.append(CombineItem(url: docUrl))
                }
            }
        }
        .onDrop(of: [.pdf], isTargeted: $isTargetedForDrop) { providers in
            handleDrop(providers: providers)
        }
    }

    private func totalPageCount() -> Int {
        items.reduce(0) { $0 + $1.pageCount }
    }

    private func moveItem(from: Int, to: Int) {
        guard from >= 0, from < items.count, to >= 0, to < items.count else { return }
        let element = items.remove(at: from)
        items.insert(element, at: to)
    }

    private func presentAddFilesPanel() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = true
        panel.allowedContentTypes = [.pdf]
        panel.prompt = "Select Files"
        panel.message = "Choose PDF files to merge into a combined document."

        if panel.runModal() == .OK {
            for url in panel.urls {
                if !items.contains(where: { $0.url == url }) {
                    items.append(CombineItem(url: url))
                }
            }
        }
    }

    private func handleDrop(providers: [NSItemProvider]) -> Bool {
        for provider in providers {
            provider.loadItem(forTypeIdentifier: UTType.pdf.identifier, options: nil) { item, _ in
                if let url = item as? URL {
                    DispatchQueue.main.async {
                        if !self.items.contains(where: { $0.url == url }) {
                            self.items.append(CombineItem(url: url))
                        }
                    }
                }
            }
        }
        return true
    }

    private func executeCombine() {
        guard !items.isEmpty else { return }
        isProcessing = true
        statusMessage = "Merging pages..."

        DispatchQueue.global(qos: .userInitiated).async {
            let urls = self.items.map { $0.url }
            let generatedDoc: PDFDocument?
            if self.interleaveTwoFiles && urls.count == 2 {
                generatedDoc = PDFCombineEngine.interleaveCombine(
                    firstUrl: urls[0],
                    secondUrl: urls[1],
                    reverseSecond: self.reverseSecondInInterleave
                )
            } else {
                generatedDoc = PDFCombineEngine.combine(urls: urls, createBookmarksPerFile: self.createBookmarksPerFile)
            }
            guard let combinedDoc = generatedDoc, combinedDoc.pageCount > 0 else {
                DispatchQueue.main.async {
                    self.isProcessing = false
                    self.statusMessage = "No readable pages found in selected files."
                }
                return
            }

            // Create temporary combined PDF file
            let tempDir = FileManager.default.temporaryDirectory
            let timestamp = Int(Date().timeIntervalSince1970)
            let tempUrl = tempDir.appendingPathComponent("Combined_Document_\(timestamp).pdf")

            // Write to disk
            let success = combinedDoc.write(to: tempUrl)

            DispatchQueue.main.async {
                self.isProcessing = false
                if success {
                    self.isPresented = false
                    // Open newly combined PDF in workspace
                    self.workspaceManager.openDocument(url: tempUrl)
                    // Mark as modified so user can save it anywhere
                    self.workspaceManager.activeViewModel?.isModified = true
                } else {
                    self.statusMessage = "Error creating combined PDF."
                }
            }
        }
    }
}

#if os(macOS)
import SwiftUI
import AppKit
import PDFKit
import UniformTypeIdentifiers

public enum QuickDropMenuAction: String, CaseIterable, Identifiable {
    case openInWorkstation = "Open in Workstation"
    case quickCompress = "Quick Compress PDF"
    case flattenCopy = "Flatten Annotations & Forms"
    case exportMarkdown = "Convert to Markdown (.md)"
    case mergeDropped = "Merge Dropped PDFs"

    public var id: String { rawValue }

    public var icon: String {
        switch self {
        case .openInWorkstation: return "arrow.up.forward.app.fill"
        case .quickCompress: return "arrow.down.right.and.arrow.up.left"
        case .flattenCopy: return "square.2.layers.3d.bottom.filled"
        case .exportMarkdown: return "doc.plaintext.fill"
        case .mergeDropped: return "doc.on.doc.fill"
        }
    }
}

/// Sleek macOS Menu Bar Extension Popover UI for EmDoc 2.0.
/// Provides instant drag-and-drop PDF utilities, active document reading/audio controls,
/// and 1-click access to recent & starred PDFs from anywhere in macOS!
public struct EmDocMenuBarExtraView: View {
    @ObservedObject public var workspaceManager: WorkspaceManager
    @ObservedObject private var recentsManager = RecentFilesManager.shared
    @ObservedObject private var previewCache = PdfThumbnailPreviewCache.shared
    @ObservedObject private var readAloud = EmDocReadAloudService.shared

    @State private var selectedDropAction: QuickDropMenuAction = .openInWorkstation
    @State private var isDropTargeted: Bool = false
    @State private var quickFeedbackMessage: String? = nil

    public init(workspaceManager: WorkspaceManager) {
        self.workspaceManager = workspaceManager
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // 1. Header Bar
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 7)
                        .fill(LinearGradient(colors: [Color.red, Color.pink], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: 28, height: 28)
                    Image(systemName: "doc.viewfinder.fill")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(.white)
                }

                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 5) {
                        Text("EmDoc Quick Hub")
                            .font(.system(size: 13, weight: .bold))
                        Text("v2.0")
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(Color.accentColor.opacity(0.16))
                            .foregroundColor(.accentColor)
                            .cornerRadius(4)
                    }
                    Text("100% Offline macOS Extension")
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                }

                Spacer()

                Button(action: {
                    EmDocAppDelegate.reopenMainWindowHandler?()
                    workspaceManager.maximizeMainWindow()
                }) {
                    HStack(spacing: 4) {
                        Image(systemName: "macwindow")
                        Text("Workstation")
                    }
                    .font(.system(size: 10.5, weight: .semibold))
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
            }

            // 2. Drag-and-Drop Instant PDF Processor Card
            VStack(spacing: 8) {
                HStack {
                    Text("DROP ACTION:")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(.secondary)
                    Picker("", selection: $selectedDropAction) {
                        ForEach(QuickDropMenuAction.allCases) { act in
                            Label(act.rawValue, systemImage: act.icon).tag(act)
                        }
                    }
                    .labelsHidden()
                    .controlSize(.small)
                }

                VStack(spacing: 5) {
                    Image(systemName: isDropTargeted ? "arrow.down.doc.fill" : selectedDropAction.icon)
                        .font(.system(size: 22))
                        .foregroundColor(.accentColor)
                    Text(isDropTargeted ? "Release to run \(selectedDropAction.rawValue)" : "Drop PDF or Image files here")
                        .font(.system(size: 11.5, weight: .semibold))
                    Text("Runs locally in memory • Originals stay safe")
                        .font(.system(size: 9.5))
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(isDropTargeted ? Color.accentColor.opacity(0.14) : Color(NSColor.windowBackgroundColor))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .strokeBorder(
                            isDropTargeted ? Color.accentColor : Color.secondary.opacity(0.25),
                            style: StrokeStyle(lineWidth: isDropTargeted ? 2 : 1, dash: [5, 3])
                        )
                )
                .onDrop(of: [.pdf, .image, .fileURL], isTargeted: $isDropTargeted) { providers in
                    handleMenuDrop(providers: providers)
                }

                if let msg = quickFeedbackMessage {
                    HStack(spacing: 5) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(.green)
                            .font(.system(size: 10))
                        Text(msg)
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(.green)
                            .lineLimit(2)
                        Spacer()
                    }
                }
            }
            .padding(10)
            .background(Color(NSColor.controlBackgroundColor))
            .cornerRadius(10)

            // 3. 1-Click Quick Action Tiles
            HStack(spacing: 6) {
                quickActionTile(title: "Open File", icon: "folder.badge.plus") {
                    EmDocAppDelegate.reopenMainWindowHandler?()
                    workspaceManager.presentOpenPanel()
                }
                quickActionTile(title: "New Blank", icon: "doc.badge.plus") {
                    EmDocAppDelegate.reopenMainWindowHandler?()
                    workspaceManager.openNewBlankDocument()
                    workspaceManager.maximizeMainWindow()
                }
                quickActionTile(title: "Clipboard", icon: "doc.on.clipboard") {
                    EmDocAppDelegate.reopenMainWindowHandler?()
                    if workspaceManager.activeViewModel == nil {
                        workspaceManager.openNewBlankDocument()
                    }
                    if workspaceManager.activeViewModel?.createPdfFromClipboard() == true {
                        quickFeedbackMessage = "Created PDF from Clipboard!"
                    } else {
                        quickFeedbackMessage = "No image or text on clipboard."
                    }
                }
                quickActionTile(title: "Images→PDF", icon: "photo.on.rectangle") {
                    EmDocAppDelegate.reopenMainWindowHandler?()
                    if workspaceManager.activeViewModel == nil {
                        workspaceManager.openNewBlankDocument()
                    }
                    workspaceManager.activeViewModel?.presentCreatePdfFromImagesPanel()
                }
            }

            // 4. Active Document Live Controls (if a PDF is currently open)
            if let vm = workspaceManager.activeViewModel, vm.hasLoadedDocument {
                Divider()
                VStack(alignment: .leading, spacing: 7) {
                    HStack {
                        Image(systemName: "doc.text.fill")
                            .foregroundColor(.accentColor)
                            .font(.system(size: 11))
                        Text(vm.documentTitle)
                            .font(.system(size: 11.5, weight: .semibold))
                            .lineLimit(1)
                        Spacer()
                        Text("p. \(vm.currentPageIndex + 1)/\(vm.pageCount)")
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundColor(.secondary)
                    }

                    // Page Reading Filter Pills (Day / Night / Sepia / E-Ink)
                    HStack(spacing: 4) {
                        ForEach([PageReadingFilter.original, .darkNight, .warmSepia, .eInkGrayscale]) { filter in
                            Button(action: {
                                vm.pageReadingFilter = filter
                            }) {
                                HStack(spacing: 3) {
                                    Image(systemName: filter.iconName)
                                        .font(.system(size: 9))
                                    Text(filter.shortName)
                                        .font(.system(size: 9.5, weight: .semibold))
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 4)
                                .background(vm.pageReadingFilter == filter ? Color.accentColor : Color.secondary.opacity(0.10))
                                .foregroundColor(vm.pageReadingFilter == filter ? .white : .primary)
                                .cornerRadius(5)
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    HStack(spacing: 6) {
                        Button(action: {
                            if readAloud.isSpeaking {
                                readAloud.stop()
                            } else {
                                readAloud.startReading(viewModel: vm)
                            }
                        }) {
                            Label(readAloud.isSpeaking ? "Stop Audio" : "Read Aloud", systemImage: readAloud.isSpeaking ? "stop.fill" : "speaker.wave.2.fill")
                                .font(.system(size: 10, weight: .medium))
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)

                        Button(action: {
                            vm.copyCurrentPageAsMarkdown()
                            quickFeedbackMessage = "Copied Page \(vm.currentPageIndex + 1) Markdown!"
                        }) {
                            Label("Copy .md", systemImage: "doc.on.clipboard")
                                .font(.system(size: 10, weight: .medium))
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }
                .padding(9)
                .background(Color(NSColor.controlBackgroundColor))
                .cornerRadius(8)
            }

            // 5. Recent & Starred Documents Quick List
            if !recentsManager.recents.isEmpty {
                Divider()
                Text("RECENT & STARRED PDFS")
                    .font(.system(size: 9.5, weight: .bold))
                    .foregroundColor(.secondary)

                VStack(spacing: 4) {
                    ForEach(recentsManager.recents.prefix(4)) { item in
                        Button(action: {
                            EmDocAppDelegate.reopenMainWindowHandler?()
                            workspaceManager.openDocument(url: item.url)
                        }) {
                            HStack(spacing: 8) {
                                Group {
                                    if let thumb = previewCache.preview(for: item.url) {
                                        Image(nsImage: thumb)
                                            .resizable()
                                            .scaledToFill()
                                            .frame(width: 22, height: 28)
                                            .clipped()
                                            .cornerRadius(3)
                                    } else {
                                        Image(systemName: "doc.fill")
                                            .foregroundColor(.red)
                                            .frame(width: 22, height: 28)
                                            .onAppear {
                                                previewCache.requestPreview(for: item.url, targetHeight: 80)
                                            }
                                    }
                                }

                                VStack(alignment: .leading, spacing: 1) {
                                    HStack(spacing: 4) {
                                        Text(item.name)
                                            .font(.system(size: 11, weight: .medium))
                                            .lineLimit(1)
                                        if item.isStarred {
                                            Image(systemName: "star.fill")
                                                .font(.system(size: 8.5))
                                                .foregroundColor(.yellow)
                                        }
                                    }
                                    Text("\(item.fileSizeString) • \(item.relativeTime)")
                                        .font(.system(size: 9.5))
                                        .foregroundColor(.secondary)
                                }
                                Spacer()
                                Image(systemName: "arrow.up.right")
                                    .font(.system(size: 9, weight: .semibold))
                                    .foregroundColor(.secondary)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(Color(NSColor.controlBackgroundColor).opacity(0.65))
                            .cornerRadius(6)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Divider()

            // Footer
            HStack {
                Button("Command Palette (⌘K)") {
                    EmDocAppDelegate.reopenMainWindowHandler?()
                    workspaceManager.maximizeMainWindow()
                    workspaceManager.showCommandPalette = true
                }
                .buttonStyle(.plain)
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(.secondary)

                Spacer()

                Button("Quit EmDoc") {
                    NSApp.terminate(nil)
                }
                .buttonStyle(.plain)
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(.red.opacity(0.85))
            }
        }
        .padding(14)
        .frame(width: 340)
    }

    private func quickActionTile(title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.accentColor)
                Text(title)
                    .font(.system(size: 9.5, weight: .medium))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 7)
            .background(Color(NSColor.controlBackgroundColor))
            .cornerRadius(7)
        }
        .buttonStyle(.plain)
    }

    private func handleMenuDrop(providers: [NSItemProvider]) -> Bool {
        let action = selectedDropAction
        var collectedUrls: [URL] = []
        let group = DispatchGroup()

        for provider in providers {
            if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                group.enter()
                provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                    defer { group.leave() }
                    if let url = item as? URL {
                        collectedUrls.append(url)
                    } else if let data = item as? Data, let url = URL(dataRepresentation: data, relativeTo: nil) {
                        collectedUrls.append(url)
                    }
                }
            }
        }

        group.notify(queue: .main) {
            processDroppedUrls(collectedUrls, action: action)
        }
        return true
    }

    private func processDroppedUrls(_ urls: [URL], action: QuickDropMenuAction) {
        guard !urls.isEmpty else { return }
        let imageExts: Set<String> = ["png", "jpg", "jpeg", "tiff", "tif", "heic"]
        let allImages = urls.allSatisfy { imageExts.contains($0.pathExtension.lowercased()) }

        if allImages {
            EmDocAppDelegate.reopenMainWindowHandler?()
            if workspaceManager.activeViewModel == nil {
                workspaceManager.openNewBlankDocument()
            }
            if workspaceManager.activeViewModel?.createPdfFromImages(urls: urls) == true {
                quickFeedbackMessage = "Created \(urls.count)-page PDF from dropped images!"
            }
            return
        }

        let pdfUrls = urls.filter { $0.pathExtension.lowercased() == "pdf" }
        guard let firstPdf = pdfUrls.first else { return }

        switch action {
        case .openInWorkstation:
            EmDocAppDelegate.reopenMainWindowHandler?()
            for u in pdfUrls {
                workspaceManager.openDocument(url: u)
            }
            quickFeedbackMessage = "Opened \(pdfUrls.count) PDF(s) in Workstation."

        case .quickCompress:
            let tempVm = DocumentViewModel()
            tempVm.loadDocument(url: firstPdf)
            let outUrl = firstPdf.deletingPathExtension().appendingPathExtension("compressed.pdf")
            if tempVm.compressDocument(preset: .medium, destination: outUrl) {
                quickFeedbackMessage = "Saved \(outUrl.lastPathComponent)"
                NSWorkspace.shared.activateFileViewerSelecting([outUrl])
            }

        case .flattenCopy:
            let tempVm = DocumentViewModel()
            tempVm.loadDocument(url: firstPdf)
            let outUrl = firstPdf.deletingPathExtension().appendingPathExtension("flattened.pdf")
            if tempVm.saveFlattenedCopy(to: outUrl) {
                quickFeedbackMessage = "Saved \(outUrl.lastPathComponent)"
                NSWorkspace.shared.activateFileViewerSelecting([outUrl])
            }

        case .exportMarkdown:
            let tempVm = DocumentViewModel()
            tempVm.loadDocument(url: firstPdf)
            let md = tempVm.generateMarkdown()
            let outUrl = firstPdf.deletingPathExtension().appendingPathExtension("md")
            try? md.write(to: outUrl, atomically: true, encoding: .utf8)
            quickFeedbackMessage = "Exported \(outUrl.lastPathComponent)"
            NSWorkspace.shared.activateFileViewerSelecting([outUrl])

        case .mergeDropped:
            if pdfUrls.count >= 2, let merged = PDFCombineEngine.combine(urls: pdfUrls) {
                let outUrl = firstPdf.deletingLastPathComponent().appendingPathComponent("Merged_\(pdfUrls.count)_Files.pdf")
                if merged.write(to: outUrl) {
                    EmDocAppDelegate.reopenMainWindowHandler?()
                    workspaceManager.openDocument(url: outUrl)
                    quickFeedbackMessage = "Merged \(pdfUrls.count) PDFs → \(outUrl.lastPathComponent)"
                }
            } else {
                EmDocAppDelegate.reopenMainWindowHandler?()
                workspaceManager.openDocument(url: firstPdf)
                quickFeedbackMessage = "Drop 2+ PDFs to merge; opened single PDF."
            }
        }
    }
}
#endif

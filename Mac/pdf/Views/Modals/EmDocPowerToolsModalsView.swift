import SwiftUI
import Combine
import AppKit
import PDFKit
import UniformTypeIdentifiers

// MARK: - 1. N-Up, Booklet, Standardize Page Size & Continuous Scroll Sheet
public struct PageLayoutImpositionSheetView: View {
    @ObservedObject public var viewModel: DocumentViewModel
    @Binding public var isPresented: Bool

    @State private var mode: Int = 0 // 0 = N-Up Per Sheet, 1 = Saddle-Stitch Booklet, 2 = Standardize Size, 3 = Single Tall Page
    @State private var pagesPerSheet: Int = 4
    @State private var paperPreset: StandardPaperPreset = .usLetter
    @State private var landscapeNUp: Bool = false
    @State private var drawBorders: Bool = true

    public init(viewModel: DocumentViewModel, isPresented: Binding<Bool>) {
        self.viewModel = viewModel
        self._isPresented = isPresented
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Image(systemName: "rectangle.grid.2x2.fill")
                    .font(.system(size: 18))
                    .foregroundColor(.accentColor)
                VStack(alignment: .leading, spacing: 2) {
                    Text("N-Up, Booklet Imposition & Page Sizing")
                        .font(.headline)
                    Text("Create multi-page handouts, fold-and-staple booklets, uniform page sizes, or tall scroll sheets.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                Spacer()
            }

            Divider()

            Picker("Layout Operation:", selection: $mode) {
                Text("N-Up Sheet").tag(0)
                Text("Booklet").tag(1)
                Text("Standardize Size").tag(2)
                Text("Single Tall Page").tag(3)
            }
            .pickerStyle(.segmented)

            if mode == 0 {
                Picker("Pages Per Sheet:", selection: $pagesPerSheet) {
                    Text("2 Pages / Sheet").tag(2)
                    Text("4 Pages / Sheet (2×2)").tag(4)
                    Text("6 Pages / Sheet (2×3)").tag(6)
                    Text("9 Pages / Sheet (3×3)").tag(9)
                }
                Picker("Target Paper:", selection: $paperPreset) {
                    ForEach(StandardPaperPreset.allCases) { p in Text(p.rawValue).tag(p) }
                }
                Toggle("Landscape Sheet Orientation", isOn: $landscapeNUp)
                Toggle("Draw Crisp Cell Borders Around Pages", isOn: $drawBorders)
            } else if mode == 1 {
                Picker("Booklet Sheet Paper:", selection: $paperPreset) {
                    ForEach(StandardPaperPreset.allCases) { p in Text(p.rawValue).tag(p) }
                }
                Toggle("Draw Center Fold Guide Line", isOn: $drawBorders)
                Text("Automatically pads \(viewModel.pageCount) page(s) to a multiple of 4 and imposes front/back saddle-stitch spreads. Print double-sided (flip on short edge), fold in half, and staple!")
                    .font(.caption)
                    .foregroundColor(.secondary)
            } else if mode == 2 {
                Picker("Normalize All Pages To:", selection: $paperPreset) {
                    ForEach(StandardPaperPreset.allCases) { p in Text(p.rawValue).tag(p) }
                }
                Text("Scales every page proportionally onto uniform \(paperPreset.rawValue) sheets in-place with full Undo.")
                    .font(.caption)
                    .foregroundColor(.secondary)
            } else {
                Text("Stitches all \(viewModel.pageCount) page(s) vertically into one seamless continuous-scroll PDF page.")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Divider()

            HStack {
                Button("Cancel") { isPresented = false }
                Spacer()
                Button(mode == 2 ? "Standardize In-Place" : "Generate & Save PDF…") {
                    if mode == 2 {
                        viewModel.standardizeAllPageSizes(to: paperPreset)
                        isPresented = false
                    } else {
                        let outDoc: PDFDocument?
                        let suffix: String
                        if mode == 0 {
                            outDoc = viewModel.generateNUpDocument(pagesPerSheet: pagesPerSheet, paper: paperPreset, landscape: landscapeNUp, drawCellBorders: drawBorders)
                            suffix = "_\(pagesPerSheet)Up.pdf"
                        } else if mode == 1 {
                            outDoc = viewModel.generateBookletDocument(paper: paperPreset, drawGuides: drawBorders)
                            suffix = "_Booklet.pdf"
                        } else {
                            outDoc = viewModel.generateSingleContinuousTallPdf()
                            suffix = "_ContinuousPage.pdf"
                        }
                        guard let validDoc = outDoc else { return }
                        let panel = NSSavePanel()
                        panel.allowedContentTypes = [.pdf]
                        let base = viewModel.currentUrl?.deletingPathExtension().lastPathComponent ?? "Document"
                        panel.nameFieldStringValue = base + suffix
                        if panel.runModal() == .OK, let dest = panel.url {
                            _ = validDoc.write(to: dest)
                            viewModel.saveStatusMessage = "Saved \(dest.lastPathComponent)."
                            isPresented = false
                        }
                    }
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(20)
        .frame(width: 520)
    }
}

// MARK: - 2. Offline QR Code Stamp Sheet View
public struct QrCodeStampSheetView: View {
    @ObservedObject public var viewModel: DocumentViewModel
    @Binding public var isPresented: Bool

    @State private var payload: String = "https://cogify.me/emdoc"
    @State private var qrDimension: Double = 110

    public init(viewModel: DocumentViewModel, isPresented: Binding<Bool>) {
        self.viewModel = viewModel
        self._isPresented = isPresented
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Image(systemName: "qrcode")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(.accentColor)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Stamp QR Code on PDF")
                        .font(.headline)
                    Text("Generate a high-resolution offline QR code for URLs, invoice links, or verification hashes.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                Spacer()
            }

            Divider()

            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("QR Content (URL, Text, or Document Hash):")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    TextField("https://...", text: $payload)
                        .textFieldStyle(.roundedBorder)

                    HStack {
                        Text("Stamp Size: \(Int(qrDimension)) pt")
                            .font(.caption)
                        Slider(value: $qrDimension, in: 56...220, step: 4)
                    }
                }

                ZStack {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color.white)
                        .frame(width: 110, height: 110)
                        .shadow(color: .black.opacity(0.12), radius: 3, y: 1)
                    if let img = DocumentViewModel.generateQrCodeImage(payload: payload.isEmpty ? "EmDoc" : payload, dimension: 96) {
                        Image(nsImage: img)
                            .interpolation(.none)
                            .resizable()
                            .frame(width: 92, height: 92)
                    }
                }
            }

            Divider()

            HStack {
                Button("Cancel") { isPresented = false }
                Spacer()
                Button("Place QR Stamp on Page \(viewModel.currentPageIndex + 1)") {
                    _ = viewModel.placeQrCodeStamp(payload: payload, dimension: CGFloat(qrDimension))
                    isPresented = false
                }
                .buttonStyle(.borderedProminent)
                .disabled(payload.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(20)
        .frame(width: 500)
    }
}

// MARK: - 3. Named Multi-Tab Workspace Sessions Modal
public struct NamedSessionsModalView: View {
    @ObservedObject public var workspaceManager: WorkspaceManager
    @ObservedObject private var sessionManager = WorkspaceSessionManager.shared
    @Binding public var isPresented: Bool
    @State private var sessionNameInput: String = ""

    public init(workspaceManager: WorkspaceManager, isPresented: Binding<Bool>) {
        self.workspaceManager = workspaceManager
        self._isPresented = isPresented
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Image(systemName: "square.stack.3d.up.fill")
                    .font(.system(size: 18))
                    .foregroundColor(.accentColor)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Saved Workspace Sessions")
                        .font(.headline)
                    Text("Save sets of open PDF tabs, page numbers, zoom levels, and reading modes to reopen anytime.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                Spacer()
            }

            Divider()

            HStack(spacing: 8) {
                TextField("Session name (e.g. Q4 Audit, Thesis Chapter 3)…", text: $sessionNameInput)
                    .textFieldStyle(.roundedBorder)
                Button("Save Current Tabs (\(workspaceManager.tabs.count))") {
                    if sessionManager.saveCurrentWorkspace(name: sessionNameInput, workspace: workspaceManager) != nil {
                        sessionNameInput = ""
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(workspaceManager.tabs.isEmpty || sessionNameInput.trimmingCharacters(in: .whitespaces).isEmpty)
            }

            if sessionManager.sessions.isEmpty {
                Text("No saved sessions yet. Open one or more PDFs in tabs and save them above.")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 28)
                    .background(Color(NSColor.controlBackgroundColor))
                    .cornerRadius(8)
            } else {
                ScrollView {
                    LazyVStack(spacing: 6) {
                        ForEach(sessionManager.sessions) { s in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(s.name)
                                        .font(.system(size: 12.5, weight: .bold))
                                    Text("\(s.tabs.count) PDF tab(s) • \(s.createdAt.formatted(date: .abbreviated, time: .shortened))")
                                        .font(.system(size: 10.5))
                                        .foregroundColor(.secondary)
                                }
                                Spacer()
                                Button("Restore Session") {
                                    sessionManager.restoreSession(s, into: workspaceManager)
                                    isPresented = false
                                }
                                .buttonStyle(.borderedProminent)
                                .controlSize(.small)

                                Button(action: {
                                    sessionManager.deleteSession(id: s.id)
                                }) {
                                    Image(systemName: "trash")
                                        .foregroundColor(.red)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(10)
                            .background(Color(NSColor.controlBackgroundColor))
                            .cornerRadius(7)
                        }
                    }
                }
                .frame(height: 190)
            }

            Divider()

            HStack {
                Spacer()
                Button("Done") { isPresented = false }
            }
        }
        .padding(20)
        .frame(width: 500)
    }
}

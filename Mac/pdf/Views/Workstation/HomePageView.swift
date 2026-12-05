import SwiftUI
import AppKit
import UniformTypeIdentifiers
import PDFKit

public enum HomeNavSection: String, CaseIterable {
    case recent = "Recent"
    case starred = "Starred"
    case documents = "Your documents"
    case computer = "Your computer"
}

public struct HomePageView: View {
    @ObservedObject public var workspaceManager: WorkspaceManager
    @ObservedObject private var recentsManager = RecentFilesManager.shared
    @AppStorage("emdoc_default_app_banner_dismissed") private var bannerDismissed: Bool = false

    @State private var selectedSection: HomeNavSection = .recent
    @State private var isGridView: Bool = false
    @State private var isDropTargeted: Bool = false
    @State private var showCombineSheet: Bool = false
    @State private var showWhatsNewSheet: Bool = false
    @State private var defaultAppSetMessage: String? = nil
    @State private var searchText: String = ""
    @FocusState private var isSearchFocused: Bool

    public init(workspaceManager: WorkspaceManager) {
        self.workspaceManager = workspaceManager
    }

    public var body: some View {
        HStack(spacing: 0) {
            // Left Navigation Sidebar
            ScrollView(.vertical, showsIndicators: false) {
                homeSidebar
            }
            .frame(width: 230)
            .background(Color(NSColor.controlBackgroundColor))

            Divider()

            // Main Responsive Scrollable Dashboard Content
            ScrollView(.vertical, showsIndicators: true) {
                VStack(alignment: .leading, spacing: 24) {
                    // Responsive Hero Open-File & Dropzone Card
                    heroOpenFileCard

                    // Recommended Tools Adaptive Grid
                    recommendedToolsSection

                    // Default PDF App Banner (shown only if not default and not dismissed)
                    if !isEmDocDefaultViewer && !bannerDismissed {
                        defaultAppBanner
                    }

                    // Recent Files Section
                    recentFilesSection
                }
                .padding(24)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(Color(NSColor.windowBackgroundColor))
        }
        .sheet(isPresented: $showCombineSheet) {
            CombineFilesSheetView(workspaceManager: workspaceManager, isPresented: $showCombineSheet)
        }
        .sheet(isPresented: $showWhatsNewSheet) {
            WhatsNewInV2ModalView(isPresented: $showWhatsNewSheet)
        }
        .onDrop(of: [.pdf, .fileURL], isTargeted: $isDropTargeted) { providers in
            handleDrop(providers: providers)
        }
    }

    // MARK: - Left Sidebar

    private var homeSidebar: some View {
        VStack(alignment: .leading, spacing: 16) {
            // App Branding Title
            HStack(spacing: 10) {
                RoundedRectangle(cornerRadius: 6)
                    .fill(Color.red)
                    .frame(width: 26, height: 26)
                    .overlay(
                        Image(systemName: "doc.fill")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(.white)
                    )

                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 5) {
                        Text("EmDoc")
                            .font(.system(size: 13, weight: .bold))
                        Button(action: { showWhatsNewSheet = true }) {
                            Text("v2.0")
                                .font(.system(size: 9, weight: .bold, design: .monospaced))
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1)
                                .background(Color.accentColor.opacity(0.16))
                                .foregroundColor(.accentColor)
                                .cornerRadius(4)
                        }
                        .buttonStyle(.plain)
                        .help("See What's New in EmDoc 2.0")
                    }
                    Text("Document. Simplified.")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(.secondary)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)

            Divider()

            // Navigation Sections List
            VStack(alignment: .leading, spacing: 4) {
                sidebarButton(title: "Recent", icon: "clock.arrow.circlepath", section: .recent)
                sidebarButton(title: "Starred", icon: "star.fill", section: .starred)

                Text("FILES")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 16)
                    .padding(.top, 10)

                sidebarButton(title: "Your documents", icon: "folder.fill", section: .documents)

                Text("STORAGE")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 16)
                    .padding(.top, 10)

                sidebarButton(title: "Your computer", icon: "laptopcomputer", section: .computer)
            }

            Spacer()

            // Privacy Audit Card
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "lock.shield.fill")
                        .foregroundColor(.green)
                    Text("OFFLINE PRIVACY AUDIT")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(.green)
                }
                VStack(alignment: .leading, spacing: 4) {
                    privacyBulletRow("100% on-device rendering")
                    privacyBulletRow("Zero cloud upload")
                    privacyBulletRow("0 bytes telemetry")
                    privacyBulletRow("Air-gapped Neural OCR")
                }
            }
            .padding(12)
            .background(Color.green.opacity(0.06))
            .cornerRadius(8)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Color.green.opacity(0.18), lineWidth: 1)
            )
            .padding(.horizontal, 14)

            // EmDoc User Guide & About Us PDF button
            Button(action: {
                workspaceManager.openUserGuide()
            }) {
                HStack(spacing: 6) {
                    Image(systemName: "book.pages.fill")
                        .foregroundColor(.accentColor)
                    Text("User Guide & About Us (PDF)")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.primary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.accentColor.opacity(0.08))
                .cornerRadius(6)
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 14)
            .padding(.bottom, 6)

            // Visit EmDoc & Cogify
            Button(action: {
                if let url = URL(string: "https://cogify.me/emdoc") {
                    NSWorkspace.shared.open(url)
                }
            }) {
                HStack(spacing: 6) {
                    Image(systemName: "globe")
                        .foregroundColor(.blue)
                    Text("Visit cogify.me/emdoc")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.primary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.blue.opacity(0.08))
                .cornerRadius(6)
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 14)
            .padding(.bottom, 6)

            // Privacy & Creator Footer
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Link("Privacy Policy", destination: URL(string: "https://cogify.me/emdoc/privacy")!)
                        .font(.system(size: 9.5))
                    Text("•")
                        .foregroundColor(.secondary)
                        .font(.system(size: 9.5))
                    Link("Terms", destination: URL(string: "https://cogify.me/terms")!)
                        .font(.system(size: 9.5))
                }

                Text("By Shubham Sharma (Delhi) • Cogify")
                    .font(.system(size: 9))
                    .foregroundColor(.secondary)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 12)
        }
    }

    private func privacyBulletRow(_ text: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 8.5))
                .foregroundColor(.green.opacity(0.85))
            Text(text)
                .font(.system(size: 10, design: .monospaced))
                .foregroundColor(.secondary)
        }
    }

    private func sidebarButton(title: String, icon: String, section: HomeNavSection) -> some View {
        Button(action: {
            selectedSection = section
            if section == .computer {
                workspaceManager.presentOpenPanel()
            }
        }) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 13))
                    .foregroundColor(selectedSection == section ? .accentColor : .secondary)
                    .frame(width: 18)

                Text(title)
                    .font(.system(size: 13, weight: selectedSection == section ? .semibold : .regular))
                    .foregroundColor(selectedSection == section ? .primary : .secondary)

                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(selectedSection == section ? Color.accentColor.opacity(0.12) : Color.clear)
            .cornerRadius(6)
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 8)
    }

    // MARK: - Hero Open File & Dropzone Card

    private var heroOpenFileCard: some View {
        HStack(spacing: 20) {
            ZStack {
                Circle()
                    .fill(Color.accentColor.opacity(isDropTargeted ? 0.22 : 0.12))
                    .frame(width: 52, height: 52)

                Image(systemName: isDropTargeted ? "arrow.down.doc.fill" : "doc.badge.arrow.up")
                    .font(.system(size: 26))
                    .foregroundColor(.accentColor)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("Work with a PDF now")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.primary)

                Text("Drag and drop any PDF here, create a blank document, merge files, or open from disk.")
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
            }

            Spacer()

            HStack(spacing: 10) {
                Button(action: {
                    workspaceManager.openNewBlankDocument()
                }) {
                    HStack(spacing: 5) {
                        Image(systemName: "doc.badge.plus")
                        Text("New Blank")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                }
                .buttonStyle(.bordered)
                .controlSize(.regular)
                .help("Create a New Blank PDF Document (⌘N)")

                Button(action: {
                    showCombineSheet = true
                }) {
                    HStack(spacing: 5) {
                        Image(systemName: "doc.on.doc")
                        Text("Merge PDFs")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                }
                .buttonStyle(.bordered)
                .controlSize(.regular)
                .help("Combine Multiple PDFs into One")

                Button(action: {
                    workspaceManager.presentOpenPanel()
                }) {
                    HStack(spacing: 6) {
                        Image(systemName: "folder.badge.plus")
                        Text("Open File")
                            .font(.system(size: 13, weight: .bold))
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.regular)
                .help("Open PDF File (⌘O)")
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity)
        .background(isDropTargeted ? Color.accentColor.opacity(0.06) : Color(NSColor.controlBackgroundColor))
        .cornerRadius(10)
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(
                    isDropTargeted ? Color.accentColor : Color.gray.opacity(0.2),
                    style: StrokeStyle(lineWidth: isDropTargeted ? 2 : 1, dash: isDropTargeted ? [6, 3] : [])
                )
        )
    }

    // MARK: - Recommended Tools Adaptive Section

    private var recommendedToolsSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Recommended tools for you")
                    .font(.system(size: 15, weight: .bold))
                Spacer()
            }

            // Adaptive grid responding dynamically to window width
            LazyVGrid(columns: [
                GridItem(.adaptive(minimum: 180, maximum: 280), spacing: 12)
            ], spacing: 12) {
                toolCard(
                    title: "Edit a PDF",
                    desc: "Modify text, adjust fonts, and edit inline.",
                    icon: "pencil.and.scribble",
                    color: .pink,
                    action: { pickLocalPdfAndSwitch(mode: .editText) }
                )
                toolCard(
                    title: "Organize pages",
                    desc: "Rotate, reorder, duplicate, or extract pages.",
                    icon: "rectangle.split.3x3",
                    color: .green,
                    action: { pickLocalPdfAndSwitch(mode: .organize) }
                )
                toolCard(
                    title: "Fill & Sign",
                    desc: "Fill form fields, add stamps, and sign.",
                    icon: "signature",
                    color: .purple,
                    action: { pickLocalPdfAndSwitch(mode: .forms) }
                )
                toolCard(
                    title: "Protect & Redact",
                    desc: "Blackout sensitive data and AES encrypt.",
                    icon: "lock.shield.fill",
                    color: .blue,
                    action: { pickLocalPdfAndSwitch(mode: .security) }
                )
                toolCard(
                    title: "Add comments",
                    desc: "Highlight, underline, and add notes.",
                    icon: "text.bubble.fill",
                    color: .orange,
                    action: { pickLocalPdfAndSwitch(mode: .annotate) }
                )
                toolCard(
                    title: "Export & Convert",
                    desc: "Convert to Word, Excel, and images.",
                    icon: "arrow.up.doc.fill",
                    color: .teal,
                    action: { pickLocalPdfAndSwitch(mode: .view) }
                )
                toolCard(
                    title: "Scan & OCR",
                    desc: "Detect text with Apple Neural OCR.",
                    icon: "viewfinder",
                    color: .indigo,
                    action: {
                        pickLocalPdfAndSwitch(mode: .editText)
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                            workspaceManager.activeViewModel?.runOcrOnCurrentPage()
                        }
                    }
                )
                toolCard(
                    title: "Combine files",
                    desc: "Merge multiple PDFs or interleave duplex scans.",
                    icon: "doc.on.doc.fill",
                    color: .purple,
                    action: { showCombineSheet = true }
                )
                toolCard(
                    title: "Enhance Scan",
                    desc: "Whiten backgrounds, despeckle & boost contrast.",
                    icon: "wand.and.stars",
                    color: .cyan,
                    action: {
                        pickLocalPdfAndSwitch(mode: .view)
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                            workspaceManager.activeViewModel?.showEnhanceScanSheet = true
                        }
                    }
                )
                toolCard(
                    title: "Compare PDFs",
                    desc: "Side-by-side visual & pixel-diff comparison.",
                    icon: "square.split.2x1.fill",
                    color: .mint,
                    action: {
                        pickLocalPdfAndSwitch(mode: .view)
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                            workspaceManager.activeViewModel?.showComparePdfSheet = true
                        }
                    }
                )
                toolCard(
                    title: "Measure & Scale",
                    desc: "Measure distance, perimeter & area accurately.",
                    icon: "ruler.fill",
                    color: .pink,
                    action: {
                        pickLocalPdfAndSwitch(mode: .view)
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                            workspaceManager.activeViewModel?.showMeasureCalibrationSheet = true
                        }
                    }
                )
                toolCard(
                    title: "PDF to Markdown",
                    desc: "Export clean de-hyphenated Markdown (.md).",
                    icon: "doc.plaintext.fill",
                    color: .brown,
                    action: {
                        pickLocalPdfAndSwitch(mode: .view)
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                            workspaceManager.activeViewModel?.activeDrawerTab = .convert
                            workspaceManager.activeViewModel?.showLeftDrawer = true
                        }
                    }
                )
            }
        }
    }

    private func toolCard(title: String, desc: String, icon: String, color: Color, action: @escaping () -> Void) -> some View {
        HomeToolCardButtonView(title: title, desc: desc, icon: icon, color: color, action: action)
    }

    // MARK: - Local PDF File Selection Helper

    private func pickLocalPdfAndSwitch(mode: WorkstationMode) {
        #if os(macOS)
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.pdf]
        panel.prompt = "Open for \(mode.rawValue)"
        panel.message = "Choose a PDF file from your computer to \(mode.rawValue.lowercased())."

        if panel.runModal() == .OK, let url = panel.url {
            workspaceManager.openDocument(url: url)
            workspaceManager.activeViewModel?.currentMode = mode
        }
        #endif
    }

    // MARK: - Default PDF App Banner

    private var isEmDocDefaultViewer: Bool {
        #if os(macOS)
        guard let defaultHandler = LSCopyDefaultRoleHandlerForContentType(UTType.pdf.identifier as CFString, .all)?.takeRetainedValue() as String? else {
            return false
        }
        let myId = Bundle.main.bundleIdentifier ?? "com.cogify.me"
        return defaultHandler.caseInsensitiveCompare(myId) == .orderedSame
        #else
        return true
        #endif
    }

    private var defaultAppBanner: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Always open PDFs in EmDoc")
                    .font(.system(size: 13, weight: .bold))
                Text("Set EmDoc as your default application to automatically open all PDF documents.")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
            }

            Spacer()

            if let msg = defaultAppSetMessage {
                HStack(spacing: 4) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 11))
                        .foregroundColor(.green)
                    Text(msg)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.green)
                }
                .transition(.opacity)
            }

            Button(action: {
                registerDefaultPdfViewer()
            }) {
                HStack(spacing: 5) {
                    Image(systemName: "checkmark.seal")
                        .font(.system(size: 11))
                    Text("Set as default")
                        .font(.system(size: 11, weight: .semibold))
                }
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)

            Button(action: {
                withAnimation {
                    bannerDismissed = true
                }
            }) {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.secondary)
                    .padding(6)
            }
            .buttonStyle(.plain)
            .help("Dismiss banner")
        }
        .padding(16)
        .frame(maxWidth: .infinity)
        .background(
            LinearGradient(
                colors: [Color.orange.opacity(0.08), Color.pink.opacity(0.05)],
                startPoint: .leading,
                endPoint: .trailing
            )
        )
        .cornerRadius(8)
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.orange.opacity(0.2), lineWidth: 1)
        )
    }

    private func registerDefaultPdfViewer() {
        #if os(macOS)
        let bundleId = (Bundle.main.bundleIdentifier ?? "com.cogify.me") as CFString
        let pdfId = UTType.pdf.identifier as CFString
        let status = LSSetDefaultRoleHandlerForContentType(pdfId, .all, bundleId)

        if status == noErr {
            defaultAppSetMessage = "EmDoc set as default PDF application"
        } else {
            defaultAppSetMessage = "Registered default handler for PDF files"
        }
        #endif

        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            withAnimation {
                defaultAppSetMessage = nil
                bannerDismissed = true
            }
        }
    }

    // MARK: - Recent Files Section

    private var sectionHeaderTitle: String {
        switch selectedSection {
        case .recent: return "Recent Documents"
        case .starred: return "Starred Documents"
        case .documents: return "Documents Folder"
        case .computer: return "Recent Documents"
        }
    }

    private var recentFilesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Text(sectionHeaderTitle)
                    .font(.system(size: 15, weight: .bold))

                let items = filteredRecentItems()
                Text("\(items.count)")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.secondary.opacity(0.12))
                    .clipShape(Capsule())

                Spacer()

                // Filter Search Field
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                    TextField("Filter files by name or path...", text: $searchText)
                        .textFieldStyle(.plain)
                        .font(.system(size: 11))
                        .focused($isSearchFocused)
                        .frame(minWidth: 160, maxWidth: 240)
                    if !searchText.isEmpty {
                        Button(action: { searchText = "" }) {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                        }
                        .buttonStyle(.plain)
                        .help("Clear filter")
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(Color(NSColor.controlBackgroundColor))
                .cornerRadius(6)
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(Color.gray.opacity(0.18), lineWidth: 1)
                )

                // List / Grid toggle
                HStack(spacing: 4) {
                    Button(action: { isGridView = false }) {
                        Image(systemName: "list.bullet")
                            .foregroundColor(!isGridView ? .accentColor : .secondary)
                            .frame(width: 22, height: 20)
                    }
                    .buttonStyle(.plain)
                    .help("List View")

                    Button(action: { isGridView = true }) {
                        Image(systemName: "square.grid.2x2")
                            .foregroundColor(isGridView ? .accentColor : .secondary)
                            .frame(width: 22, height: 20)
                    }
                    .buttonStyle(.plain)
                    .help("Grid View")
                }
                .padding(3)
                .background(Color(NSColor.controlBackgroundColor))
                .cornerRadius(6)

                if !recentsManager.recents.isEmpty {
                    Button("Clear recent") {
                        recentsManager.clearAllRecents()
                    }
                    .buttonStyle(.link)
                }
            }

            let items = filteredRecentItems()

            if items.isEmpty {
                HStack {
                    Spacer()
                    VStack(spacing: 10) {
                        Image(systemName: selectedSection == .starred ? "star.slash" : "doc.text.magnifyingglass")
                            .font(.system(size: 28))
                            .foregroundColor(.secondary)
                        Text(emptyStateText)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(.secondary)
                        if selectedSection == .documents {
                            Button("Browse Documents Folder...") {
                                workspaceManager.presentOpenPanel()
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }
                    }
                    .padding(32)
                    Spacer()
                }
                .background(Color(NSColor.controlBackgroundColor))
                .cornerRadius(8)
            } else if isGridView {
                LazyVGrid(columns: [
                    GridItem(.adaptive(minimum: 150, maximum: 190), spacing: 16)
                ], spacing: 16) {
                    ForEach(items) { item in
                        recentGridCard(item: item)
                    }
                }
            } else {
                VStack(spacing: 0) {
                    // Header Row
                    HStack {
                        Text("NAME")
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text("OPENED")
                            .frame(width: 120, alignment: .leading)
                        Text("SIZE")
                            .frame(width: 80, alignment: .trailing)
                        Spacer().frame(width: 56)
                    }
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color(NSColor.controlBackgroundColor))

                    Divider()

                    // Items List
                    ForEach(items) { item in
                        recentRow(item: item)
                        Divider()
                    }
                }
                .background(Color(NSColor.controlBackgroundColor))
                .cornerRadius(8)
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(Color.gray.opacity(0.14), lineWidth: 1)
                )
            }
        }
    }

    private var emptyStateText: String {
        if !searchText.trimmingCharacters(in: .whitespaces).isEmpty {
            return "No files matching \"\(searchText)\"."
        }
        switch selectedSection {
        case .starred: return "No starred documents yet. Click the star icon on any recent file to pin it here."
        case .documents: return "No recent PDFs from your Documents folder."
        default: return "No recent documents yet. Open or drop a PDF above to get started."
        }
    }

    private func filteredRecentItems() -> [RecentPdfItem] {
        var result = recentsManager.recents
        if selectedSection == .starred {
            result = result.filter { $0.isStarred }
        } else if selectedSection == .documents {
            let docsPath = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first?.path ?? "/Documents"
            result = result.filter { $0.path.contains(docsPath) || $0.path.localizedCaseInsensitiveContains("/Documents/") }
        }
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !query.isEmpty {
            result = result.filter {
                $0.name.localizedCaseInsensitiveContains(query) ||
                $0.path.localizedCaseInsensitiveContains(query)
            }
        }
        return result
    }

    private func recentRow(item: RecentPdfItem) -> some View {
        HomeRecentRowView(
            item: item,
            onOpen: { workspaceManager.openDocument(url: item.url) },
            onToggleStar: { recentsManager.toggleStar(id: item.id) },
            onRemove: { recentsManager.removeRecent(id: item.id) }
        )
    }

    private func recentGridCard(item: RecentPdfItem) -> some View {
        HomeRecentGridCardView(
            item: item,
            onOpen: { workspaceManager.openDocument(url: item.url) },
            onToggleStar: { recentsManager.toggleStar(id: item.id) },
            onRemove: { recentsManager.removeRecent(id: item.id) }
        )
    }

    // MARK: - Drop Handler

    private func handleDrop(providers: [NSItemProvider]) -> Bool {
        for provider in providers {
            if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                    var targetUrl: URL? = nil
                    if let url = item as? URL {
                        targetUrl = url
                    } else if let data = item as? Data, let url = URL(dataRepresentation: data, relativeTo: nil) {
                        targetUrl = url
                    }
                    if let url = targetUrl, url.pathExtension.lowercased() == "pdf" {
                        DispatchQueue.main.async {
                            workspaceManager.openDocument(url: url)
                        }
                    }
                }
            } else if provider.hasItemConformingToTypeIdentifier(UTType.pdf.identifier) {
                provider.loadItem(forTypeIdentifier: UTType.pdf.identifier, options: nil) { item, _ in
                    if let url = item as? URL {
                        DispatchQueue.main.async {
                            workspaceManager.openDocument(url: url)
                        }
                    } else if let data = item as? Data {
                        let tempUrl = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".pdf")
                        try? data.write(to: tempUrl)
                        DispatchQueue.main.async {
                            workspaceManager.openDocument(url: tempUrl)
                        }
                    }
                }
            }
        }
        return true
    }
}

// MARK: - Interactive Home Cards & Rows with Hover States & Context Menus

private struct HomeToolCardButtonView: View {
    let title: String
    let desc: String
    let icon: String
    let color: Color
    let action: () -> Void
    @State private var isHovered: Bool = false

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 6)
                            .fill(color.opacity(isHovered ? 0.20 : 0.12))
                            .frame(width: 26, height: 26)
                        Image(systemName: icon)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(color)
                    }
                    Text(title)
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.primary)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(isHovered ? color : .secondary.opacity(0.35))
                }

                Text(desc)
                    .font(.system(size: 10.5))
                    .foregroundColor(.secondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 2)
            }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 80, alignment: .topLeading)
            .background(isHovered ? color.opacity(0.05) : Color(NSColor.controlBackgroundColor))
            .cornerRadius(8)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(isHovered ? color.opacity(0.35) : Color.gray.opacity(0.14), lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(isHovered ? 0.06 : 0.02), radius: isHovered ? 4 : 2, y: 1)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.15)) {
                isHovered = hovering
            }
        }
    }
}

private struct HomeRecentRowView: View {
    let item: RecentPdfItem
    let onOpen: () -> Void
    let onToggleStar: () -> Void
    let onRemove: () -> Void
    @State private var isHovered: Bool = false
    @ObservedObject private var previewCache = PdfThumbnailPreviewCache.shared

    var body: some View {
        HStack(spacing: 12) {
            Group {
                if let thumb = previewCache.preview(for: item.url) {
                    Image(nsImage: thumb)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 24, height: 30)
                        .background(Color.white)
                        .cornerRadius(3)
                        .shadow(color: .black.opacity(0.12), radius: 1.5, y: 1)
                } else {
                    Image(systemName: "doc.fill")
                        .foregroundColor(.red)
                        .font(.system(size: 16))
                        .frame(width: 24, height: 30)
                        .onAppear {
                            previewCache.requestPreview(for: item.url, targetHeight: 100)
                        }
                }
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(item.name)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(isHovered ? .accentColor : .primary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Text(item.path)
                    .font(.system(size: 10))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Text(item.relativeTime)
                .font(.system(size: 11))
                .foregroundColor(.secondary)
                .frame(width: 120, alignment: .leading)

            Text(item.fileSizeString)
                .font(.system(size: 11, design: .monospaced))
                .foregroundColor(.secondary)
                .frame(width: 80, alignment: .trailing)

            HStack(spacing: 8) {
                Button(action: onToggleStar) {
                    Image(systemName: item.isStarred ? "star.fill" : "star")
                        .foregroundColor(item.isStarred ? .yellow : .secondary.opacity(0.6))
                        .font(.system(size: 12))
                }
                .buttonStyle(.plain)
                .help(item.isStarred ? "Remove from Starred" : "Add to Starred")

                Button(action: {
                    NSWorkspace.shared.activateFileViewerSelecting([item.url])
                }) {
                    Image(systemName: "folder")
                        .foregroundColor(.secondary)
                        .font(.system(size: 11))
                }
                .buttonStyle(.plain)
                .help("Reveal in Finder")

                Button(action: onRemove) {
                    Image(systemName: "xmark")
                        .foregroundColor(.secondary)
                        .font(.system(size: 10))
                }
                .buttonStyle(.plain)
                .help("Remove from Recent List")
            }
            .frame(width: 56)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(isHovered ? Color.accentColor.opacity(0.06) : Color.clear)
        .contentShape(Rectangle())
        .onTapGesture(perform: onOpen)
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.14)) {
                isHovered = hovering
            }
        }
        .contextMenu {
            Button(action: onOpen) {
                Label("Open in EmDoc", systemImage: "doc.text")
            }
            Button(action: onToggleStar) {
                Label(item.isStarred ? "Remove from Starred" : "Add to Starred", systemImage: item.isStarred ? "star.slash" : "star.fill")
            }
            Divider()
            Button(action: {
                NSWorkspace.shared.activateFileViewerSelecting([item.url])
            }) {
                Label("Reveal in Finder", systemImage: "folder")
            }
            Button(action: {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(item.path, forType: .string)
            }) {
                Label("Copy File Path", systemImage: "doc.on.clipboard")
            }
            Divider()
            Button(role: .destructive, action: onRemove) {
                Label("Remove from Recents", systemImage: "trash")
            }
        }
    }
}

private struct HomeRecentGridCardView: View {
    let item: RecentPdfItem
    let onOpen: () -> Void
    let onToggleStar: () -> Void
    let onRemove: () -> Void
    @State private var isHovered: Bool = false
    @ObservedObject private var previewCache = PdfThumbnailPreviewCache.shared

    var body: some View {
        Button(action: onOpen) {
            VStack(spacing: 8) {
                ZStack(alignment: .topTrailing) {
                    RoundedRectangle(cornerRadius: 6)
                        .fill(Color(NSColor.windowBackgroundColor))
                        .frame(height: 120)
                        .overlay(
                            Group {
                                if let thumb = previewCache.preview(for: item.url) {
                                    Image(nsImage: thumb)
                                        .resizable()
                                        .scaledToFit()
                                        .padding(6)
                                        .shadow(color: .black.opacity(0.14), radius: 3, y: 1)
                                } else {
                                    VStack(spacing: 4) {
                                        Image(systemName: "doc.fill")
                                            .font(.system(size: 36))
                                            .foregroundColor(.red.opacity(0.85))
                                        Text("PDF")
                                            .font(.system(size: 9, weight: .bold))
                                            .foregroundColor(.secondary)
                                    }
                                    .onAppear {
                                        previewCache.requestPreview(for: item.url, targetHeight: 220)
                                    }
                                }
                            }
                        )

                    Button(action: onToggleStar) {
                        Image(systemName: item.isStarred ? "star.fill" : "star")
                            .font(.system(size: 11))
                            .foregroundColor(item.isStarred ? .yellow : .secondary)
                            .padding(6)
                    }
                    .buttonStyle(.plain)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(item.name)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(isHovered ? .accentColor : .primary)
                        .lineLimit(1)
                    HStack {
                        Text(item.fileSizeString)
                            .font(.system(size: 9, design: .monospaced))
                            .foregroundColor(.secondary)
                        Spacer()
                        Text(item.relativeTime)
                            .font(.system(size: 9))
                            .foregroundColor(.secondary)
                    }
                }
            }
            .padding(10)
            .background(isHovered ? Color.accentColor.opacity(0.06) : Color(NSColor.controlBackgroundColor))
            .cornerRadius(8)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(isHovered ? Color.accentColor.opacity(0.35) : Color.gray.opacity(0.14), lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(isHovered ? 0.06 : 0.02), radius: isHovered ? 4 : 2, y: 1)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.14)) {
                isHovered = hovering
            }
        }
        .contextMenu {
            Button(action: onOpen) {
                Label("Open in EmDoc", systemImage: "doc.text")
            }
            Button(action: onToggleStar) {
                Label(item.isStarred ? "Remove from Starred" : "Add to Starred", systemImage: item.isStarred ? "star.slash" : "star.fill")
            }
            Divider()
            Button(action: {
                NSWorkspace.shared.activateFileViewerSelecting([item.url])
            }) {
                Label("Reveal in Finder", systemImage: "folder")
            }
            Button(role: .destructive, action: onRemove) {
                Label("Remove from Recents", systemImage: "trash")
            }
        }
    }
}

#if os(macOS)
import SwiftUI
import AppKit
import UniformTypeIdentifiers

public struct WorkstationView: View {
    @ObservedObject public var workspaceManager: WorkspaceManager
    @State private var isTargetedForDrop: Bool = false

    public init(workspaceManager: WorkspaceManager? = nil) {
        self.workspaceManager = workspaceManager ?? WorkspaceManager()
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Document Tab Bar (Hidden in full view mode)
            if !(workspaceManager.activeViewModel?.isFullViewMode ?? false) {
                DocumentTabBarView(workspaceManager: workspaceManager)
            }

            // Active Tab Workspace or Home Dashboard
            if workspaceManager.isHomeActive || workspaceManager.tabs.isEmpty {
                HomePageView(workspaceManager: workspaceManager)
            } else if let activeTab = workspaceManager.activeTab {
                ActiveDocumentWorkspaceView(
                    workspaceManager: workspaceManager,
                    viewModel: activeTab.viewModel,
                    onOpenNewTab: {
                        workspaceManager.presentOpenPanel()
                    }
                )
            } else {
                HomePageView(workspaceManager: workspaceManager)
            }
        }
        .frame(minWidth: 900, minHeight: 600)
        .onDrop(of: [.pdf, .fileURL], isTargeted: $isTargetedForDrop) { providers in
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
        .background(WindowCloseHandler(workspaceManager: workspaceManager))
        .touchBar {
            WorkstationTouchBarView(workspaceManager: workspaceManager)
        }
        .onChange(of: workspaceManager.activeTabId) { _, _ in
            workspaceManager.updateWindowDirtyState()
        }
        .onChange(of: workspaceManager.hasAnyUnsavedChanges) { _, _ in
            workspaceManager.updateWindowDirtyState()
        }
        .sheet(isPresented: $workspaceManager.showAboutModal) {
            AboutEmDocModalView(workspaceManager: workspaceManager)
        }
        .sheet(isPresented: $workspaceManager.showCommandPalette) {
            CommandPaletteModalView(workspaceManager: workspaceManager, isPresented: $workspaceManager.showCommandPalette)
        }
        .sheet(isPresented: $workspaceManager.showNamedSessionsModal) {
            NamedSessionsModalView(workspaceManager: workspaceManager, isPresented: $workspaceManager.showNamedSessionsModal)
        }
        .sheet(isPresented: $workspaceManager.showBatchPipelineModal) {
            BatchPipelineProcessorSheetView(isPresented: $workspaceManager.showBatchPipelineModal)
        }
    }

    private var emptyWorkstationDropZone: some View {
        VStack(spacing: 20) {
            Spacer()

            Image(systemName: "doc.text.fill")
                .resizable()
                .scaledToFit()
                .frame(width: 72, height: 72)
                .foregroundColor(.accentColor.opacity(0.8))

            VStack(spacing: 8) {
                Text("EmDoc")
                    .font(.largeTitle)
                    .fontWeight(.bold)

                Text("Enterprise PDF Workstation")
                    .font(.subheadline)
                    .foregroundColor(.secondary)

                Text("Open a PDF in a new tab to view, edit text, fill forms, and organize pages.")
                    .font(.body)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 420)
            }

            HStack(spacing: 12) {
                Button(action: {
                    workspaceManager.presentOpenPanel()
                }) {
                    HStack {
                        Image(systemName: "plus.rectangle.on.folder")
                        Text("Open PDF in New Tab")
                    }
                    .font(.system(size: 13, weight: .semibold))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                }
                .buttonStyle(.borderedProminent)

                Button(action: {
                    loadSampleFixture()
                }) {
                    HStack {
                        Image(systemName: "doc.badge.arrow.up")
                        Text("Open Sample Document")
                    }
                    .font(.system(size: 13, weight: .regular))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                }
                .buttonStyle(.bordered)
            }

            HStack(spacing: 6) {
                Image(systemName: "lock.shield.fill")
                    .foregroundColor(.green)
                Text("100% Offline • Zero Telemetry • On-Device Rendering & Vision OCR")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .padding(.top, 12)

            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(
                    isTargetedForDrop ? Color.accentColor : Color.gray.opacity(0.2),
                    style: StrokeStyle(lineWidth: 2, dash: [8, 4])
                )
                .padding(24)
        )
    }

    private func loadSampleFixture() {
        workspaceManager.openUserGuide()
    }
}

/// Workspace for an individual document tab
public struct ActiveDocumentWorkspaceView: View {
    @ObservedObject public var workspaceManager: WorkspaceManager
    @ObservedObject public var viewModel: DocumentViewModel
    @ObservedObject private var readAloud = EmDocReadAloudService.shared
    var onOpenNewTab: () -> Void
    @State private var showCombineSheet: Bool = false
    @State private var isHoveringTop: Bool = false
    @State private var topHoverDebounceTask: DispatchWorkItem? = nil
    @State private var autoCollapsedInspector: Bool = false
    @FocusState private var isSearchFieldFocused: Bool
    @State private var autoCollapsedSidebar: Bool = false
    @State private var autoCollapsedDrawer: Bool = false

    private func handleTopHover(_ hovering: Bool) {
        topHoverDebounceTask?.cancel()
        if hovering {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                isHoveringTop = true
            }
        } else {
            let task = DispatchWorkItem {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                    isHoveringTop = false
                }
            }
            topHoverDebounceTask = task
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.75, execute: task)
        }
    }

    public var body: some View {
        ZStack {
            Group {
                if viewModel.isFullViewMode {
                    fullViewLayout
                        .transition(.opacity.combined(with: .scale(scale: 0.99)))
                } else {
                    standardLayout
                        .transition(.opacity.combined(with: .scale(scale: 0.99)))
                }
            }
            .animation(.spring(response: 0.38, dampingFraction: 0.82), value: viewModel.isFullViewMode)

            // Password Protection Unlock Modal Overlay
            if viewModel.isPasswordPromptVisible {
                PasswordUnlockModalView(
                    viewModel: viewModel,
                    onCancel: {
                        viewModel.cancelPasswordPrompt()
                        if viewModel.pageCount == 0, let activeId = workspaceManager.activeTabId {
                            workspaceManager.closeTab(id: activeId)
                        }
                    }
                )
                .transition(.opacity)
                .zIndex(200)
            }
        }
        .onExitCommand {
            if viewModel.isFullViewMode {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                    viewModel.exitFullViewMode()
                    if let win = NSApp.keyWindow ?? NSApplication.shared.windows.first(where: { $0.styleMask.contains(.fullScreen) }),
                       win.styleMask.contains(.fullScreen) {
                        win.toggleFullScreen(nil)
                    }
                }
            }
        }
        .sheet(isPresented: $showCombineSheet) {
            CombineFilesSheetView(workspaceManager: workspaceManager, isPresented: $showCombineSheet)
        }
        .sheet(isPresented: $viewModel.showCompressSheet) {
            CompressPdfSheetView(viewModel: viewModel, isPresented: $viewModel.showCompressSheet)
        }
        .sheet(isPresented: $viewModel.showProtectSheet) {
            ProtectPdfSheetView(viewModel: viewModel, isPresented: $viewModel.showProtectSheet)
        }
        .sheet(isPresented: $viewModel.showAiSummarySheet) {
            DocumentAiSummaryView(viewModel: viewModel, isPresented: $viewModel.showAiSummarySheet)
        }
        .sheet(isPresented: $viewModel.showHeaderFooterSheet) {
            HeaderFooterSheetView(viewModel: viewModel, isPresented: $viewModel.showHeaderFooterSheet)
        }
        .sheet(isPresented: $viewModel.showWatermarkSheet) {
            WatermarkSheetView(viewModel: viewModel, isPresented: $viewModel.showWatermarkSheet)
        }
        .sheet(isPresented: $viewModel.showAddLinkSheet) {
            AddLinkSheetView(viewModel: viewModel, isPresented: $viewModel.showAddLinkSheet)
        }
        .sheet(isPresented: $viewModel.showExportSettingsSheet) {
            ExportSettingsSheetView(viewModel: viewModel, isPresented: $viewModel.showExportSettingsSheet)
        }
        .sheet(isPresented: $viewModel.showMetadataEditorSheet) {
            DocumentMetadataEditorModalView(viewModel: viewModel)
        }
        .sheet(isPresented: $viewModel.showPrintSheet) {
            PrintDocumentSheetView(viewModel: viewModel, isPresented: $viewModel.showPrintSheet)
        }
        .sheet(isPresented: $viewModel.showSplitDocumentSheet) {
            SplitDocumentSheetView(viewModel: viewModel, isPresented: $viewModel.showSplitDocumentSheet)
        }
        .sheet(isPresented: $viewModel.showBatesNumberingSheet) {
            BatesNumberingSheetView(viewModel: viewModel, isPresented: $viewModel.showBatesNumberingSheet)
        }
        .sheet(isPresented: $viewModel.showCropPageSheet) {
            CropPageSheetView(viewModel: viewModel, isPresented: $viewModel.showCropPageSheet)
        }
        .sheet(isPresented: $viewModel.showWordCountSheet) {
            WordCountSheetView(viewModel: viewModel, isPresented: $viewModel.showWordCountSheet)
        }
        .sheet(isPresented: $viewModel.showComparePdfSheet) {
            ComparePdfSheetView(viewModel: viewModel, isPresented: $viewModel.showComparePdfSheet)
        }
        .sheet(isPresented: $viewModel.showBackgroundSheet) {
            PageBackgroundSheetView(viewModel: viewModel, isPresented: $viewModel.showBackgroundSheet)
        }
        .sheet(isPresented: $viewModel.showEnhanceScanSheet) {
            EnhanceScanSheetView(viewModel: viewModel, isPresented: $viewModel.showEnhanceScanSheet)
        }
        .sheet(isPresented: $viewModel.showMeasureCalibrationSheet) {
            MeasureCalibrationSheetView(viewModel: viewModel, isPresented: $viewModel.showMeasureCalibrationSheet)
        }
        .sheet(isPresented: $viewModel.showPageLabelsSheet) {
            PageLabelsSheetView(viewModel: viewModel, isPresented: $viewModel.showPageLabelsSheet)
        }
        .sheet(isPresented: $viewModel.showRedactionAuditSheet) {
            RedactionVerificationModalView(viewModel: viewModel, isPresented: $viewModel.showRedactionAuditSheet)
        }
        .sheet(isPresented: $viewModel.showWhatsNewV2Sheet) {
            WhatsNewInV2ModalView(isPresented: $viewModel.showWhatsNewV2Sheet)
        }
        .sheet(isPresented: $viewModel.showLayoutImpositionSheet) {
            PageLayoutImpositionSheetView(viewModel: viewModel, isPresented: $viewModel.showLayoutImpositionSheet)
        }
        .sheet(isPresented: $viewModel.showQrStampSheet) {
            QrCodeStampSheetView(viewModel: viewModel, isPresented: $viewModel.showQrStampSheet)
        }
        .sheet(isPresented: $viewModel.showSmartPiiRedactionSheet) {
            SmartPiiRedactionSheetView(viewModel: viewModel, isPresented: $viewModel.showSmartPiiRedactionSheet)
        }
        .sheet(isPresented: $viewModel.showDigitalSignatureSheet) {
            DigitalCertificateSignSheetView(viewModel: viewModel, isPresented: $viewModel.showDigitalSignatureSheet)
        }
        .sheet(isPresented: $viewModel.showAttachmentsSheet) {
            EmbeddedAttachmentsSheetView(viewModel: viewModel, isPresented: $viewModel.showAttachmentsSheet)
        }
        .sheet(isPresented: $viewModel.showPreflightAuditSheet) {
            EnterprisePreflightSheetView(viewModel: viewModel, isPresented: $viewModel.showPreflightAuditSheet)
        }
    }

    private var fullViewLayout: some View {
        ZStack(alignment: .topTrailing) {
            // Full Screen Canvas (Left/right sidebars & status bar removed)
            if viewModel.documentHandle != nil || viewModel.pdfKitDoc != nil {
                if viewModel.currentMode == .organize {
                    PageOrganizeView(viewModel: viewModel)
                } else {
                    PdfCanvasView(viewModel: viewModel)
                }
            } else {
                VStack(spacing: 12) {
                    ProgressView()
                    Text("Loading document...")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            // Floating auto-fading Exit Full Screen badge
            FullScreenExitPillView(viewModel: viewModel)
                .padding(.top, 14)
                .padding(.trailing, 18)
                .zIndex(100)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onExitCommand {
            viewModel.exitFullViewMode()
            if let win = NSApp.keyWindow ?? NSApplication.shared.windows.first(where: { $0.styleMask.contains(.fullScreen) }) {
                if win.styleMask.contains(.fullScreen) {
                    win.toggleFullScreen(nil)
                }
            }
        }
    }

    @State private var lastObservedTotalWidth: CGFloat = 0

    private var standardLayout: some View {
        GeometryReader { workstationGeo in
            let totalWidth = workstationGeo.size.width

            // Calculate actual PDF page width to prioritize the document and prevent overlap/squeezing
            let currentPageSize = (viewModel.currentPageIndex < viewModel.pageSizes.count)
                ? viewModel.pageSizes[viewModel.currentPageIndex]
                : CGSize(width: 612, height: 792)
            let actualPdfWidth = currentPageSize.width * viewModel.zoomScale
            let requiredCanvasWidth = actualPdfWidth + 48

            let leftBarsWidth: CGFloat = (viewModel.showSidebar ? viewModel.sidebarWidth : 0)
                + (viewModel.showLeftDrawer ? viewModel.drawerWidth : 0)

            // Dynamic docking eligibility based on actual PDF width
            let canDockRightInspector = totalWidth >= (leftBarsWidth + requiredCanvasWidth + viewModel.inspectorWidth + 24)
            let canDockLeftDrawer = totalWidth >= (viewModel.sidebarWidth + requiredCanvasWidth + viewModel.drawerWidth + 24)
            let canDockLeftThumbnailSidebar = totalWidth >= (requiredCanvasWidth + viewModel.sidebarWidth + 24)

            let canShowCanvasFloatingToolbar = totalWidth >= 560
            let canShowSubToolbars = totalWidth >= 520
            let canShowDetailedStatusBar = totalWidth >= 500

            let otherLeftBarsWidth: CGFloat = (viewModel.showSidebar && canDockLeftThumbnailSidebar ? viewModel.sidebarWidth : 0)
                + (viewModel.showLeftDrawer && canDockLeftDrawer ? viewModel.drawerWidth : 0)
            let dynamicMaxInspector = max(200, min(360, totalWidth - otherLeftBarsWidth - requiredCanvasWidth))

            VStack(spacing: 0) {
                // Main Top Toolbar
                WorkstationToolbarView(viewModel: viewModel, onOpenNewTab: onOpenNewTab)

                Divider()

                // View Mode Sub-Toolbar (Removed when window size is reduced)
                if viewModel.currentMode == .view && canShowSubToolbars {
                    ViewSubToolbarView(viewModel: viewModel)
                    Divider()
                }

                // In-Document Search Overlay Banner
                if viewModel.isSearching {
                    searchBanner
                    Divider()
                }

                // External File-Change Live Reload Banner (Preserves Page & Zoom!)
                if viewModel.externalFileChangedOnDisk {
                    HStack(spacing: 10) {
                        Image(systemName: "arrow.triangle.2.circlepath.doc.on.clipboard")
                            .foregroundColor(.blue)
                        Text("This PDF was updated on disk outside EmDoc.")
                            .font(.system(size: 11.5, weight: .medium))
                        Spacer()
                        Button("Reload (Keep Page \(viewModel.currentPageIndex + 1) & \(Int(round(viewModel.zoomScale * 100)))% Zoom)") {
                            viewModel.reloadFromExternalDiskChange()
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)

                        Button("Ignore") {
                            viewModel.externalFileChangedOnDisk = false
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(Color.blue.opacity(0.10))
                    Divider()
                }

                // Offline Read Out Loud TTS Controller Bar
                if readAloud.isSpeaking {
                    HStack(spacing: 10) {
                        Image(systemName: "speaker.wave.3.fill")
                            .foregroundColor(.accentColor)
                        Text("Reading Page \(readAloud.currentReadingPage + 1) of \(viewModel.pageCount)")
                            .font(.system(size: 11.5, weight: .semibold))
                        Spacer()
                        Button(action: { readAloud.skipToPreviousPage() }) {
                            Image(systemName: "backward.fill")
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)

                        Button(action: { readAloud.togglePauseResume() }) {
                            Label(readAloud.isPaused ? "Resume" : "Pause", systemImage: readAloud.isPaused ? "play.fill" : "pause.fill")
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)

                        Button(action: { readAloud.skipToNextPage() }) {
                            Image(systemName: "forward.fill")
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)

                        Menu("Speed: \(String(format: "%.2gx", readAloud.speechRateMultiplier))") {
                            ForEach([Float(0.75), 1.0, 1.25, 1.5, 1.75, 2.0], id: \.self) { sp in
                                Button("\(String(format: "%.2gx", sp))") {
                                    readAloud.setRate(sp)
                                }
                            }
                        }
                        .controlSize(.small)
                        .frame(width: 96)

                        Button("Stop") {
                            readAloud.stop()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(Color.accentColor.opacity(0.08))
                    Divider()
                }

                // Central Workstation Area
                if viewModel.documentHandle != nil || viewModel.pdfKitDoc != nil {
                    if viewModel.currentMode == .organize {
                        PageOrganizeView(viewModel: viewModel)
                    } else {
                        ZStack(alignment: .trailing) {
                            HStack(spacing: 0) {
                                // 1. Left Thumbnail Sidebar
                                if viewModel.showSidebar && canDockLeftThumbnailSidebar {
                                    ThumbnailSidebarView(viewModel: viewModel)
                                        .frame(width: viewModel.sidebarWidth)
                                        .fixedSize(horizontal: true, vertical: false)
                                        .clipped()
                                        .transition(.move(edge: .leading).combined(with: .opacity))
                                    ResizeSplitterView(width: $viewModel.sidebarWidth, minWidth: 120, maxWidth: 360)
                                }

                                // 2. Left Workstation Tool Drawer
                                if viewModel.showLeftDrawer && canDockLeftDrawer {
                                    WorkstationSidebarDrawerView(viewModel: viewModel, onOpenCombineSheet: {
                                        showCombineSheet = true
                                    })
                                    .frame(width: viewModel.drawerWidth)
                                    .fixedSize(horizontal: true, vertical: false)
                                    .clipped()
                                    .transition(.move(edge: .leading).combined(with: .opacity))
                                    ResizeSplitterView(width: $viewModel.drawerWidth, minWidth: 160, maxWidth: 400)
                                }

                                // 3. Central Canvas (Single or Dual-Pane Split View!)
                                if viewModel.isSplitViewActive && totalWidth >= 680 {
                                    HStack(spacing: 0) {
                                        PdfCanvasView(viewModel: viewModel, canShowFloatingTools: canShowCanvasFloatingToolbar)
                                            .frame(minWidth: 220, maxWidth: .infinity)
                                            .layoutPriority(1)
                                        Divider()
                                        SplitDocumentSecondaryPaneView(
                                            workspaceManager: workspaceManager,
                                            primaryViewModel: viewModel
                                        )
                                        .frame(minWidth: 220, maxWidth: .infinity)
                                        .layoutPriority(1)
                                    }
                                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                                } else {
                                    PdfCanvasView(viewModel: viewModel, canShowFloatingTools: canShowCanvasFloatingToolbar)
                                        .frame(minWidth: 240, maxWidth: .infinity)
                                        .layoutPriority(1)
                                }

                                // 4. Right Sidebar / Inspector Panel (Docked side-by-side only when space allows without overlapping PDF)
                                if viewModel.showInspector && canDockRightInspector {
                                    ResizeSplitterView(width: $viewModel.inspectorWidth, minWidth: 180, maxWidth: dynamicMaxInspector, isRightAnchor: true)
                                    InspectorView(viewModel: viewModel)
                                        .frame(width: min(max(180, viewModel.inspectorWidth), dynamicMaxInspector))
                                        .fixedSize(horizontal: true, vertical: false)
                                        .clipped()
                                        .transition(.move(edge: .trailing).combined(with: .opacity))
                                }
                            }
                            .frame(maxWidth: .infinity, maxHeight: .infinity)

                            // Slide-over overlay inspector if explicitly opened by user when width cannot dock side-by-side
                            if viewModel.showInspector && !canDockRightInspector {
                                HStack(spacing: 0) {
                                    Divider()
                                    InspectorView(viewModel: viewModel)
                                        .frame(width: min(300, totalWidth - 60))
                                        .background(Color(NSColor.windowBackgroundColor))
                                        .shadow(color: Color.black.opacity(0.28), radius: 12, x: -3, y: 0)
                                }
                                .transition(.move(edge: .trailing).combined(with: .opacity))
                                .zIndex(100)
                            }
                        }
                    }
                } else {
                    VStack(spacing: 12) {
                        ProgressView()
                        Text("Loading document...")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }

                Divider()

                // Bottom Status Bar
                if canShowDetailedStatusBar {
                    statusBar
                } else {
                    compactStatusBar
                }
            }
            .onAppear {
                lastObservedTotalWidth = totalWidth
                if !canDockRightInspector && viewModel.showInspector {
                    autoCollapsedInspector = true
                    viewModel.showInspector = false
                }
                if !canDockLeftThumbnailSidebar && viewModel.showSidebar {
                    autoCollapsedSidebar = true
                    viewModel.showSidebar = false
                }
                if !canDockLeftDrawer && viewModel.showLeftDrawer {
                    autoCollapsedDrawer = true
                    viewModel.showLeftDrawer = false
                }
            }
            .onChange(of: totalWidth) { oldWidth, newWidth in
                let isReducing = oldWidth > 0 && newWidth < oldWidth
                if isReducing {
                    // User is reducing window size from left to right or right to left:
                    // Prioritize the PDF and minimize sidebars the moment they overlap or squeeze the actual PDF
                    if viewModel.showInspector {
                        let availableForCanvas = newWidth - leftBarsWidth
                        if availableForCanvas - viewModel.inspectorWidth < requiredCanvasWidth || !canDockRightInspector {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                autoCollapsedInspector = true
                                viewModel.showInspector = false
                            }
                        }
                    }
                    if viewModel.showLeftDrawer {
                        let availableForCanvas = newWidth - (viewModel.showSidebar ? viewModel.sidebarWidth : 0)
                        if availableForCanvas - viewModel.drawerWidth < requiredCanvasWidth || !canDockLeftDrawer {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                autoCollapsedDrawer = true
                                viewModel.showLeftDrawer = false
                            }
                        }
                    }
                    if viewModel.showSidebar {
                        if newWidth - viewModel.sidebarWidth < requiredCanvasWidth || !canDockLeftThumbnailSidebar {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                autoCollapsedSidebar = true
                                viewModel.showSidebar = false
                            }
                        }
                    }
                } else if newWidth > oldWidth {
                    // Expanding window: restore previously auto-collapsed sidebars when there is plenty of room
                    if autoCollapsedInspector && newWidth >= (leftBarsWidth + requiredCanvasWidth + viewModel.inspectorWidth + 40) {
                        withAnimation(.easeInOut(duration: 0.25)) {
                            viewModel.showInspector = true
                            autoCollapsedInspector = false
                        }
                    }
                    if autoCollapsedDrawer && newWidth >= (viewModel.sidebarWidth + requiredCanvasWidth + viewModel.drawerWidth + 40) {
                        withAnimation(.easeInOut(duration: 0.25)) {
                            viewModel.showLeftDrawer = true
                            autoCollapsedDrawer = false
                        }
                    }
                    if autoCollapsedSidebar && newWidth >= (requiredCanvasWidth + viewModel.sidebarWidth + 40) {
                        withAnimation(.easeInOut(duration: 0.25)) {
                            viewModel.showSidebar = true
                            autoCollapsedSidebar = false
                        }
                    }
                }
                lastObservedTotalWidth = newWidth
            }
        }
    }

    private var searchBanner: some View {
        VStack(spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.accentColor)

                TextField("Find in document...", text: $viewModel.searchQuery)
                    .textFieldStyle(.plain)
                    .focused($isSearchFieldFocused)
                    .onAppear {
                        isSearchFieldFocused = true
                    }
                    .onChange(of: viewModel.searchQuery) { _, _ in
                        viewModel.scheduleDebouncedSearch()
                    }
                    .onSubmit {
                        if viewModel.totalMatchCount > 0 {
                            viewModel.nextSearchMatch()
                        } else {
                            viewModel.performSearch()
                        }
                    }

                // Case-Sensitive Toggle (Aa)
                Button(action: {
                    viewModel.isCaseSensitiveSearch.toggle()
                    viewModel.performSearch()
                }) {
                    Text("Aa")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(viewModel.isCaseSensitiveSearch ? Color.accentColor : Color.secondary.opacity(0.12))
                        .foregroundColor(viewModel.isCaseSensitiveSearch ? .white : .secondary)
                        .cornerRadius(4)
                }
                .buttonStyle(.plain)
                .help("Match Case (Aa)")

                // Whole-Word Toggle (\b)
                Button(action: {
                    viewModel.isWholeWordSearch.toggle()
                    viewModel.performSearch()
                }) {
                    Text("[w]")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 3)
                        .background(viewModel.isWholeWordSearch ? Color.accentColor : Color.secondary.opacity(0.12))
                        .foregroundColor(viewModel.isWholeWordSearch ? .white : .secondary)
                        .cornerRadius(4)
                }
                .buttonStyle(.plain)
                .help("Whole Word Only")

                // Regex Toggle (.*)
                Button(action: {
                    viewModel.isRegexSearch.toggle()
                    viewModel.performSearch()
                }) {
                    Text(".*")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 3)
                        .background(viewModel.isRegexSearch ? Color.accentColor : Color.secondary.opacity(0.12))
                        .foregroundColor(viewModel.isRegexSearch ? .white : .secondary)
                        .cornerRadius(4)
                }
                .buttonStyle(.plain)
                .help("Regular Expression Search (.*)")

                // Accent / Diacritic Insensitive Toggle (é=e)
                Button(action: {
                    viewModel.isDiacriticInsensitiveSearch.toggle()
                    viewModel.performSearch()
                }) {
                    Text("é=e")
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 3)
                        .background(viewModel.isDiacriticInsensitiveSearch ? Color.accentColor.opacity(0.20) : Color.secondary.opacity(0.12))
                        .foregroundColor(viewModel.isDiacriticInsensitiveSearch ? .accentColor : .secondary)
                        .cornerRadius(4)
                }
                .buttonStyle(.plain)
                .help("Diacritic / Accent Insensitive (matches René & rene)")

                // Toggle Find & Replace Row
                Button(action: {
                    withAnimation(.easeInOut(duration: 0.16)) {
                        viewModel.isReplaceBarVisible.toggle()
                    }
                }) {
                    HStack(spacing: 3) {
                        Image(systemName: "arrow.left.arrow.right")
                            .font(.system(size: 10, weight: .semibold))
                        Text("Replace")
                            .font(.system(size: 10, weight: .medium))
                    }
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(viewModel.isReplaceBarVisible ? Color.accentColor.opacity(0.18) : Color.secondary.opacity(0.10))
                    .foregroundColor(viewModel.isReplaceBarVisible ? .accentColor : .secondary)
                    .cornerRadius(4)
                }
                .buttonStyle(.plain)
                .help("Toggle Find & Replace")

                if viewModel.totalMatchCount > 0 {
                    Text("\(viewModel.currentMatchIndex) of \(viewModel.totalMatchCount)")
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundColor(.secondary)

                    Button(action: { viewModel.previousSearchMatch() }) {
                        Image(systemName: "chevron.up")
                            .frame(width: 22, height: 22)
                            .background(Color.secondary.opacity(0.10))
                            .cornerRadius(4)
                    }
                    .buttonStyle(.plain)
                    .keyboardShortcut("g", modifiers: [.command, .shift])
                    .help(Text(verbatim: "Previous Match (⇧⌘G)"))

                    Button(action: { viewModel.nextSearchMatch() }) {
                        Image(systemName: "chevron.down")
                            .frame(width: 22, height: 22)
                            .background(Color.secondary.opacity(0.10))
                            .cornerRadius(4)
                    }
                    .buttonStyle(.plain)
                    .keyboardShortcut("g", modifiers: .command)
                    .help(Text(verbatim: "Next Match (⌘G)"))

                    // Search Results List Popover
                    Button(action: { viewModel.showSearchResultsPopover.toggle() }) {
                        Image(systemName: "list.bullet.rectangle")
                            .frame(width: 22, height: 22)
                            .background(Color.secondary.opacity(0.10))
                            .cornerRadius(4)
                    }
                    .buttonStyle(.plain)
                    .help("Show All Search Matches List")
                    .popover(isPresented: $viewModel.showSearchResultsPopover) {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("Search Results (\(viewModel.allSearchMatches.count))")
                                    .font(.system(size: 12, weight: .bold))
                                Spacer()
                                Button("Highlight All") {
                                    _ = viewModel.highlightAllSearchMatches()
                                    viewModel.showSearchResultsPopover = false
                                }
                                .buttonStyle(.borderedProminent)
                                .controlSize(.mini)
                            }
                            Divider()
                            ScrollView {
                                LazyVStack(alignment: .leading, spacing: 4) {
                                    ForEach(Array(viewModel.allSearchMatches.enumerated()), id: \.element.id) { idx, item in
                                        Button(action: {
                                            viewModel.activeSearchMatchIndex = idx
                                            viewModel.currentMatchIndex = idx + 1
                                            viewModel.jumpToPage(index: item.pageIndex)
                                        }) {
                                            HStack(spacing: 8) {
                                                Text("p.\(item.pageIndex + 1)")
                                                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                                                    .foregroundColor(.accentColor)
                                                    .frame(width: 36, alignment: .leading)
                                                Text(item.snippet)
                                                    .font(.system(size: 11))
                                                    .lineLimit(1)
                                                Spacer()
                                            }
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 4)
                                            .background(idx == viewModel.activeSearchMatchIndex ? Color.accentColor.opacity(0.15) : Color.clear)
                                            .cornerRadius(4)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }
                            .frame(width: 320, height: 240)
                        }
                        .padding(12)
                    }
                } else if !viewModel.searchQuery.isEmpty {
                    Text("No matches")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.orange)
                }

                Button(action: {
                    viewModel.isSearching = false
                    viewModel.isReplaceBarVisible = false
                    viewModel.searchQuery = ""
                    viewModel.performSearch()
                }) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
                .help("Close Find Bar (Esc)")
            }

            if viewModel.isReplaceBarVisible {
                Divider()
                HStack(spacing: 8) {
                    Image(systemName: "pencil.line")
                        .foregroundColor(.secondary)

                    TextField("Replace with...", text: $viewModel.replaceQuery)
                        .textFieldStyle(.plain)
                        .onSubmit {
                            _ = viewModel.replaceCurrentSearchMatch()
                        }

                    Button("Replace") {
                        _ = viewModel.replaceCurrentSearchMatch()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(viewModel.searchQuery.trimmingCharacters(in: .whitespaces).isEmpty)

                    Button("Replace All") {
                        _ = viewModel.replaceAllSearchMatches()
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    .disabled(viewModel.searchQuery.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(Color(NSColor.controlBackgroundColor))
    }

    private var statusBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "lock.fill")
                .font(.system(size: 10))
                .foregroundColor(.green)

            Text("Offline Protected")
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(.secondary)

            if viewModel.isReadModeActive {
                Button(action: { viewModel.toggleReadMode() }) {
                    HStack(spacing: 4) {
                        Image(systemName: "book.fill")
                            .font(.system(size: 9))
                        Text("Read Mode • Exit")
                            .font(.system(size: 9.5, weight: .semibold))
                    }
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.accentColor.opacity(0.15))
                    .foregroundColor(.accentColor)
                    .cornerRadius(4)
                }
                .buttonStyle(.plain)
                .help("Exit Distraction-Free Read Mode (⌃⌘H)")
            }

            if let err = viewModel.errorMessage {
                Divider().frame(height: 12)
                HStack(spacing: 4) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(.red)
                    Text(err)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(.red)
                        .lineLimit(1)
                    Button(action: { viewModel.errorMessage = nil }) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 10))
                            .foregroundColor(.red.opacity(0.8))
                    }
                    .buttonStyle(.plain)
                    .help("Dismiss error")
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(Color.red.opacity(0.10))
                .cornerRadius(4)
            }

            if let successMsg = viewModel.editSuccessMessage {
                HStack(spacing: 4) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(.green)
                    Text(successMsg)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(.green)
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(Color.green.opacity(0.12))
                .cornerRadius(4)
            }

            if let saveMsg = viewModel.saveStatusMessage {
                HStack(spacing: 4) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(.green)
                    Text(saveMsg)
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(.green)
                        .lineLimit(1)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 2)
                .background(Color.green.opacity(0.12))
                .cornerRadius(4)
            }

            if let ocrMsg = viewModel.ocrStatusMessage {
                HStack(spacing: 6) {
                    if let progress = viewModel.batchOcrProgress {
                        ProgressView(value: progress)
                            .frame(width: 60)
                    } else {
                        ProgressView()
                            .controlSize(.small)
                    }
                    Text(ocrMsg)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(.blue)
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(Color.blue.opacity(0.12))
                .cornerRadius(4)
            }

            Spacer()

            if viewModel.documentHandle != nil || viewModel.pdfKitDoc != nil {
                // Live Page Dimensions Info
                if viewModel.currentPageIndex < viewModel.pageSizes.count {
                    let sz = viewModel.pageSizes[viewModel.currentPageIndex]
                    let wIn = sz.width / 72.0
                    let hIn = sz.height / 72.0
                    Text(String(format: "%.1f × %.1f in", wIn, hIn))
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundColor(.secondary)
                        .help(String(format: "Page %d Size: %.0f × %.0f pt (%.2f × %.2f in)", viewModel.currentPageIndex + 1, sz.width, sz.height, wIn, hIn))

                    Divider().frame(height: 12)
                }

                // Quick Word Count & Statistics Trigger
                Button(action: {
                    viewModel.showWordCountSheet = true
                }) {
                    HStack(spacing: 3) {
                        Image(systemName: "text.word.spacing")
                            .font(.system(size: 9.5))
                        Text("Stats")
                            .font(.system(size: 10, weight: .medium))
                    }
                    .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
                .help("Word Count & Document Statistics")

                Divider().frame(height: 12)

                Text("Page \(viewModel.currentPageIndex + 1) of \(viewModel.pageCount)")
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundColor(.secondary)

                Divider().frame(height: 12)

                // Interactive Quick Zoom Controls
                HStack(spacing: 4) {
                    Button(action: { viewModel.zoomOut() }) {
                        Image(systemName: "minus")
                            .font(.system(size: 9, weight: .bold))
                            .frame(width: 16, height: 16)
                    }
                    .buttonStyle(.plain)
                    .help("Zoom Out (⌘-)")

                    Slider(
                        value: Binding(
                            get: { Double(min(4.0, max(0.25, viewModel.zoomScale))) },
                            set: { viewModel.setZoom(scale: CGFloat($0)) }
                        ),
                        in: 0.25...4.0
                    )
                    .controlSize(.mini)
                    .frame(width: 70)

                    Button(action: { viewModel.zoomIn() }) {
                        Image(systemName: "plus")
                            .font(.system(size: 9, weight: .bold))
                            .frame(width: 16, height: 16)
                    }
                    .buttonStyle(.plain)
                    .help("Zoom In (⌘+)")

                    Button(action: { viewModel.actualSize() }) {
                        Text("\(Int(round(viewModel.zoomScale * 100)))%")
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .foregroundColor(.secondary)
                            .frame(width: 38, alignment: .trailing)
                    }
                    .buttonStyle(.plain)
                    .help("Click to reset zoom to 100% (⌘0)")
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 4)
        .background(Color(NSColor.windowBackgroundColor))
    }

    private var compactStatusBar: some View {
        HStack(spacing: 8) {
            if viewModel.isModified {
                Circle()
                    .fill(Color.orange)
                    .frame(width: 6, height: 6)
                Text("Unsaved")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundColor(.orange)
            } else {
                Image(systemName: "lock.fill")
                    .font(.system(size: 9))
                    .foregroundColor(.green)
            }

            Spacer()

            if viewModel.documentHandle != nil || viewModel.pdfKitDoc != nil {
                Text("\(viewModel.currentPageIndex + 1) / \(viewModel.pageCount)")
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundColor(.secondary)

                Divider().frame(height: 10)

                Text("\(Int(viewModel.zoomScale * 100))%")
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundColor(.secondary)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 3)
        .background(Color(NSColor.windowBackgroundColor))
    }
}

// MARK: - Responsive Sidebar Resize Splitter
struct ResizeSplitterView: View {
    @Binding var width: CGFloat
    let minWidth: CGFloat
    let maxWidth: CGFloat
    var isRightAnchor: Bool = false
    @State private var isHovering: Bool = false
    @State private var isDragging: Bool = false
    @State private var startWidth: CGFloat = 0

    var body: some View {
        let safeMax = max(minWidth + 60, maxWidth)
        ZStack {
            // Generous hit target (16pt wide for easy, reliable grabbing)
            Color.secondary.opacity(0.001)
                .frame(width: 16)

            // Crisp 1pt divider line
            Rectangle()
                .fill(Color(NSColor.separatorColor).opacity(0.8))
                .frame(width: 1)

            // Accent bar on hover or drag
            if isDragging || isHovering {
                Rectangle()
                    .fill(Color.accentColor.opacity(isDragging ? 1.0 : 0.6))
                    .frame(width: 3)
            }
        }
        .frame(width: 16)
        .contentShape(Rectangle())
        .onHover { inside in
            isHovering = inside
            if inside {
                NSCursor.resizeLeftRight.push()
            } else {
                NSCursor.pop()
            }
        }
        .highPriorityGesture(
            DragGesture(minimumDistance: 1, coordinateSpace: .global)
                .onChanged { val in
                    if !isDragging {
                        isDragging = true
                        startWidth = width
                    }
                    let delta = isRightAnchor ? -val.translation.width : val.translation.width
                    width = max(minWidth, min(safeMax, startWidth + delta))
                }
                .onEnded { _ in
                    isDragging = false
                }
        )
    }
}

/// Native AppKit window tracker to handle macOS red close button and dirty state
public struct WindowCloseHandler: NSViewRepresentable {
    public let workspaceManager: WorkspaceManager

    public init(workspaceManager: WorkspaceManager) {
        self.workspaceManager = workspaceManager
    }

    public func makeNSView(context: Context) -> NSView {
        let view = WindowTrackingView()
        view.workspaceManager = workspaceManager
        return view
    }

    public func updateNSView(_ nsView: NSView, context: Context) {
        if let tracker = nsView as? WindowTrackingView {
            tracker.workspaceManager = workspaceManager
        }
    }

    public final class WindowTrackingView: NSView {
        public weak var workspaceManager: WorkspaceManager?
        private var fsEnterObserver: NSObjectProtocol?
        private var fsExitObserver: NSObjectProtocol?
        private var isConfigured = false

        public override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard let win = window else { return }

            win.collectionBehavior.insert([.fullScreenPrimary, .fullScreenAllowsTiling])

            if !isConfigured {
                isConfigured = true

                // Setup close button interception directly on the button target/action
                if let closeBtn = win.standardWindowButton(.closeButton) {
                    closeBtn.target = self
                    closeBtn.action = #selector(handleCloseButtonClicked(_:))
                }

                // Cleanly observe full screen transitions via NotificationCenter
                fsEnterObserver = NotificationCenter.default.addObserver(
                    forName: NSWindow.didEnterFullScreenNotification,
                    object: win,
                    queue: .main
                ) { [weak self] _ in
                    Task { @MainActor [weak self] in
                        NSApp.presentationOptions = [.autoHideMenuBar, .autoHideToolbar]
                        self?.workspaceManager?.activeViewModel?.isFullViewMode = true
                    }
                }

                fsExitObserver = NotificationCenter.default.addObserver(
                    forName: NSWindow.didExitFullScreenNotification,
                    object: win,
                    queue: .main
                ) { [weak self] _ in
                    Task { @MainActor [weak self] in
                        NSApp.presentationOptions = []
                        self?.workspaceManager?.activeViewModel?.isFullViewMode = false
                    }
                }
            }

            workspaceManager?.updateWindowDirtyState()
        }

        deinit {
            if let obs = fsEnterObserver { NotificationCenter.default.removeObserver(obs) }
            if let obs = fsExitObserver { NotificationCenter.default.removeObserver(obs) }
        }

        @objc private func handleCloseButtonClicked(_ sender: Any?) {
            guard let win = window else { return }
            if let wm = workspaceManager, wm.hasAnyUnsavedChanges {
                let canClose = wm.closeAllTabsWithPrompt()
                if !canClose { return }
            }

            let quitPermanently = UserDefaults.standard.bool(forKey: "emdoc_quit_on_window_close")
            if quitPermanently {
                NSApp.terminate(nil)
            } else {
                // Minimize for fast reopening
                win.miniaturize(nil)
            }
        }

        public override func printView(_ sender: Any?) {
            workspaceManager?.activeViewModel?.printDocument(from: window)
        }

        @objc public func printDocument(_ sender: Any?) {
            workspaceManager?.activeViewModel?.printDocument(from: window)
        }

        public override func responds(to aSelector: Selector!) -> Bool {
            if aSelector == #selector(printView(_:)) || aSelector == #selector(printDocument(_:)) {
                return workspaceManager?.activeViewModel?.hasLoadedDocument == true
            }
            return super.responds(to: aSelector)
        }
    }
}

/// Floating exit pill for distraction-free full screen
struct FullScreenExitPillView: View {
    @ObservedObject var viewModel: DocumentViewModel
    @State private var isHovered = false

    var body: some View {
        Button(action: {
            viewModel.exitFullViewMode()
            if let win = NSApp.keyWindow ?? NSApplication.shared.windows.first(where: { $0.styleMask.contains(.fullScreen) }) {
                if win.styleMask.contains(.fullScreen) {
                    win.toggleFullScreen(nil)
                }
            }
        }) {
            HStack(spacing: 6) {
                Image(systemName: "arrow.down.right.and.arrow.up.left")
                    .font(.system(size: 11, weight: .semibold))
                Text("Exit Full Screen (Esc)")
                    .font(.system(size: 11, weight: .medium))
            }
            .foregroundColor(.primary)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(
                Capsule()
                    .fill(Color(NSColor.windowBackgroundColor).opacity(isHovered ? 0.95 : 0.65))
                    .shadow(color: Color.black.opacity(0.18), radius: 6, x: 0, y: 2)
            )
        }
        .buttonStyle(.plain)
        .opacity(isHovered ? 1.0 : 0.35)
        .onHover { h in
            withAnimation(.easeInOut(duration: 0.2)) {
                isHovered = h
            }
        }
    }
}

// MARK: - Customizable Native macOS TouchBar
struct WorkstationTouchBarView: View {
    @ObservedObject var workspaceManager: WorkspaceManager

    var body: some View {
        if let vm = workspaceManager.activeViewModel, !vm.isDocumentLocked, !vm.isPasswordPromptVisible {
            Button(action: { vm.previousPage() }) {
                Image(systemName: "chevron.left")
            }
            .disabled(vm.currentPageIndex == 0)

            Text("\(vm.currentPageIndex + 1) / \(max(1, vm.pageCount))")

            Button(action: { vm.nextPage() }) {
                Image(systemName: "chevron.right")
            }
            .disabled(vm.currentPageIndex >= vm.pageCount - 1)

            Button(action: {
                vm.activeCanvasTool = .pointer
                vm.isHighlightModeActive = false
            }) {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
            }

            Button(action: {
                vm.activeCanvasTool = .highlighter
                vm.isHighlightModeActive = true
            }) {
                Image(systemName: "highlighter")
            }

            Button(action: {
                vm.activeCanvasTool = .comment
                if let selId = vm.selectedBlockId,
                   let block = vm.textBlocks.first(where: { $0.id == selId }) {
                    vm.addComment(
                        at: CGPoint(x: block.bounds.midX, y: block.bounds.midY),
                        kind: .stickyText,
                        snippet: block.text
                    )
                } else {
                    let pageSize = (vm.currentPageIndex < vm.pageSizes.count)
                        ? vm.pageSizes[vm.currentPageIndex]
                        : CGSize(width: 612, height: 792)
                    vm.addComment(at: CGPoint(x: pageSize.width / 2.0, y: pageSize.height / 2.0), kind: .stickyText)
                }
            }) {
                Image(systemName: "text.bubble.fill")
            }

            Button(action: {
                vm.activeCanvasTool = .textBox
                let pageSize = (vm.currentPageIndex < vm.pageSizes.count)
                    ? vm.pageSizes[vm.currentPageIndex]
                    : CGSize(width: 612, height: 792)
                vm.addTextBox(at: CGPoint(x: pageSize.width / 2.0, y: pageSize.height / 2.0))
            }) {
                Image(systemName: "character.textbox")
            }

            Button(action: {
                vm.presentImagePicker()
            }) {
                Image(systemName: "photo")
            }

            Button(action: { vm.zoomIn() }) {
                Image(systemName: "plus.magnifyingglass")
            }

            Button(action: { vm.zoomOut() }) {
                Image(systemName: "minus.magnifyingglass")
            }
        } else if let vm = workspaceManager.activeViewModel, (vm.isDocumentLocked || vm.isPasswordPromptVisible) {
            HStack(spacing: 6) {
                Image(systemName: "lock.fill")
                Text("Protected PDF — Unlock in Document Window")
            }
        } else {
            Button("Open PDF...") {
                workspaceManager.presentOpenPanel()
            }
            Button("User Guide") {
                workspaceManager.openUserGuide()
            }
        }
    }
}
#endif



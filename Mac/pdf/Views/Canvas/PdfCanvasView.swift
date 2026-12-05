import SwiftUI
import AppKit
import UniformTypeIdentifiers

public struct PdfCanvasView: View {
    @ObservedObject var viewModel: DocumentViewModel
    var canShowFloatingTools: Bool = true
    @State private var startZoomScale: CGFloat = 0.0
    @State private var showCompactToolsOverride: Bool = false

    @AppStorage("emdoc_canvas_theme") private var canvasTheme: String = "system"
    @AppStorage("emdoc_canvas_custom_hex") private var canvasCustomHex: String = "#30343C"

    private var canvasBackgroundColor: Color {
        (CanvasTheme(rawValue: canvasTheme) ?? .system).resolveColor(customHex: canvasCustomHex)
    }

    public var body: some View {
        GeometryReader { proxy in
            let shouldShowTools = canShowFloatingTools && !viewModel.isReadModeActive && proxy.size.width >= 440
            ScrollViewReader { scrollProxy in
                ScrollView([.horizontal, .vertical]) {
                    canvasPageContent(proxy: proxy)
                        .padding(32)
                        .frame(minWidth: proxy.size.width, minHeight: proxy.size.height)
                }
                .scrollContentBackground(.hidden)
                .coordinateSpace(name: "CanvasViewportSpace")
                .background(canvasBackgroundColor)
                .onAppear {
                    if proxy.size.width > 0 && proxy.size.height > 0 {
                        viewModel.canvasViewportSize = proxy.size
                    }
                }
                .onChange(of: proxy.size) { _, newSize in
                    if newSize.width > 0 && newSize.height > 0 {
                        viewModel.canvasViewportSize = newSize
                    }
                }
                .onChange(of: viewModel.scrollTargetPageIndex) { _, targetIndex in
                    if let target = targetIndex {
                        withAnimation(.easeInOut(duration: 0.25)) {
                            scrollProxy.scrollTo(target, anchor: .center)
                        }
                    }
                }
                .onChange(of: shouldShowTools) { _, isWide in
                    if isWide {
                        showCompactToolsOverride = false
                    }
                }
                .overlay(floatingNavigationOverlay, alignment: .bottom)
                .overlay(highlightModeBannerView, alignment: .top)
                .overlay(drawingSuiteTopBannerView, alignment: .top)
                .overlay(measureModeBannerView, alignment: .top)
                .overlay(
                    Group {
                        if shouldShowTools || showCompactToolsOverride {
                            CanvasFloatingToolbarView(viewModel: viewModel)
                                .padding(.leading, 18)
                                .padding(.top, 24)
                                .transition(.scale(scale: 0.85).combined(with: .opacity))
                        } else if proxy.size.width >= 240 {
                            // Discreet compact button when size is reduced, preventing tools from blocking PDF text
                            Button(action: {
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                                    showCompactToolsOverride.toggle()
                                }
                            }) {
                                Image(systemName: "wrench.and.screwdriver")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(.secondary)
                                    .frame(width: 26, height: 26)
                                    .background(Color(NSColor.windowBackgroundColor).opacity(0.9))
                                    .clipShape(Circle())
                                    .shadow(color: Color.black.opacity(0.18), radius: 4, x: 0, y: 2)
                            }
                            .buttonStyle(.plain)
                            .padding(.leading, 10)
                            .padding(.top, 14)
                            .help("Show Tools")
                        }
                    },
                    alignment: .topLeading
                )
                .background(ScrollWheelZoomListener { delta in
                    let newScale = min(5.0, max(0.25, viewModel.zoomScale + delta))
                    viewModel.zoomScale = newScale
                })
                .gesture(
                    MagnificationGesture()
                        .onChanged { val in
                            if startZoomScale == 0.0 { startZoomScale = viewModel.zoomScale }
                            let newScale = min(5.0, max(0.25, startZoomScale * val))
                            viewModel.zoomScale = newScale
                        }
                        .onEnded { _ in
                            startZoomScale = 0.0
                        }
                )
                .sheet(isPresented: $viewModel.showSignatureModal) {
                    CursiveSignatureModalView(
                        viewModel: viewModel,
                        isPresented: $viewModel.showSignatureModal,
                        initialKind: viewModel.signatureModalInitialKind
                    )
                }
                .sheet(isPresented: $viewModel.showCertifiedCopyModal) {
                    CertifiedCopyModalView(viewModel: viewModel)
                }
                .sheet(isPresented: $viewModel.showRequestSignaturesModal) {
                    RequestSignaturesModalView(viewModel: viewModel)
                }
            }
        }
    }

    private var measureModeBannerView: some View {
        Group {
            if viewModel.isMeasureModeActive {
                HStack(spacing: 10) {
                    Image(systemName: "ruler.fill")
                        .foregroundColor(.pink)
                        .font(.system(size: 13, weight: .bold))
                    Picker("", selection: $viewModel.activeMeasureKind) {
                        ForEach(MeasurementKind.allCases) { k in
                            Text(k.rawValue).tag(k)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 210)
                    .controlSize(.small)

                    Picker("", selection: $viewModel.measurementScaleConfig.displayUnit) {
                        ForEach(MeasurementUnit.allCases) { u in
                            Text(u.rawValue).tag(u)
                        }
                    }
                    .frame(width: 66)
                    .controlSize(.small)
                    .onChange(of: viewModel.measurementScaleConfig.displayUnit) { _, _ in
                        viewModel.recalculateAllMeasurementLabels()
                    }

                    Button("Scale…") {
                        viewModel.showMeasureCalibrationSheet = true
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)

                    Button("Done") {
                        viewModel.isMeasureModeActive = false
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.pink)
                    .controlSize(.small)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(
                    Capsule()
                        .fill(Color(NSColor.windowBackgroundColor).opacity(0.96))
                        .shadow(color: Color.black.opacity(0.22), radius: 8, x: 0, y: 3)
                )
                .padding(.top, 16)
            }
        }
    }

    private var highlightModeBannerView: some View {
        Group {
            if viewModel.isHighlightModeActive || viewModel.activeCanvasTool == .highlighter {
                HStack(spacing: 12) {
                    Image(systemName: "highlighter")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(viewModel.savedHighlightColor)
                    Text(viewModel.highlightMode == .text ? "Text Highlight: Drag across text or click a block to highlight" : "Box Area Highlight: Drag a rectangular marquee to highlight")
                        .font(.system(size: 11, weight: .semibold))
                    Button("Done") {
                        viewModel.isHighlightModeActive = false
                        if viewModel.activeCanvasTool == .highlighter {
                            viewModel.activeCanvasTool = .pointer
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(
                    Capsule()
                        .fill(Color(NSColor.windowBackgroundColor).opacity(0.96))
                        .shadow(color: Color.black.opacity(0.22), radius: 8, x: 0, y: 3)
                )
                .padding(.top, 16)
            }
        }
    }

    private func colorName(_ color: Color) -> String {
        switch color {
        case .black: return "Black"
        case .blue: return "Blue"
        case .red: return "Red"
        case .green: return "Green"
        case .orange: return "Orange"
        case .purple: return "Purple"
        case .yellow: return "Yellow"
        default: return "Color"
        }
    }

    private var drawingSuiteTopBannerView: some View {
        Group {
            if viewModel.activeCanvasTool == .pen || viewModel.activeCanvasTool == .draw || viewModel.isPenDrawingActive {
                HStack(spacing: 8) {
                    // Tool Feature Picker (Icons Only with Hover Tooltips)
                    HStack(spacing: 4) {
                        ForEach(DrawingFeatureMode.allCases) { mode in
                            Button(action: {
                                viewModel.drawingFeatureMode = mode
                            }) {
                                Image(systemName: mode.icon)
                                    .font(.system(size: 13, weight: .semibold))
                                    .frame(width: 28, height: 28)
                                    .background(viewModel.drawingFeatureMode == mode ? Color.accentColor.opacity(0.2) : Color.clear)
                                    .foregroundColor(viewModel.drawingFeatureMode == mode ? .accentColor : .primary)
                                    .clipShape(RoundedRectangle(cornerRadius: 6))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 6)
                                            .stroke(viewModel.drawingFeatureMode == mode ? Color.accentColor.opacity(0.4) : Color.clear, lineWidth: 1)
                                    )
                            }
                            .buttonStyle(.plain)
                            .help(mode.rawValue)
                        }
                    }

                    Divider().frame(height: 20)

                    // Color Presets & Stroke Width (when NOT Eraser)
                    if viewModel.drawingFeatureMode != .eraser {
                        // Color Presets with Active Selection Highlight
                        HStack(spacing: 6) {
                            ForEach([Color.black, Color.blue, Color.red, Color.green, Color.orange, Color.purple, Color.yellow], id: \.self) { clr in
                                DrawingColorCircleButton(
                                    color: clr,
                                    isSelected: viewModel.drawingColor == clr,
                                    colorTitle: colorName(clr)
                                ) {
                                    viewModel.drawingColor = clr
                                    if viewModel.selectedCommentId != nil {
                                        viewModel.updateSelectedCommentColor(clr)
                                    }
                                }
                            }
                        }

                        Divider().frame(height: 20)

                        // Stroke Width Picker with Active Highlight
                        HStack(spacing: 5) {
                            ForEach([CGFloat(1.5), 3.0, 5.0, 8.0, 12.0], id: \.self) { w in
                                DrawingStrokeWidthButton(
                                    width: w,
                                    isSelected: viewModel.drawingStrokeWidth == w
                                ) {
                                    viewModel.drawingStrokeWidth = w
                                    if viewModel.selectedCommentId != nil {
                                        viewModel.updateSelectedCommentStrokeWidth(w)
                                    }
                                }
                            }
                        }

                        Divider().frame(height: 20)
                    } else {
                        // Dedicated Eraser Controls: Mode (Whole Stroke vs By Size) & Eraser Size
                        HStack(spacing: 6) {
                            ForEach(EraserMode.allCases) { mode in
                                Button(action: {
                                    viewModel.eraserMode = mode
                                }) {
                                    HStack(spacing: 4) {
                                        Image(systemName: mode.icon)
                                            .font(.system(size: 11, weight: .semibold))
                                        Text(mode.rawValue)
                                            .font(.system(size: 11, weight: .medium))
                                    }
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(viewModel.eraserMode == mode ? Color.accentColor.opacity(0.18) : Color.clear)
                                    .foregroundColor(viewModel.eraserMode == mode ? .accentColor : .primary)
                                    .clipShape(RoundedRectangle(cornerRadius: 6))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 6)
                                            .stroke(viewModel.eraserMode == mode ? Color.accentColor.opacity(0.4) : Color.secondary.opacity(0.2), lineWidth: 1)
                                    )
                                }
                                .buttonStyle(.plain)
                                .help(mode == .stroke ? "Delete whole stroke on touch" : "Erase points along path by size")
                            }
                        }

                        if viewModel.eraserMode == .size {
                            Divider().frame(height: 20)

                            HStack(spacing: 4) {
                                Text("Size:")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundColor(.secondary)
                                ForEach([CGFloat(8.0), 16.0, 24.0, 36.0, 48.0], id: \.self) { sz in
                                    Button(action: {
                                        viewModel.eraserSize = sz
                                    }) {
                                        Text("\(Int(sz))")
                                            .font(.system(size: 10, weight: viewModel.eraserSize == sz ? .bold : .regular))
                                            .frame(width: 24, height: 24)
                                            .background(viewModel.eraserSize == sz ? Color.accentColor.opacity(0.2) : Color.clear)
                                            .foregroundColor(viewModel.eraserSize == sz ? .accentColor : .primary)
                                            .clipShape(Circle())
                                            .overlay(
                                                Circle()
                                                    .stroke(viewModel.eraserSize == sz ? Color.accentColor : Color.secondary.opacity(0.2), lineWidth: 1)
                                            )
                                    }
                                    .buttonStyle(.plain)
                                    .help("Eraser size \(Int(sz)) pt")
                                }
                            }
                        }

                        Divider().frame(height: 20)
                    }

                    // Selected item action: Delete
                    if let selId = viewModel.selectedCommentId {
                        Button(action: {
                            viewModel.deleteCommentOrDrawing(id: selId)
                        }) {
                            Image(systemName: "trash.fill")
                                .font(.system(size: 13, weight: .semibold))
                                .frame(width: 28, height: 28)
                                .background(Color.red.opacity(0.12))
                                .foregroundColor(.red)
                                .clipShape(RoundedRectangle(cornerRadius: 6))
                        }
                        .buttonStyle(.plain)
                        .help("Delete selected layer/drawing")

                        Divider().frame(height: 20)
                    }

                    // Layers Panel Shortcut (Icon Only)
                    Button(action: {
                        viewModel.showInspector = true
                        viewModel.inspectorTab = 2
                    }) {
                        Image(systemName: "square.3.layers.3d")
                            .font(.system(size: 13, weight: .semibold))
                            .frame(width: 28, height: 28)
                            .background(Color.secondary.opacity(0.1))
                            .foregroundColor(.primary)
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                    }
                    .buttonStyle(.plain)
                    .help(Text(verbatim: "Layers (View and reorder drawing layers)"))

                    Divider().frame(height: 20)

                    // Clear Page Drawings (Icon Only)
                    Button(action: {
                        clearCurrentPageDrawings()
                    }) {
                        Image(systemName: "trash")
                            .font(.system(size: 13, weight: .semibold))
                            .frame(width: 28, height: 28)
                            .background(Color.secondary.opacity(0.1))
                            .foregroundColor(.secondary)
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                    }
                    .buttonStyle(.plain)
                    .help(Text(verbatim: "Clear drawings on this page"))

                    // Close / Exit Drawing Mode Button
                    Button(action: {
                        viewModel.activeCanvasTool = .pointer
                        viewModel.isPenDrawingActive = false
                        viewModel.selectedCommentId = nil
                    }) {
                        Image(systemName: "xmark")
                            .font(.system(size: 11, weight: .bold))
                            .frame(width: 26, height: 26)
                            .background(Color.blue)
                            .foregroundColor(.white)
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .keyboardShortcut(.cancelAction)
                    .help(Text(verbatim: "Close Draw (Esc)"))
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: 10)
                        .fill(Color(NSColor.windowBackgroundColor))
                        .shadow(color: Color.black.opacity(0.18), radius: 8, x: 0, y: 3)
                )
                .padding(.top, 10)
                .padding(.horizontal, 16)
                .onExitCommand {
                    viewModel.activeCanvasTool = .pointer
                    viewModel.isPenDrawingActive = false
                    viewModel.selectedCommentId = nil
                }
            }
        }
    }

    private func clearCurrentPageDrawings() {
        let pageIdx = viewModel.currentPageIndex
        let isDrawingShape: (CanvasCommentItem) -> Bool = { item in
            item.shape == .polygonPath || item.shape == .line || item.shape == .arrow ||
            item.shape == .rectangle || item.shape == .roundedRectangle ||
            item.shape == .circle || item.shape == .ellipse || item.shape == .cloud
        }
        let removedItems = viewModel.activeComments.filter {
            $0.pageIndex == pageIdx && isDrawingShape($0)
        }
        guard !removedItems.isEmpty else { return }
        for item in removedItems {
            viewModel.removeBakedAnnotation(id: item.id, pageIndex: pageIdx)
        }
        viewModel.activeComments.removeAll {
            $0.pageIndex == pageIdx && isDrawingShape($0)
        }
        viewModel.requestPageRender(index: pageIdx)
        viewModel.invalidateThumbnail(for: pageIdx)

        viewModel.registerChange(
            title: "Cleared Page Drawings",
            detail: "Page \(pageIdx + 1)",
            icon: "trash",
            undo: { [weak viewModel] in
                var restored = removedItems
                for i in 0..<restored.count {
                    restored[i].isConfirmed = false
                }
                viewModel?.activeComments.append(contentsOf: restored)
                viewModel?.requestPageRender(index: pageIdx)
                viewModel?.invalidateThumbnail(for: pageIdx)
            },
            redo: { [weak viewModel] in
                let ids = Set(removedItems.map { $0.id })
                for item in removedItems {
                    viewModel?.removeBakedAnnotation(id: item.id, pageIndex: pageIdx)
                }
                viewModel?.activeComments.removeAll { ids.contains($0.id) }
                viewModel?.requestPageRender(index: pageIdx)
                viewModel?.invalidateThumbnail(for: pageIdx)
            }
        )
    }

    private var floatingNavigationOverlay: some View {
        Group {
            if viewModel.pageCount > 1 && !viewModel.isFullViewMode {
                HStack(spacing: 8) {
                    Button(action: { viewModel.firstPage() }) {
                        Image(systemName: "backward.end.fill")
                            .font(.system(size: 10, weight: .bold))
                    }
                    .buttonStyle(.plain)
                    .disabled(viewModel.currentPageIndex <= 0)
                    .help("First Page")

                    Button(action: { viewModel.previousPage() }) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 11, weight: .bold))
                    }
                    .buttonStyle(.plain)
                    .disabled(viewModel.currentPageIndex <= 0)
                    .help("Previous Page")

                    CanvasPageJumpField(viewModel: viewModel)

                    Button(action: { viewModel.nextPage() }) {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .bold))
                    }
                    .buttonStyle(.plain)
                    .disabled(viewModel.currentPageIndex >= viewModel.pageCount - 1)
                    .help("Next Page")

                    Button(action: { viewModel.lastPage() }) {
                        Image(systemName: "forward.end.fill")
                            .font(.system(size: 10, weight: .bold))
                    }
                    .buttonStyle(.plain)
                    .disabled(viewModel.currentPageIndex >= viewModel.pageCount - 1)
                    .help("Last Page")

                    Divider().frame(height: 14)

                    // Zoom indicator
                    Text("\(Int(viewModel.zoomScale * 100))%")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundColor(.secondary)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(
                    Capsule()
                        .fill(Color(NSColor.windowBackgroundColor).opacity(0.95))
                        .shadow(color: Color.black.opacity(0.22), radius: 8, x: 0, y: 3)
                )
                .padding(.bottom, 20)
            }
        }
    }

    @ViewBuilder
    private func canvasPageContent(proxy: GeometryProxy) -> some View {
        let vHeight = proxy.size.height
        switch viewModel.pageLayoutMode {
        case .single:
            if viewModel.isContinuousMultiPage {
                LazyVStack(spacing: 24) {
                    ForEach(0..<viewModel.pageCount, id: \.self) { idx in
                        PageView(pageIndex: idx, viewModel: viewModel, viewportHeight: vHeight)
                            .id(idx)
                    }
                }
            } else {
                if viewModel.currentPageIndex < viewModel.pageCount {
                    PageView(pageIndex: viewModel.currentPageIndex, viewModel: viewModel, viewportHeight: vHeight)
                        .id(viewModel.currentPageIndex)
                }
            }
        case .facing:
            if viewModel.isContinuousMultiPage {
                if viewModel.showCoverPageInTwoUp {
                    let remainingPages = max(0, viewModel.pageCount - 1)
                    let pairSpreadCount = (remainingPages + 1) / 2
                    LazyVStack(spacing: 24) {
                        if viewModel.pageCount > 0 {
                            PageView(pageIndex: 0, viewModel: viewModel, viewportHeight: vHeight)
                                .id(0)
                        }
                        ForEach(0..<pairSpreadCount, id: \.self) { pairIdx in
                            let left = 1 + pairIdx * 2
                            HStack(spacing: 20) {
                                if left < viewModel.pageCount {
                                    PageView(pageIndex: left, viewModel: viewModel, viewportHeight: vHeight)
                                        .id(left)
                                }
                                if left + 1 < viewModel.pageCount {
                                    PageView(pageIndex: left + 1, viewModel: viewModel, viewportHeight: vHeight)
                                        .id(left + 1)
                                }
                            }
                        }
                    }
                } else {
                    let spreadCount = (viewModel.pageCount + 1) / 2
                    LazyVStack(spacing: 24) {
                        ForEach(0..<spreadCount, id: \.self) { spread in
                            let left = spread * 2
                            HStack(spacing: 20) {
                                if left < viewModel.pageCount {
                                    PageView(pageIndex: left, viewModel: viewModel, viewportHeight: vHeight)
                                        .id(left)
                                }
                                if left + 1 < viewModel.pageCount {
                                    PageView(pageIndex: left + 1, viewModel: viewModel, viewportHeight: vHeight)
                                        .id(left + 1)
                                }
                            }
                        }
                    }
                }
            } else {
                if viewModel.showCoverPageInTwoUp && viewModel.currentPageIndex == 0 {
                    PageView(pageIndex: 0, viewModel: viewModel, viewportHeight: vHeight)
                        .id(0)
                } else {
                    let left = viewModel.showCoverPageInTwoUp
                        ? (1 + ((viewModel.currentPageIndex - 1) / 2) * 2)
                        : ((viewModel.currentPageIndex / 2) * 2)
                    HStack(spacing: 20) {
                        if left < viewModel.pageCount {
                            PageView(pageIndex: left, viewModel: viewModel, viewportHeight: vHeight)
                                .id(left)
                        }
                        if left + 1 < viewModel.pageCount {
                            PageView(pageIndex: left + 1, viewModel: viewModel, viewportHeight: vHeight)
                                .id(left + 1)
                        }
                    }
                }
            }
        case .quad:
            if viewModel.isContinuousMultiPage {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 20), GridItem(.flexible(), spacing: 20)], spacing: 24) {
                    ForEach(0..<viewModel.pageCount, id: \.self) { pIdx in
                        PageView(pageIndex: pIdx, viewModel: viewModel, viewportHeight: vHeight)
                            .id(pIdx)
                    }
                }
            } else {
                let start = (viewModel.currentPageIndex / 4) * 4
                let indices = Array(start..<min(start + 4, viewModel.pageCount))
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 20), GridItem(.flexible(), spacing: 20)], spacing: 24) {
                    ForEach(indices, id: \.self) { pIdx in
                        PageView(pageIndex: pIdx, viewModel: viewModel, viewportHeight: vHeight)
                            .id(pIdx)
                    }
                }
            }
        case .continuous:
            LazyVStack(spacing: 24) {
                ForEach(0..<viewModel.pageCount, id: \.self) { pageIndex in
                    PageView(
                        pageIndex: pageIndex,
                        viewModel: viewModel,
                        viewportHeight: vHeight
                    )
                    .id(pageIndex)
                }
            }
        }
    }
}
// MARK: - Canvas Page View & Jump Field
// Extracted to CanvasPageView.swift

// MARK: - Form Field Canvas Item View
// Extracted to FormFieldCanvasItemView.swift

// MARK: - Security Redaction Canvas View
// Extracted to SecurityRedactionCanvasView.swift

// MARK: - Highlight Canvas Overlay
// Extracted to HighlightCanvasOverlayView.swift

// MARK: - Comment Canvas Placement Overlay
// Extracted to CommentCanvasPlacementOverlayView.swift

// MARK: - Text Block Overlay
// Extracted to TextBlockOverlayView.swift

// MARK: - Pen Vector Drawing Overlay
// Extracted to PenVectorDrawingOverlayView.swift

// MARK: - Command + Scroll Wheel Zoom Listener (Directive 1)
#if os(macOS)
struct ScrollWheelZoomListener: NSViewRepresentable {
    var onZoom: (CGFloat) -> Void

    func makeNSView(context: Context) -> ListenerNSView {
        let view = ListenerNSView()
        view.onZoom = onZoom
        return view
    }

    func updateNSView(_ nsView: ListenerNSView, context: Context) {
        nsView.onZoom = onZoom
    }

    class ListenerNSView: NSView {
        var onZoom: ((CGFloat) -> Void)?
        private var monitor: Any?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if window != nil && monitor == nil {
                monitor = NSEvent.addLocalMonitorForEvents(matching: [.scrollWheel, .magnify]) { [weak self] event in
                    guard let self = self, self.window == event.window else { return event }
                    
                    if event.type == .magnify {
                        // Pinch to zoom trackpad gesture
                        self.onZoom?(event.magnification)
                        return nil
                    }
                    
                    if event.type == .scrollWheel {
                        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
                        if flags.contains(.command) {
                            let deltaY = event.scrollingDeltaY
                            if abs(deltaY) > 0.05 {
                                let step: CGFloat = deltaY > 0 ? 0.05 : -0.05
                                self.onZoom?(step)
                                return nil
                            }
                        }
                    }
                    return event
                }
            } else if window == nil, let m = monitor {
                NSEvent.removeMonitor(m)
                monitor = nil
            }
        }

        deinit {
            if let m = monitor {
                NSEvent.removeMonitor(m)
            }
        }
    }
}
#else
struct ScrollWheelZoomListener: View {
    var onZoom: (CGFloat) -> Void
    var body: some View {
        Color.clear
    }
}
#endif

// MARK: - Drawing Suite Subviews (Lightweight for Compiler Performance)

struct DrawingColorCircleButton: View {
    let color: Color
    let isSelected: Bool
    let colorTitle: String
    let onSelect: () -> Void

    var body: some View {
        Button(action: onSelect) {
            Circle()
                .fill(color)
                .frame(width: 18, height: 18)
                .overlay(
                    Circle()
                        .stroke(isSelected ? Color.accentColor : Color.secondary.opacity(0.3), lineWidth: isSelected ? 2.5 : 1)
                )
                .scaleEffect(isSelected ? 1.15 : 1.0)
                .shadow(color: isSelected ? Color.accentColor.opacity(0.35) : Color.clear, radius: 2)
        }
        .buttonStyle(.plain)
        .help(colorTitle)
    }
}

struct DrawingStrokeWidthButton: View {
    let width: CGFloat
    let isSelected: Bool
    let onSelect: () -> Void

    var body: some View {
        Button(action: onSelect) {
            ZStack {
                RoundedRectangle(cornerRadius: 5)
                    .fill(isSelected ? Color.accentColor.opacity(0.2) : Color.clear)
                    .frame(width: 26, height: 26)
                    .overlay(
                        RoundedRectangle(cornerRadius: 5)
                            .stroke(isSelected ? Color.accentColor : Color.clear, lineWidth: 1)
                    )
                Circle()
                    .fill(isSelected ? Color.accentColor : Color.secondary.opacity(0.7))
                    .frame(width: min(16, max(4, width * 1.3)), height: min(16, max(4, width * 1.3)))
            }
        }
        .buttonStyle(.plain)
        .help(Text(verbatim: "Stroke Width: \(String(format: "%.1f", width)) pt"))
    }
}


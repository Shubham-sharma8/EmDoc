import SwiftUI
import AppKit

#if os(macOS)
// MARK: - Native Color Panel Coordinator
final class NativeColorPanelCoordinator: NSObject {
    static let shared = NativeColorPanelCoordinator()
    private var updateHandler: ((Color) -> Void)?

    override init() {
        super.init()
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(colorDidChange(_:)),
            name: NSColorPanel.colorDidChangeNotification,
            object: nil
        )
    }

    @objc private func colorDidChange(_ notification: Notification) {
        guard let panel = notification.object as? NSColorPanel else { return }
        let c = Color(panel.color)
        DispatchQueue.main.async {
            self.updateHandler?(c)
        }
    }

    func present(color: Color, onChange: @escaping (Color) -> Void) {
        self.updateHandler = onChange
        let panel = NSColorPanel.shared
        panel.color = NSColor(color)
        panel.showsAlpha = true
        panel.isContinuous = true
        panel.orderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}

// Directive 3 & Directive 2 & Directive 5: Custom Color Button providing native macOS NSColorPanel
public struct CustomColorWheelButton: View {
    @Binding var selection: Color
    var size: CGFloat = 18

    public init(selection: Binding<Color>, size: CGFloat = 18) {
        self._selection = selection
        self.size = size
    }

    public var body: some View {
        Button(action: {
            NativeColorPanelCoordinator.shared.present(color: selection) { newColor in
                self.selection = newColor
            }
        }) {
            ZStack {
                Circle()
                    .fill(selection)
                    .frame(width: size, height: size)
                    .overlay(
                        Circle()
                            .strokeBorder(Color.primary.opacity(0.35), lineWidth: 1.5)
                    )
                    .overlay(
                        Image(systemName: "paintpalette.fill")
                            .font(.system(size: max(8, size * 0.52), weight: .bold))
                            .foregroundColor(.white)
                            .shadow(color: .black.opacity(0.5), radius: 1, x: 0, y: 0)
                    )
            }
            .frame(width: size, height: size)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help(Text(verbatim: "Open native macOS color panel (color wheel, Hex code, RGB sliders, opacity)"))
    }
}
#else
public struct CustomColorWheelButton: View {
    @Binding var selection: Color
    var size: CGFloat = 18

    public init(selection: Binding<Color>, size: CGFloat = 18) {
        self._selection = selection
        self.size = size
    }

    public var body: some View {
        ColorPicker("", selection: $selection)
            .labelsHidden()
            .frame(width: size, height: size)
    }
}
#endif

// MARK: - 1. Draggable Watermark Overlay
// Extracted to DraggableWatermarkOverlayView.swift

// MARK: - 2. Draggable Signature Overlay
// Extracted to DraggableSignatureOverlayView.swift

// MARK: - Callout Connector Shape (Image media_1788593859094.png)
// MARK: - 3. Draggable Comment Overlay
// Extracted to DraggableCommentOverlayView.swift

// MARK: - 4. Draggable Text Box Overlay
// Extracted to DraggableTextBoxOverlayView.swift

// MARK: - 4b. Draggable & Resizable Image Overlay
// Extracted to DraggableImageOverlayView.swift

// MARK: - 5. Draggable Sign Mark Overlay
// Extracted to DraggableSignMarkOverlayView.swift

// MARK: - 6. Draggable Rubber Stamp Overlay
// Extracted to DraggableStampOverlayView.swift

import AppKit
import PDFKit

// MARK: - Native Chrome-Style PDF Text Selection Overlay
public struct PdfTextSelectionOverlayView: View {
    let pageSize: CGSize
    let scale: CGFloat
    let pageIndex: Int
    @ObservedObject var viewModel: DocumentViewModel

    @State private var dragStart: CGPoint? = nil
    @State private var dragCurrent: CGPoint? = nil
    @State private var selectedLineRects: [CGRect] = []
    @State private var selectedText: String = ""
    @State private var showHighlightDialog: Bool = false
    @State private var highlightColor: Color = .yellow
    @State private var highlightOpacity: Double = 0.4
    @State private var isHoveringText: Bool = false

    private enum SelectionPillAction: Hashable {
        case copy
        case comment
        case highlight
        case strike
    }

    @State private var hoveredPillAction: SelectionPillAction? = nil
    @State private var manualPillPlacementBelow: Bool? = nil
    @State private var isPillDismissed: Bool = false
    @State private var pillDragOffset: CGSize = .zero

    private let presetHighlightColors: [Color] = [
        Color(red: 1.0, green: 0.92, blue: 0.23), // Yellow
        Color(red: 0.55, green: 0.95, blue: 0.55), // Green
        Color(red: 0.45, green: 0.82, blue: 1.0),  // Cyan/Blue
        Color(red: 1.0, green: 0.65, blue: 0.75), // Pink
        Color(red: 1.0, green: 0.78, blue: 0.45), // Orange
        Color(red: 0.85, green: 0.70, blue: 1.0)  // Purple
    ]

    public var body: some View {
        let displayWidth = pageSize.width * scale
        let displayHeight = pageSize.height * scale

        ZStack(alignment: .topLeading) {
            // 1. Render Active Selection Rectangles (Chrome-style semi-transparent blue boxes)
            if !selectedLineRects.isEmpty {
                ForEach(selectedLineRects.indices, id: \.self) { idx in
                    let rect = selectedLineRects[idx]
                    let vx = rect.origin.x * scale
                    let vy = (pageSize.height - (rect.origin.y + rect.size.height)) * scale
                    let vw = max(2.0, rect.size.width * scale)
                    let vh = max(2.0, rect.size.height * scale)

                    Rectangle()
                        .fill(Color.accentColor.opacity(0.32))
                        .overlay(
                            Rectangle()
                                .stroke(Color.accentColor.opacity(0.5), lineWidth: 0.5)
                        )
                        .frame(width: vw, height: vh)
                        .position(x: vx + (vw / 2.0), y: vy + (vh / 2.0))
                }

                // 2. Floating Action Pill Toolbar with Collision-Free Smart Placement
                if !isPillDismissed, let topRect = selectedLineRects.first {
                    let bottomRect = selectedLineRects.last ?? topRect
                    let topVx = topRect.origin.x * scale
                    let topVy = (pageSize.height - (topRect.origin.y + topRect.size.height)) * scale
                    let bottomVy = (pageSize.height - bottomRect.origin.y) * scale

                    // Detect if placing above would collide with text above or page boundary
                    let hasCollisionAbove: Bool = {
                        if topVy < 54.0 { return true }
                        let checkYMin = topVy - 45.0
                        let checkYMax = topVy - 1.0
                        for b in viewModel.textBlocks {
                            let bVyTop = (pageSize.height - (b.bounds.origin.y + b.bounds.size.height)) * scale
                            let bVyBottom = (pageSize.height - b.bounds.origin.y) * scale
                            if bVyBottom >= checkYMin && bVyTop <= checkYMax {
                                return true
                            }
                        }
                        return false
                    }()

                    let shouldPlaceBelow = manualPillPlacementBelow ?? hasCollisionAbove
                    let estimatedWidth: CGFloat = hoveredPillAction != nil ? 240.0 : 170.0
                    let pillHeight: CGFloat = 34.0
                    let baseCenterX = max(estimatedWidth / 2.0 + 8.0, min(displayWidth - estimatedWidth / 2.0 - 8.0, topVx + (topRect.size.width * scale / 2.0)))
                    let baseCenterY: CGFloat = shouldPlaceBelow
                        ? min(displayHeight - pillHeight / 2.0 - 8.0, bottomVy + pillHeight / 2.0 + 8.0)
                        : max(pillHeight / 2.0 + 8.0, topVy - pillHeight / 2.0 - 8.0)

                    let pillCenterX = baseCenterX + pillDragOffset.width
                    let pillCenterY = baseCenterY + pillDragOffset.height

                    HStack(spacing: 3) {
                        // Drag Handle
                        Image(systemName: "ellipsis")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundColor(.secondary.opacity(0.6))
                            .frame(width: 12, height: 20)
                            .help("Drag to reposition toolbar")

                        if !selectedText.isEmpty {
                            // Copy (⌘C)
                            pillIconButton(
                                action: .copy,
                                systemImage: "doc.on.doc",
                                title: "Copy",
                                color: .primary,
                                helpText: "Copy selected text (⌘C)",
                                onTrigger: copySelection
                            )

                            Divider()
                                .frame(height: 14)
                        }

                        // Add Comment (Universal - works on scanned PDFs too!)
                        pillIconButton(
                            action: .comment,
                            systemImage: "bubble.left.fill",
                            title: "Add Comment",
                            color: .purple,
                            helpText: "Add comment to selection",
                            onTrigger: addCommentToSelection
                        )

                        Divider()
                            .frame(height: 14)

                        // Highlight (⌘H) - Default direct highlight
                        pillIconButton(
                            action: .highlight,
                            systemImage: "highlighter",
                            title: selectedText.isEmpty ? "Highlight Area" : "Highlight",
                            color: Color(red: 0.95, green: 0.72, blue: 0.1),
                            helpText: selectedText.isEmpty ? "Highlight selected area" : "Highlight selected text (⌘H)",
                            onTrigger: applyDefaultHighlight
                        )

                        if !selectedText.isEmpty {
                            Divider()
                                .frame(height: 14)

                            // Strikethrough (⌘⇧X)
                            pillIconButton(
                                action: .strike,
                                systemImage: "strikethrough",
                                title: "Strike",
                                color: .red,
                                helpText: "Strikethrough selected text (⌘⇧X)",
                                onTrigger: strikethroughSelection
                            )
                        }

                        Divider()
                            .frame(height: 14)

                        // Flip Placement Button (Above / Below)
                        Button(action: {
                            manualPillPlacementBelow = !shouldPlaceBelow
                        }) {
                            Image(systemName: shouldPlaceBelow ? "arrow.up.to.line" : "arrow.down.to.line")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundColor(.secondary)
                                .frame(width: 20, height: 20)
                        }
                        .buttonStyle(.plain)
                        .help(shouldPlaceBelow ? "Move toolbar above selection" : "Move toolbar below selection")

                        // Dismiss Pill Button
                        Button(action: {
                            isPillDismissed = true
                        }) {
                            Image(systemName: "xmark")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundColor(.secondary.opacity(0.8))
                                .frame(width: 16, height: 20)
                        }
                        .buttonStyle(.plain)
                        .help("Dismiss toolbar")
                    }
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(
                        Capsule()
                            .fill(Color(NSColor.windowBackgroundColor))
                            .shadow(color: Color.black.opacity(0.24), radius: 6, x: 0, y: 2)
                    )
                    .overlay(
                        Capsule()
                            .stroke(Color.secondary.opacity(0.28), lineWidth: 1)
                    )
                    .position(x: pillCenterX, y: pillCenterY)
                    .transition(.opacity.combined(with: .scale(scale: 0.95)))
                }
            }

            // Hidden Keyboard Shortcut Handlers when selection is active
            if !selectedText.isEmpty {
                Button("") { copySelection() }
                    .keyboardShortcut("c", modifiers: .command)
                    .opacity(0)
                    .frame(width: 0, height: 0)

                Button("") { strikethroughSelection() }
                    .keyboardShortcut("x", modifiers: [.command, .shift])
                    .opacity(0)
                    .frame(width: 0, height: 0)

                Button("") { applyDefaultHighlight() }
                    .keyboardShortcut("h", modifiers: .command)
                    .opacity(0)
                    .frame(width: 0, height: 0)

                Button("") { clearSelection() }
                    .keyboardShortcut(.escape, modifiers: [])
                    .opacity(0)
                    .frame(width: 0, height: 0)
            }
        }
        .frame(width: displayWidth, height: displayHeight)
        .contentShape(Rectangle())
        .onHover { hovering in
            isHoveringText = hovering
        }
        .gesture(
            DragGesture(minimumDistance: 2)
                .onChanged { val in
                    if dragStart == nil {
                        dragStart = val.startLocation
                    }
                    dragCurrent = val.location
                    updateSelection(from: val.startLocation, to: val.location)
                }
                .onEnded { val in
                    updateSelection(from: val.startLocation, to: val.location)
                    dragStart = nil
                    dragCurrent = nil
                }
        )
        .onTapGesture(count: 3) { location in
            // Triple-click: Select entire line
            selectLine(at: location)
        }
        .onTapGesture(count: 2) { location in
            // Double-click: Select word, or place a sticky note comment on scanned / empty canvas
            if !selectWord(at: location) {
                let clickPdfX = location.x / scale
                let clickPdfY = pageSize.height - (location.y / scale)
                viewModel.addComment(
                    at: CGPoint(x: clickPdfX, y: clickPdfY),
                    kind: .stickyText,
                    snippet: "",
                    pageIndex: pageIndex
                )
            }
        }
        .onTapGesture(count: 1) { _ in
            // Single-click on blank space clears selection
            clearSelection()
        }
        .contextMenu {
            Button(action: {
                let centerPdfX = pageSize.width / 2.0
                let centerPdfY = pageSize.height / 2.0
                viewModel.addComment(
                    at: CGPoint(x: centerPdfX, y: centerPdfY),
                    kind: .stickyText,
                    snippet: "",
                    pageIndex: pageIndex
                )
            }) {
                Label("Add Comment", systemImage: "bubble.left.fill")
            }

            Button(action: {
                let centerPdfX = pageSize.width / 2.0
                let centerPdfY = pageSize.height / 2.0
                viewModel.addTextBox(
                    at: CGPoint(x: centerPdfX, y: centerPdfY),
                    text: "Type text here...",
                    pageIndex: pageIndex
                )
            }) {
                Label("Add Text Box", systemImage: "character.textbox")
            }

            Menu("Add Stamp") {
                ForEach(CustomStampType.allCases) { stamp in
                    Button(stamp.rawValue) {
                        let centerPdfX = pageSize.width / 2.0
                        let centerPdfY = pageSize.height / 2.0
                        viewModel.addCustomStampItem(
                            type: stamp,
                            pageIndex: pageIndex,
                            point: CGPoint(x: centerPdfX, y: centerPdfY)
                        )
                    }
                }
            }
        }
        .popover(isPresented: $showHighlightDialog, arrowEdge: .top) {
            highlightDialogPopover
        }
    }

    // MARK: - Native Text Selection Extraction
    private func updateSelection(from start: CGPoint, to current: CGPoint) {
        let pdfStart = CGPoint(x: start.x / scale, y: pageSize.height - (start.y / scale))
        let pdfCurrent = CGPoint(x: current.x / scale, y: pageSize.height - (current.y / scale))

        // Attempt 1: Native PDFPage text stream (zero OCR needed)
        if let pdfDoc = viewModel.pdfKitDoc,
           pageIndex >= 0 && pageIndex < pdfDoc.pageCount,
           let page = pdfDoc.page(at: pageIndex) {
            if let selection = page.selection(from: pdfStart, to: pdfCurrent) {
                let str = selection.string?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                if !str.isEmpty {
                    let lines = selection.selectionsByLine()
                    let rects = lines.map { $0.bounds(for: page) }.filter { $0.width > 1 && $0.height > 1 }
                    if !rects.isEmpty {
                        self.selectedText = str
                        self.selectedLineRects = rects
                        return
                    }
                }
            }
        }

        // Attempt 2: Vector textBlocks matching
        let minX = min(pdfStart.x, pdfCurrent.x)
        let maxX = max(pdfStart.x, pdfCurrent.x)
        let minY = min(pdfStart.y, pdfCurrent.y)
        let maxY = max(pdfStart.y, pdfCurrent.y)
        let dragRect = CGRect(x: minX, y: minY, width: max(4.0, maxX - minX), height: max(4.0, maxY - minY))

        let candidateBlocks = (viewModel.textBlocks.isEmpty && viewModel.cachedOcrBlocks[pageIndex] != nil)
            ? (viewModel.cachedOcrBlocks[pageIndex] ?? [])
            : viewModel.textBlocks
        let hitBlocks = candidateBlocks.filter { dragRect.intersects($0.bounds) }
        if !hitBlocks.isEmpty {
            self.selectedText = hitBlocks.map { $0.text.trimmingCharacters(in: .whitespacesAndNewlines) }.joined(separator: " ")
            self.selectedLineRects = hitBlocks.map { $0.bounds }
            return
        }

        // Attempt 3: Universal Scanned/Image PDF Area Selection Fallback
        if hypot(current.x - start.x, current.y - start.y) >= 6 {
            self.selectedText = ""
            self.selectedLineRects = [dragRect]
        }
    }

    @discardableResult
    private func selectWord(at point: CGPoint) -> Bool {
        let pdfPoint = CGPoint(x: point.x / scale, y: pageSize.height - (point.y / scale))
        if let pdfDoc = viewModel.pdfKitDoc,
           pageIndex >= 0 && pageIndex < pdfDoc.pageCount,
           let page = pdfDoc.page(at: pageIndex) {
            let deltas: [(CGFloat, CGFloat)] = [(0, 0), (0, -2), (0, 2), (-3, 0), (3, 0), (-3, -3), (3, 3), (0, -5), (0, 5)]
            for (dx, dy) in deltas {
                let testPt = CGPoint(x: pdfPoint.x + dx, y: pdfPoint.y + dy)
                if let wordSel = page.selectionForWord(at: testPt) {
                    let str = wordSel.string?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                    if !str.isEmpty {
                        self.selectedText = str
                        self.selectedLineRects = [wordSel.bounds(for: page)]
                        return true
                    }
                }
            }
        }

        let candidateBlocks = (viewModel.textBlocks.isEmpty && viewModel.cachedOcrBlocks[pageIndex] != nil)
            ? (viewModel.cachedOcrBlocks[pageIndex] ?? [])
            : viewModel.textBlocks
        if let block = candidateBlocks.first(where: { $0.bounds.insetBy(dx: -4, dy: -4).contains(pdfPoint) }) {
            self.selectedText = block.text
            self.selectedLineRects = [block.bounds]
            return true
        }

        return false
    }

    private func selectLine(at point: CGPoint) {
        let pdfPoint = CGPoint(x: point.x / scale, y: pageSize.height - (point.y / scale))
        if let pdfDoc = viewModel.pdfKitDoc,
           pageIndex >= 0 && pageIndex < pdfDoc.pageCount,
           let page = pdfDoc.page(at: pageIndex) {
            let deltas: [(CGFloat, CGFloat)] = [(0, 0), (0, -2), (0, 2), (-3, 0), (3, 0), (0, -5), (0, 5)]
            for (dx, dy) in deltas {
                let testPt = CGPoint(x: pdfPoint.x + dx, y: pdfPoint.y + dy)
                if let lineSel = page.selectionForLine(at: testPt) {
                    let str = lineSel.string?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                    if !str.isEmpty {
                        self.selectedText = str
                        self.selectedLineRects = [lineSel.bounds(for: page)]
                        return
                    }
                }
            }
        }

        let candidateBlocks = (viewModel.textBlocks.isEmpty && viewModel.cachedOcrBlocks[pageIndex] != nil)
            ? (viewModel.cachedOcrBlocks[pageIndex] ?? [])
            : viewModel.textBlocks
        if let block = candidateBlocks.first(where: { $0.bounds.insetBy(dx: -4, dy: -4).contains(pdfPoint) }) {
            self.selectedText = block.text
            self.selectedLineRects = [block.bounds]
        }
    }

    private func clearSelection() {
        hoveredPillAction = nil
        selectedText = ""
        selectedLineRects.removeAll()
        isPillDismissed = false
        pillDragOffset = .zero
        manualPillPlacementBelow = nil
    }

    // MARK: - Responsive Floating Pill Icon Button (Icons only; reveals text on hover)
    @ViewBuilder
    private func pillIconButton(
        action: SelectionPillAction,
        systemImage: String,
        title: String,
        color: Color,
        helpText: String,
        onTrigger: @escaping () -> Void
    ) -> some View {
        let isHovered = hoveredPillAction == action
        Button(action: onTrigger) {
            HStack(spacing: 5) {
                Image(systemName: systemImage)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(color)
                    .frame(width: 22, height: 22)

                if isHovered {
                    Text(title)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(color == .primary ? .primary : color)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                        .transition(.opacity.combined(with: .move(edge: .leading)))
                }
            }
            .padding(.horizontal, isHovered ? 8 : 4)
            .padding(.vertical, 3)
            .background(
                Capsule()
                    .fill(isHovered ? color.opacity(0.14) : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(.spring(response: 0.22, dampingFraction: 0.82)) {
                if hovering {
                    hoveredPillAction = action
                } else if hoveredPillAction == action {
                    hoveredPillAction = nil
                }
            }
        }
        .help(helpText)
    }

    // MARK: - Actions
    private func copySelection() {
        guard !selectedText.isEmpty else { return }
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(selectedText, forType: .string)
        viewModel.saveStatusMessage = "Copied \(selectedText.count) characters to clipboard."
        clearSelection()
    }

    private func applyDefaultHighlight() {
        guard !selectedLineRects.isEmpty else { return }
        viewModel.highlightSelectionRects(
            selectedLineRects,
            snippet: selectedText,
            color: .yellow,
            opacity: 0.40,
            onPage: pageIndex
        )
        clearSelection()
    }

    private func strikethroughSelection() {
        guard !selectedLineRects.isEmpty else { return }
        viewModel.strikethroughSelectionRects(selectedLineRects, snippet: selectedText, onPage: pageIndex)
        clearSelection()
    }

    private func addCommentToSelection() {
        guard let firstRect = selectedLineRects.first else { return }
        let minX = selectedLineRects.map(\.minX).min() ?? firstRect.minX
        let maxX = selectedLineRects.map(\.maxX).max() ?? firstRect.maxX
        let minY = selectedLineRects.map(\.minY).min() ?? firstRect.minY
        let maxY = selectedLineRects.map(\.maxY).max() ?? firstRect.maxY
        let midX = (minX + maxX) / 2.0
        let midY = (minY + maxY) / 2.0
        let width = max(40.0, maxX - minX)
        let height = max(16.0, maxY - minY)

        let isAreaSelection = selectedText.isEmpty
        viewModel.addCommentBox(
            at: CGPoint(x: midX, y: midY),
            size: CGSize(width: width, height: height),
            shape: isAreaSelection ? .rectangle : .highlightArea,
            snippet: selectedText.isEmpty ? "Scanned Area Note" : selectedText,
            pageIndex: pageIndex,
            actionKind: .addComment,
            lineRects: selectedLineRects
        )
        clearSelection()
    }

    // MARK: - Highlight Dialog Popover (Requirement 9)
    private var highlightDialogPopover: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("Highlight Text", systemImage: "highlighter")
                    .font(.system(size: 13, weight: .bold))
                Spacer()
                Button(action: { showHighlightDialog = false }) {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
            }

            if !selectedText.isEmpty {
                Text("\"\(selectedText.prefix(60))\(selectedText.count > 60 ? "..." : "")\"")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.secondary)
                    .lineLimit(2)
                    .padding(6)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.secondary.opacity(0.08))
                    .cornerRadius(6)
            }

            // Color Swatches
            VStack(alignment: .leading, spacing: 6) {
                Text("Highlight Color")
                    .font(.system(size: 11, weight: .semibold))
                HStack(spacing: 8) {
                    ForEach(presetHighlightColors, id: \.self) { c in
                        Circle()
                            .fill(c)
                            .frame(width: 22, height: 22)
                            .overlay(
                                Circle()
                                    .stroke(highlightColor == c ? Color.primary : Color.black.opacity(0.15), lineWidth: highlightColor == c ? 2 : 1)
                            )
                            .onTapGesture {
                                highlightColor = c
                            }
                    }
                    ColorPicker("", selection: $highlightColor)
                        .labelsHidden()
                }
            }

            // Transparency Slider
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Transparency / Opacity")
                        .font(.system(size: 11, weight: .semibold))
                    Spacer()
                    Text("\(Int(round(highlightOpacity * 100)))%")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.secondary)
                }
                Slider(value: $highlightOpacity, in: 0.15...1.0, step: 0.05)
            }

            // Live Preview Box
            HStack {
                Text("Sample highlighted text")
                    .font(.system(size: 12))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(highlightColor.opacity(highlightOpacity))
                    .cornerRadius(4)
            }
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.vertical, 4)

            // Bottom Buttons
            HStack(spacing: 10) {
                Spacer()
                Button("Cancel") {
                    showHighlightDialog = false
                }
                .buttonStyle(.plain)
                .font(.system(size: 12))
                .foregroundColor(.secondary)

                Button("Apply Highlight") {
                    viewModel.highlightSelectionRects(
                        selectedLineRects,
                        snippet: selectedText,
                        color: highlightColor,
                        opacity: highlightOpacity,
                        onPage: pageIndex
                    )
                    showHighlightDialog = false
                    clearSelection()
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.regular)
            }
        }
        .padding(16)
        .frame(width: 290)
    }
}

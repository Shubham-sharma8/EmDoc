import SwiftUI
import PDFKit

struct HighlightCanvasOverlayView: View {
    let pageSize: CGSize
    let scale: CGFloat
    let pageIndex: Int
    @ObservedObject var viewModel: DocumentViewModel

    @State private var dragStart: CGPoint? = nil
    @State private var dragCurrent: CGPoint? = nil
    @State private var liveSelectionRects: [CGRect] = []
    @State private var liveSelectionText: String = ""

    var body: some View {
        let pageBlocks = viewModel.textBlocksForPage(index: pageIndex)
        ZStack {
            // Live Highlight Feedback during drag
            if viewModel.highlightMode == .text {
                // In Text Highlight mode: render live text strips hugging the text
                if !liveSelectionRects.isEmpty {
                    ForEach(Array(liveSelectionRects.enumerated()), id: \.offset) { _, rect in
                        let vx = rect.origin.x * scale
                        let vy = (pageSize.height - (rect.origin.y + rect.size.height)) * scale
                        let vw = max(2.0, rect.size.width * scale)
                        let vh = max(2.0, rect.size.height * scale)

                        RoundedRectangle(cornerRadius: 2)
                            .fill(viewModel.savedHighlightColor.opacity(viewModel.savedHighlightOpacity * 0.55))
                            .frame(width: vw, height: vh)
                            .position(x: vx + vw / 2.0, y: vy + vh / 2.0)
                    }
                } else if let start = dragStart, let curr = dragCurrent {
                    // Fallback subtle swipe line when dragging between characters
                    let rect = CGRect(
                        x: min(start.x, curr.x),
                        y: min(start.y, curr.y),
                        width: max(2.0, abs(curr.x - start.x)),
                        height: max(2.0, abs(curr.y - start.y))
                    )
                    RoundedRectangle(cornerRadius: 2)
                        .fill(viewModel.savedHighlightColor.opacity(viewModel.savedHighlightOpacity * 0.40))
                        .frame(width: rect.width, height: rect.height)
                        .position(x: rect.midX, y: rect.midY)
                }
            } else {
                // In Box Area mode: render clean marquee selection rectangle
                if let start = dragStart, let curr = dragCurrent {
                    let rect = CGRect(
                        x: min(start.x, curr.x),
                        y: min(start.y, curr.y),
                        width: abs(curr.x - start.x),
                        height: abs(curr.y - start.y)
                    )

                    RoundedRectangle(cornerRadius: 3)
                        .strokeBorder(viewModel.savedHighlightColor, style: StrokeStyle(lineWidth: 1.5, dash: [5, 3]))
                        .background(RoundedRectangle(cornerRadius: 3).fill(viewModel.savedHighlightColor.opacity(viewModel.savedHighlightOpacity * 0.35)))
                        .frame(width: rect.width, height: rect.height)
                        .position(x: rect.midX, y: rect.midY)
                }
            }
        }
        .contentShape(Rectangle())
        .highPriorityGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    if dragStart == nil {
                        dragStart = value.startLocation
                    }
                    dragCurrent = value.location

                    if viewModel.highlightMode == .text, let start = dragStart, let curr = dragCurrent {
                        updateLiveTextSelection(from: start, to: curr)
                    }
                }
                .onEnded { value in
                    guard let start = dragStart else { return }
                    let curr = value.location
                    let width = abs(curr.x - start.x)
                    let height = abs(curr.y - start.y)

                    if viewModel.highlightMode == .text {
                        // --- TEXT HIGHLIGHT MODE ---
                        if width >= 4 || height >= 4 {
                            // Finish dragging over text
                            if !liveSelectionRects.isEmpty {
                                viewModel.highlightSelectionRects(
                                    liveSelectionRects,
                                    snippet: liveSelectionText.isEmpty ? "Highlighted Text" : liveSelectionText,
                                    color: viewModel.savedHighlightColor,
                                    opacity: viewModel.savedHighlightOpacity,
                                    onPage: pageIndex
                                )
                            } else {
                                // Try area-to-text extraction
                                let viewRect = CGRect(
                                    x: min(start.x, curr.x),
                                    y: min(start.y, curr.y),
                                    width: max(4.0, width),
                                    height: max(4.0, height)
                                )
                                let pdfX = viewRect.origin.x / scale
                                let pdfY = pageSize.height - ((viewRect.origin.y + viewRect.size.height) / scale)
                                let pdfW = viewRect.size.width / scale
                                let pdfH = viewRect.size.height / scale
                                let pdfRect = CGRect(x: pdfX, y: pdfY, width: pdfW, height: pdfH)

                                let (extractedLines, text) = extractLinesAndText(for: pdfRect)
                                if !extractedLines.isEmpty {
                                    viewModel.highlightSelectionRects(
                                        extractedLines,
                                        snippet: text,
                                        color: viewModel.savedHighlightColor,
                                        opacity: viewModel.savedHighlightOpacity,
                                        onPage: pageIndex
                                    )
                                } else {
                                    // Fallback: highlight closest intersecting text block
                                    let hitBlock = pageBlocks.first { $0.bounds.intersects(pdfRect) }
                                    if let hit = hitBlock {
                                        viewModel.highlightTextBlock(id: hit.id, onPage: pageIndex)
                                    }
                                }
                            }
                        } else {
                            // Single tap / click in Text Highlight Mode: highlight clicked line or word
                            handleSingleClickTextHighlight(at: start, pageBlocks: pageBlocks)
                        }

                        if !viewModel.isHighlightColorFrozen {
                            viewModel.activeCanvasTool = .pointer
                            viewModel.isHighlightModeActive = false
                        }
                    } else {
                        // --- BOX AREA HIGHLIGHT MODE ---
                        if width >= 4 && height >= 4 {
                            let viewRect = CGRect(
                                x: min(start.x, curr.x),
                                y: min(start.y, curr.y),
                                width: width,
                                height: height
                            )

                            let pdfX = viewRect.origin.x / scale
                            let pdfY = pageSize.height - ((viewRect.origin.y + viewRect.size.height) / scale)
                            let pdfW = viewRect.size.width / scale
                            let pdfH = viewRect.size.height / scale
                            let pdfRect = CGRect(x: pdfX, y: pdfY, width: pdfW, height: pdfH)

                            viewModel.highlightRect(pdfRect, onPage: pageIndex)
                        } else {
                            // Click in Box Mode: place standard note highlight box
                            let clickPoint = start
                            let stripW: CGFloat = min(pageSize.width * 0.45, 180.0)
                            let stripH: CGFloat = 22.0
                            let pdfX = max(0, (clickPoint.x / scale) - (stripW / 2.0))
                            let pdfY = max(0, pageSize.height - (clickPoint.y / scale) - (stripH / 2.0))
                            let pdfRect = CGRect(x: pdfX, y: pdfY, width: stripW, height: stripH)
                            viewModel.highlightRect(pdfRect, onPage: pageIndex)
                        }
                    }

                    dragStart = nil
                    dragCurrent = nil
                    liveSelectionRects = []
                    liveSelectionText = ""
                }
        )
        .onAppear {
            if pageIndex == viewModel.currentPageIndex && viewModel.textBlocks.isEmpty {
                viewModel.loadTextBlocksForCurrentPage()
            }
        }
    }

    // MARK: - Live Text Extraction Helpers

    private func updateLiveTextSelection(from startPoint: CGPoint, to currentPoint: CGPoint) {
        guard let pdfDoc = viewModel.pdfKitDoc,
              pageIndex >= 0 && pageIndex < pdfDoc.pageCount,
              let page = pdfDoc.page(at: pageIndex) else { return }

        let p1 = CGPoint(x: startPoint.x / scale, y: pageSize.height - (startPoint.y / scale))
        let p2 = CGPoint(x: currentPoint.x / scale, y: pageSize.height - (currentPoint.y / scale))

        // Try PDFKit range selection first
        if let sel = page.selection(from: p1, to: p2), let str = sel.string, !str.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let lineSels = sel.selectionsByLine()
            let rects = lineSels.compactMap { $0.bounds(for: page) }.filter { $0.width > 1 && $0.height > 1 }
            if !rects.isEmpty {
                liveSelectionRects = rects
                liveSelectionText = str
                return
            }
        }

        // Try rectangle selection for block drag
        let dragRect = CGRect(
            x: min(p1.x, p2.x),
            y: min(p1.y, p2.y),
            width: max(2.0, abs(p2.x - p1.x)),
            height: max(2.0, abs(p2.y - p1.y))
        )

        let (extracted, text) = extractLinesAndText(for: dragRect)
        if !extracted.isEmpty {
            liveSelectionRects = extracted
            liveSelectionText = text
        }
    }

    private func extractLinesAndText(for pdfRect: CGRect) -> ([CGRect], String) {
        guard let pdfDoc = viewModel.pdfKitDoc,
              pageIndex >= 0 && pageIndex < pdfDoc.pageCount,
              let page = pdfDoc.page(at: pageIndex) else {
            return ([], "")
        }

        if let sel = page.selection(for: pdfRect), let str = sel.string, !str.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let lineSels = sel.selectionsByLine()
            let rects = lineSels.compactMap { $0.bounds(for: page) }.filter { $0.width > 1 && $0.height > 1 }
            if !rects.isEmpty {
                return (rects, str)
            }
        }

        // Fallback to textBlocks / OCR blocks intersecting pdfRect
        let blocks = viewModel.textBlocksForPage(index: pageIndex)
        let hitBlocks = blocks.filter { $0.bounds.intersects(pdfRect) }
        var resultLines: [CGRect] = []
        var resultText: [String] = []

        for block in hitBlocks {
            resultText.append(block.text)
            if let blockSel = page.selection(for: block.bounds) {
                let lines = blockSel.selectionsByLine().compactMap { $0.bounds(for: page) }
                if !lines.isEmpty {
                    resultLines.append(contentsOf: lines)
                    continue
                }
            }

            if block.lineCount > 1 {
                let lineH = block.bounds.height / CGFloat(block.lineCount)
                for l in 0..<block.lineCount {
                    let lineY = block.bounds.maxY - CGFloat(l + 1) * lineH
                    resultLines.append(CGRect(x: block.bounds.origin.x, y: lineY, width: block.bounds.width, height: lineH))
                }
            } else {
                resultLines.append(block.bounds)
            }
        }

        return (resultLines, resultText.joined(separator: " "))
    }

    private func handleSingleClickTextHighlight(at clickPoint: CGPoint, pageBlocks: [PDFTextBlock]) {
        let pdfClick = CGPoint(x: clickPoint.x / scale, y: pageSize.height - (clickPoint.y / scale))

        // Check if user clicked directly inside a known text block
        if let hit = pageBlocks.first(where: { $0.bounds.insetBy(dx: -4, dy: -4).contains(pdfClick) }) {
            viewModel.highlightTextBlock(id: hit.id, onPage: pageIndex)
            return
        }

        // Check native PDFKit selection for word at point
        if let pdfDoc = viewModel.pdfKitDoc,
           pageIndex >= 0 && pageIndex < pdfDoc.pageCount,
           let page = pdfDoc.page(at: pageIndex) {
            let searchBox = CGRect(x: pdfClick.x - 10, y: pdfClick.y - 10, width: 20, height: 20)
            if let sel = page.selection(for: searchBox), let str = sel.string, !str.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                let lineSels = sel.selectionsByLine()
                let rects = lineSels.compactMap { $0.bounds(for: page) }.filter { $0.width > 1 && $0.height > 1 }
                if !rects.isEmpty {
                    viewModel.highlightSelectionRects(
                        rects,
                        snippet: str,
                        color: viewModel.savedHighlightColor,
                        opacity: viewModel.savedHighlightOpacity,
                        onPage: pageIndex
                    )
                    return
                }
            }
        }
    }
}

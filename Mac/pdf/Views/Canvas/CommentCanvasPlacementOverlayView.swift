import SwiftUI
import AppKit
import PDFKit

struct CommentCanvasPlacementOverlayView: View {
    let pageSize: CGSize
    let scale: CGFloat
    let pageIndex: Int
    @ObservedObject var viewModel: DocumentViewModel

    @State private var dragStart: CGPoint? = nil
    @State private var dragCurrent: CGPoint? = nil
    @State private var hoveredBlockId: String? = nil

    var body: some View {
        ZStack {
            // Text block click-to-comment targets (Directive 6: Add comment to selected text)
            // Displays target outline ONLY on hover to avoid cluttering page with 10-15 simultaneous boxes
            ForEach(viewModel.textBlocks.filter { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) { block in
                let vx = block.bounds.origin.x * scale
                let vy = (pageSize.height - (block.bounds.origin.y + block.bounds.size.height)) * scale
                let vw = max(24.0, block.bounds.size.width * scale)
                let vh = max(18.0, block.bounds.size.height * scale)
                let isHovered = (hoveredBlockId == block.id)

                Button(action: {
                    let pdfX = block.bounds.midX
                    let pdfY = block.bounds.midY
                    let action = viewModel.activeCommentAction
                    if action == .insertText {
                        viewModel.addComment(
                            at: CGPoint(x: pdfX, y: pdfY),
                            kind: .shapeBox,
                            snippet: block.text,
                            pageIndex: pageIndex,
                            shape: .caret,
                            actionKind: .insertText
                        )
                    } else if action == .replaceSelectedText {
                        viewModel.addCommentBox(
                            at: CGPoint(x: pdfX, y: pdfY),
                            size: block.bounds.size,
                            shape: .strikethrough,
                            snippet: block.text,
                            pageIndex: pageIndex,
                            actionKind: .replaceSelectedText,
                            lineRects: [block.bounds]
                        )
                    } else if action == .addTextComment {
                        viewModel.addCommentBox(
                            at: CGPoint(x: pdfX, y: pdfY),
                            size: CGSize(width: max(140.0, block.bounds.width), height: max(32.0, block.bounds.height)),
                            shape: .rectangle,
                            snippet: block.text,
                            pageIndex: pageIndex,
                            actionKind: .addTextComment,
                            lineRects: [block.bounds]
                        )
                    } else {
                        viewModel.addComment(
                            at: CGPoint(x: pdfX, y: pdfY),
                            kind: .stickyText,
                            snippet: block.text,
                            pageIndex: pageIndex
                        )
                    }
                    viewModel.activeCanvasTool = .pointer
                }) {
                    RoundedRectangle(cornerRadius: 3)
                        .fill(isHovered ? Color.purple.opacity(0.16) : Color.clear)
                        .overlay(
                            RoundedRectangle(cornerRadius: 3)
                                .stroke(isHovered ? Color.purple.opacity(0.85) : Color.clear, style: StrokeStyle(lineWidth: 1.5, dash: [4, 2]))
                        )
                        .overlay(
                            Group {
                                if isHovered {
                                    Image(systemName: "bubble.left.fill")
                                        .font(.system(size: 9, weight: .bold))
                                        .foregroundColor(.purple)
                                        .padding(2)
                                }
                            }, alignment: .topTrailing
                        )
                }
                .buttonStyle(.plain)
                .frame(width: vw, height: vh)
                .onHover { h in
                    hoveredBlockId = h ? block.id : nil
                }
                .position(x: vx + vw / 2.0, y: vy + vh / 2.0)
                .help(Text(verbatim: "Add comment to: \"\(block.text.prefix(35))\""))
            }

            // Drag marquee box (Directive 6: Add comment with a box)
            if let start = dragStart, let curr = dragCurrent, hypot(curr.x - start.x, curr.y - start.y) >= 5 {
                let rect = CGRect(
                    x: min(start.x, curr.x),
                    y: min(start.y, curr.y),
                    width: max(8, abs(curr.x - start.x)),
                    height: max(8, abs(curr.y - start.y))
                )

                Rectangle()
                    .strokeBorder(Color.purple, style: StrokeStyle(lineWidth: 1.5, dash: [4, 2]))
                    .background(Rectangle().fill(Color.purple.opacity(0.15)))
                    .frame(width: rect.width, height: rect.height)
                    .position(x: rect.midX, y: rect.midY)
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
                }
                .onEnded { value in
                    let start = dragStart ?? value.startLocation
                    let curr = value.location
                    let viewRect = CGRect(
                        x: min(start.x, curr.x),
                        y: min(start.y, curr.y),
                        width: abs(curr.x - start.x),
                        height: abs(curr.y - start.y)
                    )

                    if viewRect.width < 10 && viewRect.height < 10 {
                        let clickPdfX = start.x / scale
                        let clickPdfY = pageSize.height - (start.y / scale)

                        if viewModel.activeCanvasTool == .textBox {
                            viewModel.addTextBox(
                                at: CGPoint(x: clickPdfX, y: clickPdfY),
                                text: "Type text here...",
                                pageIndex: pageIndex
                            )
                        } else {
                            // Click on text block or canvas: anchor comment directly to selected text if clicked on text
                            let hitBlock = viewModel.textBlocks.first { block in
                                let vx = block.bounds.origin.x * scale
                                let vy = (pageSize.height - (block.bounds.origin.y + block.bounds.size.height)) * scale
                                let vw = max(24.0, block.bounds.size.width * scale)
                                let vh = max(18.0, block.bounds.size.height * scale)
                                return CGRect(x: vx, y: vy, width: vw, height: vh).insetBy(dx: -4, dy: -4).contains(start)
                            }

                            let action = viewModel.activeCommentAction
                            let isTextSpecific = (action == .insertText || action == .replaceSelectedText || action == .addTextComment)
                            let pdfX = (isTextSpecific && hitBlock != nil) ? hitBlock!.bounds.midX : clickPdfX
                            let pdfY = (isTextSpecific && hitBlock != nil) ? hitBlock!.bounds.midY : clickPdfY

                            if action == .insertText {
                                viewModel.addComment(
                                    at: CGPoint(x: pdfX, y: pdfY),
                                    kind: .shapeBox,
                                    snippet: "",
                                    pageIndex: pageIndex,
                                    shape: .caret,
                                    actionKind: .insertText
                                )
                            } else if action == .replaceSelectedText {
                                let snippet = hitBlock?.text ?? ""
                                let lineRects = hitBlock != nil ? [hitBlock!.bounds] : []
                                viewModel.addCommentBox(
                                    at: CGPoint(x: pdfX, y: pdfY),
                                    size: hitBlock?.bounds.size ?? CGSize(width: 120, height: 24),
                                    shape: .strikethrough,
                                    snippet: snippet,
                                    pageIndex: pageIndex,
                                    actionKind: .replaceSelectedText,
                                    lineRects: lineRects
                                )
                            } else if action == .addTextComment {
                                let snippet = hitBlock?.text ?? ""
                                let lineRects = hitBlock != nil ? [hitBlock!.bounds] : []
                                let boxW: CGFloat = hitBlock?.bounds.width ?? 140.0
                                let boxH: CGFloat = hitBlock?.bounds.height ?? 32.0
                                let posX = hitBlock != nil ? hitBlock!.bounds.midX : (pdfX + boxW / 2.0)
                                let posY = hitBlock != nil ? hitBlock!.bounds.midY : (pdfY - boxH / 2.0)
                                viewModel.addCommentBox(
                                    at: CGPoint(x: posX, y: posY),
                                    size: CGSize(width: boxW, height: boxH),
                                    shape: .rectangle,
                                    snippet: snippet,
                                    pageIndex: pageIndex,
                                    actionKind: .addTextComment,
                                    lineRects: lineRects
                                )
                            } else {
                                // Standard .addComment / sticky note: Place at exact clicked coordinate
                                viewModel.addComment(
                                    at: CGPoint(x: clickPdfX, y: clickPdfY),
                                    kind: .stickyText,
                                    snippet: "",
                                    pageIndex: pageIndex
                                )
                            }
                        }
                    } else {
                        // Dragged box comment: extract underlying text snippet if overlapping text
                        let centerViewX = (start.x + curr.x) / 2.0
                        let centerViewY = (start.y + curr.y) / 2.0
                        let pdfW = min(pageSize.width, max(8.0, viewRect.width) / scale)
                        let pdfH = min(pageSize.height, max(8.0, viewRect.height) / scale)
                        let rawCenterX = centerViewX / scale
                        let rawCenterY = pageSize.height - (centerViewY / scale)
                        let centerPdfX = min(pageSize.width - pdfW / 2.0, max(pdfW / 2.0, rawCenterX))
                        let centerPdfY = min(pageSize.height - pdfH / 2.0, max(pdfH / 2.0, rawCenterY))

                        let pdfX = centerPdfX - (pdfW / 2.0)
                        let pdfY = centerPdfY - (pdfH / 2.0)
                        let pdfBox = CGRect(x: pdfX, y: pdfY, width: pdfW, height: pdfH)

                        let action = viewModel.activeCommentAction
                        if viewModel.activeCanvasTool == .textBox {
                            viewModel.addTextBox(
                                at: CGPoint(x: centerPdfX, y: centerPdfY),
                                size: CGSize(width: pdfW, height: pdfH),
                                text: "Type text here...",
                                pageIndex: pageIndex
                            )
                        } else if action == .insertText {
                            viewModel.addComment(
                                at: CGPoint(x: centerPdfX, y: centerPdfY),
                                kind: .shapeBox,
                                snippet: "",
                                pageIndex: pageIndex,
                                shape: .caret,
                                actionKind: .insertText
                            )
                        } else {
                            var matchedText = ""
                            var capturedLineRects: [CGRect] = []

                            if action == .addTextComment || action == .replaceSelectedText {
                                if let pdfDoc = viewModel.pdfKitDoc,
                                   pageIndex >= 0 && pageIndex < pdfDoc.pageCount,
                                   let page = pdfDoc.page(at: pageIndex) {
                                    let queryBox = pdfBox.insetBy(dx: -3, dy: -4)
                                    if let sel = page.selection(for: queryBox),
                                       let selStr = sel.string?.trimmingCharacters(in: .whitespacesAndNewlines),
                                       !selStr.isEmpty {
                                        matchedText = selStr
                                        for lineSel in sel.selectionsByLine() {
                                            let b = lineSel.bounds(for: page)
                                            if b.width > 1 && b.height > 1 {
                                                capturedLineRects.append(b)
                                            }
                                        }
                                    }
                                }
                                if matchedText.isEmpty {
                                    let queryBox = pdfBox.insetBy(dx: -3, dy: -4)
                                    let candidateBlocks = (viewModel.textBlocks.isEmpty && viewModel.cachedOcrBlocks[pageIndex] != nil)
                                        ? (viewModel.cachedOcrBlocks[pageIndex] ?? [])
                                        : viewModel.textBlocks
                                    let intersectingBlocks = candidateBlocks
                                        .filter { queryBox.intersects($0.bounds) }
                                        .sorted { $0.bounds.maxY > $1.bounds.maxY || ($0.bounds.maxY == $1.bounds.maxY && $0.bounds.minX < $1.bounds.minX) }
                                    matchedText = intersectingBlocks.map { $0.text.trimmingCharacters(in: .whitespacesAndNewlines) }.joined(separator: " ")
                                    capturedLineRects = intersectingBlocks.map(\.bounds)
                                }
                            }

                            let targetShape: CanvasCommentShape
                            switch action {
                            case .replaceSelectedText:
                                targetShape = .strikethrough
                            case .addTextComment:
                                targetShape = .highlightArea
                            default:
                                targetShape = .rectangle
                            }

                            viewModel.addCommentBox(
                                at: CGPoint(x: centerPdfX, y: centerPdfY),
                                size: CGSize(width: pdfW, height: pdfH),
                                shape: targetShape,
                                snippet: matchedText,
                                pageIndex: pageIndex,
                                actionKind: action,
                                lineRects: capturedLineRects
                            )
                        }
                    }
                    viewModel.activeCanvasTool = .pointer
                    dragStart = nil
                    dragCurrent = nil
                }
        )
        .onAppear {
            if viewModel.textBlocks.isEmpty {
                viewModel.loadTextBlocksForCurrentPage()
            }
        }
    }
}

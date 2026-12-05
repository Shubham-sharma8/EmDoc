import SwiftUI
import AppKit
import PDFKit

// MARK: - DocumentViewModel + Highlighting Engine
extension DocumentViewModel {
    // MARK: - Highlighting Engine

    public func freezeHighlightColor(color: Color, opacity: Double) {
        savedHighlightColor = color
        savedHighlightOpacity = opacity
        isHighlightColorFrozen = true
        UserDefaults.standard.set(opacity, forKey: "saved_highlight_opacity")
        saveStatusMessage = "Highlight color frozen for upcoming highlights."
    }

    public func highlightTextBlock(id: String, onPage pageIdx: Int? = nil) {
        let pIndex = pageIdx ?? currentPageIndex
        guard let pdfDoc = pdfKitDoc, pIndex >= 0 && pIndex < pdfDoc.pageCount,
              let page = pdfDoc.page(at: pIndex),
              let block = textBlocksForPage(index: pIndex).first(where: { $0.id == id }) ?? textBlocks.first(where: { $0.id == id }) else { return }

        let highlightColor = savedHighlightColor
        let highlightAlpha = savedHighlightOpacity

        // Extract line-by-line bounding rects for accurate text strip highlighting
        var lineRects: [CGRect] = []
        if let sel = page.selection(for: block.bounds) {
            let lineSels = sel.selectionsByLine()
            lineRects = lineSels.map { $0.bounds(for: page) }.filter { $0.width > 1 && $0.height > 1 }
        }
        if lineRects.isEmpty {
            if block.lineCount > 1 {
                let lineH = block.bounds.height / CGFloat(block.lineCount)
                for l in 0..<block.lineCount {
                    let lineY = block.bounds.maxY - CGFloat(l + 1) * lineH
                    lineRects.append(CGRect(x: block.bounds.origin.x, y: lineY, width: block.bounds.width, height: lineH))
                }
            } else {
                lineRects = [block.bounds]
            }
        }

        highlightSelectionRects(
            lineRects,
            snippet: block.text,
            color: highlightColor,
            opacity: highlightAlpha,
            onPage: pIndex
        )

        if !isHighlightColorFrozen {
            activeCanvasTool = .pointer
            isHighlightModeActive = false
        }
    }

    public func highlightRect(_ rect: CGRect, onPage pageIdx: Int? = nil) {
        let pIndex = pageIdx ?? currentPageIndex
        guard let pdfDoc = pdfKitDoc, pIndex >= 0 && pIndex < pdfDoc.pageCount,
              pdfDoc.page(at: pIndex) != nil else { return }

        let highlightColor = savedHighlightColor
        let highlightAlpha = savedHighlightOpacity

        closeAllCommentCards()

        // Highlight Box: Interactive moveable CanvasCommentItem with tight bounds & collapsed note card
        let item = CanvasCommentItem(
            pageIndex: pIndex,
            kind: .shapeBox,
            shape: .highlightArea,
            position: CGPoint(x: rect.midX, y: rect.midY),
            size: CGSize(width: max(6, rect.width), height: max(4, rect.height)),
            commentText: "",
            author: CommentUserProfile.defaultName,
            email: CommentUserProfile.defaultEmail,
            color: highlightColor,
            strokeColor: highlightColor.opacity(0.85),
            strokeWidth: 1.0,
            fillOpacity: highlightAlpha,
            isExpanded: false
        )
        activeComments.append(item)
        invalidateThumbnail(for: pIndex)
        if !isHighlightColorFrozen {
            activeCanvasTool = .pointer
            isHighlightModeActive = false
        }
        saveStatusMessage = "Highlight added. Drag to move or tap to add notes."
        registerChange(
            title: "Added Highlight Box",
            detail: "Page \(pIndex + 1)",
            icon: "highlighter",
            undo: { [weak self] in
                self?.activeComments.removeAll { $0.id == item.id }
                self?.invalidateThumbnail(for: pIndex)
            },
            redo: { [weak self] in
                self?.activeComments.append(item)
                self?.invalidateThumbnail(for: pIndex)
            }
        )
    }

    public func highlightSelectionRects(_ rects: [CGRect], snippet: String, color: Color, opacity: Double, onPage pageIdx: Int? = nil) {
        guard !rects.isEmpty, pageCount > 0 else { return }
        let pIndex = max(0, min(pageCount - 1, pageIdx ?? currentPageIndex))
        guard let pdfDoc = pdfKitDoc, pdfDoc.page(at: pIndex) != nil else { return }

        let minX = rects.map(\.minX).min() ?? 0
        let maxX = rects.map(\.maxX).max() ?? 0
        let minY = rects.map(\.minY).min() ?? 0
        let maxY = rects.map(\.maxY).max() ?? 0
        let unionCenter = CGPoint(x: (minX + maxX) / 2.0, y: (minY + maxY) / 2.0)
        let unionSize = CGSize(width: max(8, maxX - minX), height: max(6, maxY - minY))

        let item = CanvasCommentItem(
            pageIndex: pIndex,
            kind: .shapeBox,
            shape: .highlightArea,
            position: unionCenter,
            size: unionSize,
            commentText: "",
            author: CommentUserProfile.defaultName,
            email: CommentUserProfile.defaultEmail,
            color: color,
            strokeColor: color.opacity(0.85),
            strokeWidth: 1.0,
            fillOpacity: opacity,
            isExpanded: false,
            selectedTextSnippet: snippet,
            lineRects: rects
        )

        activeComments.append(item)
        selectedCommentId = item.id
        invalidateThumbnail(for: pIndex)
        saveStatusMessage = "Highlighted text selection."

        registerChange(
            title: "Highlighted Text",
            detail: "\"\(snippet.prefix(20))...\" on Page \(pIndex + 1)",
            icon: "highlighter",
            undo: { [weak self] in
                self?.activeComments.removeAll { $0.id == item.id }
                self?.invalidateThumbnail(for: pIndex)
            },
            redo: { [weak self] in
                self?.activeComments.append(item)
                self?.invalidateThumbnail(for: pIndex)
            }
        )
    }

    public func strikethroughSelectionRects(_ rects: [CGRect], snippet: String, onPage pageIdx: Int? = nil) {
        guard !rects.isEmpty, pageCount > 0 else { return }
        let pIndex = max(0, min(pageCount - 1, pageIdx ?? currentPageIndex))
        guard let pdfDoc = pdfKitDoc, pdfDoc.page(at: pIndex) != nil else { return }

        let minX = rects.map(\.minX).min() ?? 0
        let maxX = rects.map(\.maxX).max() ?? 0
        let minY = rects.map(\.minY).min() ?? 0
        let maxY = rects.map(\.maxY).max() ?? 0
        let unionCenter = CGPoint(x: (minX + maxX) / 2.0, y: (minY + maxY) / 2.0)
        let unionSize = CGSize(width: max(8, maxX - minX), height: max(6, maxY - minY))

        let item = CanvasCommentItem(
            pageIndex: pIndex,
            kind: .shapeBox,
            shape: .strikethrough,
            position: unionCenter,
            size: unionSize,
            commentText: "",
            author: CommentUserProfile.defaultName,
            email: CommentUserProfile.defaultEmail,
            color: .red,
            strokeColor: .red,
            strokeWidth: 2.0,
            fillOpacity: 0.2,
            isExpanded: false,
            actionKind: .replaceSelectedText,
            selectedTextSnippet: snippet,
            lineRects: rects
        )

        activeComments.append(item)
        selectedCommentId = item.id
        invalidateThumbnail(for: pIndex)

        // Copy selected text to clipboard
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(snippet, forType: .string)

        saveStatusMessage = "Strikethrough applied to \"\(snippet.prefix(15))...\""

        registerChange(
            title: "Strikethrough Text",
            detail: "Page \(pIndex + 1)",
            icon: "strikethrough",
            undo: { [weak self] in
                self?.activeComments.removeAll { $0.id == item.id }
                self?.invalidateThumbnail(for: pIndex)
            },
            redo: { [weak self] in
                self?.activeComments.append(item)
                self?.invalidateThumbnail(for: pIndex)
            }
        )
    }

    public func applyHighlightToSelectedText(color: Color? = nil, opacity: Double? = nil) {
        if let blockId = selectedBlockId {
            highlightTextBlock(id: blockId)
            return
        }
        toggleHighlightMode()
    }

    public func addBoxHighlight(at point: CGPoint? = nil, pageIndex: Int? = nil) {
        let pIndex = pageIndex ?? currentPageIndex
        guard let pdfDoc = pdfKitDoc, pIndex >= 0 && pIndex < pdfDoc.pageCount,
              pdfDoc.page(at: pIndex) != nil else { return }

        let pageSize = (pIndex < pageSizes.count) ? pageSizes[pIndex] : CGSize(width: 612, height: 792)
        let center = point ?? CGPoint(x: pageSize.width / 2.0, y: pageSize.height / 2.0)
        let rect = CGRect(x: center.x - 100, y: center.y - 30, width: 200, height: 60)

        highlightRect(rect, onPage: pIndex)
    }

}

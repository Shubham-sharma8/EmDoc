import Foundation
import SwiftUI
import AppKit
import PDFKit

// MARK: - DocumentViewModel + Native PDF Annotations & Enterprise Bookmarks
extension DocumentViewModel {

    public func loadNativePdfAnnotations() {
        guard let pdfDoc = pdfKitDoc else { return }
        for pageIdx in 0..<pdfDoc.pageCount {
            guard let page = pdfDoc.page(at: pageIdx) else { continue }
            for annot in page.annotations {
                if annot.type == "Text" {
                    let noteText = annot.contents ?? ""
                    let author = annot.userName ?? "Reviewer"
                    let date = annot.modificationDate ?? Date()
                    let rect = annot.bounds
                    let item = CanvasCommentItem(
                        pageIndex: pageIdx,
                        kind: .stickyText,
                        shape: .stickyNote,
                        position: CGPoint(x: rect.midX, y: rect.midY),
                        size: CGSize(width: 24, height: 24),
                        commentText: noteText,
                        author: author,
                        date: date,
                        color: Color(annot.color),
                        strokeColor: Color(annot.color),
                        isConfirmed: true
                    )
                    if !activeComments.contains(where: { $0.pageIndex == pageIdx && abs($0.position.x - item.position.x) < 2 && abs($0.position.y - item.position.y) < 2 && $0.commentText == noteText }) {
                        activeComments.append(item)
                    }
                }
            }
        }
    }

    public func isPageBookmarked(_ index: Int) -> Bool {
        return bookmarks.contains { $0.pageIndex == index }
    }

    public func toggleBookmarkForCurrentPage() {
        toggleBookmark(for: currentPageIndex)
    }

    public func toggleBookmark(for pageIndex: Int) {
        if let existing = bookmarks.first(where: { $0.pageIndex == pageIndex }) {
            removeBookmark(id: existing.id)
        } else {
            let title = "Page \(pageIndex + 1)"
            addBookmark(pageIndex: pageIndex, title: title)
        }
    }

    public func addBookmark(pageIndex: Int, title: String, colorHex: String = "#F97316") {
        let bookmark = DocumentBookmark(pageIndex: pageIndex, title: title, colorHex: colorHex)
        bookmarks.append(bookmark)
        bookmarks.sort { $0.pageIndex < $1.pageIndex }
        syncBookmarksToPdfOutline()
        saveStatusMessage = "Bookmarked Page \(pageIndex + 1)"
        registerChange(
            title: "Added Bookmark",
            detail: "\(title) (Page \(pageIndex + 1))",
            icon: "bookmark.fill",
            undo: { [weak self] in
                self?.bookmarks.removeAll { $0.id == bookmark.id }
                self?.syncBookmarksToPdfOutline()
            },
            redo: { [weak self] in
                self?.bookmarks.append(bookmark)
                self?.bookmarks.sort { $0.pageIndex < $1.pageIndex }
                self?.syncBookmarksToPdfOutline()
            }
        )
    }

    public func updateBookmarkColor(id: UUID, colorHex: String) {
        guard let idx = bookmarks.firstIndex(where: { $0.id == id }) else { return }
        bookmarks[idx].colorHex = colorHex
        isModified = true
    }

    public func removeBookmark(id: UUID) {
        guard let idx = bookmarks.firstIndex(where: { $0.id == id }) else { return }
        let removed = bookmarks[idx]
        bookmarks.remove(at: idx)
        syncBookmarksToPdfOutline()
        saveStatusMessage = "Removed bookmark: \(removed.title)"
        registerChange(
            title: "Removed Bookmark",
            detail: removed.title,
            icon: "bookmark",
            undo: { [weak self] in
                self?.bookmarks.append(removed)
                self?.bookmarks.sort { $0.pageIndex < $1.pageIndex }
                self?.syncBookmarksToPdfOutline()
            },
            redo: { [weak self] in
                self?.bookmarks.removeAll { $0.id == removed.id }
                self?.syncBookmarksToPdfOutline()
            }
        )
    }

    public func renameBookmark(id: UUID, newTitle: String) {
        guard let idx = bookmarks.firstIndex(where: { $0.id == id }) else { return }
        let oldTitle = bookmarks[idx].title
        bookmarks[idx].title = newTitle
        syncBookmarksToPdfOutline()
        saveStatusMessage = "Renamed bookmark to: \(newTitle)"
        registerChange(
            title: "Renamed Bookmark",
            detail: "\(oldTitle) → \(newTitle)",
            icon: "bookmark",
            undo: { [weak self] in
                if let i = self?.bookmarks.firstIndex(where: { $0.id == id }) {
                    self?.bookmarks[i].title = oldTitle
                    self?.syncBookmarksToPdfOutline()
                }
            },
            redo: { [weak self] in
                if let i = self?.bookmarks.firstIndex(where: { $0.id == id }) {
                    self?.bookmarks[i].title = newTitle
                    self?.syncBookmarksToPdfOutline()
                }
            }
        )
    }

    public func jumpToBookmark(_ bookmark: DocumentBookmark) {
        jumpToPage(index: bookmark.pageIndex)
    }

    public func syncBookmarksToPdfOutline() {
        guard let pdfDoc = pdfKitDoc else { return }
        let root = PDFOutline()
        for bm in bookmarks {
            if bm.pageIndex >= 0 && bm.pageIndex < pdfDoc.pageCount, let page = pdfDoc.page(at: bm.pageIndex) {
                let item = PDFOutline()
                item.label = bm.title
                item.destination = PDFDestination(page: page, at: CGPoint(x: 0, y: page.bounds(for: .cropBox).height))
                root.insertChild(item, at: root.numberOfChildren)
            }
        }
        pdfDoc.outlineRoot = root
        isModified = true
    }

    public func loadBookmarksFromPdfOutline() {
        guard let pdfDoc = pdfKitDoc, let root = pdfDoc.outlineRoot else { return }
        var loaded: [DocumentBookmark] = []
        func extractOutlines(node: PDFOutline) {
            for i in 0..<node.numberOfChildren {
                if let child = node.child(at: i) {
                    if let dest = child.destination, let page = dest.page {
                        let pageIdx = pdfDoc.index(for: page)
                        if pageIdx != NSNotFound {
                            let bm = DocumentBookmark(pageIndex: pageIdx, title: child.label ?? "Page \(pageIdx + 1)")
                            loaded.append(bm)
                        }
                    }
                    extractOutlines(node: child)
                }
            }
        }
        extractOutlines(node: root)
        if !loaded.isEmpty {
            self.bookmarks = loaded.sorted { $0.pageIndex < $1.pageIndex }
        }
    }
}

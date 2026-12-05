import SwiftUI
import AppKit
import PDFKit

// MARK: - DocumentViewModel + Track Changes & Undo/Redo Engine
extension DocumentViewModel {
    public func registerChange(title: String, detail: String, icon: String, undo: @escaping () -> Void, redo: @escaping () -> Void) {
        guard !isPerformingUndoRedo, !isBakingOverlays else { return }
        let record = DocumentChangeRecord(title: title, detail: detail, icon: icon, undoAction: undo, redoAction: redo)
        changeHistory.append(record)
        if changeHistory.count > 100 {
            changeHistory.removeFirst(changeHistory.count - 100)
        }
        undoneHistory.removeAll()
        isModified = true
    }

    public func performUndo() {
        guard let lastChange = changeHistory.popLast() else { return }
        cachedVectorBlocks.removeAll()
        isPerformingUndoRedo = true
        defer { isPerformingUndoRedo = false }
        Self.pdfKitLock.lock()
        lastChange.undoAction()
        Self.pdfKitLock.unlock()
        undoneHistory.append(lastChange)
        if undoneHistory.count > 100 {
            undoneHistory.removeFirst(undoneHistory.count - 100)
        }
        isModified = true
        saveStatusMessage = "Undid: \(lastChange.title)"
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [weak self] in
            self?.saveStatusMessage = nil
        }
    }

    public func performRedo() {
        guard let nextChange = undoneHistory.popLast() else { return }
        cachedVectorBlocks.removeAll()
        isPerformingUndoRedo = true
        defer { isPerformingUndoRedo = false }
        Self.pdfKitLock.lock()
        nextChange.redoAction()
        Self.pdfKitLock.unlock()
        changeHistory.append(nextChange)
        if changeHistory.count > 100 {
            changeHistory.removeFirst(changeHistory.count - 100)
        }
        isModified = true
        saveStatusMessage = "Redid: \(nextChange.title)"
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [weak self] in
            self?.saveStatusMessage = nil
        }
    }

    public func revertAllChanges() {
        // 1. Wipe all active in-memory overlays across all categories (text boxes, comments, drawings, stamps, etc.)
        activeTextBoxes.removeAll()
        activeComments.removeAll()
        activeImages.removeAll()
        activeStamps.removeAll()
        activeSignMarks.removeAll()
        activeWatermarks.removeAll()
        activePenVertices.removeAll()
        isPenDrawingActive = false
        selectedBlockId = nil
        editingText = ""

        // 2. Clear undo and redo history
        changeHistory.removeAll()
        undoneHistory.removeAll()

        // 3. Reload clean document state from disk if available, or reset blank document
        if let url = currentUrl {
            loadDocument(url: url)
            saveStatusMessage = "Reverted all changes to saved document on disk."
        } else {
            createNewBlankDocument()
            saveStatusMessage = "Reverted all changes to blank document."
        }

        for p in 0..<pageCount {
            invalidateThumbnail(for: p)
        }

        isModified = false
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) { [weak self] in
            self?.saveStatusMessage = nil
        }
    }

    public func deleteSpecificChange(id: UUID) {
        guard let idx = changeHistory.firstIndex(where: { $0.id == id }) else { return }
        let change = changeHistory[idx]
        isPerformingUndoRedo = true
        change.undoAction()
        isPerformingUndoRedo = false
        changeHistory.remove(at: idx)
        undoneHistory.append(change)
        isModified = true
        saveStatusMessage = "Reverted change: \(change.title)"
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [weak self] in
            self?.saveStatusMessage = nil
        }
    }

    public func redoSpecificChange(id: UUID) {
        guard let idx = undoneHistory.firstIndex(where: { $0.id == id }) else { return }
        let change = undoneHistory[idx]
        isPerformingUndoRedo = true
        change.redoAction()
        isPerformingUndoRedo = false
        undoneHistory.remove(at: idx)
        changeHistory.append(change)
        isModified = true
        saveStatusMessage = "Re-applied change: \(change.title)"
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [weak self] in
            self?.saveStatusMessage = nil
        }
    }

    public func bakeAllActiveOverlays() {
        guard !activeWatermarks.isEmpty ||
              !activeComments.isEmpty ||
              !activeSignatures.isEmpty ||
              !activeTextBoxes.isEmpty ||
              !activeImages.isEmpty ||
              !activeSignMarks.isEmpty ||
              !activeStamps.isEmpty else { return }

        let watermarksSnapshot = Array(activeWatermarks)
        let commentsSnapshot = Array(activeComments)
        let signaturesSnapshot = Array(activeSignatures)
        let textBoxesSnapshot = Array(activeTextBoxes)
        let imagesSnapshot = Array(activeImages)
        let signMarksSnapshot = Array(activeSignMarks)
        let stampsSnapshot = Array(activeStamps)

        isBakingOverlays = true
        for wm in watermarksSnapshot { bakeWatermark(item: wm) }
        for c in commentsSnapshot { bakeComment(item: c) }
        for s in signaturesSnapshot { bakeSignature(item: s) }
        for tb in textBoxesSnapshot { bakeTextBox(item: tb) }
        for img in imagesSnapshot { bakeImage(item: img) }
        for sm in signMarksSnapshot { bakeSignMark(item: sm) }
        for st in stampsSnapshot { bakeStamp(item: st) }
        isBakingOverlays = false

        let totalCount = watermarksSnapshot.count + commentsSnapshot.count + signaturesSnapshot.count + textBoxesSnapshot.count + imagesSnapshot.count + signMarksSnapshot.count + stampsSnapshot.count

        registerChange(
            title: "Bake All Overlays",
            detail: "\(totalCount) items",
            icon: "checkmark.seal",
            undo: { [weak self] in
                guard let self = self else { return }
                for wm in watermarksSnapshot { self.removeBakedAnnotation(id: wm.id, pageIndex: wm.pageIndex) }
                for c in commentsSnapshot { self.removeBakedAnnotation(id: c.id, pageIndex: c.pageIndex) }
                for s in signaturesSnapshot { self.removeBakedAnnotation(id: s.id, pageIndex: s.pageIndex) }
                for tb in textBoxesSnapshot { self.removeBakedAnnotation(id: tb.id, pageIndex: tb.pageIndex) }
                for img in imagesSnapshot { self.removeBakedAnnotation(id: img.id, pageIndex: img.pageIndex) }
                for sm in signMarksSnapshot { self.removeBakedAnnotation(id: sm.id, pageIndex: sm.pageIndex) }
                for st in stampsSnapshot { self.removeBakedAnnotation(id: st.id, pageIndex: st.pageIndex) }

                self.activeWatermarks.append(contentsOf: watermarksSnapshot)
                for c in commentsSnapshot {
                    if let idx = self.activeComments.firstIndex(where: { $0.id == c.id }) {
                        self.activeComments[idx].isConfirmed = false
                    } else {
                        self.activeComments.append(c)
                    }
                }
                self.activeSignatures.append(contentsOf: signaturesSnapshot)
                self.activeTextBoxes.append(contentsOf: textBoxesSnapshot)
                self.activeImages.append(contentsOf: imagesSnapshot)
                self.activeSignMarks.append(contentsOf: signMarksSnapshot)
                self.activeStamps.append(contentsOf: stampsSnapshot)

                self.renderedPages.removeAll()
                self.requestPageRender(index: self.currentPageIndex)
            },
            redo: { [weak self] in
                self?.bakeAllActiveOverlays()
            }
        )
    }

    /// Cleans up all memory, cached page bitmaps, and cancels active rendering and OCR tasks when closing a document.
}

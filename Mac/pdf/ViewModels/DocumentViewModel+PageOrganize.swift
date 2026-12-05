import SwiftUI
import AppKit
import PDFKit
import UniformTypeIdentifiers

// MARK: - DocumentViewModel + Page Organization Engine
extension DocumentViewModel {

    public func rotatePage(at index: Int, clockwise: Bool) {
        guard let pdfDoc = pdfKitDoc, index >= 0 && index < pdfDoc.pageCount else { return }
        if let page = pdfDoc.page(at: index) {
            let delta = clockwise ? 90 : -90
            page.rotation = (page.rotation + delta + 360) % 360

            // Recalculate aspect ratio dimensions for this page
            let b = page.bounds(for: .cropBox)
            let rawSize = b.isEmpty ? page.bounds(for: .mediaBox).size : b.size
            let isRotated = (page.rotation % 180 != 0)
            let newSize = isRotated ? CGSize(width: rawSize.height, height: rawSize.width) : rawSize
            if index < pageSizes.count {
                pageSizes[index] = newSize
            }

            // Invalidate only this page's render and thumbnail caches
            renderedPages.removeValue(forKey: index)
            thumbnails.removeValue(forKey: index)
            renderTasks[index]?.cancel()
            renderTasks.removeValue(forKey: index)

            // Re-render only this rotated page
            if let thumb = renderThumbnail(for: index) {
                thumbnails[index] = thumb
            }
            requestPageRender(index: index)

            isModified = true
            saveStatusMessage = clockwise ? "Rotated page \(index + 1) CW" : "Rotated page \(index + 1) CCW"
            registerChange(
                title: clockwise ? "Rotated Page CW" : "Rotated Page CCW",
                detail: "Page \(index + 1)",
                icon: "arrow.clockwise",
                undo: { [weak self] in
                    self?.rotatePage(at: index, clockwise: !clockwise)
                },
                redo: { [weak self] in
                    self?.rotatePage(at: index, clockwise: clockwise)
                }
            )
        }
    }

    public func movePage(from sourceIndex: Int, to targetIndex: Int) {
        guard let pdfDoc = pdfKitDoc,
              sourceIndex >= 0 && sourceIndex < pdfDoc.pageCount,
              targetIndex >= 0 && targetIndex < pdfDoc.pageCount,
              sourceIndex != targetIndex else { return }

        if let page = pdfDoc.page(at: sourceIndex),
           let pageData = page.dataRepresentation,
           let copiedDoc = PDFDocument(data: pageData),
           let copiedPage = copiedDoc.page(at: 0) {
            pdfDoc.removePage(at: sourceIndex)
            pdfDoc.insert(copiedPage, at: targetIndex)
            remapOverlaysAfterMovingPage(from: sourceIndex, to: targetIndex)
            selectedPageIndices = [targetIndex]
            lastSelectedAnchor = targetIndex
            refreshDocumentStructure()
            jumpToPage(index: targetIndex)
            registerChange(
                title: "Reordered Page",
                detail: "Page \(sourceIndex + 1) to \(targetIndex + 1)",
                icon: "arrow.up.and.down",
                undo: { [weak self] in
                    self?.movePage(from: targetIndex, to: sourceIndex)
                },
                redo: { [weak self] in
                    self?.movePage(from: sourceIndex, to: targetIndex)
                }
            )
        }
    }

    // MARK: - Page Overlay & Annotation Index Remapping
    public func remapOverlaysAfterMovingPage(from sourceIndex: Int, to targetIndex: Int) {
        guard sourceIndex != targetIndex else { return }
        func remapIndex(_ index: Int) -> Int {
            if index == sourceIndex {
                return targetIndex
            }
            if sourceIndex < targetIndex {
                if index > sourceIndex && index <= targetIndex {
                    return index - 1
                }
            } else if sourceIndex > targetIndex {
                if index >= targetIndex && index < sourceIndex {
                    return index + 1
                }
            }
            return index
        }

        for i in 0..<activeComments.count {
            activeComments[i].pageIndex = remapIndex(activeComments[i].pageIndex)
        }
        for i in 0..<activeWatermarks.count {
            activeWatermarks[i].pageIndex = remapIndex(activeWatermarks[i].pageIndex)
        }
        for i in 0..<activeSignatures.count {
            activeSignatures[i].pageIndex = remapIndex(activeSignatures[i].pageIndex)
        }
        for i in 0..<activeTextBoxes.count {
            activeTextBoxes[i].pageIndex = remapIndex(activeTextBoxes[i].pageIndex)
        }
        for i in 0..<activeStamps.count {
            activeStamps[i].pageIndex = remapIndex(activeStamps[i].pageIndex)
        }
        for i in 0..<activeImages.count {
            activeImages[i].pageIndex = remapIndex(activeImages[i].pageIndex)
        }
        for i in 0..<activeSignMarks.count {
            activeSignMarks[i].pageIndex = remapIndex(activeSignMarks[i].pageIndex)
        }
        for i in 0..<activeDrawingPaths.count {
            activeDrawingPaths[i].pageIndex = remapIndex(activeDrawingPaths[i].pageIndex)
        }
        for i in 0..<bookmarks.count {
            bookmarks[i].pageIndex = remapIndex(bookmarks[i].pageIndex)
        }
        bookmarks.sort { $0.pageIndex < $1.pageIndex }
        syncBookmarksToPdfOutline()
    }

    public func remapOverlaysAfterDeletingPage(at index: Int) {
        activeComments.removeAll { $0.pageIndex == index }
        activeWatermarks.removeAll { $0.pageIndex == index }
        activeSignatures.removeAll { $0.pageIndex == index }
        activeTextBoxes.removeAll { $0.pageIndex == index }
        activeStamps.removeAll { $0.pageIndex == index }
        activeImages.removeAll { $0.pageIndex == index }
        activeSignMarks.removeAll { $0.pageIndex == index }
        activeDrawingPaths.removeAll { $0.pageIndex == index }
        bookmarks.removeAll { $0.pageIndex == index }

        for i in 0..<activeComments.count where activeComments[i].pageIndex > index {
            activeComments[i].pageIndex -= 1
        }
        for i in 0..<activeWatermarks.count where activeWatermarks[i].pageIndex > index {
            activeWatermarks[i].pageIndex -= 1
        }
        for i in 0..<activeSignatures.count where activeSignatures[i].pageIndex > index {
            activeSignatures[i].pageIndex -= 1
        }
        for i in 0..<activeTextBoxes.count where activeTextBoxes[i].pageIndex > index {
            activeTextBoxes[i].pageIndex -= 1
        }
        for i in 0..<activeStamps.count where activeStamps[i].pageIndex > index {
            activeStamps[i].pageIndex -= 1
        }
        for i in 0..<activeImages.count where activeImages[i].pageIndex > index {
            activeImages[i].pageIndex -= 1
        }
        for i in 0..<activeSignMarks.count where activeSignMarks[i].pageIndex > index {
            activeSignMarks[i].pageIndex -= 1
        }
        for i in 0..<activeDrawingPaths.count where activeDrawingPaths[i].pageIndex > index {
            activeDrawingPaths[i].pageIndex -= 1
        }
        for i in 0..<bookmarks.count where bookmarks[i].pageIndex > index {
            bookmarks[i].pageIndex -= 1
        }
    }

    public func remapOverlaysAfterInsertingPage(at index: Int) {
        for i in 0..<activeComments.count where activeComments[i].pageIndex >= index {
            activeComments[i].pageIndex += 1
        }
        for i in 0..<activeWatermarks.count where activeWatermarks[i].pageIndex >= index {
            activeWatermarks[i].pageIndex += 1
        }
        for i in 0..<activeSignatures.count where activeSignatures[i].pageIndex >= index {
            activeSignatures[i].pageIndex += 1
        }
        for i in 0..<activeTextBoxes.count where activeTextBoxes[i].pageIndex >= index {
            activeTextBoxes[i].pageIndex += 1
        }
        for i in 0..<activeStamps.count where activeStamps[i].pageIndex >= index {
            activeStamps[i].pageIndex += 1
        }
        for i in 0..<activeImages.count where activeImages[i].pageIndex >= index {
            activeImages[i].pageIndex += 1
        }
        for i in 0..<activeSignMarks.count where activeSignMarks[i].pageIndex >= index {
            activeSignMarks[i].pageIndex += 1
        }
        for i in 0..<activeDrawingPaths.count where activeDrawingPaths[i].pageIndex >= index {
            activeDrawingPaths[i].pageIndex += 1
        }
        for i in 0..<bookmarks.count where bookmarks[i].pageIndex >= index {
            bookmarks[i].pageIndex += 1
        }
    }

    public func duplicatePage(at index: Int) {
        guard let pdfDoc = pdfKitDoc, index >= 0 && index < pdfDoc.pageCount else { return }
        if let page = pdfDoc.page(at: index),
           let pageData = page.dataRepresentation,
           let copiedDoc = PDFDocument(data: pageData),
           let copiedPage = copiedDoc.page(at: 0) {
            let newIndex = index + 1
            pdfDoc.insert(copiedPage, at: newIndex)
            remapOverlaysAfterInsertingPage(at: newIndex)
            refreshDocumentStructure()
            jumpToPage(index: newIndex)
            registerChange(
                title: "Duplicated Page",
                detail: "Page \(index + 1)",
                icon: "plus.square.on.square",
                undo: { [weak self] in
                    self?.deletePage(at: newIndex)
                },
                redo: { [weak self] in
                    self?.duplicatePage(at: index)
                }
            )
        }
    }

    public func insertBlankPage(at index: Int) {
        guard let pdfDoc = pdfKitDoc else { return }
        let target = min(index, pdfDoc.pageCount)
        let blankPage = Self.makeBackedBlankPDFPage(size: CGSize(width: 612, height: 792))
        pdfDoc.insert(blankPage, at: target)
        remapOverlaysAfterInsertingPage(at: target)
        refreshDocumentStructure()
        jumpToPage(index: target)
        registerChange(
            title: "Inserted Blank Page",
            detail: "Page \(target + 1)",
            icon: "plus.rectangle",
            undo: { [weak self] in
                self?.deletePage(at: target)
            },
            redo: { [weak self] in
                self?.insertBlankPage(at: target)
            }
        )
    }

    public func deletePage(at index: Int) {
        guard let pdfDoc = pdfKitDoc, index >= 0 && index < pdfDoc.pageCount else { return }
        guard pdfDoc.pageCount > 1 else {
            errorMessage = "Cannot delete the only page in the document."
            return
        }
        guard let page = pdfDoc.page(at: index),
              let pageData = page.dataRepresentation,
              let backupDoc = PDFDocument(data: pageData),
              let restoredPage = backupDoc.page(at: 0) else {
            pdfDoc.removePage(at: index)
            remapOverlaysAfterDeletingPage(at: index)
            refreshDocumentStructure()
            jumpToPage(index: min(index, pageCount - 1))
            isModified = true
            return
        }
        let deletedComments = activeComments.filter { $0.pageIndex == index }
        let deletedWatermarks = activeWatermarks.filter { $0.pageIndex == index }
        let deletedSignatures = activeSignatures.filter { $0.pageIndex == index }
        let deletedTextBoxes = activeTextBoxes.filter { $0.pageIndex == index }
        let deletedStamps = activeStamps.filter { $0.pageIndex == index }
        let deletedImages = activeImages.filter { $0.pageIndex == index }
        let deletedSignMarks = activeSignMarks.filter { $0.pageIndex == index }
        let deletedDrawingPaths = activeDrawingPaths.filter { $0.pageIndex == index }
        let deletedBookmarks = bookmarks.filter { $0.pageIndex == index }

        pdfDoc.removePage(at: index)
        remapOverlaysAfterDeletingPage(at: index)
        refreshDocumentStructure()
        jumpToPage(index: min(index, pageCount - 1))
        isModified = true
        registerChange(
            title: "Deleted Page",
            detail: "Page \(index + 1)",
            icon: "trash",
            undo: { [weak self] in
                guard let self = self, let doc = self.pdfKitDoc else { return }
                let restoreIdx = min(index, doc.pageCount)
                doc.insert(restoredPage, at: restoreIdx)
                self.remapOverlaysAfterInsertingPage(at: restoreIdx)
                self.activeComments.append(contentsOf: deletedComments)
                self.activeWatermarks.append(contentsOf: deletedWatermarks)
                self.activeSignatures.append(contentsOf: deletedSignatures)
                self.activeTextBoxes.append(contentsOf: deletedTextBoxes)
                self.activeStamps.append(contentsOf: deletedStamps)
                self.activeImages.append(contentsOf: deletedImages)
                self.activeSignMarks.append(contentsOf: deletedSignMarks)
                self.activeDrawingPaths.append(contentsOf: deletedDrawingPaths)
                self.bookmarks.append(contentsOf: deletedBookmarks)
                self.bookmarks.sort { $0.pageIndex < $1.pageIndex }
                self.refreshDocumentStructure()
                self.jumpToPage(index: index)
            },
            redo: { [weak self] in
                self?.deletePage(at: index)
            }
        )
    }

    // MARK: - Multi-Page Selection, Cut, Copy, Paste & Batch Operations

    public func togglePageSelection(index: Int, isCommand: Bool, isShift: Bool) {
        if isCommand && isShift {
            let anchor = lastSelectedAnchor ?? 0
            let low = min(anchor, index)
            let high = max(anchor, index)
            for p in low...high {
                selectedPageIndices.insert(p)
            }
        } else if isShift {
            let anchor = lastSelectedAnchor ?? 0
            let low = min(anchor, index)
            let high = max(anchor, index)
            selectedPageIndices = Set(low...high)
        } else if isCommand {
            if selectedPageIndices.contains(index) {
                if selectedPageIndices.count > 1 {
                    selectedPageIndices.remove(index)
                }
            } else {
                selectedPageIndices.insert(index)
                lastSelectedAnchor = index
            }
        } else {
            selectedPageIndices = [index]
            lastSelectedAnchor = index
            jumpToPage(index: index)
        }
    }

    public func selectAllPages() {
        selectedPageIndices = Set(0..<pageCount)
    }

    public func deselectAllPages() {
        if pageCount > 0 {
            selectedPageIndices = [0]
            currentPageIndex = 0
        } else {
            selectedPageIndices = []
        }
    }

    public func invertPageSelection() {
        let all = Set(0..<pageCount)
        let inverted = all.subtracting(selectedPageIndices)
        if !inverted.isEmpty {
            selectedPageIndices = inverted
        }
    }

    public func selectEvenPages() {
        let evens = (0..<pageCount).filter { ($0 + 1) % 2 == 0 }
        if !evens.isEmpty {
            selectedPageIndices = Set(evens)
        }
    }

    public func selectOddPages() {
        let odds = (0..<pageCount).filter { ($0 + 1) % 2 != 0 }
        if !odds.isEmpty {
            selectedPageIndices = Set(odds)
        }
    }

    public func selectPageRange(expression: String) {
        var result = Set<Int>()
        let parts = expression.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        for part in parts {
            if part.contains("-") {
                let rangeComponents = part.split(separator: "-").map { $0.trimmingCharacters(in: .whitespaces) }
                if rangeComponents.count == 2,
                   let start = Int(rangeComponents[0]),
                   let end = Int(rangeComponents[1]) {
                    let s = max(1, min(start, end))
                    let e = min(pageCount, max(start, end))
                    if s <= e {
                        for p in s...e {
                            result.insert(p - 1)
                        }
                    }
                }
            } else if let p = Int(part), p >= 1 && p <= pageCount {
                result.insert(p - 1)
            }
        }
        if !result.isEmpty {
            selectedPageIndices = result
            if let first = result.sorted().first {
                currentPageIndex = first
            }
        }
    }

    public func clearPageSelection() {
        selectedPageIndices.removeAll()
    }

    public func cutSelectedPages(indices: Set<Int>? = nil) {
        let targets = (indices ?? selectedPageIndices).sorted(by: >)
        guard let pdfDoc = pdfKitDoc, !targets.isEmpty else { return }
        guard pdfDoc.pageCount > targets.count else {
            errorMessage = "Cannot cut all pages. Document must have at least one page."
            return
        }

        pageClipboard.removeAll()
        for idx in targets.sorted() {
            if let page = pdfDoc.page(at: idx), let data = page.dataRepresentation,
               let doc = PDFDocument(data: data), let copy = doc.page(at: 0) {
                pageClipboard.append(copy)
            }
        }

        for idx in targets {
            pdfDoc.removePage(at: idx)
            remapOverlaysAfterDeletingPage(at: idx)
        }

        refreshDocumentStructure()
        selectedPageIndices = [min(targets.last ?? 0, pageCount - 1)]
        lastSelectedAnchor = selectedPageIndices.first
        isModified = true
        saveStatusMessage = "Cut \(targets.count) page(s) to clipboard."
    }

    public func copySelectedPages(indices: Set<Int>? = nil) {
        let targets = (indices ?? selectedPageIndices).sorted()
        guard let pdfDoc = pdfKitDoc, !targets.isEmpty else { return }

        pageClipboard.removeAll()
        for idx in targets {
            if let page = pdfDoc.page(at: idx), let data = page.dataRepresentation,
               let doc = PDFDocument(data: data), let copy = doc.page(at: 0) {
                pageClipboard.append(copy)
            }
        }
        saveStatusMessage = "Copied \(pageClipboard.count) page(s) to clipboard."
    }

    public func pastePages(at targetIndex: Int? = nil) {
        guard let pdfDoc = pdfKitDoc, !pageClipboard.isEmpty else { return }
        let maxIndex = pdfDoc.pageCount
        let rawTarget = targetIndex ?? (selectedPageIndices.max() ?? currentPageIndex)
        let insertionIndex = max(0, min(rawTarget + 1, maxIndex))

        for (offset, page) in pageClipboard.enumerated() {
            if let data = page.dataRepresentation, let doc = PDFDocument(data: data), let copy = doc.page(at: 0) {
                let insertIdx = insertionIndex + offset
                pdfDoc.insert(copy, at: insertIdx)
                remapOverlaysAfterInsertingPage(at: insertIdx)
            }
        }

        refreshDocumentStructure()
        let pastedRange = Set(insertionIndex..<(insertionIndex + pageClipboard.count))
        selectedPageIndices = pastedRange
        lastSelectedAnchor = insertionIndex
        isModified = true
        saveStatusMessage = "Pasted \(pageClipboard.count) page(s)."
    }

    public func rotateSelectedPages(indices: Set<Int>? = nil, clockwise: Bool) {
        let targets = indices ?? selectedPageIndices
        for idx in targets {
            rotatePage(at: idx, clockwise: clockwise)
        }
    }

    public func duplicateSelectedPages(indices: Set<Int>? = nil) {
        let targets = (indices ?? selectedPageIndices).sorted().reversed()
        for idx in targets {
            duplicatePage(at: idx)
        }
    }

    public func deleteSelectedPages(indices: Set<Int>? = nil) {
        let targets = (indices ?? selectedPageIndices).sorted().reversed()
        for idx in targets {
            deletePage(at: idx)
        }
        selectedPageIndices.removeAll()
    }

    public func extractCurrentPage() {
        guard currentPageIndex < pageCount else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.pdf]
        let base = currentUrl?.deletingPathExtension().lastPathComponent ?? "Document"
        panel.nameFieldStringValue = "\(base)_Page_\(currentPageIndex + 1).pdf"
        panel.prompt = "Extract Page"

        if panel.runModal() == .OK, let dest = panel.url {
            extractPages(indices: [currentPageIndex], to: dest)
        }
    }

    public func extractPages(indices: [Int], to url: URL) {
        guard let pdfDoc = pdfKitDoc, !indices.isEmpty else { return }
        let extractedDoc = PDFDocument()

        for pageIndex in indices {
            guard pageIndex >= 0 && pageIndex < pdfDoc.pageCount else { continue }
            if let page = pdfDoc.page(at: pageIndex),
               let pageData = page.dataRepresentation,
               let doc = PDFDocument(data: pageData),
               let copy = doc.page(at: 0) {
                extractedDoc.insert(copy, at: extractedDoc.pageCount)
            }
        }

        guard extractedDoc.pageCount > 0 else {
            errorMessage = "No valid pages were extracted."
            return
        }

        let tempUrl = FileManager.default.temporaryDirectory
            .appendingPathComponent("temp_extracted_\(UUID().uuidString).pdf")

        if extractedDoc.write(to: tempUrl) {
            do {
                if FileManager.default.fileExists(atPath: url.path) {
                    _ = try FileManager.default.replaceItemAt(url, withItemAt: tempUrl)
                } else {
                    try FileManager.default.moveItem(at: tempUrl, to: url)
                }
                saveStatusMessage = "Extracted \(indices.count) page(s) to \(url.lastPathComponent)"
                DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
                    self?.saveStatusMessage = nil
                }
            } catch {
                errorMessage = "Failed to save extracted pages: \(error.localizedDescription)"
            }
        }
    }

    func refreshDocumentStructure() {
        guard let pdfDoc = pdfKitDoc else { return }

        // Cancel in-flight background render tasks to prevent race conditions
        for task in self.renderTasks.values { task.cancel() }
        self.renderTasks.removeAll()
        for task in self.thumbnailRenderTasks.values { task.cancel() }
        self.thumbnailRenderTasks.removeAll()

        // Re-read page sizes respecting visual rotation orientation
        var sizes: [CGSize] = []
        sizes.reserveCapacity(pdfDoc.pageCount)
        for i in 0..<pdfDoc.pageCount {
            if let p = pdfDoc.page(at: i) {
                let b = p.bounds(for: .cropBox)
                let rawSize = b.isEmpty ? p.bounds(for: .mediaBox).size : b.size
                let isRotated = (p.rotation % 180 != 0)
                sizes.append(isRotated ? CGSize(width: rawSize.height, height: rawSize.width) : rawSize)
            } else {
                sizes.append(CGSize(width: 612, height: 792))
            }
        }
        self.pageSizes = sizes

        // Clamp currentPageIndex to valid bounds [0 ..< pageCount]
        self.currentPageIndex = max(0, min(self.currentPageIndex, max(0, pdfDoc.pageCount - 1)))
        self.selectedPageIndices = [self.currentPageIndex]

        // Cancel any in-flight render/thumbnail/sync tasks BEFORE mutating caches or starting background serialization
        for task in self.renderTasks.values { task.cancel() }
        self.renderTasks.removeAll()
        for task in self.thumbnailRenderTasks.values { task.cancel() }
        self.thumbnailRenderTasks.removeAll()
        self.handleSyncTask?.cancel()
        self.handleSyncTask = nil
        self.cachedVectorBlocks.removeAll()

        // Sync with C++ handle (debounced & serialized under pdfKitLock so rapid page mutations/undos never race!)
        if pdfDoc.pageCount <= 8 {
            Self.pdfKitLock.lock()
            let data = pdfDoc.dataRepresentation()
            Self.pdfKitLock.unlock()
            if let data = data, let newHandle = try? PDFDocumentHandle.open(data: data) {
                self.documentHandle = newHandle
            }
        } else {
            self.handleSyncTask = Task.detached(priority: .utility) { [weak self, pdfDoc] in
                try? await Task.sleep(nanoseconds: 75_000_000)
                guard !Task.isCancelled else { return }
                let data = Self.pdfKitLock.withLock { pdfDoc.dataRepresentation() }
                guard !Task.isCancelled,
                      let validData = data,
                      let newHandle = try? PDFDocumentHandle.open(data: validData) else { return }
                await MainActor.run { [weak self] in
                    self?.documentHandle = newHandle
                }
            }
        }

        self.isModified = true
        self.renderedPages.removeAll()
        self.thumbnails.removeAll()
        generateThumbnails(limit: 8)
        requestPageRender(index: self.currentPageIndex)
        extractTextForCurrentPage()
    }
}

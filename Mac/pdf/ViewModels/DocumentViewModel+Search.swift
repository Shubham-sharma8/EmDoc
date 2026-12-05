import SwiftUI
import AppKit
import PDFKit

// MARK: - DocumentViewModel + Multi-Layer Search (PDFKit + OCR + C++ Core)
extension DocumentViewModel {
    // MARK: - Multi-Layer Search (PDFKit + OCR + C++ Core)

    /// Debounces live keystroke search in the UI so rapid typing does not block the main thread.
    public func scheduleDebouncedSearch(delayNanoseconds: UInt64 = 120_000_000) {
        searchDebounceTask?.cancel()
        let trimmed = searchQuery.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty {
            performSearch()
            return
        }
        searchDebounceTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: delayNanoseconds)
            guard !Task.isCancelled else { return }
            self?.performSearch()
        }
    }

    public func performSearch() {
        searchDebounceTask?.cancel()
        searchDebounceTask = nil
        let query = searchQuery.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else {
            searchMatches.removeAll()
            allSearchMatches.removeAll()
            totalMatchCount = 0
            currentMatchIndex = 0
            activeSearchMatchIndex = 0
            return
        }

        let maxMatches = 1500
        var matches: [Int: [CGRect]] = [:]
        var flatList: [SearchMatchItem] = []
        flatList.reserveCapacity(min(256, maxMatches))
        var matchId = 0

        // 1. Native PDFKit search (robust Unicode, ligatures, Diacritic-Insensitive, Whole-Word, and Regex!)
        var pdfSearchOptions: NSString.CompareOptions = isCaseSensitiveSearch ? [] : [.caseInsensitive]
        if isDiacriticInsensitiveSearch {
            pdfSearchOptions.insert(.diacriticInsensitive)
        }

        if let pdfDoc = pdfKitDoc {
            if isRegexSearch {
                // Full Regular Expression search across all pages with bounding boxes
                var regexOpts: NSRegularExpression.Options = []
                if !isCaseSensitiveSearch { regexOpts.insert(.caseInsensitive) }
                if let regex = try? NSRegularExpression(pattern: query, options: regexOpts) {
                    outerRegexLoop: for pageIdx in 0..<pdfDoc.pageCount {
                        guard let page = pdfDoc.page(at: pageIdx), let pageStr = page.string else { continue }
                        let nsStr = pageStr as NSString
                        let regMatches = regex.matches(in: pageStr, options: [], range: NSRange(location: 0, length: nsStr.length))
                        for rm in regMatches where rm.range.length > 0 {
                            if let sel = page.selection(for: rm.range) {
                                let rect = sel.bounds(for: page)
                                matches[pageIdx, default: []].append(rect)
                                flatList.append(SearchMatchItem(
                                    id: matchId,
                                    pageIndex: pageIdx,
                                    rect: rect,
                                    snippet: nsStr.substring(with: rm.range)
                                ))
                                matchId += 1
                                if matchId >= maxMatches { break outerRegexLoop }
                            }
                        }
                    }
                }
            } else {
                let selections = pdfDoc.findString(query, withOptions: pdfSearchOptions)
                outerLoop: for sel in selections {
                    for page in sel.pages {
                        let pageIdx = pdfDoc.index(for: page)
                        guard pageIdx != NSNotFound else { continue }
                        if isWholeWordSearch, let pageStr = page.string, let selStr = sel.string {
                            let escaped = NSRegularExpression.escapedPattern(for: selStr)
                            let regOpts: NSRegularExpression.Options = isCaseSensitiveSearch ? [] : [.caseInsensitive]
                            if let wordRegex = try? NSRegularExpression(pattern: "\\b\(escaped)\\b", options: regOpts),
                               wordRegex.firstMatch(in: pageStr, options: [], range: NSRange(location: 0, length: (pageStr as NSString).length)) == nil {
                                continue
                            }
                        }
                        let rect = sel.bounds(for: page)
                        matches[pageIdx, default: []].append(rect)
                        flatList.append(SearchMatchItem(
                            id: matchId,
                            pageIndex: pageIdx,
                            rect: rect,
                            snippet: sel.string ?? query
                        ))
                        matchId += 1
                        if matchId >= maxMatches {
                            break outerLoop
                        }
                    }
                }
            }
        }

        // 2. Search cached OCR text blocks
        for (pageIdx, blocks) in cachedOcrBlocks {
            for b in blocks {
                let containsMatch = isCaseSensitiveSearch
                    ? b.text.contains(query)
                    : b.text.localizedCaseInsensitiveContains(query)
                if containsMatch {
                    if matches[pageIdx] == nil { matches[pageIdx] = [] }
                    if !(matches[pageIdx]?.contains(b.rect) ?? false) {
                        matches[pageIdx]?.append(b.rect)
                        flatList.append(SearchMatchItem(
                            id: matchId,
                            pageIndex: pageIdx,
                            rect: b.rect,
                            snippet: b.text
                        ))
                        matchId += 1
                    }
                }
            }
        }

        // 3. Fallback to C++ Core search if needed
        if flatList.isEmpty, let doc = documentHandle {
            for i in 0..<doc.pageCount {
                if let page = try? doc.getPage(index: i) {
                    let rects = page.search(query: query, matchCase: isCaseSensitiveSearch)
                    if !rects.isEmpty {
                        matches[i] = rects
                        for r in rects {
                            flatList.append(SearchMatchItem(
                                id: matchId,
                                pageIndex: i,
                                rect: r,
                                snippet: query
                            ))
                            matchId += 1
                        }
                    }
                }
            }
        }

        // 4. Search annotations (FreeText, Widget, Stamps, Text notes)
        if let pdfDoc = pdfKitDoc {
            for pIdx in 0..<pdfDoc.pageCount {
                guard let p = pdfDoc.page(at: pIdx) else { continue }
                for annot in p.annotations {
                    let annotText = (annot.contents ?? annot.widgetStringValue ?? "")
                    let containsMatch = isCaseSensitiveSearch
                        ? annotText.contains(query)
                        : annotText.localizedCaseInsensitiveContains(query)
                    if containsMatch {
                        let rect = annot.bounds
                        if matches[pIdx] == nil { matches[pIdx] = [] }
                        if !(matches[pIdx]?.contains(rect) ?? false) {
                            matches[pIdx]?.append(rect)
                            flatList.append(SearchMatchItem(
                                id: matchId,
                                pageIndex: pIdx,
                                rect: rect,
                                snippet: annotText
                            ))
                            matchId += 1
                        }
                    }
                }
            }
        }

        // Sort in logical reading order: page ascending, top-to-bottom (y descending), left-to-right (x ascending)
        flatList.sort { a, b in
            if a.pageIndex != b.pageIndex {
                return a.pageIndex < b.pageIndex
            }
            if abs(a.rect.origin.y - b.rect.origin.y) > 5.0 {
                return a.rect.origin.y > b.rect.origin.y
            }
            return a.rect.origin.x < b.rect.origin.x
        }

        // Cap matches to prevent memory exhaustion and UI freeze on massive documents
        let truncatedList = Array(flatList.prefix(maxMatches))
        let indexedList = truncatedList.enumerated().map { idx, item in
            SearchMatchItem(id: idx, pageIndex: item.pageIndex, rect: item.rect, snippet: item.snippet)
        }

        self.searchMatches = matches
        self.allSearchMatches = indexedList
        self.totalMatchCount = flatList.count
        self.activeSearchMatchIndex = 0
        self.currentMatchIndex = indexedList.isEmpty ? 0 : 1

        if flatList.count > maxMatches {
            saveStatusMessage = "Found \(flatList.count) matches (displaying first \(maxMatches))"
        }

        if let first = indexedList.first {
            jumpToPage(index: first.pageIndex)
        }
    }

    public func nextSearchMatch() {
        guard !allSearchMatches.isEmpty else { return }
        activeSearchMatchIndex = (activeSearchMatchIndex + 1) % allSearchMatches.count
        currentMatchIndex = activeSearchMatchIndex + 1
        let match = allSearchMatches[activeSearchMatchIndex]
        if currentPageIndex != match.pageIndex {
            jumpToPage(index: match.pageIndex)
        }
    }

    public func prevSearchMatch() {
        guard !allSearchMatches.isEmpty else { return }
        activeSearchMatchIndex = (activeSearchMatchIndex - 1 + allSearchMatches.count) % allSearchMatches.count
        currentMatchIndex = activeSearchMatchIndex + 1
        let match = allSearchMatches[activeSearchMatchIndex]
        if currentPageIndex != match.pageIndex {
            jumpToPage(index: match.pageIndex)
        }
    }

    public func previousSearchMatch() {
        prevSearchMatch()
    }

    // MARK: - Find & Replace Engine

    /// Replaces the currently focused search match with `replacement` (or `replaceQuery` if nil) and advances to the next match.
    @discardableResult
    public func replaceCurrentSearchMatch(with replacement: String? = nil) -> Bool {
        let query = searchQuery.trimmingCharacters(in: .whitespaces)
        let targetReplacement = replacement ?? replaceQuery
        guard !query.isEmpty else { return false }
        if allSearchMatches.isEmpty {
            performSearch()
        }
        guard let activeMatch = activeSearchMatch else { return false }

        let targetPageIdx = activeMatch.pageIndex
        if currentPageIndex != targetPageIdx {
            jumpToPage(index: targetPageIdx)
        }
        if textBlocks.isEmpty {
            loadTextBlocksForCurrentPage()
        }

        let compareOptions: String.CompareOptions = isCaseSensitiveSearch ? [] : [.caseInsensitive]

        // 1. Try matching a vector/OCR text block on the active page
        if let blockIdx = textBlocks.firstIndex(where: { blk in
            blk.bounds.intersects(activeMatch.rect.insetBy(dx: -8, dy: -8)) &&
            blk.text.range(of: query, options: compareOptions) != nil
        }) {
            let block = textBlocks[blockIdx]
            if let range = block.text.range(of: query, options: compareOptions) {
                let updatedText = block.text.replacingCharacters(in: range, with: targetReplacement)
                commitTextBlockEdit(id: block.id, newText: updatedText)
                performSearch()
                saveStatusMessage = "Replaced '\(query)' with '\(targetReplacement)' on Page \(targetPageIdx + 1)"
                return true
            }
        }

        // 2. Fallback: any text block on the page containing the query
        if let block = textBlocks.first(where: { $0.text.range(of: query, options: compareOptions) != nil }),
           let range = block.text.range(of: query, options: compareOptions) {
            let updatedText = block.text.replacingCharacters(in: range, with: targetReplacement)
            commitTextBlockEdit(id: block.id, newText: updatedText)
            performSearch()
            saveStatusMessage = "Replaced '\(query)' with '\(targetReplacement)' on Page \(targetPageIdx + 1)"
            return true
        }

        // 3. Fallback: annotations on the target page
        if let page = pdfKitDoc?.page(at: targetPageIdx) {
            for annot in page.annotations {
                if let contents = annot.contents, let range = contents.range(of: query, options: compareOptions) {
                    let oldVal = contents
                    let newVal = contents.replacingCharacters(in: range, with: targetReplacement)
                    annot.contents = newVal
                    markAsModifiedAndRerender(pageIndex: targetPageIdx, message: "Replaced text in annotation on Page \(targetPageIdx + 1)")
                    registerChange(
                        title: "Replaced Text in Annotation",
                        detail: "Page \(targetPageIdx + 1)",
                        icon: "arrow.left.arrow.right",
                        undo: { [weak self] in
                            annot.contents = oldVal
                            self?.markAsModifiedAndRerender(pageIndex: targetPageIdx, message: "Undid annotation text replacement")
                        },
                        redo: { [weak self] in
                            annot.contents = newVal
                            self?.markAsModifiedAndRerender(pageIndex: targetPageIdx, message: "Redid annotation text replacement")
                        }
                    )
                    performSearch()
                    return true
                }
            }
        }

        return false
    }

    /// Replaces all occurrences of `searchQuery` across the entire document and returns the total number of replacements made.
    @discardableResult
    public func replaceAllSearchMatches(with replacement: String? = nil) -> Int {
        let query = searchQuery.trimmingCharacters(in: .whitespaces)
        let targetReplacement = replacement ?? replaceQuery
        guard !query.isEmpty, let pdfDoc = pdfKitDoc else { return 0 }

        let compareOptions: String.CompareOptions = isCaseSensitiveSearch ? [] : [.caseInsensitive]
        let savedPageIndex = currentPageIndex
        var totalReplaced = 0

        for pIdx in 0..<pdfDoc.pageCount {
            currentPageIndex = pIdx
            loadTextBlocksForCurrentPage()
            for block in textBlocks {
                var working = block.text
                var blockReplacements = 0
                while let range = working.range(of: query, options: compareOptions) {
                    working.replaceSubrange(range, with: targetReplacement)
                    blockReplacements += 1
                    // Prevent infinite loop if replacement contains query
                    if targetReplacement.range(of: query, options: compareOptions) != nil {
                        working = block.text.replacingOccurrences(of: query, with: targetReplacement, options: compareOptions)
                        blockReplacements = max(1, blockReplacements)
                        break
                    }
                }
                if blockReplacements > 0 && working != block.text {
                    commitTextBlockEdit(id: block.id, newText: working)
                    totalReplaced += blockReplacements
                }
            }

            if let page = pdfDoc.page(at: pIdx) {
                for annot in page.annotations where !(annot is EmDocInlineTextAnnotation) {
                    if let contents = annot.contents, contents.range(of: query, options: compareOptions) != nil {
                        let updated = contents.replacingOccurrences(of: query, with: targetReplacement, options: compareOptions)
                        if updated != contents {
                            annot.contents = updated
                            totalReplaced += 1
                            renderedPages.removeValue(forKey: pIdx)
                        }
                    }
                }
            }
        }

        currentPageIndex = savedPageIndex
        loadTextBlocksForCurrentPage()
        requestPageRender(index: savedPageIndex, forceDpi: max(2.0, zoomScale))
        performSearch()
        if totalReplaced > 0 {
            saveStatusMessage = "Replaced \(totalReplaced) occurrence(s) of '\(query)' with '\(targetReplacement)'"
        } else {
            saveStatusMessage = "No replaceable matches found for '\(query)'"
        }
        return totalReplaced
    }

    /// Highlights every active search match across the document with Undo/Redo support.
    @discardableResult
    public func highlightAllSearchMatches() -> Int {
        if allSearchMatches.isEmpty {
            performSearch()
        }
        guard !allSearchMatches.isEmpty else { return 0 }

        var addedIds: [UUID] = []
        var addedItems: [CanvasCommentItem] = []
        let highlightClr = savedHighlightColor

        for match in allSearchMatches {
            let item = CanvasCommentItem(
                pageIndex: match.pageIndex,
                kind: .shapeBox,
                shape: .highlightArea,
                position: CGPoint(x: match.rect.midX, y: match.rect.midY),
                size: CGSize(width: max(8, match.rect.width + 2), height: max(8, match.rect.height + 2)),
                commentText: "",
                color: highlightClr,
                strokeColor: highlightClr,
                strokeWidth: 0,
                fillOpacity: savedHighlightOpacity,
                isConfirmed: true,
                selectedTextSnippet: match.snippet
            )
            activeComments.append(item)
            addedIds.append(item.id)
            addedItems.append(item)
        }

        isModified = true
        saveStatusMessage = "Highlighted \(addedItems.count) search match(es) across document."

        let idsSet = Set(addedIds)
        registerChange(
            title: "Highlighted \(addedItems.count) Search Matches",
            detail: "Query: '\(searchQuery)'",
            icon: "highlighter",
            undo: { [weak self] in
                self?.activeComments.removeAll { idsSet.contains($0.id) }
            },
            redo: { [weak self] in
                self?.activeComments.append(contentsOf: addedItems)
            }
        )
        return addedItems.count
    }

    /// Permanently marks every active search match for blackout redaction.
    @discardableResult
    public func redactAllCurrentSearchMatches() -> Int {
        let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return 0 }
        searchAndRedact(phrase: q)
        return allSearchMatches.count
    }

    public func extractTextForCurrentPage() {
        guard currentPageIndex < pageCount else {
            extractedText = ""
            return
        }

        // 1. If text blocks are present (e.g. loaded, segmented, or edited),
        // prioritize them so edits and OCR detections are immediately visible to AI features
        if !textBlocks.isEmpty {
            self.extractedText = textBlocks.map { $0.text }.joined(separator: "\n")
            return
        }

        // 2. High-fidelity native PDFKit page string (preserves 100% of characters with zero drops)
        if let pdfDoc = pdfKitDoc, let p = pdfDoc.page(at: currentPageIndex), let txt = p.string, !txt.isEmpty {
            self.extractedText = txt
            return
        }

        // 3. Fallback to C++ core
        if let doc = documentHandle, currentPageIndex < doc.pageCount, let page = try? doc.getPage(index: currentPageIndex) {
            let txt = page.extractText()
            if !txt.isEmpty {
                self.extractedText = txt
                return
            }
        }

        // 4. Fallback to cached OCR blocks if available
        if let ocrBlocks = cachedOcrBlocks[currentPageIndex], !ocrBlocks.isEmpty {
            self.extractedText = ocrBlocks.map { $0.text }.joined(separator: "\n")
        } else {
            self.extractedText = ""
        }
    }

}

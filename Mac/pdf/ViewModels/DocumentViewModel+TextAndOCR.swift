import SwiftUI
import AppKit
import PDFKit
import NaturalLanguage

// MARK: - DocumentViewModel + Direct Text Editing & OCR Scanning
extension DocumentViewModel {
    // MARK: - Direct Text Editing & OCR Scanning

    public func extractVectorTextBlocks(from page: PDFPage, pageIndex: Int) -> [PDFTextBlock] {
        let pageCrop = page.bounds(for: .cropBox)
        let effectiveCrop = (pageCrop.isEmpty || pageCrop.width <= 0) ? page.bounds(for: .mediaBox) : pageCrop
        guard let entireSel = page.selection(for: effectiveCrop) else { return [] }
        let lines = entireSel.selectionsByLine()
        if lines.isEmpty { return [] }

        struct ExtractedLine {
            let text: String
            let bounds: CGRect
            let fontName: String
            let fontFamily: String
            let fontSize: Double
            let isBold: Bool
            let isItalic: Bool
            let textColorHex: String
        }

        var extractedLines: [ExtractedLine] = []
        for lineSel in lines {
            let rawText = lineSel.string?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if rawText.isEmpty { continue }
            let lineBounds = lineSel.bounds(for: page)

            var fontName = "Helvetica"
            var fontSize: Double = 12.0
            var isBold = false
            var isItalic = false
            var hexColor = "#000000"

            if let attrStr = lineSel.attributedString, attrStr.length > 0 {
                var effectiveRange = NSRange(location: 0, length: 0)
                if let f = attrStr.attribute(NSAttributedString.Key.font, at: 0, effectiveRange: &effectiveRange) as? NSFont {
                    fontName = f.fontName
                    fontSize = Double(f.pointSize)
                    let traits = f.fontDescriptor.symbolicTraits
                    isBold = traits.contains(.bold) || fontName.localizedCaseInsensitiveContains("bold")
                    isItalic = traits.contains(.italic) || fontName.localizedCaseInsensitiveContains("italic")
                }
                if let c = attrStr.attribute(NSAttributedString.Key.foregroundColor, at: 0, effectiveRange: &effectiveRange) as? NSColor {
                    let rgb = c.usingColorSpace(.sRGB) ?? c
                    hexColor = String(format: "#%02X%02X%02X", Int(round(rgb.redComponent * 255)), Int(round(rgb.greenComponent * 255)), Int(round(rgb.blueComponent * 255)))
                }
            }

            let resolvedInfo = SystemFontResolver.shared.resolveFont(pdfFontName: fontName)
            extractedLines.append(ExtractedLine(
                text: rawText,
                bounds: lineBounds,
                fontName: resolvedInfo.fontFamily,
                fontFamily: resolvedInfo.fontFamily,
                fontSize: fontSize,
                isBold: isBold || resolvedInfo.isBold,
                isItalic: isItalic || resolvedInfo.isItalic,
                textColorHex: hexColor
            ))
        }

        if extractedLines.isEmpty { return [] }

        // Group into semantic paragraphs:
        // Merge lines ONLY if they share font size, style, color, and standard line spacing
        // NEVER merge headings (e.g. 24pt) with body copy (e.g. 12pt)
        struct ParagraphGroup {
            var lines: [ExtractedLine]
            var bounds: CGRect
            var fontName: String
            var fontSize: Double
            var isBold: Bool
            var isItalic: Bool
            var textColorHex: String
        }

        var paragraphs: [ParagraphGroup] = []
        for line in extractedLines {
            if paragraphs.isEmpty {
                paragraphs.append(ParagraphGroup(
                    lines: [line],
                    bounds: line.bounds,
                    fontName: line.fontName,
                    fontSize: line.fontSize,
                    isBold: line.isBold,
                    isItalic: line.isItalic,
                    textColorHex: line.textColorHex
                ))
                continue
            }

            var last = paragraphs.removeLast()
            let prevLine = last.lines.last!
            let prevBottom = prevLine.bounds.origin.y
            let currTop = line.bounds.origin.y + line.bounds.height
            let lineSpacing = prevBottom - currTop

            let sizeDiff = abs(last.fontSize - line.fontSize)
            let sameStyle = (last.isBold == line.isBold) && (last.isItalic == line.isItalic) && (sizeDiff <= 1.5)
            let sameColor = (last.textColorHex == line.textColorHex)
            let maxAllowedSpacing = max(last.fontSize, line.fontSize) * 1.8
            let normalSpacing = (lineSpacing >= -3.0) && (lineSpacing <= maxAllowedSpacing)
            let hOverlap = min(last.bounds.maxX, line.bounds.maxX) - max(last.bounds.minX, line.bounds.minX)
            let aligned = hOverlap > 10.0

            if sameStyle && sameColor && normalSpacing && aligned {
                last.lines.append(line)
                last.bounds = last.bounds.union(line.bounds)
                paragraphs.append(last)
            } else {
                paragraphs.append(last)
                paragraphs.append(ParagraphGroup(
                    lines: [line],
                    bounds: line.bounds,
                    fontName: line.fontName,
                    fontSize: line.fontSize,
                    isBold: line.isBold,
                    isItalic: line.isItalic,
                    textColorHex: line.textColorHex
                ))
            }
        }

        var results: [PDFTextBlock] = []
        for (pIdx, pg) in paragraphs.enumerated() {
            let fullText = pg.lines.map { $0.text }.joined(separator: "\n")
            let blk = PDFTextBlock(
                id: "p\(pageIndex)_b\(pIdx)",
                rect: pg.bounds,
                text: fullText,
                fontName: pg.fontName,
                fontSize: pg.fontSize,
                lineCount: pg.lines.count,
                confidence: 1.0,
                language: "English",
                isOcrDetected: false,
                isBold: pg.isBold,
                isItalic: pg.isItalic,
                textColorHex: pg.textColorHex
            )
            results.append(blk)
        }
        return results
    }

    public func textBlocksForPage(index: Int) -> [PDFTextBlock] {
        if index == currentPageIndex && !textBlocks.isEmpty {
            return textBlocks
        }
        if let cached = cachedOcrBlocks[index], !cached.isEmpty {
            return cached
        }
        if let pdfDoc = pdfKitDoc, index >= 0 && index < pdfDoc.pageCount, let p = pdfDoc.page(at: index) {
            let blocks = extractVectorTextBlocks(from: p, pageIndex: index)
            if !blocks.isEmpty {
                return blocks
            }
        }
        if let doc = documentHandle, index >= 0 && index < doc.pageCount, let page = try? doc.getPage(index: index) {
            let blocks = page.getTextBlocks()
            if !blocks.isEmpty {
                return blocks
            }
        }
        return []
    }

    public func loadTextBlocksForCurrentPage() {
        guard currentPageIndex < pageCount else {
            textBlocks = []
            selectedBlockId = nil
            return
        }

        // Check if we already have OCR or cached vector blocks for this page
        if let cached = cachedOcrBlocks[currentPageIndex], !cached.isEmpty {
            self.textBlocks = cached
            extractTextForCurrentPage()
            return
        }
        let curAnnotCount = pdfKitDoc?.page(at: currentPageIndex)?.annotations.count ?? 0
        if let vCached = cachedVectorBlocks[currentPageIndex],
           vCached.annotCount == curAnnotCount,
           !vCached.blocks.isEmpty {
            let existingManual = self.textBlocks.filter { $0.id.hasPrefix("manual_tb_") }
            self.textBlocks = vCached.blocks + existingManual.filter { m in !vCached.blocks.contains(where: { $0.id == m.id }) }
            extractTextForCurrentPage()
            return
        }

        var candidateBlocks: [PDFTextBlock] = []

        // 1. First Tier: PDFKit native high-fidelity line extraction with semantic paragraph clustering
        if let pdfDoc = pdfKitDoc, let p = pdfDoc.page(at: currentPageIndex) {
            candidateBlocks = extractVectorTextBlocks(from: p, pageIndex: currentPageIndex)
        }

        // 2. Secondary Tier: C++ core engine fallback if PDFKit returned no lines
        if candidateBlocks.isEmpty, let doc = documentHandle, currentPageIndex < doc.pageCount, let page = try? doc.getPage(index: currentPageIndex) {
            let blocks = page.getTextBlocks()
            if !blocks.isEmpty {
                candidateBlocks = blocks
            }
        }

        // 3. Process candidate vector blocks if found
        if !candidateBlocks.isEmpty {
            // Determine page-level stable language
            let allText = candidateBlocks.map { $0.text }.joined(separator: " ")
            let recognizer = NLLanguageRecognizer()
            recognizer.processString(allText)
            let domLang = recognizer.dominantLanguage?.rawValue ?? "en"
            let langName = Locale.current.localizedString(forIdentifier: domLang) ?? "English"
            self.documentDominantLanguage = langName

            var documentFonts: [String] = []
            for i in 0..<candidateBlocks.count {
                candidateBlocks[i].language = langName
                let fam = candidateBlocks[i].fontFamily
                if !documentFonts.contains(fam) {
                    documentFonts.append(fam)
                }
            }

            // Update availableFontFamilies with discovered document fonts + system fonts
            self.availableFontFamilies = SystemFontResolver.shared.buildCategorizedFontFamilies(documentFonts: documentFonts)

            let existingManual = self.textBlocks.filter { $0.id.hasPrefix("manual_tb_") }
            self.cachedVectorBlocks[currentPageIndex] = (curAnnotCount, candidateBlocks)
            self.textBlocks = candidateBlocks + existingManual.filter { m in !candidateBlocks.contains(where: { $0.id == m.id }) }
            extractTextForCurrentPage()
            return
        }

        // 4. AUTOMATIC OCR FALLBACK:
        // If vector text blocks are empty (or sparse raster/handwritten page),
        // AUTOMATICALLY invoke high-accuracy Vision OCR in the background!
        let existingManual = self.textBlocks.filter { $0.id.hasPrefix("manual_tb_") }
        self.textBlocks = existingManual

        // Automatically trigger OCR for unreadable or scanned pages
        runOcrOnCurrentPage()
    }

    public func runOcrOnCurrentPage() {
        guard currentPageIndex < pageCount else { return }
        isOcrRunning = true
        ocrProgress = "Analyzing text geometry & handwriting via Apple Neural Engine..."

        currentOcrTask?.cancel()
        currentOcrTask = Task.detached(priority: .userInitiated) { [weak self, doc = self.documentHandle, pdfDoc = self.pdfKitDoc, pageIndex = self.currentPageIndex, pageSizes = self.pageSizes] in
            defer {
                Task { @MainActor [weak self] in
                    self?.isOcrRunning = false
                }
            }
            guard let self = self, !Task.isCancelled else { return }
            var cgImage: CGImage? = nil

            if let doc = doc, pageIndex < doc.pageCount, let page = try? doc.getPage(index: pageIndex) {
                cgImage = page.renderCGImage(dpiScale: 2.0)
            } else if let pdfDoc = pdfDoc, let p = pdfDoc.page(at: pageIndex) {
                let rect = p.bounds(for: .cropBox)
                let isRotated = (p.rotation % 180 != 0)
                let baseWidth = isRotated ? rect.height : rect.width
                let baseHeight = isRotated ? rect.width : rect.height
                let effectiveDpi: CGFloat = 2.0
                let targetW = max(1, Int(baseWidth * effectiveDpi))
                let targetH = max(1, Int(baseHeight * effectiveDpi))
                let colorSpace = CGColorSpaceCreateDeviceRGB()
                if let ctx = CGContext(
                    data: nil,
                    width: targetW,
                    height: targetH,
                    bitsPerComponent: 8,
                    bytesPerRow: targetW * 4,
                    space: colorSpace,
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                ) {
                    ctx.setFillColor(NSColor.white.cgColor)
                    ctx.fill(CGRect(x: 0, y: 0, width: targetW, height: targetH))
                    ctx.saveGState()
                    ctx.scaleBy(x: effectiveDpi, y: effectiveDpi)
                    ctx.concatenate(p.transform(for: .cropBox))
                    p.draw(with: .cropBox, to: ctx)
                    ctx.restoreGState()
                    cgImage = ctx.makeImage()
                }
            }

            guard let validImg = cgImage, !Task.isCancelled else {
                await MainActor.run {
                    self.ocrProgress = "Could not render page image for OCR."
                }
                return
            }

            let pageSize = (pageIndex < pageSizes.count) ? pageSizes[pageIndex] : CGSize(width: 612, height: 792)
            let ocrResults = await OfflinePdfOcrEngine.shared.recognizePage(
                image: validImg,
                pageSize: pageSize,
                pageIndex: pageIndex
            )

            guard !Task.isCancelled else { return }

            var blocks: [PDFTextBlock] = []
            var languages: Set<String> = []
            var totalConf: Float = 0
            var discoveredFonts: [String] = []

            for r in ocrResults {
                languages.insert(r.detectedLanguage)
                totalConf += r.confidence

                let resolvedInfo = SystemFontResolver.shared.resolveFont(pdfFontName: r.estimatedFontName)
                if !discoveredFonts.contains(resolvedInfo.fontFamily) {
                    discoveredFonts.append(resolvedInfo.fontFamily)
                }

                blocks.append(PDFTextBlock(
                    id: r.id,
                    rect: r.rect,
                    text: r.text,
                    fontName: resolvedInfo.fontFamily,
                    fontSize: r.estimatedFontSize,
                    lineCount: 1,
                    confidence: r.confidence,
                    language: r.detectedLanguage,
                    isOcrDetected: true,
                    isBold: r.isBold,
                    isItalic: r.isItalic,
                    textColorHex: r.textColorHex,
                    isHandwritten: r.isHandwritten,
                    backgroundColorHex: r.backgroundColorHex
                ))
            }

            let pageBlocks = blocks
            let pageLanguages = languages
            let pageConf = ocrResults.isEmpty ? Float(1.0) : (totalConf / Float(ocrResults.count))
            let pageFonts = discoveredFonts

            await MainActor.run {
                guard !Task.isCancelled else { return }
                self.availableFontFamilies = SystemFontResolver.shared.buildCategorizedFontFamilies(documentFonts: pageFonts)

                if !ocrResults.isEmpty {
                    self.ocrConfidence = pageConf
                    self.detectedLanguage = pageLanguages.joined(separator: ", ")
                    self.documentDominantLanguage = self.detectedLanguage
                    self.ocrProgress = "OCR complete: \(pageBlocks.count) text blocks recognized."
                } else {
                    self.ocrProgress = "No text detected on this page."
                }

                self.cachedOcrBlocks[pageIndex] = pageBlocks
                if self.currentPageIndex == pageIndex {
                    let existingManual = self.textBlocks.filter { $0.id.hasPrefix("manual_tb_") }
                    self.textBlocks = pageBlocks + existingManual.filter { m in !pageBlocks.contains(where: { $0.id == m.id }) }
                    self.extractTextForCurrentPage()
                }
            }
        }
    }

    public func selectTextBlock(id: String) {
        selectedBlockId = id
        guard let b = textBlocks.first(where: { $0.id == id }) else { return }
        editingText = b.text

        // Auto-detect and populate font options & typography using SystemFontResolver
        let resolved = SystemFontResolver.shared.resolveFont(pdfFontName: b.fontName)
        self.selectedFontFamily = resolved.fontFamily
        self.selectedFontSize = max(6.0, b.fontSize)
        self.selectedIsBold = b.isBold
        self.selectedIsItalic = b.isItalic
        self.selectedIsUnderline = b.isUnderline
        self.selectedIsStrikethrough = b.isStrikethrough
        self.selectedLineSpacingMultiplier = b.lineSpacingMultiplier
        self.selectedTextAlignment = .left
        self.selectedTextColor = Color(nsColor: b.textColor)
        self.selectedLanguage = b.language

        if !availableFontFamilies.contains(resolved.fontFamily) {
            availableFontFamilies.insert(resolved.fontFamily, at: 0)
        }
    }

    public func clearSelection() {
        selectedBlockId = nil
        editingText = ""
    }

    public func updateTextBlockBounds(id: String, newBounds: CGRect) {
        guard let idx = textBlocks.firstIndex(where: { $0.id == id }) else { return }
        let oldBounds = textBlocks[idx].bounds
        guard oldBounds != newBounds else { return }

        textBlocks[idx].bounds = newBounds
        textBlocks[idx].rect = newBounds
        isModified = true

        registerChange(
            title: "Moved Text Block",
            detail: "Page \(currentPageIndex + 1)",
            icon: "arrow.up.and.down.and.arrow.left.and.right",
            undo: { [weak self] in
                guard let self = self, let i = self.textBlocks.firstIndex(where: { $0.id == id }) else { return }
                self.textBlocks[i].bounds = oldBounds
                self.textBlocks[i].rect = oldBounds
            },
            redo: { [weak self] in
                guard let self = self, let i = self.textBlocks.firstIndex(where: { $0.id == id }) else { return }
                self.textBlocks[i].bounds = newBounds
                self.textBlocks[i].rect = newBounds
            }
        )
    }

    public func toggleBold() {
        selectedIsBold.toggle()
    }

    public func toggleItalic() {
        selectedIsItalic.toggle()
    }

    public func toggleUnderline() {
        selectedIsUnderline.toggle()
    }

    public func toggleStrikethrough() {
        selectedIsStrikethrough.toggle()
    }

    public func setLineSpacing(multiplier: Double) {
        selectedLineSpacingMultiplier = multiplier
    }

    public func setFontSize(size: Double) {
        selectedFontSize = min(144.0, max(6.0, size))
    }

    public func increaseFontSize() {
        selectedFontSize = min(144.0, selectedFontSize + 1.0)
    }

    public func decreaseFontSize() {
        selectedFontSize = max(6.0, selectedFontSize - 1.0)
    }

    public func splitTextBlockIntoLines(id: String) {
        guard let idx = textBlocks.firstIndex(where: { $0.id == id }) else { return }
        let targetBlock = textBlocks[idx]
        let rawLines = targetBlock.text.components(separatedBy: .newlines).filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        guard rawLines.count > 1 else { return }

        // Attempt PDFKit precise line selection bounds
        var splitBlocks: [PDFTextBlock] = []
        if let pdfDoc = pdfKitDoc, let p = pdfDoc.page(at: currentPageIndex),
           let sel = p.selection(for: targetBlock.bounds) {
            let lineSels = sel.selectionsByLine()
            if lineSels.count > 1 {
                for (subIdx, lineSel) in lineSels.enumerated() {
                    let subText = lineSel.string?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                    if subText.isEmpty { continue }
                    let lineBounds = lineSel.bounds(for: p)
                    let lineId = "tb_line_\(id)_\(subIdx)_\(UUID().uuidString.prefix(6))"
                    splitBlocks.append(PDFTextBlock(
                        id: lineId,
                        rect: lineBounds,
                        text: subText,
                        fontName: targetBlock.fontName,
                        fontSize: targetBlock.fontSize,
                        lineCount: 1,
                        confidence: targetBlock.confidence,
                        language: targetBlock.language,
                        isOcrDetected: targetBlock.isOcrDetected,
                        isBold: targetBlock.isBold,
                        isItalic: targetBlock.isItalic,
                        textColorHex: targetBlock.textColorHex,
                        isHandwritten: targetBlock.isHandwritten,
                        backgroundColorHex: targetBlock.backgroundColorHex
                    ))
                }
            }
        }

        // Fallback: divide original rect proportionally by line count
        if splitBlocks.isEmpty {
            let lineH = targetBlock.bounds.height / CGFloat(rawLines.count)
            for (subIdx, lineText) in rawLines.enumerated() {
                let yOffset = CGFloat(rawLines.count - 1 - subIdx) * lineH
                let lineBounds = CGRect(
                    x: targetBlock.bounds.origin.x,
                    y: targetBlock.bounds.origin.y + yOffset,
                    width: targetBlock.bounds.width,
                    height: lineH
                )
                let lineId = "tb_line_\(id)_\(subIdx)_\(UUID().uuidString.prefix(6))"
                splitBlocks.append(PDFTextBlock(
                    id: lineId,
                    rect: lineBounds,
                    text: lineText,
                    fontName: targetBlock.fontName,
                    fontSize: targetBlock.fontSize,
                    lineCount: 1,
                    confidence: targetBlock.confidence,
                    language: targetBlock.language,
                    isOcrDetected: targetBlock.isOcrDetected,
                    isBold: targetBlock.isBold,
                    isItalic: targetBlock.isItalic,
                    textColorHex: targetBlock.textColorHex,
                    isHandwritten: targetBlock.isHandwritten,
                    backgroundColorHex: targetBlock.backgroundColorHex
                ))
            }
        }

        guard !splitBlocks.isEmpty else { return }
        let originalBlocks = textBlocks

        textBlocks.remove(at: idx)
        textBlocks.insert(contentsOf: splitBlocks, at: idx)
        selectedBlockId = splitBlocks.first?.id
        if let first = splitBlocks.first {
            editingText = first.text
        }
        isModified = true

        registerChange(
            title: "Split Text Block into Lines",
            detail: "Created \(splitBlocks.count) discrete blocks",
            icon: "square.split.1x2",
            undo: { [weak self] in
                guard let self = self else { return }
                self.textBlocks = originalBlocks
                self.selectedBlockId = id
                self.editingText = targetBlock.text
            },
            redo: { [weak self] in
                guard let self = self, let currIdx = self.textBlocks.firstIndex(where: { $0.id == id }) else { return }
                self.textBlocks.remove(at: currIdx)
                self.textBlocks.insert(contentsOf: splitBlocks, at: currIdx)
                self.selectedBlockId = splitBlocks.first?.id
            }
        )
    }

    public func duplicateTextBlock(id: String) {
        guard let block = textBlocks.first(where: { $0.id == id }) else { return }
        let newId = "manual_tb_\(UUID().uuidString)"
        let offsetBounds = CGRect(
            x: block.bounds.origin.x + 12.0,
            y: max(0.0, block.bounds.origin.y - 12.0),
            width: block.bounds.width,
            height: block.bounds.height
        )
        let dup = PDFTextBlock(
            id: newId,
            rect: offsetBounds,
            text: block.text,
            fontName: block.fontName,
            fontSize: block.fontSize,
            lineCount: block.lineCount,
            confidence: 1.0,
            language: block.language,
            isOcrDetected: false,
            isBold: block.isBold,
            isItalic: block.isItalic,
            textColorHex: block.textColorHex,
            isHandwritten: block.isHandwritten,
            backgroundColorHex: block.backgroundColorHex
        )

        textBlocks.append(dup)
        selectTextBlock(id: newId)
        isModified = true

        registerChange(
            title: "Duplicated Text Block",
            detail: "Page \(currentPageIndex + 1)",
            icon: "plus.square.on.square",
            undo: { [weak self] in
                guard let self = self else { return }
                self.textBlocks.removeAll { $0.id == newId }
                self.clearSelection()
            },
            redo: { [weak self] in
                guard let self = self else { return }
                self.textBlocks.append(dup)
                self.selectTextBlock(id: newId)
            }
        )
    }

    public func commitCurrentTextBlockEdit() {
        guard let id = selectedBlockId else { return }
        commitTextBlockEdit(id: id, newText: editingText)
    }

    public func commitTextBlockEdit(id: String, newText: String) {
        guard currentPageIndex < pageCount else { return }
        cachedVectorBlocks.removeValue(forKey: currentPageIndex)
        isCommittingEdit = true
        defer { isCommittingEdit = false }

        // Find block
        guard let block = textBlocks.first(where: { $0.id == id }) else { return }
        let originalText = block.text

        // High-fidelity in-place FreeText replacement via PDFKit
        if let pdfDoc = pdfKitDoc, let p = pdfDoc.page(at: currentPageIndex) {
            // Remove prior replacement for this block if re-editing
            for annot in p.annotations {
                if annot.fieldName == "edit_\(id)" || (annot.contents == originalText && annot.type == "FreeText") {
                    p.removeAnnotation(annot)
                }
            }

            // Build NSFont with exact family, weight, and italic traits
            var fontDescriptor = NSFontDescriptor(fontAttributes: [
                .family: selectedFontFamily
            ])
            var traits: NSFontDescriptor.SymbolicTraits = []
            if selectedIsBold { traits.insert(.bold) }
            if selectedIsItalic { traits.insert(.italic) }
            if !traits.isEmpty {
                fontDescriptor = fontDescriptor.withSymbolicTraits(traits)
            }
            let targetFontSize = CGFloat(max(6.0, selectedFontSize))
            let font = NSFont(descriptor: fontDescriptor, size: targetFontSize)
                ?? NSFont.systemFont(ofSize: targetFontSize, weight: selectedIsBold ? .bold : .regular)

            let safeFont = (font.fontName.hasPrefix(".") || font.fontName.hasPrefix("/")) ? NSFont.pdfSafeFont(name: font.familyName, size: font.pointSize) : font
            let nsColor = NSColor(selectedTextColor)

            // STRICT INVARIANT: Preserve existing width and X position!
            // When editing text in a PDF, the layout structure and margins MUST be strictly preserved.
            // Never expand width automatically; text wraps naturally within the block width.
            let para = NSMutableParagraphStyle()
            para.alignment = selectedTextAlignment
            para.lineBreakMode = .byWordWrapping
            if selectedLineSpacingMultiplier > 0.5 {
                para.lineHeightMultiple = CGFloat(selectedLineSpacingMultiplier)
            }
            let measureAttrs: [NSAttributedString.Key: Any] = [
                .font: safeFont,
                .paragraphStyle: para
            ]
            let attrStr = NSAttributedString(string: newText, attributes: measureAttrs)
            let textBoundingBox = attrStr.boundingRect(
                with: CGSize(width: block.rect.size.width, height: .greatestFiniteMagnitude),
                options: [.usesLineFragmentOrigin, .usesFontLeading]
            )

            // Vertical height: preserve original height unless newText has more lines / larger font that needs more vertical space
            let measuredH = ceil(textBoundingBox.height)
            let finalH = max(block.rect.size.height, measuredH)
            let finalY = (finalH > block.rect.size.height)
                ? (block.rect.origin.y + block.rect.size.height - finalH)
                : block.rect.origin.y

            let editRect = CGRect(
                x: block.rect.origin.x,
                y: finalY,
                width: block.rect.size.width,
                height: finalH
            )

            // Sample background color around the text block in the rendered page bitmap
            var sampledBgColor: NSColor = .white
            if let renderedNsImg = renderedPages[currentPageIndex],
               let cgImg = renderedNsImg.cgImage(forProposedRect: nil, context: nil, hints: nil) {
                let pageSize = p.bounds(for: .cropBox).size
                let colors = PagePixelColorSampler.shared.sampleColors(for: block.rect, in: cgImg, pageSize: pageSize)
                sampledBgColor = colors.backgroundColor
            }

            // High-fidelity custom inline annotation
            let annot = EmDocInlineTextAnnotation(
                bounds: editRect,
                fieldName: "edit_\(id)",
                text: newText,
                font: safeFont,
                textColor: nsColor,
                backgroundColor: sampledBgColor,
                alignment: selectedTextAlignment,
                isUnderline: selectedIsUnderline,
                isStrikethrough: selectedIsStrikethrough,
                lineSpacingMultiplier: selectedLineSpacingMultiplier
            )

            p.addAnnotation(annot)

            // Update in-memory text block
            let rgb = nsColor.usingColorSpace(.sRGB) ?? nsColor
            let r = Int(round(rgb.redComponent * 255))
            let g = Int(round(rgb.greenComponent * 255))
            let b = Int(round(rgb.blueComponent * 255))
            let newColorHex = String(format: "#%02X%02X%02X", r, g, b)

            let resolvedFontName = font.fontName.hasPrefix(".") ? (font.familyName ?? "Helvetica") : font.fontName
            if let idx = textBlocks.firstIndex(where: { $0.id == id }) {
                textBlocks[idx].bounds = editRect
                textBlocks[idx].rect = editRect
                textBlocks[idx].text = newText
                textBlocks[idx].fontName = resolvedFontName
                textBlocks[idx].fontSize = Double(targetFontSize)
                textBlocks[idx].isBold = selectedIsBold
                textBlocks[idx].isItalic = selectedIsItalic
                textBlocks[idx].isUnderline = selectedIsUnderline
                textBlocks[idx].isStrikethrough = selectedIsStrikethrough
                textBlocks[idx].lineSpacingMultiplier = selectedLineSpacingMultiplier
                textBlocks[idx].language = selectedLanguage
                textBlocks[idx].textColorHex = newColorHex
            }
            if var ocrList = cachedOcrBlocks[currentPageIndex], let idx = ocrList.firstIndex(where: { $0.id == id }) {
                ocrList[idx].bounds = editRect
                ocrList[idx].rect = editRect
                ocrList[idx].text = newText
                ocrList[idx].fontName = resolvedFontName
                ocrList[idx].fontSize = Double(targetFontSize)
                ocrList[idx].isBold = selectedIsBold
                ocrList[idx].isItalic = selectedIsItalic
                ocrList[idx].isUnderline = selectedIsUnderline
                ocrList[idx].isStrikethrough = selectedIsStrikethrough
                ocrList[idx].lineSpacingMultiplier = selectedLineSpacingMultiplier
                ocrList[idx].language = selectedLanguage
                ocrList[idx].textColorHex = newColorHex
                cachedOcrBlocks[currentPageIndex] = ocrList
            }

            // Mark modified and refresh canvas
            isModified = true
            renderedPages.removeValue(forKey: currentPageIndex)
            requestPageRender(index: currentPageIndex)
            extractTextForCurrentPage()
            selectedBlockId = nil
            editingText = ""
            editSuccessMessage = "Text updated with \(font.fontName) (\(Int(targetFontSize))pt)"
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
                self?.editSuccessMessage = nil
            }

            let previousText = originalText
            let targetPage = currentPageIndex
            registerChange(
                title: "Edited Text",
                detail: "\"\(newText)\"",
                icon: "character.cursor.ibeam",
                undo: { [weak self] in
                    guard let self = self else { return }
                    self.currentPageIndex = targetPage
                    self.commitTextBlockEdit(id: id, newText: previousText)
                },
                redo: { [weak self] in
                    guard let self = self else { return }
                    self.currentPageIndex = targetPage
                    self.commitTextBlockEdit(id: id, newText: newText)
                }
            )
        }
    }

    public func addNewTextBox(at point: CGPoint? = nil) {
        guard currentPageIndex < pageCount else { return }
        if currentMode != .editText {
            currentMode = .editText
        }
        let pageSize = (currentPageIndex < pageSizes.count) ? pageSizes[currentPageIndex] : CGSize(width: 612, height: 792)
        let originX = point?.x ?? 50.0
        let originY = point?.y ?? (pageSize.height - 150)
        let rect = CGRect(x: min(pageSize.width - 230, max(20, originX)), y: min(pageSize.height - 40, max(20, originY)), width: 220, height: 28)
        let newId = "manual_tb_\(UUID().uuidString.prefix(6))"
        let newBlock = PDFTextBlock(
            id: newId,
            rect: rect,
            text: "Type new text here...",
            fontName: "Helvetica",
            fontSize: 14.0,
            lineCount: 1,
            confidence: 1.0,
            language: "English",
            isOcrDetected: false
        )
        textBlocks.append(newBlock)
        selectedBlockId = newId
        editingText = "Type new text here..."

        let targetPage = currentPageIndex
        registerChange(
            title: "Added Text Box",
            detail: "Page \(targetPage + 1)",
            icon: "plus.square",
            undo: { [weak self] in
                guard let self = self else { return }
                self.textBlocks.removeAll { $0.id == newId }
                if self.selectedBlockId == newId {
                    self.selectedBlockId = nil
                    self.editingText = ""
                }
            },
            redo: { [weak self] in
                guard let self = self else { return }
                self.textBlocks.append(newBlock)
                self.selectedBlockId = newId
                self.editingText = "Type new text here..."
            }
        )
    }
}

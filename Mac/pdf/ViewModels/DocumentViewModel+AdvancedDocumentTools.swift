import SwiftUI
import AppKit
import PDFKit
import Combine
import UniformTypeIdentifiers

// MARK: - Advanced Enterprise Document Tool Models & Configurations

public enum SplitDocumentMode: Equatable {
    case everyNPages(Int)
    case intoNFiles(Int)
    case customRanges(String)
    case byBookmarks
}

public enum BatesPosition: String, CaseIterable, Identifiable {
    case topLeft = "Top Left"
    case topCenter = "Top Center"
    case topRight = "Top Right"
    case bottomLeft = "Bottom Left"
    case bottomCenter = "Bottom Center"
    case bottomRight = "Bottom Right"

    public var id: String { rawValue }
}

public struct BatesNumberingConfiguration {
    public var prefix: String = "BATES-"
    public var suffix: String = ""
    public var startNumber: Int = 1
    public var digits: Int = 6
    public var position: BatesPosition = .bottomRight
    public var fontName: String = "Courier-Bold"
    public var fontSize: CGFloat = 10
    public var fontColor: Color = .primary
    public var margin: CGFloat = 24
    public var pageRange: HeaderFooterPageRange = .all

    public init(
        prefix: String = "BATES-",
        suffix: String = "",
        startNumber: Int = 1,
        digits: Int = 6,
        position: BatesPosition = .bottomRight,
        fontName: String = "Courier-Bold",
        fontSize: CGFloat = 10,
        fontColor: Color = .primary,
        margin: CGFloat = 24,
        pageRange: HeaderFooterPageRange = .all
    ) {
        self.prefix = prefix
        self.suffix = suffix
        self.startNumber = startNumber
        self.digits = digits
        self.position = position
        self.fontName = fontName
        self.fontSize = fontSize
        self.fontColor = fontColor
        self.margin = margin
        self.pageRange = pageRange
    }

    public func formattedLabel(forOffset offset: Int) -> String {
        let num = max(0, startNumber + offset)
        let fmt = String(format: "%0\(max(1, min(12, digits)))d", num)
        return "\(prefix)\(fmt)\(suffix)"
    }
}

public struct CropMarginsConfiguration {
    public var top: CGFloat = 0
    public var bottom: CGFloat = 0
    public var left: CGFloat = 0
    public var right: CGFloat = 0
    public var applyToAllPages: Bool = false
    public var applyToSelectedPages: Bool = true

    public init(
        top: CGFloat = 0,
        bottom: CGFloat = 0,
        left: CGFloat = 0,
        right: CGFloat = 0,
        applyToAllPages: Bool = false,
        applyToSelectedPages: Bool = true
    ) {
        self.top = top
        self.bottom = bottom
        self.left = left
        self.right = right
        self.applyToAllPages = applyToAllPages
        self.applyToSelectedPages = applyToSelectedPages
    }
}

public struct DocumentWordCountStats {
    public let totalPages: Int
    public let currentPageWords: Int
    public let currentPageCharactersWithSpaces: Int
    public let currentPageCharactersWithoutSpaces: Int
    public let currentPageLines: Int
    public let documentWords: Int
    public let documentCharactersWithSpaces: Int
    public let documentCharactersWithoutSpaces: Int
    public let documentLines: Int
    public let documentParagraphs: Int
    public let totalAnnotations: Int
    public let totalFormFields: Int
    public let totalBookmarks: Int
    public let estimatedReadingMinutes: Int
}

public struct PageDiffSummary: Identifiable {
    public let id: Int
    public let pageNumber: Int
    public let status: String // "Identical", "Modified", "Added", "Removed"
    public let leftWordCount: Int
    public let rightWordCount: Int
    public let snippetDiff: String
}

public struct PdfComparisonReport {
    public let leftTitle: String
    public let rightTitle: String
    public let leftPageCount: Int
    public let rightPageCount: Int
    public let identicalPages: Int
    public let modifiedPages: Int
    public let addedOrRemovedPages: Int
    public let similarityPercentage: Double
    public let pageDiffs: [PageDiffSummary]
}

public final class PageBackgroundAnnotation: PDFAnnotation {
    public var fillColor: NSColor
    public var fillOpacity: CGFloat

    public init(bounds: CGRect, color: NSColor, opacity: CGFloat) {
        self.fillColor = color
        self.fillOpacity = opacity
        super.init(bounds: bounds, forType: .stamp, withProperties: nil)
        self.shouldPrint = true
        self.shouldDisplay = true
    }

    public required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public override func draw(with box: PDFDisplayBox, in context: CGContext) {
        context.saveGState()
        context.setBlendMode(.multiply)
        context.setFillColor(fillColor.withAlphaComponent(fillOpacity).cgColor)
        context.fill(bounds)
        context.restoreGState()
    }
}

// MARK: - DocumentViewModel + Advanced Enterprise Document Tools
extension DocumentViewModel {

    // MARK: - 1. Split Document Engine
    @discardableResult
    public func splitDocument(mode: SplitDocumentMode, outputDirectory: URL) -> [URL] {
        guard let pdfDoc = pdfKitDoc, pdfDoc.pageCount > 0 else { return [] }
        let total = pdfDoc.pageCount
        let baseName = currentUrl?.deletingPathExtension().lastPathComponent ?? "Document"

        var pageGroups: [[Int]] = []
        switch mode {
        case .everyNPages(let rawStep):
            let step = max(1, rawStep)
            var idx = 0
            while idx < total {
                let end = min(total, idx + step)
                pageGroups.append(Array(idx..<end))
                idx = end
            }
        case .intoNFiles(let rawCount):
            let fileCount = max(1, min(total, rawCount))
            let baseChunk = total / fileCount
            let remainder = total % fileCount
            var current = 0
            for f in 0..<fileCount {
                let count = baseChunk + (f < remainder ? 1 : 0)
                if count > 0 {
                    pageGroups.append(Array(current..<(current + count)))
                    current += count
                }
            }
        case .customRanges(let expr):
            let segments = expr.components(separatedBy: ",")
            for seg in segments {
                let indices = parsePageRangeString(seg, maxPages: total)
                if !indices.isEmpty {
                    pageGroups.append(indices)
                }
            }
            if pageGroups.isEmpty {
                pageGroups = [Array(0..<total)]
            }
        case .byBookmarks:
            let sortedStops = Set([0] + bookmarks.map { max(0, min(total - 1, $0.pageIndex)) }).sorted()
            for i in 0..<sortedStops.count {
                let start = sortedStops[i]
                let end = (i + 1 < sortedStops.count) ? sortedStops[i + 1] : total
                if start < end {
                    pageGroups.append(Array(start..<end))
                }
            }
        }

        try? FileManager.default.createDirectory(at: outputDirectory, withIntermediateDirectories: true)
        var writtenUrls: [URL] = []

        for (partIndex, indices) in pageGroups.enumerated() {
            let partDoc = PDFDocument()
            for pIdx in indices {
                if let page = pdfDoc.page(at: pIdx),
                   let data = page.dataRepresentation,
                   let copiedDoc = PDFDocument(data: data),
                   let copiedPage = copiedDoc.page(at: 0) {
                    partDoc.insert(copiedPage, at: partDoc.pageCount)
                }
            }
            if partDoc.pageCount > 0 {
                let firstPage = (indices.first ?? 0) + 1
                let lastPage = (indices.last ?? 0) + 1
                let fileName = "\(baseName)_Part\(partIndex + 1)_p\(firstPage)-\(lastPage).pdf"
                let fileUrl = outputDirectory.appendingPathComponent(fileName)
                if partDoc.write(to: fileUrl) {
                    writtenUrls.append(fileUrl)
                }
            }
        }

        saveStatusMessage = "Split document into \(writtenUrls.count) PDF file(s) in \(outputDirectory.lastPathComponent)."
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
            self?.saveStatusMessage = nil
        }
        return writtenUrls
    }

    // MARK: - 2. Insert Pages from Another PDF
    public func insertPages(from sourceUrl: URL, at targetIndex: Int? = nil) {
        guard let pdfDoc = pdfKitDoc,
              let sourceDoc = PDFDocument(url: sourceUrl),
              sourceDoc.pageCount > 0 else {
            errorMessage = "Could not open source PDF to insert pages."
            return
        }

        let insertionBase = max(0, min(targetIndex ?? (currentPageIndex + 1), pdfDoc.pageCount))
        let countToInsert = sourceDoc.pageCount
        var insertedPages: [PDFPage] = []

        for i in 0..<countToInsert {
            if let srcPage = sourceDoc.page(at: i),
               let pageData = srcPage.dataRepresentation,
               let tempDoc = PDFDocument(data: pageData),
               let copyPage = tempDoc.page(at: 0) {
                let destIdx = insertionBase + insertedPages.count
                pdfDoc.insert(copyPage, at: destIdx)
                remapOverlaysAfterInsertingPage(at: destIdx)
                insertedPages.append(copyPage)
            }
        }

        guard !insertedPages.isEmpty else { return }
        refreshDocumentStructure()
        jumpToPage(index: insertionBase)

        let insertedCount = insertedPages.count
        let fileName = sourceUrl.lastPathComponent
        saveStatusMessage = "Inserted \(insertedCount) page(s) from \(fileName)."

        registerChange(
            title: "Inserted \(insertedCount) Page(s)",
            detail: "From \(fileName) at page \(insertionBase + 1)",
            icon: "doc.badge.plus",
            undo: { [weak self] in
                guard let self = self, let doc = self.pdfKitDoc else { return }
                for offset in (0..<insertedCount).reversed() {
                    let removeIdx = insertionBase + offset
                    if removeIdx < doc.pageCount {
                        doc.removePage(at: removeIdx)
                        self.remapOverlaysAfterDeletingPage(at: removeIdx)
                    }
                }
                self.refreshDocumentStructure()
            },
            redo: { [weak self] in
                guard let self = self, let doc = self.pdfKitDoc else { return }
                for (offset, page) in insertedPages.enumerated() {
                    let destIdx = min(doc.pageCount, insertionBase + offset)
                    doc.insert(page, at: destIdx)
                    self.remapOverlaysAfterInsertingPage(at: destIdx)
                }
                self.refreshDocumentStructure()
            }
        )
    }

    public func presentInsertPagesPanel() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.pdf]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.title = "Insert Pages from PDF"
        panel.prompt = "Insert Pages"

        if panel.runModal() == .OK, let url = panel.url {
            let target = (selectedPageIndices.max() ?? currentPageIndex) + 1
            insertPages(from: url, at: target)
        }
    }

    // MARK: - 3. Replace Pages from Another PDF
    public func replacePages(indices: [Int], withPagesFrom sourceUrl: URL) {
        guard let pdfDoc = pdfKitDoc,
              let sourceDoc = PDFDocument(url: sourceUrl),
              sourceDoc.pageCount > 0 else {
            errorMessage = "Could not load replacement PDF."
            return
        }

        let sortedTargets = indices.filter { $0 >= 0 && $0 < pdfDoc.pageCount }.sorted()
        guard !sortedTargets.isEmpty else { return }

        var originalPages: [(Int, PDFPage)] = []
        var newPages: [(Int, PDFPage)] = []

        for (offset, targetIdx) in sortedTargets.enumerated() {
            let srcIdx = min(offset, sourceDoc.pageCount - 1)
            guard let oldPage = pdfDoc.page(at: targetIdx),
                  let srcPage = sourceDoc.page(at: srcIdx),
                  let srcData = srcPage.dataRepresentation,
                  let copiedDoc = PDFDocument(data: srcData),
                  let replacementPage = copiedDoc.page(at: 0) else { continue }

            originalPages.append((targetIdx, oldPage))
            newPages.append((targetIdx, replacementPage))
            pdfDoc.removePage(at: targetIdx)
            pdfDoc.insert(replacementPage, at: targetIdx)
        }

        guard !newPages.isEmpty else { return }
        refreshDocumentStructure()
        saveStatusMessage = "Replaced \(newPages.count) page(s) from \(sourceUrl.lastPathComponent)."

        registerChange(
            title: "Replaced \(newPages.count) Page(s)",
            detail: "From \(sourceUrl.lastPathComponent)",
            icon: "arrow.triangle.swap",
            undo: { [weak self] in
                guard let self = self, let doc = self.pdfKitDoc else { return }
                for (idx, oldPage) in originalPages {
                    if idx < doc.pageCount {
                        doc.removePage(at: idx)
                        doc.insert(oldPage, at: idx)
                    }
                }
                self.refreshDocumentStructure()
            },
            redo: { [weak self] in
                guard let self = self, let doc = self.pdfKitDoc else { return }
                for (idx, repPage) in newPages {
                    if idx < doc.pageCount {
                        doc.removePage(at: idx)
                        doc.insert(repPage, at: idx)
                    }
                }
                self.refreshDocumentStructure()
            }
        )
    }

    public func presentReplacePagesPanel() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.pdf]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.title = "Replace Selected Pages with PDF"
        panel.prompt = "Replace Pages"

        if panel.runModal() == .OK, let url = panel.url {
            let targets = selectedPageIndices.isEmpty ? [currentPageIndex] : selectedPageIndices.sorted()
            replacePages(indices: targets, withPagesFrom: url)
        }
    }

    // MARK: - 4. Reverse Page Order
    public func reversePages(indices: Set<Int>? = nil) {
        guard let pdfDoc = pdfKitDoc, pdfDoc.pageCount > 1 else { return }
        let targetIndices: [Int]
        if let custom = indices, custom.count > 1 {
            targetIndices = custom.filter { $0 >= 0 && $0 < pdfDoc.pageCount }.sorted()
        } else {
            targetIndices = Array(0..<pdfDoc.pageCount)
        }
        guard targetIndices.count > 1 else { return }

        let extractedPages: [PDFPage] = targetIndices.compactMap { pdfDoc.page(at: $0) }
        guard extractedPages.count == targetIndices.count else { return }

        let reversedPages = Array(extractedPages.reversed())
        for (slotOffset, pageIdx) in targetIndices.enumerated() {
            pdfDoc.removePage(at: pageIdx)
            pdfDoc.insert(reversedPages[slotOffset], at: pageIdx)
        }

        refreshDocumentStructure()
        saveStatusMessage = "Reversed order of \(targetIndices.count) page(s)."

        registerChange(
            title: "Reversed \(targetIndices.count) Pages",
            detail: targetIndices.count == pdfDoc.pageCount ? "Entire document" : "Selected pages",
            icon: "arrow.up.arrow.down.circle",
            undo: { [weak self] in
                guard let self = self, let doc = self.pdfKitDoc else { return }
                for (slotOffset, pageIdx) in targetIndices.enumerated() {
                    if pageIdx < doc.pageCount {
                        doc.removePage(at: pageIdx)
                        doc.insert(extractedPages[slotOffset], at: pageIdx)
                    }
                }
                self.refreshDocumentStructure()
            },
            redo: { [weak self] in
                guard let self = self, let doc = self.pdfKitDoc else { return }
                for (slotOffset, pageIdx) in targetIndices.enumerated() {
                    if pageIdx < doc.pageCount {
                        doc.removePage(at: pageIdx)
                        doc.insert(reversedPages[slotOffset], at: pageIdx)
                    }
                }
                self.refreshDocumentStructure()
            }
        )
    }

    // MARK: - 5. Crop Pages / Set Page Boxes
    public func cropPages(config: CropMarginsConfiguration) {
        guard let pdfDoc = pdfKitDoc, pdfDoc.pageCount > 0 else { return }
        let targetIndices: [Int]
        if config.applyToAllPages {
            targetIndices = Array(0..<pdfDoc.pageCount)
        } else if config.applyToSelectedPages && !selectedPageIndices.isEmpty {
            targetIndices = selectedPageIndices.sorted()
        } else {
            targetIndices = [currentPageIndex]
        }

        var previousBoxes: [(PDFPage, CGRect)] = []
        var newBoxes: [(PDFPage, CGRect)] = []

        for idx in targetIndices {
            guard let page = pdfDoc.page(at: idx) else { continue }
            let oldCrop = page.bounds(for: .cropBox)
            let baseBox = oldCrop.isEmpty ? page.bounds(for: .mediaBox) : oldCrop
            let newX = baseBox.origin.x + max(0, config.left)
            let newY = baseBox.origin.y + max(0, config.bottom)
            let newW = max(72, baseBox.width - max(0, config.left) - max(0, config.right))
            let newH = max(72, baseBox.height - max(0, config.top) - max(0, config.bottom))
            let croppedRect = CGRect(x: newX, y: newY, width: newW, height: newH)

            previousBoxes.append((page, baseBox))
            newBoxes.append((page, croppedRect))
            page.setBounds(croppedRect, for: .cropBox)
        }

        guard !newBoxes.isEmpty else { return }
        refreshDocumentStructure()
        saveStatusMessage = "Cropped \(newBoxes.count) page(s)."

        registerChange(
            title: "Cropped Page Margins",
            detail: "\(newBoxes.count) page(s)",
            icon: "crop",
            undo: { [weak self] in
                for (page, rect) in previousBoxes {
                    page.setBounds(rect, for: .cropBox)
                }
                self?.refreshDocumentStructure()
            },
            redo: { [weak self] in
                for (page, rect) in newBoxes {
                    page.setBounds(rect, for: .cropBox)
                }
                self?.refreshDocumentStructure()
            }
        )
    }

    // MARK: - 6. Bates Numbering
    public func applyBatesNumbering(config: BatesNumberingConfiguration) {
        guard let pdfDoc = pdfKitDoc, pdfDoc.pageCount > 0 else { return }
        let totalPages = pdfDoc.pageCount
        let targetIndices: [Int]
        switch config.pageRange {
        case .all:
            targetIndices = Array(0..<totalPages)
        case .oddOnly:
            targetIndices = Array(0..<totalPages).filter { ($0 + 1) % 2 != 0 }
        case .evenOnly:
            targetIndices = Array(0..<totalPages).filter { ($0 + 1) % 2 == 0 }
        case .custom(let rangeStr):
            targetIndices = parsePageRangeString(rangeStr, maxPages: totalPages)
        }

        let font = NSFont.pdfSafeFont(name: config.fontName, size: config.fontSize, bold: true)
        let nsColor = NSColor(config.fontColor)
        var addedAnnotations: [(PDFPage, PDFAnnotation)] = []

        for (seqOffset, pageIdx) in targetIndices.enumerated() {
            guard let page = pdfDoc.page(at: pageIdx) else { continue }
            let bounds = page.bounds(for: .cropBox)
            let label = config.formattedLabel(forOffset: seqOffset)
            let boxWidth: CGFloat = min(bounds.width - config.margin * 2, 220)
            let boxHeight: CGFloat = config.fontSize + 8

            let x: CGFloat
            let y: CGFloat
            let alignment: NSTextAlignment

            switch config.position {
            case .topLeft:
                x = config.margin
                y = bounds.height - config.margin - boxHeight
                alignment = .left
            case .topCenter:
                x = (bounds.width - boxWidth) / 2.0
                y = bounds.height - config.margin - boxHeight
                alignment = .center
            case .topRight:
                x = bounds.width - config.margin - boxWidth
                y = bounds.height - config.margin - boxHeight
                alignment = .right
            case .bottomLeft:
                x = config.margin
                y = config.margin
                alignment = .left
            case .bottomCenter:
                x = (bounds.width - boxWidth) / 2.0
                y = config.margin
                alignment = .center
            case .bottomRight:
                x = bounds.width - config.margin - boxWidth
                y = config.margin
                alignment = .right
            }

            let annot = PDFAnnotation(bounds: CGRect(x: x, y: y, width: boxWidth, height: boxHeight), forType: .freeText, withProperties: nil)
            annot.contents = label
            annot.font = font
            annot.fontColor = nsColor
            annot.color = .clear
            annot.alignment = alignment
            annot.fieldName = "bates_\(UUID().uuidString)"
            annot.shouldPrint = true
            annot.shouldDisplay = true
            page.addAnnotation(annot)
            addedAnnotations.append((page, annot))
        }

        guard !addedAnnotations.isEmpty else { return }
        renderedPages.removeAll()
        thumbnails.removeAll()
        isModified = true
        requestPageRender(index: currentPageIndex)
        saveStatusMessage = "Applied Bates numbering (\(config.formattedLabel(forOffset: 0))…) to \(addedAnnotations.count) page(s)."

        registerChange(
            title: "Bates Numbering",
            detail: "\(addedAnnotations.count) page(s)",
            icon: "number.square.fill",
            undo: { [weak self] in
                for (p, a) in addedAnnotations {
                    p.removeAnnotation(a)
                }
                self?.renderedPages.removeAll()
                self?.thumbnails.removeAll()
                self?.isModified = true
                self?.objectWillChange.send()
            },
            redo: { [weak self] in
                for (p, a) in addedAnnotations {
                    p.addAnnotation(a)
                }
                self?.renderedPages.removeAll()
                self?.thumbnails.removeAll()
                self?.isModified = true
                self?.objectWillChange.send()
            }
        )
    }

    public func removeBatesNumbering() {
        guard let pdfDoc = pdfKitDoc else { return }
        var removed: [(PDFPage, PDFAnnotation)] = []
        for i in 0..<pdfDoc.pageCount {
            guard let page = pdfDoc.page(at: i) else { continue }
            for annot in page.annotations {
                if let name = annot.fieldName, name.hasPrefix("bates_") {
                    page.removeAnnotation(annot)
                    removed.append((page, annot))
                }
            }
        }
        guard !removed.isEmpty else {
            saveStatusMessage = "No Bates numbering found to remove."
            return
        }
        renderedPages.removeAll()
        thumbnails.removeAll()
        isModified = true
        requestPageRender(index: currentPageIndex)
        saveStatusMessage = "Removed Bates numbering from \(removed.count) annotation(s)."

        registerChange(
            title: "Removed Bates Numbering",
            detail: "\(removed.count) item(s)",
            icon: "trash",
            undo: { [weak self] in
                for (p, a) in removed { p.addAnnotation(a) }
                self?.renderedPages.removeAll()
                self?.thumbnails.removeAll()
                self?.isModified = true
            },
            redo: { [weak self] in
                for (p, a) in removed { p.removeAnnotation(a) }
                self?.renderedPages.removeAll()
                self?.thumbnails.removeAll()
                self?.isModified = true
            }
        )
    }

    // MARK: - 7. Remove Watermarks & Headers/Footers
    public func removeAllWatermarks() {
        guard let pdfDoc = pdfKitDoc else { return }
        let oldActiveWatermarks = activeWatermarks
        activeWatermarks.removeAll()

        var removedAnnotations: [(PDFPage, PDFAnnotation)] = []
        for i in 0..<pdfDoc.pageCount {
            guard let page = pdfDoc.page(at: i) else { continue }
            for annot in page.annotations {
                if annot is WatermarkAnnotation || (annot.fieldName?.hasPrefix("watermark_") == true) {
                    page.removeAnnotation(annot)
                    removedAnnotations.append((page, annot))
                }
            }
        }

        guard !oldActiveWatermarks.isEmpty || !removedAnnotations.isEmpty else {
            saveStatusMessage = "No watermarks found in document."
            return
        }

        renderedPages.removeAll()
        thumbnails.removeAll()
        isModified = true
        requestPageRender(index: currentPageIndex)
        saveStatusMessage = "Removed all watermarks from document."

        registerChange(
            title: "Removed Watermarks",
            detail: "\(oldActiveWatermarks.count + removedAnnotations.count) watermark(s)",
            icon: "drop.triangle",
            undo: { [weak self] in
                self?.activeWatermarks = oldActiveWatermarks
                for (p, a) in removedAnnotations { p.addAnnotation(a) }
                self?.renderedPages.removeAll()
                self?.thumbnails.removeAll()
                self?.isModified = true
            },
            redo: { [weak self] in
                self?.activeWatermarks.removeAll()
                for (p, a) in removedAnnotations { p.removeAnnotation(a) }
                self?.renderedPages.removeAll()
                self?.thumbnails.removeAll()
                self?.isModified = true
            }
        )
    }

    public func removeAllHeadersAndFooters() {
        guard let pdfDoc = pdfKitDoc else { return }
        var removedAnnotations: [(PDFPage, PDFAnnotation)] = []

        for i in 0..<pdfDoc.pageCount {
            guard let page = pdfDoc.page(at: i) else { continue }
            let bounds = page.bounds(for: .cropBox)
            for annot in page.annotations {
                let isTagged = annot.fieldName?.hasPrefix("header_footer_") == true
                let isTopOrBottomFreeText = (annot.type == "FreeText" && (annot.bounds.minY <= 48 || annot.bounds.maxY >= bounds.height - 48))
                if isTagged || isTopOrBottomFreeText {
                    page.removeAnnotation(annot)
                    removedAnnotations.append((page, annot))
                }
            }
        }

        guard !removedAnnotations.isEmpty else {
            saveStatusMessage = "No headers or footers found to remove."
            return
        }

        renderedPages.removeAll()
        thumbnails.removeAll()
        isModified = true
        requestPageRender(index: currentPageIndex)
        saveStatusMessage = "Removed \(removedAnnotations.count) header/footer item(s)."

        registerChange(
            title: "Removed Headers & Footers",
            detail: "\(removedAnnotations.count) annotation(s)",
            icon: "trash",
            undo: { [weak self] in
                for (p, a) in removedAnnotations { p.addAnnotation(a) }
                self?.renderedPages.removeAll()
                self?.thumbnails.removeAll()
                self?.isModified = true
            },
            redo: { [weak self] in
                for (p, a) in removedAnnotations { p.removeAnnotation(a) }
                self?.renderedPages.removeAll()
                self?.thumbnails.removeAll()
                self?.isModified = true
            }
        )
    }

    // MARK: - 8. Page Backgrounds
    public func applyPageBackground(color: Color, opacity: Double = 0.18, applyToAllPages: Bool = true) {
        guard let pdfDoc = pdfKitDoc, pdfDoc.pageCount > 0 else { return }
        let targets = applyToAllPages ? Array(0..<pdfDoc.pageCount) : [currentPageIndex]
        let nsColor = NSColor(color)
        var added: [(PDFPage, PDFAnnotation)] = []

        for idx in targets {
            guard let page = pdfDoc.page(at: idx) else { continue }
            let bounds = page.bounds(for: .cropBox)
            let bgAnnot = PageBackgroundAnnotation(bounds: bounds, color: nsColor, opacity: CGFloat(opacity))
            bgAnnot.fieldName = "page_bg_\(UUID().uuidString)"
            page.addAnnotation(bgAnnot)
            added.append((page, bgAnnot))
        }

        renderedPages.removeAll()
        thumbnails.removeAll()
        isModified = true
        requestPageRender(index: currentPageIndex)
        saveStatusMessage = "Applied background tint to \(added.count) page(s)."

        registerChange(
            title: "Applied Page Background",
            detail: "\(added.count) page(s)",
            icon: "rectangle.fill",
            undo: { [weak self] in
                for (p, a) in added { p.removeAnnotation(a) }
                self?.renderedPages.removeAll()
                self?.thumbnails.removeAll()
                self?.isModified = true
            },
            redo: { [weak self] in
                for (p, a) in added { p.addAnnotation(a) }
                self?.renderedPages.removeAll()
                self?.thumbnails.removeAll()
                self?.isModified = true
            }
        )
    }

    public func removePageBackgrounds() {
        guard let pdfDoc = pdfKitDoc else { return }
        var removed: [(PDFPage, PDFAnnotation)] = []
        for i in 0..<pdfDoc.pageCount {
            guard let page = pdfDoc.page(at: i) else { continue }
            for annot in page.annotations {
                if annot is PageBackgroundAnnotation || (annot.fieldName?.hasPrefix("page_bg_") == true) {
                    page.removeAnnotation(annot)
                    removed.append((page, annot))
                }
            }
        }
        guard !removed.isEmpty else {
            saveStatusMessage = "No page backgrounds found."
            return
        }
        renderedPages.removeAll()
        thumbnails.removeAll()
        isModified = true
        requestPageRender(index: currentPageIndex)
        saveStatusMessage = "Removed page backgrounds."

        registerChange(
            title: "Removed Page Backgrounds",
            detail: "\(removed.count) page(s)",
            icon: "trash",
            undo: { [weak self] in
                for (p, a) in removed { p.addAnnotation(a) }
                self?.renderedPages.removeAll()
                self?.thumbnails.removeAll()
            },
            redo: { [weak self] in
                for (p, a) in removed { p.removeAnnotation(a) }
                self?.renderedPages.removeAll()
                self?.thumbnails.removeAll()
            }
        )
    }

    // MARK: - 9. Create PDF from Images / Clipboard & Export All Images
    @discardableResult
    public func createPdfFromImages(urls: [URL]) -> Bool {
        let newDoc = PDFDocument()
        for url in urls {
            if let img = NSImage(contentsOf: url), let page = PDFPage(image: img) {
                newDoc.insert(page, at: newDoc.pageCount)
            }
        }
        guard newDoc.pageCount > 0 else { return false }
        let tempUrl = FileManager.default.temporaryDirectory
            .appendingPathComponent("Images_Document_\(UUID().uuidString.prefix(6)).pdf")
        if newDoc.write(to: tempUrl) {
            loadDocument(url: tempUrl)
            isModified = true
            saveStatusMessage = "Created \(newDoc.pageCount)-page PDF from \(urls.count) image(s)."
            return true
        }
        return false
    }

    public func presentCreatePdfFromImagesPanel() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image, .png, .jpeg, .tiff]
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.title = "Create PDF from Images"
        panel.prompt = "Create PDF"

        if panel.runModal() == .OK, !panel.urls.isEmpty {
            _ = createPdfFromImages(urls: panel.urls)
        }
    }

    @discardableResult
    public func createPdfFromClipboard() -> Bool {
        let pb = NSPasteboard.general
        if let images = pb.readObjects(forClasses: [NSImage.self], options: nil) as? [NSImage],
           let firstImage = images.first,
           let page = PDFPage(image: firstImage) {
            let newDoc = PDFDocument()
            newDoc.insert(page, at: 0)
            let tempUrl = FileManager.default.temporaryDirectory
                .appendingPathComponent("Clipboard_\(UUID().uuidString.prefix(6)).pdf")
            if newDoc.write(to: tempUrl) {
                loadDocument(url: tempUrl)
                isModified = true
                saveStatusMessage = "Created PDF from clipboard image."
                return true
            }
        } else if let str = pb.string(forType: .string), !str.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            createNewBlankDocument()
            addTextBox(at: CGPoint(x: 306, y: 650))
            if !activeTextBoxes.isEmpty {
                activeTextBoxes[activeTextBoxes.count - 1].text = str
            }
            saveStatusMessage = "Created PDF from clipboard text."
            return true
        }
        errorMessage = "Clipboard does not contain an image or text."
        return false
    }

    public func presentExportAllImagesPanel(format: String = "PNG") {
        guard pageCount > 0 else { return }
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.title = "Select Folder to Export All Page Images"
        panel.prompt = "Export All Images"

        if panel.runModal() == .OK, let folderUrl = panel.url {
            let allPages = Array(0..<pageCount)
            do {
                try exportToImages(destination: folderUrl, pages: allPages, format: format, config: exportSettingsConfig)
                saveStatusMessage = "Exported \(allPages.count) page image(s) (\(format)) to \(folderUrl.lastPathComponent)."
            } catch {
                errorMessage = "Failed to export images: \(error.localizedDescription)"
            }
        }
    }

    // MARK: - 10. Word Count & Document Statistics
    public func computeWordCountStats() -> DocumentWordCountStats {
        guard let doc = pdfKitDoc, doc.pageCount > 0 else {
            return DocumentWordCountStats(
                totalPages: 0,
                currentPageWords: 0,
                currentPageCharactersWithSpaces: 0,
                currentPageCharactersWithoutSpaces: 0,
                currentPageLines: 0,
                documentWords: 0,
                documentCharactersWithSpaces: 0,
                documentCharactersWithoutSpaces: 0,
                documentLines: 0,
                documentParagraphs: 0,
                totalAnnotations: 0,
                totalFormFields: 0,
                totalBookmarks: 0,
                estimatedReadingMinutes: 0
            )
        }

        func metrics(for text: String) -> (words: Int, charsWithSpaces: Int, charsNoSpaces: Int, lines: Int, paragraphs: Int) {
            let words = text.components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty }.count
            let charsWithSpaces = text.count
            let charsNoSpaces = text.filter { !$0.isWhitespace && !$0.isNewline }.count
            let nonEmptyLines = text.components(separatedBy: .newlines).filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
            let paragraphs = text.components(separatedBy: "\n\n").filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }.count
            return (words, charsWithSpaces, charsNoSpaces, nonEmptyLines.count, max(nonEmptyLines.isEmpty ? 0 : 1, paragraphs))
        }

        let currentPageStr = doc.page(at: currentPageIndex)?.string ?? ""
        let currentMetrics = metrics(for: currentPageStr)

        var fullDocStr = ""
        var totalAnnots = 0
        for i in 0..<doc.pageCount {
            if let p = doc.page(at: i) {
                fullDocStr += (p.string ?? "") + "\n\n"
                totalAnnots += p.annotations.count
            }
        }
        let docMetrics = metrics(for: fullDocStr)
        let readingMins = max(1, Int(ceil(Double(docMetrics.words) / 200.0)))

        return DocumentWordCountStats(
            totalPages: doc.pageCount,
            currentPageWords: currentMetrics.words,
            currentPageCharactersWithSpaces: currentMetrics.charsWithSpaces,
            currentPageCharactersWithoutSpaces: currentMetrics.charsNoSpaces,
            currentPageLines: currentMetrics.lines,
            documentWords: docMetrics.words,
            documentCharactersWithSpaces: docMetrics.charsWithSpaces,
            documentCharactersWithoutSpaces: docMetrics.charsNoSpaces,
            documentLines: docMetrics.lines,
            documentParagraphs: docMetrics.paragraphs,
            totalAnnotations: totalAnnots + activeComments.count + activeStamps.count + activeTextBoxes.count,
            totalFormFields: formFields.count,
            totalBookmarks: bookmarks.count,
            estimatedReadingMinutes: docMetrics.words == 0 ? 0 : readingMins
        )
    }

    // MARK: - 11. Compare PDF Documents
    public func compareWithDocument(at otherUrl: URL) -> PdfComparisonReport? {
        guard let leftDoc = pdfKitDoc,
              let rightDoc = PDFDocument(url: otherUrl) else {
            return nil
        }

        let leftCount = leftDoc.pageCount
        let rightCount = rightDoc.pageCount
        let maxPages = max(leftCount, rightCount)

        var identical = 0
        var modified = 0
        var addedOrRemoved = 0
        var diffs: [PageDiffSummary] = []

        for i in 0..<maxPages {
            let leftText = (i < leftCount ? leftDoc.page(at: i)?.string : nil)?
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let rightText = (i < rightCount ? rightDoc.page(at: i)?.string : nil)?
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

            let leftWords = leftText.components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty }
            let rightWords = rightText.components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty }

            if i >= leftCount {
                addedOrRemoved += 1
                diffs.append(PageDiffSummary(
                    id: i,
                    pageNumber: i + 1,
                    status: "Added in \(otherUrl.lastPathComponent)",
                    leftWordCount: 0,
                    rightWordCount: rightWords.count,
                    snippetDiff: String(rightText.prefix(120))
                ))
            } else if i >= rightCount {
                addedOrRemoved += 1
                diffs.append(PageDiffSummary(
                    id: i,
                    pageNumber: i + 1,
                    status: "Removed in \(otherUrl.lastPathComponent)",
                    leftWordCount: leftWords.count,
                    rightWordCount: 0,
                    snippetDiff: String(leftText.prefix(120))
                ))
            } else if leftText == rightText {
                identical += 1
                diffs.append(PageDiffSummary(
                    id: i,
                    pageNumber: i + 1,
                    status: "Identical",
                    leftWordCount: leftWords.count,
                    rightWordCount: rightWords.count,
                    snippetDiff: "No text differences detected on Page \(i + 1)."
                ))
            } else {
                modified += 1
                let leftSet = Set(leftWords)
                let rightSet = Set(rightWords)
                let addedWords = rightSet.subtracting(leftSet).prefix(6).joined(separator: ", ")
                let removedWords = leftSet.subtracting(rightSet).prefix(6).joined(separator: ", ")
                var summaryParts: [String] = []
                if !addedWords.isEmpty { summaryParts.append("+ [\(addedWords)]") }
                if !removedWords.isEmpty { summaryParts.append("- [\(removedWords)]") }
                diffs.append(PageDiffSummary(
                    id: i,
                    pageNumber: i + 1,
                    status: "Modified",
                    leftWordCount: leftWords.count,
                    rightWordCount: rightWords.count,
                    snippetDiff: summaryParts.isEmpty ? "Formatting or whitespace changed." : summaryParts.joined(separator: "  ")
                ))
            }
        }

        let similarity = maxPages > 0 ? (Double(identical) / Double(maxPages)) * 100.0 : 100.0
        return PdfComparisonReport(
            leftTitle: documentTitle,
            rightTitle: otherUrl.lastPathComponent,
            leftPageCount: leftCount,
            rightPageCount: rightCount,
            identicalPages: identical,
            modifiedPages: modified,
            addedOrRemovedPages: addedOrRemoved,
            similarityPercentage: similarity,
            pageDiffs: diffs
        )
    }

    // MARK: - 12. Distraction-Free Read Mode (⌃⌘H)
    public func toggleReadMode() {
        withAnimation(.spring(response: 0.32, dampingFraction: 0.84)) {
            isReadModeActive.toggle()
            if isReadModeActive {
                showSidebar = false
                showLeftDrawer = false
                showInspector = false
                saveStatusMessage = "Read Mode enabled (⌃⌘H to exit)."
            } else {
                showSidebar = true
                showInspector = true
                saveStatusMessage = "Exited Read Mode."
            }
        }
    }

    // MARK: - 13. Export & Copy Comments Summary (Markdown)
    public func exportCommentsSummaryMarkdown() -> String {
        var lines: [String] = []
        lines.append("# Comments Summary — \(documentTitle)")
        lines.append("Total Items: \(activeComments.count)")
        lines.append("")

        let sorted = activeComments.sorted(by: { (a: CanvasCommentItem, b: CanvasCommentItem) -> Bool in
            if a.pageIndex != b.pageIndex { return a.pageIndex < b.pageIndex }
            return a.date < b.date
        })

        var lastPage: Int? = nil
        for item in sorted {
            if lastPage != item.pageIndex {
                lines.append("## Page \(item.pageIndex + 1)")
                lastPage = item.pageIndex
            }
            let statusTag = (item.status == CommentStatus.resolved) ? "[RESOLVED]" : "[OPEN]"
            let titleText = item.commentText.isEmpty ? item.shape.rawValue.capitalized : item.commentText
            lines.append("- **Page \(item.pageIndex + 1)** \(statusTag) *\(item.author)*: \(titleText)")
            if !item.selectedTextSnippet.isEmpty {
                lines.append("  > \"\(item.selectedTextSnippet)\"")
            }
            for reply in item.replies {
                lines.append("  - **\(reply.author)**: \(reply.text)")
            }
        }
        return lines.joined(separator: "\n")
    }

    public func copyCommentsSummaryToClipboard() {
        let md = exportCommentsSummaryMarkdown()
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(md, forType: .string)
        saveStatusMessage = "Copied \(activeComments.count) comment(s) summary to clipboard."
    }
}

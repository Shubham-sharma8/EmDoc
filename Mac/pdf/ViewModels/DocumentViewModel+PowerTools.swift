import Foundation
import SwiftUI
import Combine
import AppKit
import PDFKit
import CoreImage

// MARK: - 1. Named Multi-Tab Workspace Sessions (Reddit r/pdf #1 Multi-File Request)
public struct SavedTabEntry: Codable, Equatable {
    public let filePath: String
    public let pageIndex: Int
    public let zoomScale: Double
    public let readingFilterRaw: String
}

public struct NamedWorkspaceSession: Identifiable, Codable, Equatable {
    public let id: UUID
    public var name: String
    public var createdAt: Date
    public var tabs: [SavedTabEntry]

    public init(id: UUID = UUID(), name: String, createdAt: Date = Date(), tabs: [SavedTabEntry]) {
        self.id = id
        self.name = name
        self.createdAt = createdAt
        self.tabs = tabs
    }
}

@MainActor
public final class WorkspaceSessionManager: ObservableObject {
    public static let shared = WorkspaceSessionManager()
    private let storageKey = "emdoc_v2_named_workspace_sessions"
    @Published public private(set) var sessions: [NamedWorkspaceSession] = []

    private init() {
        load()
    }

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let decoded = try? JSONDecoder().decode([NamedWorkspaceSession].self, from: data) else { return }
        sessions = decoded
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(sessions) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }

    @discardableResult
    public func saveCurrentWorkspace(name: String, workspace: WorkspaceManager) -> NamedWorkspaceSession? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let entries: [SavedTabEntry] = workspace.tabs.compactMap { tab in
            guard let url = tab.url ?? tab.viewModel.currentUrl,
                  FileManager.default.fileExists(atPath: url.path) else { return nil }
            return SavedTabEntry(
                filePath: url.standardizedFileURL.path,
                pageIndex: tab.viewModel.currentPageIndex,
                zoomScale: Double(tab.viewModel.zoomScale),
                readingFilterRaw: tab.viewModel.pageReadingFilter.rawValue
            )
        }
        guard !entries.isEmpty else { return nil }
        let session = NamedWorkspaceSession(name: trimmed, tabs: entries)
        sessions.removeAll { $0.name.caseInsensitiveCompare(trimmed) == .orderedSame }
        sessions.insert(session, at: 0)
        persist()
        return session
    }

    public func restoreSession(_ session: NamedWorkspaceSession, into workspace: WorkspaceManager) {
        for entry in session.tabs {
            let url = URL(fileURLWithPath: entry.filePath)
            guard FileManager.default.fileExists(atPath: url.path) else { continue }
            workspace.openDocument(url: url)
            if let vm = workspace.activeViewModel {
                if let filter = PageReadingFilter(rawValue: entry.readingFilterRaw) {
                    vm.pageReadingFilter = filter
                }
                vm.setZoom(scale: CGFloat(entry.zoomScale))
                if entry.pageIndex >= 0 && entry.pageIndex < vm.pageCount {
                    vm.jumpToPage(index: entry.pageIndex)
                }
            }
        }
    }

    public func deleteSession(id: UUID) {
        sessions.removeAll { $0.id == id }
        persist()
    }
}

// MARK: - 2. Standard Paper Sizes & N-Up / Booklet Configurations
public enum StandardPaperPreset: String, CaseIterable, Identifiable {
    case usLetter = "US Letter (8.5 × 11 in)"
    case isoA4 = "ISO A4 (210 × 297 mm)"
    case usLegal = "US Legal (8.5 × 14 in)"
    case isoA3 = "ISO A3 (297 × 420 mm)"

    public var id: String { rawValue }

    public var sizeInPoints: CGSize {
        switch self {
        case .usLetter: return CGSize(width: 612, height: 792)
        case .isoA4: return CGSize(width: 595.28, height: 841.89)
        case .usLegal: return CGSize(width: 612, height: 1008)
        case .isoA3: return CGSize(width: 841.89, height: 1190.55)
        }
    }
}

// MARK: - DocumentViewModel + Enterprise Imposition, QR & Batch Page Operations
extension DocumentViewModel {

    // MARK: - A. Detect & Remove Blank Pages Automatically
    @discardableResult
    public func removeBlankPages(whiteRatioThreshold: Double = 0.994) -> Int {
        guard let pdfDoc = pdfKitDoc, pdfDoc.pageCount > 1 else { return 0 }

        var blankIndices: [Int] = []
        for i in 0..<pdfDoc.pageCount {
            guard let page = pdfDoc.page(at: i) else { continue }
            let textTrimmed = page.string?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if !textTrimmed.isEmpty || !page.annotations.isEmpty {
                continue
            }
            if Self.computePageWhitePixelRatio(page: page) >= whiteRatioThreshold {
                blankIndices.append(i)
            }
        }

        // Never delete every single page in the document
        if blankIndices.count >= pdfDoc.pageCount {
            blankIndices.removeFirst()
        }
        guard !blankIndices.isEmpty else {
            saveStatusMessage = "No blank pages detected in document."
            return 0
        }

        var removedRecords: [(Int, PDFPage)] = []
        for idx in blankIndices.reversed() {
            if let p = pdfDoc.page(at: idx) {
                removedRecords.append((idx, p))
                pdfDoc.removePage(at: idx)
                remapOverlaysAfterDeletingPage(at: idx)
            }
        }
        removedRecords.reverse()

        refreshDocumentStructure()
        currentPageIndex = min(currentPageIndex, max(0, pdfDoc.pageCount - 1))
        saveStatusMessage = "Automatically detected and removed \(removedRecords.count) blank page(s)."

        registerChange(
            title: "Removed \(removedRecords.count) Blank Page(s)",
            detail: "Pages \(blankIndices.map { "\($0 + 1)" }.joined(separator: ", "))",
            icon: "doc.badge.minus",
            undo: { [weak self] in
                guard let self = self, let doc = self.pdfKitDoc else { return }
                for (origIdx, page) in removedRecords {
                    let ins = min(origIdx, doc.pageCount)
                    doc.insert(page, at: ins)
                    self.remapOverlaysAfterInsertingPage(at: ins)
                }
                self.refreshDocumentStructure()
            },
            redo: { [weak self] in
                guard let self = self, let doc = self.pdfKitDoc else { return }
                for (origIdx, _) in removedRecords.reversed() where origIdx < doc.pageCount {
                    doc.removePage(at: origIdx)
                    self.remapOverlaysAfterDeletingPage(at: origIdx)
                }
                self.refreshDocumentStructure()
            }
        )
        return removedRecords.count
    }

    private static func computePageWhitePixelRatio(page: PDFPage) -> Double {
        let w = 120
        let h = 156
        var pixels = [UInt8](repeating: 255, count: w * h * 4)
        let cs = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: &pixels,
            width: w,
            height: h,
            bitsPerComponent: 8,
            bytesPerRow: w * 4,
            space: cs,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return 0.0 }

        ctx.setFillColor(NSColor.white.cgColor)
        ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
        let box = page.bounds(for: .cropBox)
        ctx.saveGState()
        ctx.scaleBy(x: CGFloat(w) / max(1.0, box.width), y: CGFloat(h) / max(1.0, box.height))
        ctx.translateBy(x: -box.origin.x, y: -box.origin.y)
        page.draw(with: .cropBox, to: ctx)
        ctx.restoreGState()

        var whiteCount = 0
        let total = w * h
        for i in 0..<total {
            let off = i * 4
            if pixels[off] >= 246 && pixels[off + 1] >= 246 && pixels[off + 2] >= 246 {
                whiteCount += 1
            }
        }
        return Double(whiteCount) / Double(max(1, total))
    }

    // MARK: - B. N-Up Multi-Page Per Sheet Layout (2-Up, 4-Up, 6-Up, 9-Up)
    public func generateNUpDocument(
        pagesPerSheet: Int,
        paper: StandardPaperPreset = .usLetter,
        landscape: Bool = false,
        drawCellBorders: Bool = true
    ) -> PDFDocument? {
        guard let sourceDoc = pdfKitDoc, sourceDoc.pageCount > 0 else { return nil }
        let gridSpec: (cols: Int, rows: Int)
        switch pagesPerSheet {
        case 2: gridSpec = landscape ? (2, 1) : (1, 2)
        case 4: gridSpec = (2, 2)
        case 6: gridSpec = landscape ? (3, 2) : (2, 3)
        case 9: gridSpec = (3, 3)
        default: gridSpec = (2, 2)
        }

        let basePaper = paper.sizeInPoints
        let sheetSize = landscape ? CGSize(width: basePaper.height, height: basePaper.width) : basePaper
        let margin: CGFloat = 24.0
        let gap: CGFloat = 12.0
        let usableW = sheetSize.width - margin * 2 - CGFloat(gridSpec.cols - 1) * gap
        let usableH = sheetSize.height - margin * 2 - CGFloat(gridSpec.rows - 1) * gap
        let cellW = usableW / CGFloat(gridSpec.cols)
        let cellH = usableH / CGFloat(gridSpec.rows)

        let pdfData = NSMutableData()
        var mediaBox = CGRect(origin: .zero, size: sheetSize)
        guard let consumer = CGDataConsumer(data: pdfData as CFMutableData),
              let ctx = CGContext(consumer: consumer, mediaBox: &mediaBox, nil) else { return nil }

        let totalSource = sourceDoc.pageCount
        let perSheet = gridSpec.cols * gridSpec.rows
        var srcIdx = 0

        while srcIdx < totalSource {
            ctx.beginPage(mediaBox: &mediaBox)
            ctx.setFillColor(NSColor.white.cgColor)
            ctx.fill(mediaBox)

            for r in 0..<gridSpec.rows {
                for c in 0..<gridSpec.cols {
                    guard srcIdx < totalSource else { break }
                    let cellX = margin + CGFloat(c) * (cellW + gap)
                    // Top-to-bottom row ordering in PDF coordinates (bottom-left origin)
                    let cellY = sheetSize.height - margin - CGFloat(r + 1) * cellH - CGFloat(r) * gap
                    let cellRect = CGRect(x: cellX, y: cellY, width: cellW, height: cellH)

                    if let page = sourceDoc.page(at: srcIdx) {
                        let pBox = page.bounds(for: .cropBox)
                        let rot = (page.rotation % 180 != 0)
                        let pw = max(1.0, rot ? pBox.height : pBox.width)
                        let ph = max(1.0, rot ? pBox.width : pBox.height)
                        let fitScale = min((cellW - 6) / pw, (cellH - 6) / ph)
                        let drawW = pw * fitScale
                        let drawH = ph * fitScale
                        let drawX = cellRect.midX - drawW / 2.0
                        let drawY = cellRect.midY - drawH / 2.0

                        ctx.saveGState()
                        ctx.translateBy(x: drawX, y: drawY)
                        ctx.scaleBy(x: fitScale, y: fitScale)
                        ctx.concatenate(page.transform(for: .cropBox))
                        page.draw(with: .cropBox, to: ctx)
                        ctx.restoreGState()
                    }

                    if drawCellBorders {
                        ctx.setStrokeColor(NSColor.gray.withAlphaComponent(0.35).cgColor)
                        ctx.setLineWidth(0.75)
                        ctx.stroke(cellRect)
                    }
                    srcIdx += 1
                }
            }
            _ = perSheet
            ctx.endPage()
        }
        ctx.closePDF()
        return PDFDocument(data: pdfData as Data)
    }

    // MARK: - C. Saddle-Stitch Booklet Imposition (Print, Fold & Staple!)
    public func generateBookletDocument(paper: StandardPaperPreset = .usLetter, drawGuides: Bool = true) -> PDFDocument? {
        guard let sourceDoc = pdfKitDoc, sourceDoc.pageCount > 0 else { return nil }
        let rawCount = sourceDoc.pageCount
        let paddedCount = ((rawCount + 3) / 4) * 4

        let base = paper.sizeInPoints
        // Booklet sheets are landscape (two portrait half-pages side-by-side)
        let sheetSize = CGSize(width: max(base.width, base.height), height: min(base.width, base.height))
        let halfW = sheetSize.width / 2.0
        let sheetH = sheetSize.height

        // Build saddle-stitch page pairs: sheet k front = (last, first), back = (second, secondLast)
        var pairs: [(Int?, Int?)] = []
        let sheetCount = paddedCount / 4
        for s in 0..<sheetCount {
            let frontLeft = paddedCount - 1 - (s * 2)
            let frontRight = s * 2
            let backLeft = s * 2 + 1
            let backRight = paddedCount - 2 - (s * 2)
            pairs.append((frontLeft < rawCount ? frontLeft : nil, frontRight < rawCount ? frontRight : nil))
            pairs.append((backLeft < rawCount ? backLeft : nil, backRight < rawCount ? backRight : nil))
        }

        let pdfData = NSMutableData()
        var mediaBox = CGRect(origin: .zero, size: sheetSize)
        guard let consumer = CGDataConsumer(data: pdfData as CFMutableData),
              let ctx = CGContext(consumer: consumer, mediaBox: &mediaBox, nil) else { return nil }

        for (leftIdx, rightIdx) in pairs {
            ctx.beginPage(mediaBox: &mediaBox)
            ctx.setFillColor(NSColor.white.cgColor)
            ctx.fill(mediaBox)

            func drawHalf(_ pageIdx: Int?, originX: CGFloat) {
                guard let idx = pageIdx, let page = sourceDoc.page(at: idx) else { return }
                let targetRect = CGRect(x: originX + 12, y: 12, width: halfW - 24, height: sheetH - 24)
                let pBox = page.bounds(for: .cropBox)
                let rot = (page.rotation % 180 != 0)
                let pw = max(1.0, rot ? pBox.height : pBox.width)
                let ph = max(1.0, rot ? pBox.width : pBox.height)
                let s = min(targetRect.width / pw, targetRect.height / ph)
                let dw = pw * s
                let dh = ph * s

                ctx.saveGState()
                ctx.translateBy(x: targetRect.midX - dw / 2.0, y: targetRect.midY - dh / 2.0)
                ctx.scaleBy(x: s, y: s)
                ctx.concatenate(page.transform(for: .cropBox))
                page.draw(with: .cropBox, to: ctx)
                ctx.restoreGState()
            }

            drawHalf(leftIdx, originX: 0)
            drawHalf(rightIdx, originX: halfW)

            if drawGuides {
                ctx.saveGState()
                ctx.setStrokeColor(NSColor.gray.withAlphaComponent(0.35).cgColor)
                ctx.setLineWidth(0.6)
                ctx.setLineDash(phase: 0, lengths: [4, 4])
                ctx.move(to: CGPoint(x: halfW, y: 0))
                ctx.addLine(to: CGPoint(x: halfW, y: sheetH))
                ctx.strokePath()
                ctx.restoreGState()
            }

            ctx.endPage()
        }
        ctx.closePDF()
        return PDFDocument(data: pdfData as Data)
    }

    // MARK: - D. Halve / De-Spread Double-Page Scanned Books Down the Middle
    public func splitDoublePageSpreads(rightToLeftOrder: Bool = false) {
        guard let pdfDoc = pdfKitDoc, pdfDoc.pageCount > 0 else { return }
        var originalPages: [PDFPage] = []
        var halvedPages: [PDFPage] = []

        for i in 0..<pdfDoc.pageCount {
            guard let srcPage = pdfDoc.page(at: i) else { continue }
            originalPages.append(srcPage)
            let box = srcPage.bounds(for: .cropBox)
            let halfWidth = box.width / 2.0
            let leftBox = CGRect(x: box.minX, y: box.minY, width: halfWidth, height: box.height)
            let rightBox = CGRect(x: box.minX + halfWidth, y: box.minY, width: halfWidth, height: box.height)

            if let data = srcPage.dataRepresentation,
               let docL = PDFDocument(data: data), let pageL = docL.page(at: 0),
               let docR = PDFDocument(data: data), let pageR = docR.page(at: 0) {
                pageL.setBounds(leftBox, for: .cropBox)
                pageR.setBounds(rightBox, for: .cropBox)
                if rightToLeftOrder {
                    halvedPages.append(pageR)
                    halvedPages.append(pageL)
                } else {
                    halvedPages.append(pageL)
                    halvedPages.append(pageR)
                }
            }
        }

        guard halvedPages.count == originalPages.count * 2 else { return }

        while pdfDoc.pageCount > 0 {
            pdfDoc.removePage(at: pdfDoc.pageCount - 1)
        }
        for p in halvedPages {
            pdfDoc.insert(p, at: pdfDoc.pageCount)
        }

        refreshDocumentStructure()
        jumpToPage(index: 0)
        saveStatusMessage = "Split \(originalPages.count) double-page spread(s) into \(halvedPages.count) single pages."

        registerChange(
            title: "Halved Double-Page Spreads",
            detail: "\(originalPages.count) → \(halvedPages.count) pages",
            icon: "book.closed",
            undo: { [weak self] in
                guard let self = self, let doc = self.pdfKitDoc else { return }
                while doc.pageCount > 0 { doc.removePage(at: doc.pageCount - 1) }
                for p in originalPages { doc.insert(p, at: doc.pageCount) }
                self.refreshDocumentStructure()
            },
            redo: { [weak self] in
                guard let self = self, let doc = self.pdfKitDoc else { return }
                while doc.pageCount > 0 { doc.removePage(at: doc.pageCount - 1) }
                for p in halvedPages { doc.insert(p, at: doc.pageCount) }
                self.refreshDocumentStructure()
            }
        )
    }

    // MARK: - E. Standardize Page Sizes (Letter / A4 / Legal / A3) & Stitch Continuous Tall Page
    public func standardizeAllPageSizes(to preset: StandardPaperPreset) {
        guard let sourceDoc = pdfKitDoc, sourceDoc.pageCount > 0 else { return }
        let target = preset.sizeInPoints
        let pdfData = NSMutableData()
        var mediaBox = CGRect(origin: .zero, size: target)
        guard let consumer = CGDataConsumer(data: pdfData as CFMutableData),
              let ctx = CGContext(consumer: consumer, mediaBox: &mediaBox, nil) else { return }

        var backupPages: [PDFPage] = []
        for i in 0..<sourceDoc.pageCount {
            guard let page = sourceDoc.page(at: i) else { continue }
            backupPages.append(page)
            let pBox = page.bounds(for: .cropBox)
            let rot = (page.rotation % 180 != 0)
            let pw = max(1.0, rot ? pBox.height : pBox.width)
            let ph = max(1.0, rot ? pBox.width : pBox.height)
            let isLandscapePage = pw > ph
            var pageTargetBox = CGRect(
                origin: .zero,
                size: isLandscapePage ? CGSize(width: target.height, height: target.width) : target
            )

            ctx.beginPage(mediaBox: &pageTargetBox)
            ctx.setFillColor(NSColor.white.cgColor)
            ctx.fill(pageTargetBox)

            let scale = min(pageTargetBox.width / pw, pageTargetBox.height / ph)
            let dw = pw * scale
            let dh = ph * scale
            ctx.saveGState()
            ctx.translateBy(x: (pageTargetBox.width - dw) / 2.0, y: (pageTargetBox.height - dh) / 2.0)
            ctx.scaleBy(x: scale, y: scale)
            ctx.concatenate(page.transform(for: .cropBox))
            page.draw(with: .cropBox, to: ctx)
            ctx.restoreGState()
            ctx.endPage()
        }
        ctx.closePDF()

        guard let normalizedDoc = PDFDocument(data: pdfData as Data), normalizedDoc.pageCount == backupPages.count else { return }
        var newPages: [PDFPage] = []
        while sourceDoc.pageCount > 0 { sourceDoc.removePage(at: sourceDoc.pageCount - 1) }
        for i in 0..<normalizedDoc.pageCount {
            if let np = normalizedDoc.page(at: i) {
                newPages.append(np)
                sourceDoc.insert(np, at: sourceDoc.pageCount)
            }
        }
        refreshDocumentStructure()
        saveStatusMessage = "Standardized all \(newPages.count) page(s) to \(preset.rawValue)."

        registerChange(
            title: "Standardized Page Size",
            detail: preset.rawValue,
            icon: "aspectratio",
            undo: { [weak self] in
                guard let self = self, let doc = self.pdfKitDoc else { return }
                while doc.pageCount > 0 { doc.removePage(at: doc.pageCount - 1) }
                for p in backupPages { doc.insert(p, at: doc.pageCount) }
                self.refreshDocumentStructure()
            },
            redo: { [weak self] in
                guard let self = self, let doc = self.pdfKitDoc else { return }
                while doc.pageCount > 0 { doc.removePage(at: doc.pageCount - 1) }
                for p in newPages { doc.insert(p, at: doc.pageCount) }
                self.refreshDocumentStructure()
            }
        )
    }

    public func generateSingleContinuousTallPdf() -> PDFDocument? {
        guard let sourceDoc = pdfKitDoc, sourceDoc.pageCount > 0 else { return nil }
        var maxWidth: CGFloat = 612
        var totalHeight: CGFloat = 0
        var pageDimensions: [(PDFPage, CGFloat, CGFloat)] = []

        for i in 0..<sourceDoc.pageCount {
            guard let p = sourceDoc.page(at: i) else { continue }
            let b = p.bounds(for: .cropBox)
            let rot = (p.rotation % 180 != 0)
            let w = rot ? b.height : b.width
            let h = rot ? b.width : b.height
            maxWidth = max(maxWidth, w)
            totalHeight += h
            pageDimensions.append((p, w, h))
        }

        // Cap PDF coordinate limit safely at 14,400 pt (200 inches ISO 32000 limit)
        let scaleDown = totalHeight > 14000 ? (14000.0 / totalHeight) : 1.0
        let canvasW = maxWidth * scaleDown
        let canvasH = totalHeight * scaleDown

        let pdfData = NSMutableData()
        var mediaBox = CGRect(x: 0, y: 0, width: canvasW, height: canvasH)
        guard let consumer = CGDataConsumer(data: pdfData as CFMutableData),
              let ctx = CGContext(consumer: consumer, mediaBox: &mediaBox, nil) else { return nil }

        ctx.beginPage(mediaBox: &mediaBox)
        ctx.setFillColor(NSColor.white.cgColor)
        ctx.fill(mediaBox)

        var cursorY = canvasH
        for (page, w, h) in pageDimensions {
            let dh = h * scaleDown
            let dw = w * scaleDown
            cursorY -= dh
            ctx.saveGState()
            ctx.translateBy(x: (canvasW - dw) / 2.0, y: cursorY)
            ctx.scaleBy(x: scaleDown, y: scaleDown)
            ctx.concatenate(page.transform(for: .cropBox))
            page.draw(with: .cropBox, to: ctx)
            ctx.restoreGState()
        }
        ctx.endPage()
        ctx.closePDF()
        return PDFDocument(data: pdfData as Data)
    }

    // MARK: - F. Offline QR Code Stamp Generator (CIQRCodeGenerator)
    public nonisolated static func generateQrCodeImage(payload: String, dimension: CGFloat = 140) -> NSImage? {
        guard let data = payload.data(using: .utf8),
              let filter = CIFilter(name: "CIQRCodeGenerator") else { return nil }
        filter.setValue(data, forKey: "inputMessage")
        filter.setValue("M", forKey: "inputCorrectionLevel")
        guard let rawCi = filter.outputImage else { return nil }

        let scaleX = dimension / max(1.0, rawCi.extent.width)
        let scaleY = dimension / max(1.0, rawCi.extent.height)
        let scaled = rawCi.transformed(by: CGAffineTransform(scaleX: scaleX, y: scaleY))
        let ciCtx = CIContext(options: nil)
        guard let cgImg = ciCtx.createCGImage(scaled, from: scaled.extent) else { return nil }
        return NSImage(cgImage: cgImg, size: NSSize(width: dimension, height: dimension))
    }

    @discardableResult
    public func placeQrCodeStamp(payload: String, dimension: CGFloat = 110) -> Bool {
        let trimmed = payload.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let qrImg = Self.generateQrCodeImage(payload: trimmed, dimension: dimension * 2.0) else {
            errorMessage = "Could not generate QR code."
            return false
        }
        let pSize = (currentPageIndex < pageSizes.count) ? pageSizes[currentPageIndex] : CGSize(width: 612, height: 792)
        let targetPt = CGPoint(x: max(80, pSize.width - dimension), y: max(80, dimension))
        addImage(image: qrImg, pageIndex: currentPageIndex, at: targetPt)
        if !activeImages.isEmpty {
            activeImages[activeImages.count - 1].size = CGSize(width: dimension, height: dimension)
        }
        saveStatusMessage = "Placed QR Code stamp on Page \(currentPageIndex + 1). Drag to position."
        return true
    }

    // MARK: - G. Strip All Annotations & Unlock Read-Only Form Fields
    public func stripAllAnnotationsFromDocument() {
        guard let doc = pdfKitDoc else { return }
        let oldActiveComments = activeComments
        let oldStamps = activeStamps
        let oldWatermarks = activeWatermarks
        let oldTextBoxes = activeTextBoxes
        activeComments.removeAll()
        activeStamps.removeAll()
        activeWatermarks.removeAll()
        activeTextBoxes.removeAll()

        var removedNative: [(PDFPage, PDFAnnotation)] = []
        for i in 0..<doc.pageCount {
            guard let page = doc.page(at: i) else { continue }
            for annot in page.annotations where annot.type != "Widget" && annot.type != "Link" {
                page.removeAnnotation(annot)
                removedNative.append((page, annot))
            }
        }

        let totalRemoved = oldActiveComments.count + oldStamps.count + oldWatermarks.count + oldTextBoxes.count + removedNative.count
        guard totalRemoved > 0 else {
            saveStatusMessage = "No annotations found to strip."
            return
        }

        renderedPages.removeAll()
        thumbnails.removeAll()
        isModified = true
        requestPageRender(index: currentPageIndex)
        saveStatusMessage = "Stripped \(totalRemoved) annotation(s) & markup item(s)."

        registerChange(
            title: "Stripped All Annotations",
            detail: "\(totalRemoved) item(s)",
            icon: "eraser",
            undo: { [weak self] in
                self?.activeComments = oldActiveComments
                self?.activeStamps = oldStamps
                self?.activeWatermarks = oldWatermarks
                self?.activeTextBoxes = oldTextBoxes
                for (p, a) in removedNative { p.addAnnotation(a) }
                self?.renderedPages.removeAll()
                self?.thumbnails.removeAll()
                self?.requestPageRender(index: self?.currentPageIndex ?? 0)
            },
            redo: { [weak self] in
                self?.activeComments.removeAll()
                self?.activeStamps.removeAll()
                self?.activeWatermarks.removeAll()
                self?.activeTextBoxes.removeAll()
                for (p, a) in removedNative { p.removeAnnotation(a) }
                self?.renderedPages.removeAll()
                self?.thumbnails.removeAll()
                self?.requestPageRender(index: self?.currentPageIndex ?? 0)
            }
        )
    }

    @discardableResult
    public func unlockReadOnlyFormFields() -> Int {
        guard let doc = pdfKitDoc else { return 0 }
        var unlockedCount = 0
        for i in 0..<doc.pageCount {
            guard let page = doc.page(at: i) else { continue }
            for annot in page.annotations where annot.type == "Widget" {
                if annot.isReadOnly {
                    annot.isReadOnly = false
                    unlockedCount += 1
                }
            }
        }
        detectFormFields()
        if unlockedCount > 0 {
            isModified = true
            saveStatusMessage = "Unlocked \(unlockedCount) read-only form field(s) for editing."
        } else {
            saveStatusMessage = "All form fields are already editable."
        }
        return unlockedCount
    }

    // MARK: - H. Auto-Suggest Smart Filename from Document Title / Heading
    public func suggestSmartFileName() -> String {
        if let metaTitle = pdfKitDoc?.documentAttributes?[PDFDocumentAttribute.titleAttribute.rawValue] as? String {
            let cleaned = Self.sanitizeFilenameCandidate(metaTitle)
            if cleaned.count >= 4 { return cleaned + ".pdf" }
        }
        if let firstPageStr = pdfKitDoc?.page(at: 0)?.string {
            let lines = firstPageStr.components(separatedBy: .newlines)
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { $0.count >= 4 && $0.count <= 90 }
            if let firstHeading = lines.first {
                let cleaned = Self.sanitizeFilenameCandidate(firstHeading)
                if cleaned.count >= 4 { return cleaned + ".pdf" }
            }
        }
        return currentUrl?.lastPathComponent ?? "Document.pdf"
    }

    private static func sanitizeFilenameCandidate(_ raw: String) -> String {
        let forbidden = CharacterSet(charactersIn: "/\\:?%*|\"<>")
        let filtered = raw.components(separatedBy: forbidden).joined(separator: " ")
        let collapsed = filtered.components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
        return String(collapsed.prefix(72))
    }
}

import Foundation
import PDFKit
import SwiftUI
import AppKit
import ApplicationServices
import CoreImage

// MARK: - Print Models & Enums

public enum PrintPageRangeMode: String, CaseIterable, Identifiable {
    case all = "All Pages"
    case selectionInPreview = "Selection in Preview"
    case rangeFromTo = "Page Range"
    case custom = "Custom Range"
    case oddPages = "Odd Pages Only"
    case evenPages = "Even Pages Only"
    public var id: String { rawValue }
}

public enum PrintScalingMode: String, CaseIterable, Identifiable {
    case fitPrintable = "Print Entire Image (Fit)"
    case fillPaper = "Fill Entire Paper"
    case actualSize = "Actual Size (100%)"
    case customPercent = "Custom Scale"
    public var id: String { rawValue }

    #if os(macOS)
    public var pdfKitScale: PDFPrintScalingMode {
        switch self {
        case .fitPrintable, .fillPaper: return .pageScaleToFit
        case .actualSize, .customPercent: return .pageScaleNone
        }
    }
    #endif
}

public enum PrintColorMode: String, CaseIterable, Identifiable {
    case color = "Full Color"
    case grayscale = "Monochrome / Grayscale Proof"
    public var id: String { rawValue }
}

public enum PrintPaperSize: String, CaseIterable, Identifiable {
    case a4 = "A4 (210 × 297 mm)"
    case letter = "US Letter (8.5 × 11 in)"
    case a3 = "A3 (297 × 420 mm)"
    case legal = "US Legal (8.5 × 14 in)"
    case a5 = "A5 (148 × 210 mm)"
    case tabloid = "Tabloid (11 × 17 in)"
    case executive = "Executive (7.25 × 10.5 in)"
    case b5 = "B5 (176 × 250 mm)"
    public var id: String { rawValue }

    public var sizeInPoints: CGSize {
        switch self {
        case .a4: return CGSize(width: 595.28, height: 841.89)
        case .letter: return CGSize(width: 612.0, height: 792.0)
        case .a3: return CGSize(width: 841.89, height: 1190.55)
        case .legal: return CGSize(width: 612.0, height: 1008.0)
        case .a5: return CGSize(width: 419.53, height: 595.28)
        case .tabloid: return CGSize(width: 792.0, height: 1224.0)
        case .executive: return CGSize(width: 522.0, height: 756.0)
        case .b5: return CGSize(width: 498.9, height: 708.66)
        }
    }
}

public enum PrintOrientationMode: String, CaseIterable, Identifiable {
    case auto = "Auto-Rotate"
    case portrait = "Portrait"
    case landscape = "Landscape"
    public var id: String { rawValue }
}

public enum PrintDuplexMode: String, CaseIterable, Identifiable {
    case none = "Off (Single-Sided)"
    case longEdge = "Print on Long Edge (Standard)"
    case shortEdge = "Print on Short Edge (Flip / Tablet)"
    public var id: String { rawValue }

    #if os(macOS)
    public var pmDuplexMode: PMDuplexMode {
        switch self {
        case .none: return PMDuplexMode(kPMDuplexNone)
        case .longEdge: return PMDuplexMode(kPMDuplexNoTumble)
        case .shortEdge: return PMDuplexMode(kPMDuplexTumble)
        }
    }
    #endif
}

public enum PagesPerSheetMode: Int, CaseIterable, Identifiable {
    case one = 1
    case two = 2
    case four = 4
    case six = 6
    case nine = 9
    case sixteen = 16
    public var id: Int { rawValue }
    public var title: String {
        "\(rawValue) Page\(rawValue > 1 ? "s" : "")"
    }
}

public enum PrintLayoutDirection: String, CaseIterable, Identifiable {
    case leftToRightDown = "Left to Right, Down (Z)"
    case downThenRight = "Top to Bottom, Right (N)"
    public var id: String { rawValue }
}

public enum PrintBorderMode: String, CaseIterable, Identifiable {
    case none = "None"
    case hairline = "Single Hairline"
    case thin = "Thin Line"
    case doubleLine = "Double Line"
    public var id: String { rawValue }
}

public enum PrintQualityDPI: Int, CaseIterable, Identifiable {
    case draft = 150
    case standard = 300
    case highRes = 600
    public var id: Int { rawValue }
    public var title: String {
        switch self {
        case .draft: return "150 DPI (Draft Economy)"
        case .standard: return "300 DPI (Standard Print)"
        case .highRes: return "600 DPI (Publication / Press)"
        }
    }
}

public enum SheetOrderMode: String, CaseIterable, Identifiable {
    case normal = "Normal (1 to N)"
    case reverse = "Reverse (N to 1)"
    public var id: String { rawValue }
}

public struct PrintOptions {
    public var pageRangeMode: PrintPageRangeMode = .all
    public var selectedPagesInPreview: Set<Int> = []
    public var rangeStart: Int = 1
    public var rangeEnd: Int = 1
    public var customRangeString: String = "1"
    public var copies: Int = 1
    public var collate: Bool = true
    public var scalingMode: PrintScalingMode = .fitPrintable
    public var customScalePercent: Double = 100.0
    public var autoRotate: Bool = true
    public var colorMode: PrintColorMode = .color
    public var paperSize: PrintPaperSize = .a4
    public var orientationMode: PrintOrientationMode = .auto
    public var reverseOrientation: Bool = false
    public var flipHorizontally: Bool = false
    public var duplexMode: PrintDuplexMode = .none
    public var pagesPerSheet: PagesPerSheetMode = .one
    public var layoutDirection: PrintLayoutDirection = .leftToRightDown
    public var borderMode: PrintBorderMode = .none
    public var sheetOrder: SheetOrderMode = .normal
    public var qualityDPI: PrintQualityDPI = .standard
    public var includeAnnotations: Bool = true
    public var printBackgrounds: Bool = true

    public init() {}
}

#if os(macOS)
// MARK: - EmDoc Enterprise Print Engine

public final class EmDocPrintEngine {

    public static let shared = EmDocPrintEngine()
    private init() {}

    /// Resolves target 0-indexed page indices based on PrintOptions
    public static func resolveTargetPages(options: PrintOptions, totalPages: Int, currentPage: Int) -> [Int] {
        guard totalPages > 0 else { return [] }
        var result: [Int] = []

        switch options.pageRangeMode {
        case .all:
            result = Array(0..<totalPages)
        case .selectionInPreview:
            if !options.selectedPagesInPreview.isEmpty {
                result = options.selectedPagesInPreview.filter { $0 >= 0 && $0 < totalPages }.sorted()
            } else {
                result = Array(0..<totalPages)
            }
        case .rangeFromTo:
            let start = max(1, min(options.rangeStart, totalPages))
            let end = max(start, min(options.rangeEnd, totalPages))
            result = Array((start - 1)...(end - 1))
        case .custom:
            let parsed = parseRangeString(options.customRangeString, maxPages: totalPages)
            result = parsed.isEmpty ? Array(0..<totalPages) : parsed
        case .oddPages:
            result = (0..<totalPages).filter { ($0 + 1) % 2 != 0 }
        case .evenPages:
            result = (0..<totalPages).filter { ($0 + 1) % 2 == 0 }
        }

        if options.sheetOrder == .reverse {
            result.reverse()
        }

        return result
    }

    /// Parses user custom page range syntax (e.g. "1, 3-5, 8")
    public static func parseRangeString(_ str: String, maxPages: Int) -> [Int] {
        var result = Set<Int>()
        let parts = str.components(separatedBy: ",")
        for part in parts {
            let trimmed = part.trimmingCharacters(in: .whitespaces)
            if trimmed.contains("-") {
                let rangeComponents = trimmed.components(separatedBy: "-")
                if rangeComponents.count == 2,
                   let start = Int(rangeComponents[0].trimmingCharacters(in: .whitespaces)),
                   let end = Int(rangeComponents[1].trimmingCharacters(in: .whitespaces)) {
                    let low = max(1, min(start, end))
                    let high = min(maxPages, max(start, end))
                    if low <= high {
                        for p in low...high {
                            result.insert(p - 1)
                        }
                    }
                }
            } else if let single = Int(trimmed), single >= 1 && single <= maxPages {
                result.insert(single - 1)
            }
        }
        return result.sorted()
    }

    /// Prepares a self-contained, printable PDFDocument applying all page ranges, imposition (N-Up), annotation visibility, and color transformations
    public static func generatePrintableDocument(
        from sourceDoc: PDFDocument,
        options: PrintOptions,
        currentPageIndex: Int
    ) -> (printableDoc: PDFDocument, printInfo: NSPrintInfo)? {
        guard sourceDoc.pageCount > 0 else { return nil }

        let targetIndices = resolveTargetPages(options: options, totalPages: sourceDoc.pageCount, currentPage: currentPageIndex)
        guard !targetIndices.isEmpty else { return nil }

        let printableDoc = PDFDocument()

        if options.pagesPerSheet == .one {
            // Standard 1 page per sheet
            for (newIdx, originalIdx) in targetIndices.enumerated() {
                guard let page = sourceDoc.page(at: originalIdx) else { continue }

                if options.colorMode == .grayscale {
                    if let grayPage = createGrayscalePage(from: page, options: options) {
                        printableDoc.insert(grayPage, at: newIdx)
                    }
                } else {
                    if let pageData = page.dataRepresentation,
                       let tempDoc = PDFDocument(data: pageData),
                       let copiedPage = tempDoc.page(at: 0) {
                        configurePageAnnotations(page: copiedPage, includeAnnotations: options.includeAnnotations)
                        printableDoc.insert(copiedPage, at: newIdx)
                    } else {
                        configurePageAnnotations(page: page, includeAnnotations: options.includeAnnotations)
                        printableDoc.insert(page, at: newIdx)
                    }
                }
            }
        } else {
            // N-Up Multi-Page Imposition (2, 4, 6, 9, 16 per sheet)
            let n = options.pagesPerSheet.rawValue
            let sheetPages = stride(from: 0, to: targetIndices.count, by: n).map {
                Array(targetIndices[$0..<min($0 + n, targetIndices.count)])
            }

            for (sheetIdx, subIndices) in sheetPages.enumerated() {
                let pagesForThisSheet = subIndices.compactMap { sourceDoc.page(at: $0) }
                if let composedPage = createNUpSheetPage(pages: pagesForThisSheet, options: options) {
                    printableDoc.insert(composedPage, at: sheetIdx)
                }
            }
        }

        guard printableDoc.pageCount > 0 else { return nil }

        // Configure NSPrintInfo
        let printInfo = (NSPrintInfo.shared.copy() as? NSPrintInfo) ?? NSPrintInfo()
        printInfo.paperSize = options.paperSize.sizeInPoints
        switch options.orientationMode {
        case .portrait:
            printInfo.orientation = .portrait
        case .landscape:
            printInfo.orientation = .landscape
        case .auto:
            break
        }
        printInfo.horizontalPagination = .fit
        printInfo.verticalPagination = .fit
        printInfo.isHorizontallyCentered = true
        printInfo.isVerticallyCentered = true

        // Duplex / Two-Sided Printing
        let pmSettings = OpaquePointer(printInfo.pmPrintSettings())
        PMSetDuplex(pmSettings, options.duplexMode.pmDuplexMode)
        printInfo.updateFromPMPrintSettings()

        // Copies & Collation
        if options.copies > 1 {
            printInfo.dictionary()[NSPrintInfo.AttributeKey.copies] = options.copies
        }
        printInfo.dictionary()[NSPrintInfo.AttributeKey.mustCollate] = options.collate

        return (printableDoc, printInfo)
    }

    /// Sets shouldPrint and shouldDisplay on all annotations of the page
    private static func configurePageAnnotations(page: PDFPage, includeAnnotations: Bool) {
        for annot in page.annotations {
            annot.shouldPrint = includeAnnotations
            annot.shouldDisplay = true
        }
    }

    /// Renders a PDFPage in target DPI DeviceGray color space and returns a new PDFPage
    private static func createGrayscalePage(from page: PDFPage, options: PrintOptions) -> PDFPage? {
        let box = page.bounds(for: .cropBox).isEmpty ? page.bounds(for: .mediaBox) : page.bounds(for: .cropBox)
        let scale: CGFloat = CGFloat(options.qualityDPI.rawValue) / 72.0
        let pixelWidth = Int(ceil(box.width * scale))
        let pixelHeight = Int(ceil(box.height * scale))

        guard pixelWidth > 0 && pixelHeight > 0 else { return nil }

        let grayColorSpace = CGColorSpaceCreateDeviceGray()
        guard let context = CGContext(
            data: nil,
            width: pixelWidth,
            height: pixelHeight,
            bitsPerComponent: 8,
            bytesPerRow: pixelWidth,
            space: grayColorSpace,
            bitmapInfo: CGImageAlphaInfo.none.rawValue
        ) else { return nil }

        context.setFillColor(gray: 1.0, alpha: 1.0)
        context.fill(CGRect(x: 0, y: 0, width: pixelWidth, height: pixelHeight))

        context.saveGState()
        context.scaleBy(x: scale, y: scale)
        context.translateBy(x: -box.origin.x, y: -box.origin.y)

        page.draw(with: .cropBox, to: context)

        if options.includeAnnotations {
            for annot in page.annotations {
                annot.draw(with: .cropBox, in: context)
            }
        }
        context.restoreGState()

        guard let cgImage = context.makeImage() else { return nil }
        let nsImage = NSImage(cgImage: cgImage, size: box.size)
        let newPage = PDFPage(image: nsImage)
        if let np = newPage {
            np.setBounds(box, for: .mediaBox)
            np.setBounds(box, for: .cropBox)
            np.rotation = page.rotation
        }
        return newPage
    }

    /// Composes multiple pages onto a single sheet for N-Up imposition (2, 4, 6, 9, 16)
    private static func createNUpSheetPage(pages: [PDFPage], options: PrintOptions) -> PDFPage? {
        var paperSize = options.paperSize.sizeInPoints
        if options.orientationMode == .landscape || (options.pagesPerSheet == .two && options.orientationMode == .auto) {
            paperSize = CGSize(width: max(paperSize.width, paperSize.height), height: min(paperSize.width, paperSize.height))
        } else if options.orientationMode == .portrait {
            paperSize = CGSize(width: min(paperSize.width, paperSize.height), height: max(paperSize.width, paperSize.height))
        }

        let dpi = CGFloat(options.qualityDPI.rawValue)
        let scale = dpi / 72.0
        let pixelWidth = Int(ceil(paperSize.width * scale))
        let pixelHeight = Int(ceil(paperSize.height * scale))

        let colorSpace = (options.colorMode == .grayscale) ? CGColorSpaceCreateDeviceGray() : CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = (options.colorMode == .grayscale) ? CGImageAlphaInfo.none.rawValue : CGImageAlphaInfo.premultipliedLast.rawValue
        let bytesPerRow = (options.colorMode == .grayscale) ? pixelWidth : pixelWidth * 4

        guard let context = CGContext(
            data: nil,
            width: pixelWidth,
            height: pixelHeight,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ) else { return nil }

        // White paper background
        if options.colorMode == .grayscale {
            context.setFillColor(gray: 1.0, alpha: 1.0)
        } else {
            context.setFillColor(NSColor.white.cgColor)
        }
        context.fill(CGRect(x: 0, y: 0, width: pixelWidth, height: pixelHeight))

        context.scaleBy(x: scale, y: scale)

        // Determine grid (rows and columns)
        let (rows, cols): (Int, Int) = {
            switch options.pagesPerSheet {
            case .two: return (1, 2)
            case .four: return (2, 2)
            case .six: return (2, 3)
            case .nine: return (3, 3)
            case .sixteen: return (4, 4)
            default: return (1, 1)
            }
        }()

        let margin: CGFloat = 20.0
        let cellW = (paperSize.width - margin * CGFloat(cols + 1)) / CGFloat(cols)
        let cellH = (paperSize.height - margin * CGFloat(rows + 1)) / CGFloat(rows)

        for (idx, page) in pages.enumerated() {
            guard idx < rows * cols else { break }
            let r: Int
            let c: Int
            switch options.layoutDirection {
            case .leftToRightDown:
                r = idx / cols
                c = idx % cols
            case .downThenRight:
                r = idx % rows
                c = idx / rows
            }

            // Cell origin in AppKit / CoreGraphics (bottom-left)
            let cellX = margin + CGFloat(c) * (cellW + margin)
            let cellY = paperSize.height - (margin + CGFloat(r + 1) * cellH + CGFloat(r) * margin)
            let cellRect = CGRect(x: cellX, y: cellY, width: cellW, height: cellH)

            // Draw Border if requested
            drawCellBorder(in: cellRect, mode: options.borderMode, context: context)

            // Fit page content in cell
            let pageBox = page.bounds(for: .cropBox).isEmpty ? page.bounds(for: .mediaBox) : page.bounds(for: .cropBox)
            guard pageBox.width > 0 && pageBox.height > 0 else { continue }

            let pageAspect = pageBox.width / pageBox.height
            let cellAspect = cellW / cellH

            let fitW: CGFloat
            let fitH: CGFloat
            if pageAspect > cellAspect {
                fitW = cellW - 8
                fitH = fitW / pageAspect
            } else {
                fitH = cellH - 8
                fitW = fitH * pageAspect
            }

            let originX = cellRect.midX - fitW / 2.0
            let originY = cellRect.midY - fitH / 2.0

            context.saveGState()
            context.translateBy(x: originX, y: originY)
            let drawScale = fitW / pageBox.width
            context.scaleBy(x: drawScale, y: drawScale)
            context.translateBy(x: -pageBox.origin.x, y: -pageBox.origin.y)

            page.draw(with: .cropBox, to: context)
            if options.includeAnnotations {
                for annot in page.annotations {
                    annot.draw(with: .cropBox, in: context)
                }
            }
            context.restoreGState()
        }

        guard let cgImage = context.makeImage() else { return nil }
        let nsImage = NSImage(cgImage: cgImage, size: paperSize)
        let sheetPage = PDFPage(image: nsImage)
        if let sp = sheetPage {
            sp.setBounds(CGRect(origin: .zero, size: paperSize), for: .mediaBox)
            sp.setBounds(CGRect(origin: .zero, size: paperSize), for: .cropBox)
        }
        return sheetPage
    }

    private static func drawCellBorder(in rect: CGRect, mode: PrintBorderMode, context: CGContext) {
        context.saveGState()
        switch mode {
        case .none:
            break
        case .hairline:
            context.setStrokeColor(NSColor(calibratedWhite: 0.75, alpha: 1.0).cgColor)
            context.setLineWidth(0.5)
            context.stroke(rect)
        case .thin:
            context.setStrokeColor(NSColor(calibratedWhite: 0.4, alpha: 1.0).cgColor)
            context.setLineWidth(1.0)
            context.stroke(rect)
        case .doubleLine:
            context.setStrokeColor(NSColor(calibratedWhite: 0.3, alpha: 1.0).cgColor)
            context.setLineWidth(1.0)
            context.stroke(rect)
            context.stroke(rect.insetBy(dx: 3, dy: 3))
        }
        context.restoreGState()
    }

    /// Generates a live, photo-realistic preview NSImage of a target sheet (supporting single page and N-Up)
    public static func renderSheetPreview(
        from document: PDFDocument,
        sheetIndex: Int,
        targetPages: [Int],
        options: PrintOptions,
        targetWidth: CGFloat = 400
    ) -> NSImage? {
        guard !targetPages.isEmpty, document.pageCount > 0 else { return nil }

        if options.pagesPerSheet == .one {
            let clampedSheet = max(0, min(sheetIndex, targetPages.count - 1))
            let pageIdx = targetPages[clampedSheet]
            guard let page = document.page(at: pageIdx) else { return nil }
            return renderPreview(from: page, options: options, targetWidth: targetWidth)
        } else {
            let k = options.pagesPerSheet.rawValue
            let totalSheets = max(1, Int(ceil(Double(targetPages.count) / Double(k))))
            let clampedSheet = max(0, min(sheetIndex, totalSheets - 1))
            let start = clampedSheet * k
            let end = min(start + k, targetPages.count)
            guard start < end else { return nil }
            let slice = Array(targetPages[start..<end])
            let pages = slice.compactMap { document.page(at: $0) }
            guard !pages.isEmpty else { return nil }

            guard let nupPage = createNUpSheetPage(pages: pages, options: options) else { return nil }
            var singleOpt = options
            singleOpt.pagesPerSheet = .one
            return renderPreview(from: nupPage, options: singleOpt, targetWidth: targetWidth)
        }
    }

    /// Generates a live, photo-realistic preview NSImage of a target page on the selected paper sheet
    public static func renderPreview(
        from page: PDFPage,
        options: PrintOptions,
        targetWidth: CGFloat = 400
    ) -> NSImage? {
        let pageBox = page.bounds(for: .cropBox).isEmpty ? page.bounds(for: .mediaBox) : page.bounds(for: .cropBox)
        guard pageBox.width > 0 && pageBox.height > 0 else { return nil }

        // 1. Resolve target paper size in points based on paper size and orientation
        var paperSize = options.paperSize.sizeInPoints
        let isPageLandscape = (page.rotation % 180 != 0) ? (pageBox.height > pageBox.width) : (pageBox.width > pageBox.height)
        switch options.orientationMode {
        case .portrait:
            paperSize = CGSize(width: min(paperSize.width, paperSize.height), height: max(paperSize.width, paperSize.height))
        case .landscape:
            paperSize = CGSize(width: max(paperSize.width, paperSize.height), height: min(paperSize.width, paperSize.height))
        case .auto:
            if isPageLandscape {
                paperSize = CGSize(width: max(paperSize.width, paperSize.height), height: min(paperSize.width, paperSize.height))
            } else {
                paperSize = CGSize(width: min(paperSize.width, paperSize.height), height: max(paperSize.width, paperSize.height))
            }
        }

        if options.reverseOrientation {
            paperSize = CGSize(width: paperSize.height, height: paperSize.width)
        }

        // 2. Compute canvas dimensions maintaining exact paper aspect ratio
        let canvasWidth = targetWidth
        let paperAspect = paperSize.height / max(1.0, paperSize.width)
        let canvasHeight = max(180.0, min(560.0, targetWidth * paperAspect))
        let canvasSize = CGSize(width: canvasWidth, height: canvasHeight)

        let retinaScale: CGFloat = 2.0
        let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: Int(canvasSize.width * retinaScale),
            pixelsHigh: Int(canvasSize.height * retinaScale),
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        )
        guard let bitmap = rep, let context = NSGraphicsContext(bitmapImageRep: bitmap) else { return nil }

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context

        let cg = context.cgContext
        cg.scaleBy(x: retinaScale, y: retinaScale)
        cg.clear(CGRect(origin: .zero, size: canvasSize))

        // 3. Compute paper rectangle centered inside canvas
        let paperScale = min(canvasWidth / paperSize.width, canvasHeight / paperSize.height) * 0.92
        let drawnPaperWidth = paperSize.width * paperScale
        let drawnPaperHeight = paperSize.height * paperScale
        let paperRect = CGRect(
            x: (canvasWidth - drawnPaperWidth) / 2.0,
            y: (canvasHeight - drawnPaperHeight) / 2.0,
            width: drawnPaperWidth,
            height: drawnPaperHeight
        )

        // Drop shadow & crisp paper surface
        cg.saveGState()
        cg.setShadow(offset: CGSize(width: 0, height: -3), blur: 8, color: NSColor.black.withAlphaComponent(0.20).cgColor)
        NSColor.white.setFill()
        cg.fill(paperRect)
        cg.restoreGState()

        // Paper outline
        cg.saveGState()
        NSColor(calibratedWhite: 0.82, alpha: 1.0).setStroke()
        cg.setLineWidth(1.0)
        cg.stroke(paperRect)
        cg.restoreGState()

        // 4. Clip to paper and draw page content according to scaling mode
        cg.saveGState()
        cg.clip(to: paperRect)

        let margin: CGFloat = 12.0 * paperScale
        let printableRect = paperRect.insetBy(dx: margin, dy: margin)

        let isRotated = (page.rotation % 180 != 0)
        let naturalWidth = isRotated ? pageBox.height : pageBox.width
        let naturalHeight = isRotated ? pageBox.width : pageBox.height

        let autoRotateToFit = options.autoRotate && ((naturalWidth > naturalHeight) != (printableRect.width > printableRect.height))
        let effectiveWidth = autoRotateToFit ? naturalHeight : naturalWidth
        let effectiveHeight = autoRotateToFit ? naturalWidth : naturalHeight

        let drawScale: CGFloat
        switch options.scalingMode {
        case .fitPrintable:
            drawScale = min(printableRect.width / effectiveWidth, printableRect.height / effectiveHeight)
        case .fillPaper:
            drawScale = max(paperRect.width / effectiveWidth, paperRect.height / effectiveHeight)
        case .actualSize:
            drawScale = paperScale
        case .customPercent:
            drawScale = paperScale * CGFloat(options.customScalePercent / 100.0)
        }

        cg.saveGState()
        cg.translateBy(x: paperRect.midX, y: paperRect.midY)
        if options.flipHorizontally {
            cg.scaleBy(x: -1.0, y: 1.0)
        }
        if autoRotateToFit {
            cg.rotate(by: CGFloat.pi / 2.0)
        }
        cg.scaleBy(x: drawScale, y: drawScale)
        cg.translateBy(x: -pageBox.midX, y: -pageBox.midY)

        page.draw(with: .cropBox, to: cg)

        if options.includeAnnotations {
            for annot in page.annotations {
                annot.draw(with: .cropBox, in: cg)
            }
        }
        cg.restoreGState()

        cg.restoreGState() // end paper clip
        NSGraphicsContext.restoreGraphicsState()

        let finalImage = NSImage(size: canvasSize)
        finalImage.addRepresentation(bitmap)

        if options.colorMode == .grayscale {
            return convertImageToGrayscale(image: finalImage)
        }
        return finalImage
    }

    private static let grayscaleCiContext = CIContext(options: [.useSoftwareRenderer: false])

    /// Converts an NSImage to Grayscale while preserving full alpha transparency and soft drop shadows
    private static func convertImageToGrayscale(image: NSImage) -> NSImage {
        guard let tiffData = image.tiffRepresentation,
              let ciImage = CIImage(data: tiffData) else { return image }

        if let filter = CIFilter(name: "CIColorControls") {
            filter.setValue(ciImage, forKey: kCIInputImageKey)
            filter.setValue(0.0, forKey: kCIInputSaturationKey)
            if let outputCI = filter.outputImage,
               let cgImage = grayscaleCiContext.createCGImage(outputCI, from: outputCI.extent) {
                return NSImage(cgImage: cgImage, size: image.size)
            }
        }

        // Fallback: DeviceGray CoreGraphics context with alpha preservation
        guard let bitmap = NSBitmapImageRep(data: tiffData),
              let cgImage = bitmap.cgImage else { return image }
        let width = cgImage.width
        let height = cgImage.height
        let colorSpace = CGColorSpaceCreateDeviceGray()
        guard let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 2,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return image }

        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
        guard let grayCg = context.makeImage() else { return image }
        return NSImage(cgImage: grayCg, size: image.size)
    }

    /// Executes the print operation safely avoiding sheet collision deadlocks
    @MainActor
    public static func executePrintOperation(
        pdfDoc: PDFDocument,
        printInfo: NSPrintInfo,
        options: PrintOptions,
        window: NSWindow?,
        completion: @escaping (Bool) -> Void
    ) {
        guard PDFPrintService.shared.hasInstalledPrinters else {
            completion(false)
            return
        }

        let autoRotate = (options.orientationMode == .auto || options.autoRotate)
        guard let printOp = pdfDoc.printOperation(
            for: printInfo,
            scalingMode: options.scalingMode.pdfKitScale,
            autoRotate: autoRotate
        ) else {
            completion(false)
            return
        }

        printOp.showsPrintPanel = true
        printOp.showsProgressPanel = true

        DispatchQueue.main.async {
            if let win = window ?? NSApp.keyWindow ?? NSApp.mainWindow, win.attachedSheet == nil {
                printOp.runModal(for: win, delegate: nil, didRun: nil, contextInfo: nil)
                completion(true)
            } else {
                let success = printOp.run()
                completion(success)
            }
        }
    }
}
#endif

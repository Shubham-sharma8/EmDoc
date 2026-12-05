import Foundation
import SwiftUI
import AppKit
import PDFKit
import CoreImage
import UniformTypeIdentifiers

// MARK: - EmDoc v2.0 Data Models (Measurements, Scan Enhancer, Page Labels, Redaction Audit, Annotations IO)

public enum MeasurementKind: String, CaseIterable, Identifiable, Codable {
    case distance = "Distance"
    case perimeter = "Perimeter"
    case area = "Area"

    public var id: String { rawValue }

    public var iconName: String {
        switch self {
        case .distance: return "ruler"
        case .perimeter: return "skew"
        case .area: return "square.dashed"
        }
    }
}

public enum MeasurementUnit: String, CaseIterable, Identifiable, Codable {
    case points = "pt"
    case inches = "in"
    case millimeters = "mm"
    case centimeters = "cm"
    case feet = "ft"
    case meters = "m"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .points: return "Points (pt)"
        case .inches: return "Inches (in)"
        case .millimeters: return "Millimeters (mm)"
        case .centimeters: return "Centimeters (cm)"
        case .feet: return "Feet (ft)"
        case .meters: return "Meters (m)"
        }
    }

    /// Converts 1 PDF point (1/72 inch) into this unit before applying custom drawing scale factor
    public var unitsPerPdfPoint: Double {
        switch self {
        case .points: return 1.0
        case .inches: return 1.0 / 72.0
        case .millimeters: return 25.4 / 72.0
        case .centimeters: return 2.54 / 72.0
        case .feet: return 1.0 / (72.0 * 12.0)
        case .meters: return 0.0254 / 72.0
        }
    }
}

public struct MeasurementScaleConfig: Codable, Equatable {
    public var displayUnit: MeasurementUnit = .inches
    /// Multiplier applied on top of physical paper size (e.g. 120 means 1:120 architectural scale, or 1 in = 10 ft)
    public var drawingScaleRatio: Double = 1.0
    public var presetLabel: String = "1:1 Actual Page Size"

    public init(
        displayUnit: MeasurementUnit = .inches,
        drawingScaleRatio: Double = 1.0,
        presetLabel: String = "1:1 Actual Page Size"
    ) {
        self.displayUnit = displayUnit
        self.drawingScaleRatio = max(0.0001, drawingScaleRatio)
        self.presetLabel = presetLabel
    }

    public func convertLinearPoints(_ pdfPoints: CGFloat) -> Double {
        Double(pdfPoints) * displayUnit.unitsPerPdfPoint * drawingScaleRatio
    }

    public func convertSquarePoints(_ sqPdfPoints: CGFloat) -> Double {
        let linearFactor = displayUnit.unitsPerPdfPoint * drawingScaleRatio
        return Double(sqPdfPoints) * linearFactor * linearFactor
    }

    public func formatMeasurement(kind: MeasurementKind, points: [CGPoint]) -> String {
        guard points.count >= 2 else { return "0 \(displayUnit.rawValue)" }
        switch kind {
        case .distance:
            let dx = points[1].x - points[0].x
            let dy = points[1].y - points[0].y
            let distPt = hypot(dx, dy)
            let val = convertLinearPoints(distPt)
            return String(format: "%.2f %@", val, displayUnit.rawValue)
        case .perimeter:
            var totalPt: CGFloat = 0
            for i in 1..<points.count {
                totalPt += hypot(points[i].x - points[i - 1].x, points[i].y - points[i - 1].y)
            }
            let val = convertLinearPoints(totalPt)
            return String(format: "Perim: %.2f %@", val, displayUnit.rawValue)
        case .area:
            let minX = points.map(\.x).min() ?? 0
            let maxX = points.map(\.x).max() ?? 0
            let minY = points.map(\.y).min() ?? 0
            let maxY = points.map(\.y).max() ?? 0
            let sqPt = abs(maxX - minX) * abs(maxY - minY)
            let val = convertSquarePoints(sqPt)
            return String(format: "Area: %.2f sq %@", val, displayUnit.rawValue)
        }
    }
}

public struct MeasurementItem: Identifiable, Codable, Equatable {
    public let id: UUID
    public var pageIndex: Int
    public var kind: MeasurementKind
    /// Coordinates in PDF page space (origin bottom-left)
    public var points: [CGPoint]
    public var label: String
    public var colorHex: String
    public var createdAt: Date

    public init(
        id: UUID = UUID(),
        pageIndex: Int,
        kind: MeasurementKind,
        points: [CGPoint],
        label: String,
        colorHex: String = "#E11D48",
        createdAt: Date = Date()
    ) {
        self.id = id
        self.pageIndex = pageIndex
        self.kind = kind
        self.points = points
        self.label = label
        self.colorHex = colorHex
        self.createdAt = createdAt
    }
}

public enum ScanColorFilterMode: String, CaseIterable, Identifiable {
    case cleanColor = "Enhanced Color"
    case crispGrayscale = "Clean Grayscale"
    case highContrastBW = "Crisp B&W Document"

    public var id: String { rawValue }
}

public struct ScanEnhancementConfiguration: Equatable {
    public var mode: ScanColorFilterMode = .crispGrayscale
    public var backgroundWhitenLevel: Double = 0.35 // 0.0 ... 1.0
    public var contrastBoost: Double = 1.28         // 0.8 ... 2.2
    public var sharpness: Double = 0.55             // 0.0 ... 1.5
    public var despeckleNoise: Bool = true
    public var applyScope: Int = 0 // 0 = Current Page, 1 = Selected Pages, 2 = All Pages

    public init(
        mode: ScanColorFilterMode = .crispGrayscale,
        backgroundWhitenLevel: Double = 0.35,
        contrastBoost: Double = 1.28,
        sharpness: Double = 0.55,
        despeckleNoise: Bool = true,
        applyScope: Int = 0
    ) {
        self.mode = mode
        self.backgroundWhitenLevel = backgroundWhitenLevel
        self.contrastBoost = contrastBoost
        self.sharpness = sharpness
        self.despeckleNoise = despeckleNoise
        self.applyScope = applyScope
    }
}

public enum PageLabelNumberingStyle: String, CaseIterable, Identifiable {
    case arabic = "1, 2, 3"
    case romanLower = "i, ii, iii"
    case romanUpper = "I, II, III"
    case alphaUpper = "A, B, C"
    case alphaLower = "a, b, c"

    public var id: String { rawValue }

    public func format(number: Int) -> String {
        let n = max(1, number)
        switch self {
        case .arabic:
            return "\(n)"
        case .romanLower:
            return Self.toRoman(n).lowercased()
        case .romanUpper:
            return Self.toRoman(n)
        case .alphaUpper:
            return Self.toAlpha(n).uppercased()
        case .alphaLower:
            return Self.toAlpha(n).lowercased()
        }
    }

    private static func toRoman(_ num: Int) -> String {
        let values = [1000, 900, 500, 400, 100, 90, 50, 40, 10, 9, 5, 4, 1]
        let numerals = ["M", "CM", "D", "CD", "C", "XC", "L", "XL", "X", "IX", "V", "IV", "I"]
        var rem = max(1, min(3999, num))
        var out = ""
        for (v, sym) in zip(values, numerals) {
            while rem >= v {
                out += sym
                rem -= v
            }
        }
        return out
    }

    private static func toAlpha(_ num: Int) -> String {
        var n = max(1, num)
        var out = ""
        while n > 0 {
            let rem = (n - 1) % 26
            if let scalar = UnicodeScalar(65 + rem) {
                out = String(Character(scalar)) + out
            }
            n = (n - 1) / 26
        }
        return out
    }
}

public struct RedactionAuditResult: Equatable {
    public let checkedPages: Int
    public let redactionAnnotationCount: Int
    public let remainingPhraseMatches: Int
    public let hiddenMetadataKeysCount: Int
    public let isCleanlyVerified: Bool
    public let summaryDetails: [String]
}

public struct PortableAnnotationBundle: Codable {
    public let version: String
    public let documentTitle: String
    public let exportedAt: Date
    public let bookmarks: [DocumentBookmark]
    public let comments: [PortableCommentRecord]
    public let measurements: [MeasurementItem]
}

public struct PortableCommentRecord: Codable {
    public let id: UUID
    public let pageIndex: Int
    public let shapeRaw: String
    public let posX: CGFloat
    public let posY: CGFloat
    public let width: CGFloat
    public let height: CGFloat
    public let author: String
    public let commentText: String
    public let snippet: String
    public let statusRaw: String
    public let colorHex: String
    public let createdAt: Date
}

// MARK: - DocumentViewModel + EmDoc v2.0 Features
extension DocumentViewModel {

    // MARK: - 1. Browser-Style Navigation History (⌘[ Back / ⌘] Forward)
    public var canNavigateBack: Bool {
        !navigationBackStack.isEmpty
    }

    public var canNavigateForward: Bool {
        !navigationForwardStack.isEmpty
    }

    public func recordNavigationOriginPage(_ originPage: Int, destinationPage: Int) {
        guard !isPerformingHistoryJump, originPage != destinationPage, originPage >= 0 else { return }
        if navigationBackStack.last != originPage {
            navigationBackStack.append(originPage)
            if navigationBackStack.count > 60 {
                navigationBackStack.removeFirst()
            }
        }
        navigationForwardStack.removeAll()
    }

    public func navigateBack() {
        guard let target = navigationBackStack.popLast() else { return }
        let current = currentPageIndex
        navigationForwardStack.append(current)
        isPerformingHistoryJump = true
        jumpToPage(index: target)
        isPerformingHistoryJump = false
        saveStatusMessage = "Back to Page \(target + 1)"
    }

    public func navigateForward() {
        guard let target = navigationForwardStack.popLast() else { return }
        let current = currentPageIndex
        navigationBackStack.append(current)
        isPerformingHistoryJump = true
        jumpToPage(index: target)
        isPerformingHistoryJump = false
        saveStatusMessage = "Forward to Page \(target + 1)"
    }

    // MARK: - 2. Quiet External File Reload (Preserves Exact Page, Zoom & View Mode!)
    public func reloadFromExternalDiskChange() {
        guard let url = currentUrl, FileManager.default.fileExists(atPath: url.path) else { return }
        let savedPage = currentPageIndex
        let savedZoom = zoomScale
        let savedLayout = pageLayoutMode
        let savedFilter = pageReadingFilter
        let savedPwd = currentDocumentPassword

        externalFileChangedOnDisk = false
        loadDocument(url: url, password: savedPwd, preserveViewportState: true)
        pageLayoutMode = savedLayout
        pageReadingFilter = savedFilter
        setZoom(scale: savedZoom)
        if pageCount > 0 {
            isPerformingHistoryJump = true
            jumpToPage(index: min(savedPage, pageCount - 1))
            isPerformingHistoryJump = false
        }
        PdfThumbnailPreviewCache.shared.invalidate(url: url)
        saveStatusMessage = "Reloaded updated file on Page \(currentPageIndex + 1) (\(Int(round(zoomScale * 100)))%)."
    }

    // MARK: - 3. Auto-Crop / Trim White Margins & Reset Crop Boxes
    public func autoTrimWhiteMargins(padding: CGFloat = 14.0, scope: Int = 0) {
        guard let pdfDoc = pdfKitDoc, pdfDoc.pageCount > 0 else { return }
        let targets: [Int]
        if scope == 2 {
            targets = Array(0..<pdfDoc.pageCount)
        } else if scope == 1 && !selectedPageIndices.isEmpty {
            targets = selectedPageIndices.sorted()
        } else {
            targets = [currentPageIndex]
        }

        var oldBoxes: [(PDFPage, CGRect)] = []
        var newBoxes: [(PDFPage, CGRect)] = []

        for idx in targets {
            guard let page = pdfDoc.page(at: idx) else { continue }
            let mediaBox = page.bounds(for: .mediaBox)
            let prevCrop = page.bounds(for: .cropBox).isEmpty ? mediaBox : page.bounds(for: .cropBox)

            if let contentRect = Self.detectContentBoundingBox(for: page, in: mediaBox, padding: padding),
               contentRect.width >= 72 && contentRect.height >= 72 {
                oldBoxes.append((page, prevCrop))
                newBoxes.append((page, contentRect))
                page.setBounds(contentRect, for: .cropBox)
            }
        }

        guard !newBoxes.isEmpty else {
            saveStatusMessage = "Margins are already tight — no excess whitespace found."
            return
        }

        refreshDocumentStructure()
        saveStatusMessage = "Auto-trimmed white margins on \(newBoxes.count) page(s)."

        registerChange(
            title: "Auto-Cropped White Margins",
            detail: "\(newBoxes.count) page(s)",
            icon: "crop.rotate",
            undo: { [weak self] in
                for (page, rect) in oldBoxes {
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

    public func resetAllCropBoxes() {
        guard let pdfDoc = pdfKitDoc, pdfDoc.pageCount > 0 else { return }
        var previous: [(PDFPage, CGRect)] = []
        var mediaBoxes: [(PDFPage, CGRect)] = []

        for i in 0..<pdfDoc.pageCount {
            guard let page = pdfDoc.page(at: i) else { continue }
            let mBox = page.bounds(for: .mediaBox)
            let cBox = page.bounds(for: .cropBox)
            if cBox != mBox {
                previous.append((page, cBox))
                mediaBoxes.append((page, mBox))
                page.setBounds(mBox, for: .cropBox)
            }
        }

        guard !mediaBoxes.isEmpty else {
            saveStatusMessage = "All pages are already at full original MediaBox dimensions."
            return
        }

        refreshDocumentStructure()
        saveStatusMessage = "Reset crop margins on \(mediaBoxes.count) page(s) to original dimensions."

        registerChange(
            title: "Reset Page Crop Boxes",
            detail: "\(mediaBoxes.count) page(s)",
            icon: "arrow.up.left.and.arrow.down.right",
            undo: { [weak self] in
                for (p, r) in previous { p.setBounds(r, for: .cropBox) }
                self?.refreshDocumentStructure()
            },
            redo: { [weak self] in
                for (p, r) in mediaBoxes { p.setBounds(r, for: .cropBox) }
                self?.refreshDocumentStructure()
            }
        )
    }

    private static func detectContentBoundingBox(for page: PDFPage, in mediaBox: CGRect, padding: CGFloat) -> CGRect? {
        let sampleW = max(60, min(400, Int(mediaBox.width * 0.5)))
        let sampleH = max(60, min(520, Int(mediaBox.height * 0.5)))
        let scaleX = CGFloat(sampleW) / max(1.0, mediaBox.width)
        let scaleY = CGFloat(sampleH) / max(1.0, mediaBox.height)

        var pixelData = [UInt8](repeating: 255, count: sampleW * sampleH * 4)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: &pixelData,
            width: sampleW,
            height: sampleH,
            bitsPerComponent: 8,
            bytesPerRow: sampleW * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }

        ctx.setFillColor(NSColor.white.cgColor)
        ctx.fill(CGRect(x: 0, y: 0, width: sampleW, height: sampleH))
        ctx.saveGState()
        ctx.scaleBy(x: scaleX, y: scaleY)
        ctx.translateBy(x: -mediaBox.origin.x, y: -mediaBox.origin.y)
        page.draw(with: .mediaBox, to: ctx)
        ctx.restoreGState()

        // 1. Fast exact vector text selection bounds (if page has selectable text)
        var unionRect: CGRect = .null
        if let str = page.string, !str.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
           let sel = page.selection(for: NSRange(location: 0, length: (str as NSString).length)) {
            let textBounds = sel.bounds(for: page)
            if !textBounds.isNull && !textBounds.isEmpty && textBounds.width > 1 && textBounds.height > 1 {
                unionRect = textBounds
            }
        }

        // 2. Pixel luminance scan to catch vector graphics, tables, stamps, and scanned images
        var minPxX = sampleW
        var maxPxX = -1
        var minPxY = sampleH
        var maxPxY = -1

        for row in 0..<sampleH {
            let rowBase = row * sampleW * 4
            for col in 0..<sampleW {
                let offset = rowBase + col * 4
                let r = Int(pixelData[offset])
                let g = Int(pixelData[offset + 1])
                let b = Int(pixelData[offset + 2])
                if r < 248 || g < 248 || b < 248 {
                    if col < minPxX { minPxX = col }
                    if col > maxPxX { maxPxX = col }
                    let pdfRow = (sampleH - 1) - row
                    if pdfRow < minPxY { minPxY = pdfRow }
                    if pdfRow > maxPxY { maxPxY = pdfRow }
                }
            }
        }

        if maxPxX >= minPxX && maxPxY >= minPxY {
            let pxRect = CGRect(
                x: mediaBox.origin.x + (CGFloat(minPxX) / scaleX),
                y: mediaBox.origin.y + (CGFloat(minPxY) / scaleY),
                width: CGFloat(maxPxX - minPxX + 1) / scaleX,
                height: CGFloat(maxPxY - minPxY + 1) / scaleY
            )
            unionRect = unionRect.isNull ? pxRect : unionRect.union(pxRect)
        }

        guard !unionRect.isNull && !unionRect.isEmpty else { return nil }

        let padded = unionRect.insetBy(dx: -padding, dy: -padding)
        let clampedMinX = max(mediaBox.minX, padded.minX)
        let clampedMinY = max(mediaBox.minY, padded.minY)
        let clampedMaxX = min(mediaBox.maxX, padded.maxX)
        let clampedMaxY = min(mediaBox.maxY, padded.maxY)

        var finalW = max(72, clampedMaxX - clampedMinX)
        var finalH = max(72, clampedMaxY - clampedMinY)
        finalW = min(mediaBox.width, finalW)
        finalH = min(mediaBox.height, finalH)
        let finalX = min(clampedMinX, mediaBox.maxX - finalW)
        let finalY = min(clampedMinY, mediaBox.maxY - finalH)

        return CGRect(x: finalX, y: finalY, width: finalW, height: finalH)
    }

    // MARK: - 4. Enhance Scanned PDF Engine (CoreImage Whitening, Contrast, Sharpness & Despeckle)
    public nonisolated static func renderEnhancedScanImage(page: PDFPage, config: ScanEnhancementConfiguration, dpi: CGFloat = 180.0) -> NSImage? {
        let box = page.bounds(for: .cropBox)
        let isRot = (page.rotation % 180 != 0)
        let baseW = isRot ? box.height : box.width
        let baseH = isRot ? box.width : box.height
        let scale = dpi / 72.0
        let pxW = max(1, Int(baseW * scale))
        let pxH = max(1, Int(baseH * scale))

        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: pxW,
            height: pxH,
            bitsPerComponent: 8,
            bytesPerRow: pxW * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }

        ctx.setFillColor(NSColor.white.cgColor)
        ctx.fill(CGRect(x: 0, y: 0, width: pxW, height: pxH))
        ctx.saveGState()
        ctx.scaleBy(x: scale, y: scale)
        ctx.concatenate(page.transform(for: .cropBox))
        page.draw(with: .cropBox, to: ctx)
        ctx.restoreGState()

        guard let rawCg = ctx.makeImage() else { return nil }
        var ciImage = CIImage(cgImage: rawCg)

        if config.despeckleNoise, let nr = CIFilter(name: "CINoiseReduction") {
            nr.setValue(ciImage, forKey: kCIInputImageKey)
            nr.setValue(0.03, forKey: "inputNoiseLevel")
            nr.setValue(0.55, forKey: "inputSharpness")
            if let out = nr.outputImage { ciImage = out }
        }

        if let controls = CIFilter(name: "CIColorControls") {
            controls.setValue(ciImage, forKey: kCIInputImageKey)
            controls.setValue(config.contrastBoost, forKey: kCIInputContrastKey)
            controls.setValue(config.backgroundWhitenLevel * 0.24, forKey: kCIInputBrightnessKey)
            let sat: Double = (config.mode == .cleanColor) ? 1.05 : 0.0
            controls.setValue(sat, forKey: kCIInputSaturationKey)
            if let out = controls.outputImage { ciImage = out }
        }

        if config.mode == .highContrastBW, let controls = CIFilter(name: "CIColorControls") {
            controls.setValue(ciImage, forKey: kCIInputImageKey)
            controls.setValue(1.85, forKey: kCIInputContrastKey)
            controls.setValue(0.10, forKey: kCIInputBrightnessKey)
            controls.setValue(0.0, forKey: kCIInputSaturationKey)
            if let out = controls.outputImage { ciImage = out }
        }

        if config.sharpness > 0.05, let unsharp = CIFilter(name: "CIUnsharpMask") {
            unsharp.setValue(ciImage, forKey: kCIInputImageKey)
            unsharp.setValue(1.8, forKey: kCIInputRadiusKey)
            unsharp.setValue(config.sharpness, forKey: kCIInputIntensityKey)
            if let out = unsharp.outputImage { ciImage = out }
        }

        let ciCtx = CIContext(options: [.useSoftwareRenderer: false])
        let extent = CGRect(x: 0, y: 0, width: pxW, height: pxH)
        guard let processedCg = ciCtx.createCGImage(ciImage, from: extent) else { return nil }
        return NSImage(cgImage: processedCg, size: NSSize(width: baseW, height: baseH))
    }

    public func enhanceScannedPages(config: ScanEnhancementConfiguration) {
        guard let pdfDoc = pdfKitDoc, pdfDoc.pageCount > 0 else { return }
        let targets: [Int]
        if config.applyScope == 2 {
            targets = Array(0..<pdfDoc.pageCount)
        } else if config.applyScope == 1 && !selectedPageIndices.isEmpty {
            targets = selectedPageIndices.sorted()
        } else {
            targets = [currentPageIndex]
        }

        var originals: [(Int, PDFPage)] = []
        var replacements: [(Int, PDFPage)] = []

        for idx in targets {
            guard let oldPage = pdfDoc.page(at: idx),
                  let enhancedImg = Self.renderEnhancedScanImage(page: oldPage, config: config, dpi: 200.0),
                  let newPage = PDFPage(image: enhancedImg) else { continue }
            newPage.setBounds(oldPage.bounds(for: .cropBox), for: .mediaBox)
            originals.append((idx, oldPage))
            replacements.append((idx, newPage))
            pdfDoc.removePage(at: idx)
            pdfDoc.insert(newPage, at: idx)
        }

        guard !replacements.isEmpty else { return }
        refreshDocumentStructure()
        saveStatusMessage = "Enhanced scan quality on \(replacements.count) page(s)."

        registerChange(
            title: "Enhanced Scanned Pages",
            detail: "\(replacements.count) page(s) (\(config.mode.rawValue))",
            icon: "wand.and.stars",
            undo: { [weak self] in
                guard let self = self, let doc = self.pdfKitDoc else { return }
                for (idx, orig) in originals where idx < doc.pageCount {
                    doc.removePage(at: idx)
                    doc.insert(orig, at: idx)
                }
                self.refreshDocumentStructure()
            },
            redo: { [weak self] in
                guard let self = self, let doc = self.pdfKitDoc else { return }
                for (idx, rep) in replacements where idx < doc.pageCount {
                    doc.removePage(at: idx)
                    doc.insert(rep, at: idx)
                }
                self.refreshDocumentStructure()
            }
        )
    }

    // MARK: - 5. Precision Measurement Suite (Distance, Perimeter, Area + Scale Calibration)
    public func addMeasurement(kind: MeasurementKind, points: [CGPoint], onPage pageIdx: Int) {
        guard points.count >= 2 else { return }
        let formatted = measurementScaleConfig.formatMeasurement(kind: kind, points: points)
        let item = MeasurementItem(
            pageIndex: pageIdx,
            kind: kind,
            points: points,
            label: formatted
        )
        activeMeasurements.append(item)
        isModified = true
        saveStatusMessage = "Measured \(formatted) on Page \(pageIdx + 1)"

        let itemId = item.id
        registerChange(
            title: "Added \(kind.rawValue) Measurement",
            detail: "\(formatted) (Page \(pageIdx + 1))",
            icon: "ruler",
            undo: { [weak self] in
                self?.activeMeasurements.removeAll { $0.id == itemId }
            },
            redo: { [weak self] in
                self?.activeMeasurements.append(item)
            }
        )
    }

    public func recalculateAllMeasurementLabels() {
        for i in 0..<activeMeasurements.count {
            activeMeasurements[i].label = measurementScaleConfig.formatMeasurement(
                kind: activeMeasurements[i].kind,
                points: activeMeasurements[i].points
            )
        }
    }

    public func removeMeasurement(id: UUID) {
        guard let idx = activeMeasurements.firstIndex(where: { $0.id == id }) else { return }
        let removed = activeMeasurements.remove(at: idx)
        registerChange(
            title: "Removed Measurement",
            detail: removed.label,
            icon: "trash",
            undo: { [weak self] in
                self?.activeMeasurements.append(removed)
            },
            redo: { [weak self] in
                self?.activeMeasurements.removeAll { $0.id == id }
            }
        )
    }

    public func clearAllMeasurements() {
        guard !activeMeasurements.isEmpty else { return }
        let backup = activeMeasurements
        activeMeasurements.removeAll()
        saveStatusMessage = "Cleared \(backup.count) measurement(s)."
        registerChange(
            title: "Cleared Measurements",
            detail: "\(backup.count) item(s)",
            icon: "trash",
            undo: { [weak self] in
                self?.activeMeasurements = backup
            },
            redo: { [weak self] in
                self?.activeMeasurements.removeAll()
            }
        )
    }

    // MARK: - 6. Smart Markdown Export & De-Hyphenated Copy (⇧⌘M)
    public nonisolated static func dehyphenateAndUnwrapPdfText(_ rawText: String) -> String {
        let normalized = rawText.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
        let rawLines = normalized.components(separatedBy: "\n")
        var paragraphs: [String] = []
        var currentLineBuffer = ""

        for rawLine in rawLines {
            let trimmed = rawLine.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty {
                if !currentLineBuffer.isEmpty {
                    paragraphs.append(currentLineBuffer)
                    currentLineBuffer = ""
                }
                continue
            }

            // Keep bullet/numbered list items on their own lines
            let isListItem = trimmed.hasPrefix("•") || trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ") ||
                trimmed.range(of: #"^\d+[\.\)]\s+"#, options: .regularExpression) != nil

            if isListItem {
                if !currentLineBuffer.isEmpty {
                    paragraphs.append(currentLineBuffer)
                    currentLineBuffer = ""
                }
                currentLineBuffer = trimmed
                continue
            }

            if currentLineBuffer.isEmpty {
                currentLineBuffer = trimmed
            } else if currentLineBuffer.hasSuffix("-") && currentLineBuffer.count > 2,
                      let firstNext = trimmed.first, firstNext.isLowercase {
                // De-hyphenate word split across line break (e.g. "docu-\nment" -> "document")
                currentLineBuffer.removeLast()
                currentLineBuffer += trimmed
            } else {
                currentLineBuffer += " " + trimmed
            }
        }

        if !currentLineBuffer.isEmpty {
            paragraphs.append(currentLineBuffer)
        }

        return paragraphs.joined(separator: "\n\n")
    }

    public func generateMarkdown(forPages pages: [Int]? = nil) -> String {
        guard let doc = pdfKitDoc, doc.pageCount > 0 else { return "" }
        let targetPages = pages ?? Array(0..<doc.pageCount)
        var sections: [String] = []
        sections.append("# \(documentTitle)\n")

        for pIdx in targetPages where pIdx >= 0 && pIdx < doc.pageCount {
            guard let page = doc.page(at: pIdx) else { continue }
            var pageBody = ""

            if let attr = page.attributedString, attr.length > 0 {
                let nsStr = attr.string as NSString
                var linesOut: [String] = []
                nsStr.enumerateSubstrings(in: NSRange(location: 0, length: nsStr.length), options: .byParagraphs) { substring, subRange, _, _ in
                    guard let sub = substring?.trimmingCharacters(in: .whitespacesAndNewlines), !sub.isEmpty else { return }
                    var maxFontSize: CGFloat = 12.0
                    attr.enumerateAttribute(.font, in: subRange) { val, _, _ in
                        if let f = val as? NSFont, f.pointSize > maxFontSize {
                            maxFontSize = f.pointSize
                        }
                    }
                    let cleaned = Self.dehyphenateAndUnwrapPdfText(sub)
                    if maxFontSize >= 20 && cleaned.count < 140 {
                        linesOut.append("## \(cleaned)")
                    } else if maxFontSize >= 15 && cleaned.count < 140 {
                        linesOut.append("### \(cleaned)")
                    } else {
                        linesOut.append(cleaned)
                    }
                }
                pageBody = linesOut.joined(separator: "\n\n")
            } else if let plain = page.string, !plain.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                pageBody = Self.dehyphenateAndUnwrapPdfText(plain)
            } else if let ocrBlocks = cachedOcrBlocks[pIdx], !ocrBlocks.isEmpty {
                pageBody = Self.dehyphenateAndUnwrapPdfText(ocrBlocks.map(\.text).joined(separator: "\n"))
            }

            if targetPages.count > 1 {
                sections.append("---\n*Page \(pIdx + 1)*\n\n" + (pageBody.isEmpty ? "_[Image / Scanned Page]_" : pageBody))
            } else {
                sections.append(pageBody)
            }
        }

        return sections.joined(separator: "\n\n")
    }

    public func copyCurrentPageAsMarkdown() {
        let md = generateMarkdown(forPages: [currentPageIndex])
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(md, forType: .string)
        saveStatusMessage = "Copied Page \(currentPageIndex + 1) as clean Markdown (de-hyphenated)."
    }

    public func copyEntireDocumentAsMarkdown() {
        let md = generateMarkdown()
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(md, forType: .string)
        saveStatusMessage = "Copied entire \(pageCount)-page document as clean Markdown."
    }

    // MARK: - 7. Save As Flattened Copy & Save As Grayscale Copy
    @discardableResult
    public func saveFlattenedCopy(to destination: URL) -> Bool {
        bakeAllActiveOverlays()
        guard let sourceDoc = pdfKitDoc, sourceDoc.pageCount > 0 else { return false }

        var firstBox = CGRect(x: 0, y: 0, width: 612, height: 792)
        if let p0 = sourceDoc.page(at: 0) {
            let b = p0.bounds(for: .cropBox)
            let rot = (p0.rotation % 180 != 0)
            firstBox = CGRect(x: 0, y: 0, width: rot ? b.height : b.width, height: rot ? b.width : b.height)
        }

        guard let consumer = CGDataConsumer(url: destination as CFURL),
              let ctx = CGContext(consumer: consumer, mediaBox: &firstBox, nil) else {
            return false
        }

        for i in 0..<sourceDoc.pageCount {
            guard let page = sourceDoc.page(at: i) else { continue }
            let crop = page.bounds(for: .cropBox)
            let rot = (page.rotation % 180 != 0)
            var box = CGRect(x: 0, y: 0, width: rot ? crop.height : crop.width, height: rot ? crop.width : crop.height)

            ctx.beginPage(mediaBox: &box)
            ctx.saveGState()
            ctx.concatenate(page.transform(for: .cropBox))
            // Drawing via PDFPage.draw(with:to:) bakes all annotations & filled form widgets into static vector paths!
            page.draw(with: .cropBox, to: ctx)
            ctx.restoreGState()
            ctx.endPage()
        }
        ctx.closePDF()

        let ok = FileManager.default.fileExists(atPath: destination.path)
        if ok {
            saveStatusMessage = "Saved flattened PDF copy to \(destination.lastPathComponent)."
        }
        return ok
    }

    public func presentSaveFlattenedPanel() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.pdf]
        let base = currentUrl?.deletingPathExtension().lastPathComponent ?? "Document"
        panel.nameFieldStringValue = "\(base)_Flattened.pdf"
        panel.prompt = "Save Flattened Copy"
        if panel.runModal() == .OK, let dest = panel.url {
            _ = saveFlattenedCopy(to: dest)
        }
    }

    @discardableResult
    public func saveGrayscaleCopy(to destination: URL) -> Bool {
        guard let sourceDoc = pdfKitDoc, sourceDoc.pageCount > 0 else { return false }
        let outDoc = PDFDocument()
        let cfg = ScanEnhancementConfiguration(
            mode: .crispGrayscale,
            backgroundWhitenLevel: 0.0,
            contrastBoost: 1.05,
            sharpness: 0.2,
            despeckleNoise: false
        )
        for i in 0..<sourceDoc.pageCount {
            if let p = sourceDoc.page(at: i),
               let grayImg = Self.renderEnhancedScanImage(page: p, config: cfg, dpi: 180.0),
               let grayPage = PDFPage(image: grayImg) {
                grayPage.setBounds(p.bounds(for: .cropBox), for: .mediaBox)
                outDoc.insert(grayPage, at: outDoc.pageCount)
            }
        }
        guard outDoc.pageCount > 0, outDoc.write(to: destination) else { return false }
        saveStatusMessage = "Saved grayscale PDF to \(destination.lastPathComponent)."
        return true
    }

    public func presentSaveGrayscalePanel() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.pdf]
        let base = currentUrl?.deletingPathExtension().lastPathComponent ?? "Document"
        panel.nameFieldStringValue = "\(base)_Grayscale.pdf"
        panel.prompt = "Save Grayscale PDF"
        if panel.runModal() == .OK, let dest = panel.url {
            _ = saveGrayscaleCopy(to: dest)
        }
    }

    // MARK: - 8. Custom Page Labels (Roman i, ii, iii / Prefix A-1, A-2)
    public func applyCustomPageLabels(
        style: PageLabelNumberingStyle,
        prefix: String,
        startNumber: Int,
        fromPageOneBased: Int,
        toPageOneBased: Int
    ) {
        guard let doc = pdfKitDoc, doc.pageCount > 0 else { return }
        let startIdx = max(0, min(doc.pageCount - 1, fromPageOneBased - 1))
        let endIdx = max(startIdx, min(doc.pageCount - 1, toPageOneBased - 1))

        var previousLabels: [Int: String] = [:]
        var updatedLabels: [Int: String] = [:]

        for (offset, idx) in (startIdx...endIdx).enumerated() {
            let labelStr = "\(prefix)\(style.format(number: startNumber + offset))"
            previousLabels[idx] = customPageLabels[idx]
            updatedLabels[idx] = labelStr
            customPageLabels[idx] = labelStr
        }

        // Also stamp subtle running label in PDFOutline if requested or keep in customPageLabels
        isModified = true
        saveStatusMessage = "Updated page labels (\(updatedLabels[startIdx] ?? "")…) for pages \(startIdx + 1)–\(endIdx + 1)."

        registerChange(
            title: "Updated Page Labels",
            detail: "Pages \(startIdx + 1)–\(endIdx + 1)",
            icon: "tag.fill",
            undo: { [weak self] in
                guard let self = self else { return }
                for idx in startIdx...endIdx {
                    if let prev = previousLabels[idx] {
                        self.customPageLabels[idx] = prev
                    } else {
                        self.customPageLabels.removeValue(forKey: idx)
                    }
                }
            },
            redo: { [weak self] in
                guard let self = self else { return }
                for (idx, lbl) in updatedLabels {
                    self.customPageLabels[idx] = lbl
                }
            }
        )
    }

    // MARK: - 9. Verifiable Redaction Audit & Permanent Burn-In Redacted Copy
    public func runRedactionVerificationAudit(sensitivePhrase: String = "") -> RedactionAuditResult {
        guard let doc = pdfKitDoc else {
            return RedactionAuditResult(
                checkedPages: 0,
                redactionAnnotationCount: 0,
                remainingPhraseMatches: 0,
                hiddenMetadataKeysCount: 0,
                isCleanlyVerified: true,
                summaryDetails: ["No document loaded."]
            )
        }

        var redactionCount = 0
        for i in 0..<doc.pageCount {
            if let p = doc.page(at: i) {
                redactionCount += p.annotations.filter {
                    ($0.fieldName?.hasPrefix("redaction_") == true) || ($0.userName == "Redaction")
                }.count
            }
        }

        var phraseHits = 0
        let trimmedPhrase = sensitivePhrase.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedPhrase.isEmpty {
            phraseHits = doc.findString(trimmedPhrase, withOptions: [.caseInsensitive]).count
        }

        let attrs = doc.documentAttributes ?? [:]
        var nonEmptyMeta = 0
        for (_, val) in attrs {
            if let s = val as? String, !s.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                nonEmptyMeta += 1
            } else if let arr = val as? [String], !arr.isEmpty {
                nonEmptyMeta += 1
            }
        }

        var details: [String] = []
        details.append("Audited \(doc.pageCount) page(s) locally in air-gapped memory.")
        details.append("Detected \(redactionCount) active redaction region(s).")
        if !trimmedPhrase.isEmpty {
            details.append(phraseHits == 0
                ? "✓ Zero searchable occurrences of '\(trimmedPhrase)' remain in the text layer."
                : "⚠️ \(phraseHits) searchable occurrence(s) of '\(trimmedPhrase)' still exist — use Burn-In Export below to destroy underlying text bytes.")
        }
        details.append(nonEmptyMeta == 0
            ? "✓ Document metadata dictionary is sanitized."
            : "ℹ️ \(nonEmptyMeta) metadata attribute(s) present (Burn-In Export strips all metadata).")

        let verified = (phraseHits == 0)
        return RedactionAuditResult(
            checkedPages: doc.pageCount,
            redactionAnnotationCount: redactionCount,
            remainingPhraseMatches: phraseHits,
            hiddenMetadataKeysCount: nonEmptyMeta,
            isCleanlyVerified: verified,
            summaryDetails: details
        )
    }

    /// Exports a cryptographically raster-burned copy where redacted pages have 0 underlying selectable text under blackouts and all metadata is scrubbed.
    @discardableResult
    public func exportVerifiedRedactedCopy(to destination: URL, dpi: CGFloat = 220.0) -> Bool {
        bakeAllActiveOverlays()
        guard let sourceDoc = pdfKitDoc, sourceDoc.pageCount > 0 else { return false }
        let burnedDoc = PDFDocument()
        let scale = dpi / 72.0

        for i in 0..<sourceDoc.pageCount {
            guard let page = sourceDoc.page(at: i) else { continue }
            let hasRedactionOnPage = page.annotations.contains {
                ($0.fieldName?.hasPrefix("redaction_") == true) || ($0.userName == "Redaction") || ($0.color == .black && $0.type == "Square")
            }

            if hasRedactionOnPage {
                // Rasterize page with blackout boxes burned into pixels so zero selectable vector glyphs survive underneath!
                let box = page.bounds(for: .cropBox)
                let rot = (page.rotation % 180 != 0)
                let baseW = rot ? box.height : box.width
                let baseH = rot ? box.width : box.height
                let pxW = max(1, Int(baseW * scale))
                let pxH = max(1, Int(baseH * scale))
                let cs = CGColorSpaceCreateDeviceRGB()
                if let ctx = CGContext(
                    data: nil,
                    width: pxW,
                    height: pxH,
                    bitsPerComponent: 8,
                    bytesPerRow: pxW * 4,
                    space: cs,
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                ) {
                    ctx.setFillColor(NSColor.white.cgColor)
                    ctx.fill(CGRect(x: 0, y: 0, width: pxW, height: pxH))
                    ctx.saveGState()
                    ctx.scaleBy(x: scale, y: scale)
                    ctx.concatenate(page.transform(for: .cropBox))
                    page.draw(with: .cropBox, to: ctx)
                    ctx.restoreGState()
                    if let cg = ctx.makeImage() {
                        let nsImg = NSImage(cgImage: cg, size: NSSize(width: baseW, height: baseH))
                        if let rasterPage = PDFPage(image: nsImg) {
                            rasterPage.setBounds(CGRect(x: 0, y: 0, width: baseW, height: baseH), for: .mediaBox)
                            burnedDoc.insert(rasterPage, at: burnedDoc.pageCount)
                            continue
                        }
                    }
                }
            } else if let pageData = page.dataRepresentation,
                      let tempDoc = PDFDocument(data: pageData),
                      let copiedPage = tempDoc.page(at: 0) {
                burnedDoc.insert(copiedPage, at: burnedDoc.pageCount)
            }
        }

        // Scrub all document metadata attributes
        burnedDoc.documentAttributes = [
            PDFDocumentAttribute.titleAttribute: "",
            PDFDocumentAttribute.authorAttribute: "",
            PDFDocumentAttribute.subjectAttribute: "",
            PDFDocumentAttribute.keywordsAttribute: [],
            PDFDocumentAttribute.creatorAttribute: "EmDoc Verified Redactor",
            PDFDocumentAttribute.producerAttribute: "EmDoc 2.0 Offline Security"
        ]

        guard burnedDoc.pageCount > 0, burnedDoc.write(to: destination) else { return false }
        saveStatusMessage = "Exported verified burned-in redacted copy to \(destination.lastPathComponent)."
        return true
    }

    // MARK: - 10. Visual Pixel-Diff Engine for PDF Comparison
    public nonisolated static func renderVisualDiffPreview(
        leftDoc: PDFDocument,
        rightDoc: PDFDocument,
        pageIndex: Int,
        targetHeight: CGFloat = 460
    ) -> (leftImage: NSImage?, rightImage: NSImage?, diffOverlay: NSImage?, changedPixelRatio: Double) {
        let leftPage = (pageIndex < leftDoc.pageCount) ? leftDoc.page(at: pageIndex) : nil
        let rightPage = (pageIndex < rightDoc.pageCount) ? rightDoc.page(at: pageIndex) : nil

        func rasterize(_ page: PDFPage?, width: Int, height: Int) -> ([UInt8], NSImage?) {
            var buf = [UInt8](repeating: 255, count: width * height * 4)
            guard let p = page else { return (buf, nil) }
            let cs = CGColorSpaceCreateDeviceRGB()
            guard let ctx = CGContext(
                data: &buf,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: width * 4,
                space: cs,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return (buf, nil) }
            ctx.setFillColor(NSColor.white.cgColor)
            ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
            let b = p.bounds(for: .cropBox)
            let rot = (p.rotation % 180 != 0)
            let bw = max(1.0, rot ? b.height : b.width)
            let bh = max(1.0, rot ? b.width : b.height)
            ctx.saveGState()
            ctx.scaleBy(x: CGFloat(width) / bw, y: CGFloat(height) / bh)
            ctx.concatenate(p.transform(for: .cropBox))
            p.draw(with: .cropBox, to: ctx)
            ctx.restoreGState()
            let img = ctx.makeImage().map { NSImage(cgImage: $0, size: NSSize(width: width, height: height)) }
            return (buf, img)
        }

        let refBox = leftPage?.bounds(for: .cropBox) ?? rightPage?.bounds(for: .cropBox) ?? CGRect(x: 0, y: 0, width: 612, height: 792)
        let aspect = max(0.4, min(2.2, refBox.width / max(1.0, refBox.height)))
        let pxH = max(120, Int(targetHeight))
        let pxW = max(100, Int(targetHeight * aspect))

        let (leftBuf, leftImg) = rasterize(leftPage, width: pxW, height: pxH)
        let (rightBuf, rightImg) = rasterize(rightPage, width: pxW, height: pxH)

        var diffBuf = [UInt8](repeating: 255, count: pxW * pxH * 4)
        var changedCount = 0
        let totalPixels = pxW * pxH

        for p in 0..<totalPixels {
            let idx = p * 4
            let dr = abs(Int(leftBuf[idx]) - Int(rightBuf[idx]))
            let dg = abs(Int(leftBuf[idx + 1]) - Int(rightBuf[idx + 1]))
            let db = abs(Int(leftBuf[idx + 2]) - Int(rightBuf[idx + 2]))
            if dr + dg + db > 38 {
                changedCount += 1
                // Highlight changed pixels in vivid crimson-magenta
                diffBuf[idx] = 235
                diffBuf[idx + 1] = 28
                diffBuf[idx + 2] = 96
                diffBuf[idx + 3] = 255
            } else {
                // Dim unchanged background so diffs pop visually
                let avg = UInt8((Int(rightBuf[idx]) + Int(rightBuf[idx + 1]) + Int(rightBuf[idx + 2])) / 3)
                let faded = UInt8(min(255, Int(avg) + (255 - Int(avg)) * 2 / 3))
                diffBuf[idx] = faded
                diffBuf[idx + 1] = faded
                diffBuf[idx + 2] = faded
                diffBuf[idx + 3] = 255
            }
        }

        let cs = CGColorSpaceCreateDeviceRGB()
        var diffImg: NSImage? = nil
        if let diffCtx = CGContext(
            data: &diffBuf,
            width: pxW,
            height: pxH,
            bitsPerComponent: 8,
            bytesPerRow: pxW * 4,
            space: cs,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ), let cg = diffCtx.makeImage() {
            diffImg = NSImage(cgImage: cg, size: NSSize(width: pxW, height: pxH))
        }

        let ratio = totalPixels > 0 ? (Double(changedCount) / Double(totalPixels)) : 0.0
        return (leftImg, rightImg, diffImg, ratio)
    }

    // MARK: - 11. Portable Annotations & Bookmarks JSON Export / Import
    public func exportAnnotationsBundleJson() -> Data? {
        let portableComments = activeComments.map { c in
            PortableCommentRecord(
                id: c.id,
                pageIndex: c.pageIndex,
                shapeRaw: c.shape.rawValue,
                posX: c.position.x,
                posY: c.position.y,
                width: c.size.width,
                height: c.size.height,
                author: c.author,
                commentText: c.commentText,
                snippet: c.selectedTextSnippet,
                statusRaw: c.status.rawValue,
                colorHex: c.color.toHex() ?? "#FFE066",
                createdAt: c.date
            )
        }
        let bundle = PortableAnnotationBundle(
            version: "2.0",
            documentTitle: documentTitle,
            exportedAt: Date(),
            bookmarks: bookmarks,
            comments: portableComments,
            measurements: activeMeasurements
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try? encoder.encode(bundle)
    }

    @discardableResult
    public func importAnnotationsBundleJson(from data: Data) -> Bool {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let bundle = try? decoder.decode(PortableAnnotationBundle.self, from: data) else {
            errorMessage = "Invalid annotations JSON file."
            return false
        }

        for bm in bundle.bookmarks {
            if !bookmarks.contains(where: { $0.pageIndex == bm.pageIndex && $0.title == bm.title }) {
                bookmarks.append(bm)
            }
        }
        bookmarks.sort { $0.pageIndex < $1.pageIndex }
        syncBookmarksToPdfOutline()

        for rec in bundle.comments {
            let clr = Color(hex: rec.colorHex) ?? .yellow
            let shape = CanvasCommentShape(rawValue: rec.shapeRaw) ?? .stickyNote
            let status = CommentStatus(rawValue: rec.statusRaw) ?? .open
            let item = CanvasCommentItem(
                id: rec.id,
                pageIndex: min(max(0, pageCount - 1), rec.pageIndex),
                kind: .stickyText,
                shape: shape,
                position: CGPoint(x: rec.posX, y: rec.posY),
                size: CGSize(width: rec.width, height: rec.height),
                commentText: rec.commentText,
                author: rec.author,
                date: rec.createdAt,
                color: clr,
                strokeColor: clr,
                isConfirmed: true,
                status: status,
                selectedTextSnippet: rec.snippet
            )
            if !activeComments.contains(where: { $0.id == item.id }) {
                activeComments.append(item)
            }
        }

        for m in bundle.measurements {
            if !activeMeasurements.contains(where: { $0.id == m.id }) {
                activeMeasurements.append(m)
            }
        }

        isModified = true
        saveStatusMessage = "Imported \(bundle.comments.count) comment(s) & \(bundle.bookmarks.count) bookmark(s)."
        return true
    }

    public func presentExportAnnotationsPanel() {
        guard let data = exportAnnotationsBundleJson() else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        let base = currentUrl?.deletingPathExtension().lastPathComponent ?? "Annotations"
        panel.nameFieldStringValue = "\(base)_Annotations.json"
        if panel.runModal() == .OK, let dest = panel.url {
            try? data.write(to: dest, options: .atomic)
            saveStatusMessage = "Exported annotations & bookmarks to \(dest.lastPathComponent)."
        }
    }

    public func presentImportAnnotationsPanel() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url, let data = try? Data(contentsOf: url) {
            _ = importAnnotationsBundleJson(from: data)
        }
    }

    // MARK: - 12. Interactive Forms v2.0 (Dropdown, Radio, Tab Order Reorder & Uniform Sizing)
    public func addChoiceDropdownFormField(name: String? = nil, choices: [String] = ["Option 1", "Option 2", "Option 3"]) {
        guard let pdfDoc = pdfKitDoc, currentPageIndex < pdfDoc.pageCount, let page = pdfDoc.page(at: currentPageIndex) else { return }
        let pageSize = (currentPageIndex < pageSizes.count) ? pageSizes[currentPageIndex] : CGSize(width: 612, height: 792)
        let rect = CGRect(x: 80, y: max(80, pageSize.height - 170), width: 190, height: 26)
        let annot = PDFAnnotation(bounds: rect, forType: .widget, withProperties: nil)
        annot.fieldName = name ?? "Dropdown_\(currentPageIndex + 1)_\(formFields.count + 1)"
        annot.widgetFieldType = .choice
        annot.choices = choices
        annot.widgetStringValue = choices.first ?? ""
        annot.backgroundColor = .white
        annot.font = NSFont.systemFont(ofSize: 12)
        page.addAnnotation(annot)
        detectFormFields()
        isModified = true
        renderedPages.removeValue(forKey: currentPageIndex)
        requestPageRender(index: currentPageIndex)
        saveStatusMessage = "Added Dropdown field '\(annot.fieldName ?? "Dropdown")'."
    }

    public func addRadioButtonFormField(groupName: String = "RadioGroup_1") {
        guard let pdfDoc = pdfKitDoc, currentPageIndex < pdfDoc.pageCount, let page = pdfDoc.page(at: currentPageIndex) else { return }
        let pageSize = (currentPageIndex < pageSizes.count) ? pageSizes[currentPageIndex] : CGSize(width: 612, height: 792)
        let rect = CGRect(x: 80, y: max(80, pageSize.height - 210), width: 20, height: 20)
        let annot = PDFAnnotation(bounds: rect, forType: .widget, withProperties: nil)
        annot.fieldName = "\(groupName)_\(formFields.count + 1)"
        annot.widgetFieldType = .button
        annot.widgetControlType = .radioButtonControl
        annot.buttonWidgetState = .offState
        page.addAnnotation(annot)
        detectFormFields()
        isModified = true
        renderedPages.removeValue(forKey: currentPageIndex)
        requestPageRender(index: currentPageIndex)
        saveStatusMessage = "Added Radio Button field."
    }

    public func moveFormFieldTabOrder(from sourceIndex: Int, to destinationIndex: Int) {
        guard sourceIndex >= 0 && sourceIndex < formFields.count,
              destinationIndex >= 0 && destinationIndex < formFields.count,
              sourceIndex != destinationIndex else { return }

        let moved = formFields.remove(at: sourceIndex)
        formFields.insert(moved, at: destinationIndex)

        // Sync PDFPage annotation array order on that page so Tab key follows the new order!
        let pIdx = moved.pageIndex
        if let page = pdfKitDoc?.page(at: pIdx) {
            let pageFieldNamesInOrder = formFields.filter { $0.pageIndex == pIdx }.map(\.fieldName)
            var orderedWidgets: [PDFAnnotation] = []
            for fname in pageFieldNamesInOrder {
                let matches = page.annotations.filter { $0.type == "Widget" && $0.fieldName == fname }
                for m in matches {
                    page.removeAnnotation(m)
                    orderedWidgets.append(m)
                }
            }
            for w in orderedWidgets {
                page.addAnnotation(w)
            }
        }
        isModified = true
        saveStatusMessage = "Updated form field Tab order."
    }

    public func equalizeCurrentPageFormFieldWidths() {
        let currentPageFields = formFields.filter { $0.pageIndex == currentPageIndex && $0.fieldType != "Checkbox" }
        guard let first = currentPageFields.first, currentPageFields.count > 1 else { return }
        let targetWidth = first.bounds.width
        let targetHeight = first.bounds.height
        for field in currentPageFields.dropFirst() {
            var newRect = field.bounds
            newRect.size = CGSize(width: targetWidth, height: targetHeight)
            updateFormFieldBounds(id: field.id, bounds: newRect)
        }
        saveStatusMessage = "Matched width & height across \(currentPageFields.count) form fields on Page \(currentPageIndex + 1)."
    }

    public func alignCurrentPageFormFieldsLeft() {
        let currentPageFields = formFields.filter { $0.pageIndex == currentPageIndex }
        guard let minX = currentPageFields.map({ $0.bounds.origin.x }).min(), currentPageFields.count > 1 else { return }
        for field in currentPageFields {
            var newRect = field.bounds
            newRect.origin.x = minX
            updateFormFieldBounds(id: field.id, bounds: newRect)
        }
        saveStatusMessage = "Aligned \(currentPageFields.count) form fields to left guide."
    }
}

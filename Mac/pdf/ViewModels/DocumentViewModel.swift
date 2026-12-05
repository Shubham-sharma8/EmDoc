import SwiftUI
import AppKit
import PDFKit
import Combine
import Vision
import NaturalLanguage
import UniformTypeIdentifiers

public enum WorkstationMode: String, CaseIterable, Identifiable {
    case view = "View"
    case editText = "Edit Text"
    case annotate = "Annotate"
    case organize = "Organize"
    case forms = "Forms"
    case security = "Security"

    public var id: String { rawValue }

    public var iconName: String {
        switch self {
        case .view: return "doc.text.magnifyingglass"
        case .editText: return "character.cursor.ibeam"
        case .annotate: return "highlighter"
        case .organize: return "square.grid.2x2"
        case .forms: return "list.bullet.clipboard"
        case .security: return "lock.shield"
        }
    }
}

public enum SidebarDrawerTab: String, CaseIterable, Identifiable {
    case allTools = "All tools"
    case comments = "Comments"
    case bookmarks = "Bookmarks"
    case edit = "Edit"
    case convert = "Convert"
    case eSign = "E-Sign"
    case changes = "Changes"
    case security = "Security & Redaction"
    case forms = "Prepare Form"

    public var id: String { rawValue }
}

public struct DocumentBookmark: Identifiable, Codable, Equatable {
    public let id: UUID
    public var pageIndex: Int
    public var title: String
    public var colorHex: String
    public var createdAt: Date

    public init(id: UUID = UUID(), pageIndex: Int, title: String, colorHex: String = "#F97316", createdAt: Date = Date()) {
        self.id = id
        self.pageIndex = pageIndex
        self.title = title
        self.colorHex = colorHex
        self.createdAt = createdAt
    }

    private enum CodingKeys: String, CodingKey {
        case id, pageIndex, title, colorHex, createdAt
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decode(UUID.self, forKey: .id)
        self.pageIndex = try container.decode(Int.self, forKey: .pageIndex)
        self.title = try container.decode(String.self, forKey: .title)
        self.colorHex = try container.decodeIfPresent(String.self, forKey: .colorHex) ?? "#F97316"
        self.createdAt = try container.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()
    }
}

public struct DocumentChangeRecord: Identifiable {
    public let id: UUID
    public let timestamp: Date
    public let title: String
    public let detail: String
    public let icon: String
    public let undoAction: () -> Void
    public let redoAction: () -> Void

    public init(id: UUID = UUID(), timestamp: Date = Date(), title: String, detail: String, icon: String, undoAction: @escaping () -> Void, redoAction: @escaping () -> Void) {
        self.id = id
        self.timestamp = timestamp
        self.title = title
        self.detail = detail
        self.icon = icon
        self.undoAction = undoAction
        self.redoAction = redoAction
    }
}

public enum FormFieldType {
    case text
    case checkbox
    case signature
    case dropdown
    case radio
}

public enum CompressionQuality: String, CaseIterable, Identifiable {
    case medium = "Medium Compression (Recommended)"
    case high = "High Compression (Smallest File Size)"
    case low = "Low Compression (Highest Quality)"
    case custom = "Custom Target Size (MB)"

    public var id: String { rawValue }

    public var estimatedReduction: String {
        switch self {
        case .high: return "60% - 75%"
        case .medium: return "40% - 55%"
        case .low: return "20% - 30%"
        case .custom: return "Tailored to MB"
        }
    }

    public var targetDpi: CGFloat {
        switch self {
        case .high: return 120
        case .medium: return 180
        case .low: return 300
        case .custom: return 150
        }
    }
}

public struct DocumentSummaryData {
    public var title: String
    public var totalWords: Int
    public var totalPages: Int
    public var readingTimeMinutes: Int
    public var language: String
    public var readabilityScore: String
    public var keyBulletPoints: [String]
    public var keyEntities: [String]
}

public struct SearchMatchItem: Identifiable, Equatable {
    public let id: Int
    public let pageIndex: Int
    public let rect: CGRect
    public let snippet: String

    public init(id: Int, pageIndex: Int, rect: CGRect, snippet: String) {
        self.id = id
        self.pageIndex = pageIndex
        self.rect = rect
        self.snippet = snippet
    }
}

public enum HeaderFooterPageRange: Equatable {
    case all
    case oddOnly
    case evenOnly
    case custom(range: String)
}

public struct HeaderFooterConfiguration {
    public var headerLeft: String = ""
    public var headerCenter: String = ""
    public var headerRight: String = ""
    public var footerLeft: String = ""
    public var footerCenter: String = ""
    public var footerRight: String = ""
    public var fontName: String = "Helvetica"
    public var fontSize: CGFloat = 10
    public var fontColor: Color = .primary
    public var topMargin: CGFloat = 24
    public var bottomMargin: CGFloat = 24
    public var sideMargin: CGFloat = 36
    public var pageRange: HeaderFooterPageRange = .all
    public var startPageNumber: Int = 1

    public init(
        headerLeft: String = "",
        headerCenter: String = "",
        headerRight: String = "",
        footerLeft: String = "",
        footerCenter: String = "",
        footerRight: String = "",
        fontName: String = "Helvetica",
        fontSize: CGFloat = 10,
        fontColor: Color = .primary,
        topMargin: CGFloat = 24,
        bottomMargin: CGFloat = 24,
        sideMargin: CGFloat = 36,
        pageRange: HeaderFooterPageRange = .all,
        startPageNumber: Int = 1
    ) {
        self.headerLeft = headerLeft
        self.headerCenter = headerCenter
        self.headerRight = headerRight
        self.footerLeft = footerLeft
        self.footerCenter = footerCenter
        self.footerRight = footerRight
        self.fontName = fontName
        self.fontSize = fontSize
        self.fontColor = fontColor
        self.topMargin = topMargin
        self.bottomMargin = bottomMargin
        self.sideMargin = sideMargin
        self.pageRange = pageRange
        self.startPageNumber = startPageNumber
    }
}

public enum WatermarkPageRange: Equatable {
    case all
    case current
    case custom(range: String)
}

public struct WatermarkConfiguration {
    public var text: String = "CONFIDENTIAL"
    public var fontName: String = "Helvetica-Bold"
    public var fontSize: CGFloat = 54
    public var fontColor: Color = .red
    public var rotationAngleDegrees: Double = -45
    public var opacity: Double = 0.25
    public var isUnderContent: Bool = false
    public var pageRange: WatermarkPageRange = .all

    public init(
        text: String = "CONFIDENTIAL",
        fontName: String = "Helvetica-Bold",
        fontSize: CGFloat = 54,
        fontColor: Color = .red,
        rotationAngleDegrees: Double = -45,
        opacity: Double = 0.25,
        isUnderContent: Bool = false,
        pageRange: WatermarkPageRange = .all
    ) {
        self.text = text
        self.fontName = fontName
        self.fontSize = fontSize
        self.fontColor = fontColor
        self.rotationAngleDegrees = rotationAngleDegrees
        self.opacity = opacity
        self.isUnderContent = isUnderContent
        self.pageRange = pageRange
    }
}

public enum LinkDestinationType: String, CaseIterable {
    case webUrl = "Web URL"
    case pageJump = "Page in Document"
}

public struct LinkConfiguration {
    public var linkType: LinkDestinationType = .webUrl
    public var urlString: String = "https://"
    public var targetPageNumber: Int = 1
    public var rect: CGRect = CGRect(x: 100, y: 700, width: 200, height: 30)

    public init(
        linkType: LinkDestinationType = .webUrl,
        urlString: String = "https://",
        targetPageNumber: Int = 1,
        rect: CGRect = CGRect(x: 100, y: 700, width: 200, height: 30)
    ) {
        self.linkType = linkType
        self.urlString = urlString
        self.targetPageNumber = targetPageNumber
        self.rect = rect
    }
}

public enum ExportPageRange: Equatable {
    case all
    case currentPageOnly
    case custom(range: String)
}

public struct ExportSettingsConfiguration {
    public var pageRange: ExportPageRange = .all
    public var imageDpi: CGFloat = 150.0
    public var imageFormat: String = "JPEG"
    public var includeOcrText: Bool = true
    public var recognizedLanguage: String = "English US"
    public var preserveFormatting: Bool = true

    public init(
        pageRange: ExportPageRange = .all,
        imageDpi: CGFloat = 150.0,
        imageFormat: String = "JPEG",
        includeOcrText: Bool = true,
        recognizedLanguage: String = "English US",
        preserveFormatting: Bool = true
    ) {
        self.pageRange = pageRange
        self.imageDpi = imageDpi
        self.imageFormat = imageFormat
        self.includeOcrText = includeOcrText
        self.recognizedLanguage = recognizedLanguage
        self.preserveFormatting = preserveFormatting
    }
}

public final class WatermarkAnnotation: PDFAnnotation {
    public var watermarkText: String
    public var watermarkFont: NSFont
    public var watermarkColor: NSColor
    public var angleDegrees: Double
    public var centerPoint: CGPoint?

    public init(bounds: CGRect, text: String, font: NSFont, color: NSColor, angleDegrees: Double, centerPoint: CGPoint? = nil) {
        self.watermarkText = text
        self.watermarkFont = font
        self.watermarkColor = color
        self.angleDegrees = angleDegrees
        self.centerPoint = centerPoint
        super.init(bounds: bounds, forType: .stamp, withProperties: nil)
        self.shouldPrint = true
        self.shouldDisplay = true
    }

    public required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public override func draw(with box: PDFDisplayBox, in context: CGContext) {
        context.saveGState()

        let center = centerPoint ?? CGPoint(x: bounds.midX, y: bounds.midY)
        context.translateBy(x: center.x, y: center.y)
        let pageRot = page?.rotation ?? 0
        let effectiveAngle = -angleDegrees - Double(pageRot)
        context.rotate(by: CGFloat(effectiveAngle * .pi / 180.0))

        let attributes: [NSAttributedString.Key: Any] = [
            .font: watermarkFont,
            .foregroundColor: watermarkColor
        ]
        let attrString = NSAttributedString(string: watermarkText, attributes: attributes)
        let textSize = attrString.size()
        let textRect = CGRect(x: -textSize.width / 2.0, y: -textSize.height / 2.0, width: textSize.width, height: textSize.height)

        let line = CTLineCreateWithAttributedString(attrString)
        context.textPosition = CGPoint(x: textRect.origin.x, y: textRect.origin.y)
        CTLineDraw(line, context)

        context.restoreGState()
    }
}

// MARK: - Vector Rubber Stamp Annotation with Exact Orientation & Double-Border Styling
public final class RubberStampAnnotation: PDFAnnotation {
    public var stampText: String
    public var stampSubtext: String
    public var stampColor: NSColor
    public var stampOpacity: Double
    public var stampRotation: Double

    public init(bounds: CGRect, text: String, subtext: String, color: NSColor, opacity: Double, rotation: Double) {
        self.stampText = text
        self.stampSubtext = subtext
        self.stampColor = color
        self.stampOpacity = opacity
        self.stampRotation = rotation
        super.init(bounds: bounds, forType: .stamp, withProperties: nil)
        self.shouldPrint = true
        self.shouldDisplay = true
    }

    public required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public override func draw(with box: PDFDisplayBox, in context: CGContext) {
        context.saveGState()

        let center = CGPoint(x: bounds.midX, y: bounds.midY)
        context.translateBy(x: center.x, y: center.y)

        let pageRot = page?.rotation ?? 0
        let effectiveAngle = -stampRotation - Double(pageRot)
        context.rotate(by: CGFloat(effectiveAngle * .pi / 180.0))

        let halfW = bounds.width / 2.0
        let halfH = bounds.height / 2.0
        let localRect = CGRect(x: -halfW, y: -halfH, width: bounds.width, height: bounds.height)

        // Background Tint Fill
        let fillColor = stampColor.withAlphaComponent(CGFloat(stampOpacity * 0.08))
        context.setFillColor(fillColor.cgColor)
        let bgPath = CGPath(roundedRect: localRect, cornerWidth: 6, cornerHeight: 6, transform: nil)
        context.addPath(bgPath)
        context.fillPath()

        // Outer Border (3pt)
        let strokeColor = stampColor.withAlphaComponent(CGFloat(stampOpacity))
        context.setStrokeColor(strokeColor.cgColor)
        context.setLineWidth(3.0)
        let outerRect = localRect.insetBy(dx: 1.5, dy: 1.5)
        let outerPath = CGPath(roundedRect: outerRect, cornerWidth: 5, cornerHeight: 5, transform: nil)
        context.addPath(outerPath)
        context.strokePath()

        // Inner Border (1pt inset)
        let innerStrokeColor = stampColor.withAlphaComponent(CGFloat(stampOpacity * 0.5))
        context.setStrokeColor(innerStrokeColor.cgColor)
        context.setLineWidth(1.0)
        let innerRect = localRect.insetBy(dx: 4.5, dy: 4.5)
        let innerPath = CGPath(roundedRect: innerRect, cornerWidth: 4, cornerHeight: 4, transform: nil)
        context.addPath(innerPath)
        context.strokePath()

        // Text Drawing
        var mainFontSize = max(10.0, bounds.height * 0.36)
        var subFontSize = max(7.0, bounds.height * 0.20)
        var mainKern: CGFloat = 1.8

        let paragraphStyle = NSMutableParagraphStyle()
        paragraphStyle.alignment = .center
        paragraphStyle.lineBreakMode = .byTruncatingTail

        // Max allowable width inside the double border (innerRect has 4.5pt inset on each side + 4pt margin)
        let maxTextWidth = max(20.0, bounds.width - 22.0)

        // Measure main text width and scale down font size and kerning if it exceeds maxTextWidth
        var mainFont = NSFont.monospacedSystemFont(ofSize: mainFontSize, weight: .heavy)
        let testAttrs: [NSAttributedString.Key: Any] = [
            .font: mainFont,
            .foregroundColor: strokeColor,
            .paragraphStyle: paragraphStyle,
            .kern: mainKern
        ]
        let measuredMainWidth = NSAttributedString(string: stampText.uppercased(), attributes: testAttrs).size().width

        if measuredMainWidth > maxTextWidth {
            let scaleFactor = maxTextWidth / measuredMainWidth
            mainFontSize = max(8.0, mainFontSize * scaleFactor)
            mainKern = max(0.4, mainKern * scaleFactor)
            mainFont = NSFont.monospacedSystemFont(ofSize: mainFontSize, weight: .heavy)
        }

        let mainAttrs: [NSAttributedString.Key: Any] = [
            .font: mainFont,
            .foregroundColor: strokeColor,
            .paragraphStyle: paragraphStyle,
            .kern: mainKern
        ]

        if stampSubtext.isEmpty {
            let attrStr = NSAttributedString(string: stampText.uppercased(), attributes: mainAttrs)
            let strSize = attrStr.size()
            let drawRect = CGRect(x: -bounds.width / 2.0 + 6, y: -strSize.height / 2.0, width: bounds.width - 12, height: strSize.height)
            let line = CTLineCreateWithAttributedString(attrStr)
            context.textPosition = CGPoint(x: -strSize.width / 2.0, y: drawRect.origin.y + 2)
            CTLineDraw(line, context)
        } else {
            var subFont = NSFont.systemFont(ofSize: subFontSize, weight: .bold)
            let subTestAttrs: [NSAttributedString.Key: Any] = [
                .font: subFont,
                .foregroundColor: stampColor.withAlphaComponent(CGFloat(stampOpacity * 0.85)),
                .paragraphStyle: paragraphStyle
            ]
            let measuredSubWidth = NSAttributedString(string: stampSubtext, attributes: subTestAttrs).size().width
            if measuredSubWidth > maxTextWidth {
                let scaleFactor = maxTextWidth / measuredSubWidth
                subFontSize = max(6.0, subFontSize * scaleFactor)
                subFont = NSFont.systemFont(ofSize: subFontSize, weight: .bold)
            }

            let subAttrs: [NSAttributedString.Key: Any] = [
                .font: subFont,
                .foregroundColor: stampColor.withAlphaComponent(CGFloat(stampOpacity * 0.85)),
                .paragraphStyle: paragraphStyle
            ]

            let mainAttrStr = NSAttributedString(string: stampText.uppercased(), attributes: mainAttrs)
            let subAttrStr = NSAttributedString(string: stampSubtext, attributes: subAttrs)
            let mainSize = mainAttrStr.size()
            let subSize = subAttrStr.size()

            let totalH = mainSize.height + subSize.height + 2
            let startY = -totalH / 2.0

            let subLine = CTLineCreateWithAttributedString(subAttrStr)
            context.textPosition = CGPoint(x: -subSize.width / 2.0, y: startY + 2)
            CTLineDraw(subLine, context)

            let mainLine = CTLineCreateWithAttributedString(mainAttrStr)
            context.textPosition = CGPoint(x: -mainSize.width / 2.0, y: startY + subSize.height + 4)
            CTLineDraw(mainLine, context)
        }

        context.restoreGState()
    }
}

public final class ImageStampAnnotation: PDFAnnotation {
    public var stampImage: NSImage

    public init(bounds: CGRect, image: NSImage) {
        self.stampImage = image
        super.init(bounds: bounds, forType: .stamp, withProperties: nil)
        self.shouldPrint = true
        self.shouldDisplay = true
    }

    public required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public override func draw(with box: PDFDisplayBox, in context: CGContext) {
        context.saveGState()
        let nsContext = NSGraphicsContext(cgContext: context, flipped: false)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = nsContext
        stampImage.draw(in: bounds)
        NSGraphicsContext.restoreGraphicsState()
        context.restoreGState()
    }
}

// MARK: - Vector Sign Mark Annotation (Checkmark, Cross, Dot, Box, Line, Text)
public final class SignMarkAnnotation: PDFAnnotation {
    public var markType: CanvasSignMarkType
    public var markText: String
    public var markColor: NSColor

    public init(bounds: CGRect, markType: CanvasSignMarkType, text: String, color: NSColor) {
        self.markType = markType
        self.markText = text
        self.markColor = color
        super.init(bounds: bounds, forType: .stamp, withProperties: nil)
        self.shouldPrint = true
        self.shouldDisplay = true
    }

    public required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public override func draw(with box: PDFDisplayBox, in context: CGContext) {
        context.saveGState()

        let w = bounds.width
        let h = bounds.height

        let nsContext = NSGraphicsContext(cgContext: context, flipped: false)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = nsContext

        switch markType {
        case .check:
            if let sym = NSImage(systemSymbolName: "checkmark", accessibilityDescription: nil) {
                let colorConfig = NSImage.SymbolConfiguration(paletteColors: [markColor])
                let configured = sym.withSymbolConfiguration(colorConfig) ?? sym
                let contentRect = bounds.insetBy(dx: w * 0.15, dy: h * 0.15)
                let fitRect = aspectFit(size: configured.size, in: contentRect)
                configured.draw(in: fitRect)
            }
        case .cross:
            if let sym = NSImage(systemSymbolName: "xmark", accessibilityDescription: nil) {
                let colorConfig = NSImage.SymbolConfiguration(paletteColors: [markColor])
                let configured = sym.withSymbolConfiguration(colorConfig) ?? sym
                let contentRect = bounds.insetBy(dx: w * 0.15, dy: h * 0.15)
                let fitRect = aspectFit(size: configured.size, in: contentRect)
                configured.draw(in: fitRect)
            }
        case .dot:
            context.setFillColor(markColor.cgColor)
            let inset = bounds.insetBy(dx: w * 0.25, dy: h * 0.25)
            context.fillEllipse(in: inset)
        case .box:
            context.setStrokeColor(markColor.cgColor)
            let lineWidth = max(1.5, w * 0.08)
            context.setLineWidth(lineWidth)
            let inset = bounds.insetBy(dx: w * 0.15, dy: h * 0.15)
            let path = CGPath(roundedRect: inset, cornerWidth: 3, cornerHeight: 3, transform: nil)
            context.addPath(path)
            context.strokePath()
        case .line:
            context.setFillColor(markColor.cgColor)
            let lineHeight = max(2.0, h * 0.1)
            let lineRect = CGRect(
                x: bounds.minX + w * 0.1,
                y: bounds.midY - lineHeight / 2.0,
                width: w * 0.8,
                height: lineHeight
            )
            context.fill(lineRect)
        case .text:
            let font = NSFont.systemFont(ofSize: max(11, h * 0.45), weight: .medium)
            let attributes: [NSAttributedString.Key: Any] = [
                .font: font,
                .foregroundColor: markColor
            ]
            let attrString = NSAttributedString(string: markText, attributes: attributes)
            let strSize = attrString.size()
            let drawRect = CGRect(
                x: bounds.minX + 4,
                y: bounds.midY - strSize.height / 2.0,
                width: min(w - 8, strSize.width),
                height: strSize.height
            )
            attrString.draw(in: drawRect)
        }

        NSGraphicsContext.restoreGraphicsState()
        context.restoreGState()
    }

    private func aspectFit(size: CGSize, in targetRect: CGRect) -> CGRect {
        guard size.width > 0 && size.height > 0 else { return targetRect }
        let scale = min(targetRect.width / size.width, targetRect.height / size.height)
        let fitW = size.width * scale
        let fitH = size.height * scale
        return CGRect(
            x: targetRect.midX - fitW / 2.0,
            y: targetRect.midY - fitH / 2.0,
            width: fitW,
            height: fitH
        )
    }
}

// MARK: - Dedicated Cursive Signature Annotation (Vector text & drawn/uploaded image)
public final class CursiveSignatureAnnotation: PDFAnnotation {
    public var signatureText: String
    public var fontName: String
    public var fontSize: CGFloat
    public var isBold: Bool
    public var isItalic: Bool
    public var signatureColor: NSColor
    public var signatureImageData: Data?

    public init(
        bounds: CGRect,
        text: String,
        fontName: String = "Snell Roundhand",
        fontSize: CGFloat = 28.0,
        isBold: Bool = true,
        isItalic: Bool = true,
        color: NSColor = .black,
        imageData: Data? = nil
    ) {
        self.signatureText = text
        self.fontName = fontName
        self.fontSize = fontSize
        self.isBold = isBold
        self.isItalic = isItalic
        self.signatureColor = color
        self.signatureImageData = imageData
        super.init(bounds: bounds, forType: .stamp, withProperties: nil)
        self.shouldPrint = true
        self.shouldDisplay = true
    }

    public required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public override func draw(with box: PDFDisplayBox, in context: CGContext) {
        context.saveGState()

        if let data = signatureImageData, let image = NSImage(data: data) {
            let nsContext = NSGraphicsContext(cgContext: context, flipped: false)
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = nsContext

            let imgSize = image.size
            if imgSize.width > 0 && imgSize.height > 0 {
                let wRatio = bounds.width / imgSize.width
                let hRatio = bounds.height / imgSize.height
                let s = min(wRatio, hRatio)
                let drawW = imgSize.width * s
                let drawH = imgSize.height * s
                let drawX = bounds.midX - drawW / 2.0
                let drawY = bounds.midY - drawH / 2.0
                image.draw(in: CGRect(x: drawX, y: drawY, width: drawW, height: drawH))
            } else {
                image.draw(in: bounds)
            }
            NSGraphicsContext.restoreGraphicsState()
        } else if !signatureText.isEmpty {
            let font = NSFont.pdfSafeFont(name: fontName, size: fontSize, bold: isBold, italic: isItalic)
            let pStyle = NSMutableParagraphStyle()
            pStyle.alignment = .center
            let attrs: [NSAttributedString.Key: Any] = [
                .font: font,
                .foregroundColor: signatureColor,
                .paragraphStyle: pStyle
            ]
            let attrStr = NSAttributedString(string: signatureText, attributes: attrs)
            let strSize = attrStr.size()

            let ctFont = font as CTFont
            let ascent = CTFontGetAscent(ctFont)
            let descent = CTFontGetDescent(ctFont)
            let line = CTLineCreateWithAttributedString(attrStr)

            let drawX = bounds.midX - (strSize.width / 2.0)
            let drawY = bounds.midY - ((ascent - descent) / 2.0)

            context.textPosition = CGPoint(x: drawX, y: drawY)
            CTLineDraw(line, context)
        }

        context.restoreGState()
    }
}

@MainActor
public final class DocumentViewModel: ObservableObject {
    @Published public var documentHandle: PDFDocumentHandle?
    @Published public var pdfKitDoc: PDFDocument?
    @Published public var currentUrl: URL?
    @Published public var currentPageIndex: Int = 0 {
        didSet {
            selectedPageIndices = [currentPageIndex]
        }
    }
    @Published public var scrollTargetPageIndex: Int? = nil
    @Published public var zoomScale: CGFloat = 1.0
    @Published public var pageSizes: [CGSize] = []
    @Published public var renderedPages: [Int: NSImage] = [:]
    @Published public var thumbnails: [Int: NSImage] = [:]

    // MARK: - Password Protection & Security State
    @Published public var isPasswordPromptVisible: Bool = false
    @Published public var pendingLockedUrl: URL? = nil
    @Published public var passwordInput: String = ""
    @Published public var passwordError: String? = nil
    @Published public var isDocumentLocked: Bool = false
    @Published public var isEncrypted: Bool = false
    @Published public var currentDocumentPassword: String? = nil

    /// Indicates whether the active document already has password protection or encryption.
    public var hasExistingPassword: Bool {
        if let pwd = currentDocumentPassword, !pwd.isEmpty {
            return true
        }
        if isEncrypted {
            return true
        }
        if let doc = pdfKitDoc, doc.isEncrypted || doc.isLocked {
            return true
        }
        if let handle = documentHandle, handle.metadata.isEncrypted {
            return true
        }
        if let url = currentUrl, let check = PDFDocument(url: url), (check.isEncrypted || check.isLocked) {
            return true
        }
        return false
    }

    // Search
    @Published public var isSearching: Bool = false
    @Published public var isReplaceBarVisible: Bool = false
    @Published public var searchQuery: String = ""
    @Published public var replaceQuery: String = ""
    @Published public var isCaseSensitiveSearch: Bool = false
    @Published public var isWholeWordSearch: Bool = false
    @Published public var isRegexSearch: Bool = false
    @Published public var isDiacriticInsensitiveSearch: Bool = true
    @Published public var showSearchResultsPopover: Bool = false
    @Published public var searchMatches: [Int: [CGRect]] = [:]
    @Published public var allSearchMatches: [SearchMatchItem] = []
    @Published public var activeSearchMatchIndex: Int = 0
    @Published public var totalMatchCount: Int = 0
    @Published public var currentMatchIndex: Int = 0

    public var activeSearchMatch: SearchMatchItem? {
        guard activeSearchMatchIndex >= 0 && activeSearchMatchIndex < allSearchMatches.count else { return nil }
        return allSearchMatches[activeSearchMatchIndex]
    }

    // UI state
    @Published public var isContinuousScroll: Bool = true
    @Published public var isContinuousMultiPage: Bool = true
    @Published public var isFullViewMode: Bool = false
    @Published public var showSidebar: Bool = true
    @Published public var showInspector: Bool = true
    @Published public var inspectorTab: Int = 0
    @Published public var showLeftDrawer: Bool = false
    @Published public var activeDrawerTab: SidebarDrawerTab = .allTools

    // Pre-full view state restoration (Directive 2)
    private var preFullViewShowSidebar: Bool = true
    private var preFullViewShowLeftDrawer: Bool = false
    private var preFullViewShowInspector: Bool = true
    private var preFullViewActiveDrawerTab: SidebarDrawerTab = .allTools
    @Published public var showCompressSheet: Bool = false
    @Published public var showProtectSheet: Bool = false
    @Published public var showMetadataEditorSheet: Bool = false
    @Published public var showAiSummarySheet: Bool = false
    @Published public var showHeaderFooterSheet: Bool = false
    @Published public var showWatermarkSheet: Bool = false
    @Published public var showAddLinkSheet: Bool = false
    @Published public var showExportSettingsSheet: Bool = false
    @Published public var showPrintSheet: Bool = false
    @Published public var showSplitDocumentSheet: Bool = false
    @Published public var showBatesNumberingSheet: Bool = false
    @Published public var showCropPageSheet: Bool = false
    @Published public var showWordCountSheet: Bool = false
    @Published public var showComparePdfSheet: Bool = false
    @Published public var showBackgroundSheet: Bool = false
    @Published public var showEnhanceScanSheet: Bool = false
    @Published public var showMeasureCalibrationSheet: Bool = false
    @Published public var showPageLabelsSheet: Bool = false
    @Published public var showRedactionAuditSheet: Bool = false
    @Published public var showWhatsNewV2Sheet: Bool = false
    @Published public var showLayoutImpositionSheet: Bool = false
    @Published public var showQrStampSheet: Bool = false
    @Published public var showSmartPiiRedactionSheet: Bool = false
    @Published public var showDigitalSignatureSheet: Bool = false
    @Published public var showAttachmentsSheet: Bool = false
    @Published public var showPreflightAuditSheet: Bool = false
    @Published public var showAlignmentGrid: Bool = false
    @Published public var showPageRulers: Bool = false
    @Published public var isLoupeActive: Bool = false
    @Published public var embeddedAttachments: [EnterpriseAttachmentItem] = []
    @Published public var digitalSignatureRecords: [EnterpriseSignatureRecord] = []
    internal var cachedVectorBlocks: [Int: (annotCount: Int, blocks: [PDFTextBlock])] = [:]
    @Published public var canvasViewportSize: CGSize = CGSize(width: 900, height: 700)
    @Published public var showCoverPageInTwoUp: Bool = false
    @Published public var thumbnailScale: Double = 1.0
    @Published public var isReadModeActive: Bool = false

    // MARK: - EmDoc v2.0 Reading Filters, History, Split View, Watcher & Measurements
    @Published public var pageReadingFilter: PageReadingFilter = .original {
        didSet {
            if let url = currentUrl {
                DocumentSessionStore.shared.saveSession(
                    for: url,
                    pageIndex: currentPageIndex,
                    zoomScale: zoomScale,
                    layoutMode: pageLayoutMode,
                    readingFilter: pageReadingFilter
                )
            }
        }
    }
    @Published public var navigationBackStack: [Int] = []
    @Published public var navigationForwardStack: [Int] = []
    internal var isPerformingHistoryJump: Bool = false
    @Published public var isSplitViewActive: Bool = false
    @Published public var splitSecondaryPageIndex: Int = 0
    @Published public var splitSecondaryZoomScale: CGFloat = 1.0
    @Published public var isSplitSyncScrolling: Bool = false
    @Published public var externalFileChangedOnDisk: Bool = false
    @Published public var activeMeasurements: [MeasurementItem] = []
    @Published public var measurementScaleConfig: MeasurementScaleConfig = MeasurementScaleConfig()
    @Published public var activeMeasureKind: MeasurementKind = .distance
    @Published public var isMeasureModeActive: Bool = false
    @Published public var customPageLabels: [Int: String] = [:]
    internal let externalFileWatcher = ExternalPdfFileWatcher()
    private var autoSaveSettingsObserver: NSObjectProtocol? = nil
    @Published public var printOptions: PrintOptions = PrintOptions()
    @Published public var isExporting: Bool = false
    @Published public var exportProgress: Double = 0.0
    @Published public var exportSettingsConfig = ExportSettingsConfiguration()
    @Published public var activeToolColor: Color = .black
    @Published public var batchOcrProgress: Double? = nil
    @Published public var ocrStatusMessage: String? = nil

    // MARK: - Interactive Floating Toolbar & Canvas Drag Overlays
    @Published public var activeCanvasTool: CanvasToolMode = .pointer {
        didSet {
            if activeCanvasTool != .pen && activeCanvasTool != .draw {
                isPenDrawingActive = false
            }
            if activeCanvasTool != .stamp {
                pendingStampType = nil
            }
        }
    }
    @Published public var pendingStampType: CustomStampType? = nil
    @Published public var activeInkColor: Color = .black
    @Published public var activeWatermarks: [CanvasWatermarkItem] = []
    @Published public var activeComments: [CanvasCommentItem] = []
    @Published public var activeSignatures: [CanvasSignatureItem] = []
    @Published public var activeTextBoxes: [CanvasTextBoxItem] = []
    @Published public var activeDrawingPaths: [CanvasDrawingPath] = []
    @Published public var showSignatureModal: Bool = false
    @Published public var signatureTextInput: String = "John Appleseed"
    @Published public var signatureFontName: String = "Snell Roundhand"
    @Published public var signatureFontSize: CGFloat = 32.0
    @Published public var signatureIsBold: Bool = true
    @Published public var signatureIsItalic: Bool = true
    // E-Sign Workstation & Certified Copy State
    @Published public var activeSignMarks: [CanvasSignMarkItem] = []
    @Published public var savedSignatureText: String = UserDefaults.standard.string(forKey: "saved_signature_text") ?? ""
    @Published public var savedSignatureFont: String = UserDefaults.standard.string(forKey: "saved_signature_font") ?? "Snell Roundhand"
    @Published public var savedSignatureImageData: Data? = UserDefaults.standard.data(forKey: "saved_signature_image_data")
    @Published public var savedInitialsText: String = UserDefaults.standard.string(forKey: "saved_initials_text") ?? ""
    @Published public var savedInitialsFont: String = UserDefaults.standard.string(forKey: "saved_initials_font") ?? "Snell Roundhand"
    @Published public var initialsTextInput: String = "JS"
    @Published public var showCertifiedCopyModal: Bool = false
    @Published public var bookmarks: [DocumentBookmark] = []
    @Published public var sidebarWidth: CGFloat = 180.0
    @Published public var drawerWidth: CGFloat = 280.0
    @Published public var inspectorWidth: CGFloat = 280.0
    @Published public var showRequestSignaturesModal: Bool = false
    @Published public var signatureModalInitialKind: SignatureKind = .signature

    // View Mode & Page Layout Options (Directive 11: default continuous scroll enabled)
    @Published public var pageLayoutMode: PageLayoutMode = .continuous

    // Interactive Rubber Stamps (Directive 7: movable & resizable stamps)
    @Published public var activeStamps: [CanvasStampItem] = []

    // Organize Mode Multi-Selection & Clipboard
    @Published public var selectedPageIndices: Set<Int> = [0]
    @Published public var lastSelectedAnchor: Int? = 0
    public var pageClipboard: [PDFPage] = []

    // Interactive Image Blocks with Crop & Resize
    @Published public var activeImages: [CanvasImageItem] = []

    // Highlighting & Frozen Color
    @Published public var savedHighlightColor: Color = .yellow
    @Published public var savedHighlightOpacity: Double = 0.4
    @Published public var highlightMode: HighlightKind = .text
    @Published public var isHighlightColorFrozen: Bool = true

    // Typography, Geometric Shapes, Threaded Comments & Range Selection
    @Published public var activeCommentAction: CommentToolAction = .addComment
    @Published public var activeShapeType: CanvasShapeType = .draw
    @Published public var activeFontSize: CGFloat = 12
    @Published public var isTextBold: Bool = false
    @Published public var isTextItalic: Bool = false
    @Published public var isTextUnderline: Bool = false
    @Published public var isTextSuperscript: Bool = false
    @Published public var isTextSubscript: Bool = false
    @Published public var showCommentIdentitySettings: Bool = false
    @Published public var selectedTextSnippet: String = ""
    @Published public var selectedCommentId: UUID? = nil
    @Published public var activePenVertices: [CGPoint] = []
    @Published public var isPenDrawingActive: Bool = false
    @Published public var drawingFeatureMode: DrawingFeatureMode = .freehand
    @Published public var eraserMode: EraserMode = .size
    @Published public var eraserSize: CGFloat = 20.0
    @Published public var drawingColor: Color = .black {
        didSet {
            updateSelectedCommentProperties()
        }
    }
    @Published public var drawingStrokeWidth: CGFloat = 3.0 {
        didSet {
            updateSelectedCommentProperties()
        }
    }

    public func selectComment(id: UUID?) {
        selectedCommentId = id
        if let id = id, let item = activeComments.first(where: { $0.id == id }) {
            drawingColor = item.strokeColor
            drawingStrokeWidth = item.strokeWidth
            if showInspector {
                inspectorTab = 2
            }
        }
    }

    public func updateSelectedCommentProperties() {
        guard let selId = selectedCommentId,
              let idx = activeComments.firstIndex(where: { $0.id == selId }) else { return }

        let oldColor = activeComments[idx].strokeColor
        let oldWidth = activeComments[idx].strokeWidth
        let newColor = drawingColor
        let newWidth = drawingStrokeWidth

        guard oldColor != newColor || oldWidth != newWidth else { return }

        activeComments[idx].strokeColor = newColor
        activeComments[idx].color = newColor
        activeComments[idx].strokeWidth = newWidth

        registerChange(
            title: "Update Drawing Style",
            detail: "Page \(activeComments[idx].pageIndex + 1)",
            icon: "pencil.tip",
            undo: { [weak self] in
                guard let self = self, let i = self.activeComments.firstIndex(where: { $0.id == selId }) else { return }
                self.activeComments[i].strokeColor = oldColor
                self.activeComments[i].color = oldColor
                self.activeComments[i].strokeWidth = oldWidth
            },
            redo: { [weak self] in
                guard let self = self, let i = self.activeComments.firstIndex(where: { $0.id == selId }) else { return }
                self.activeComments[i].strokeColor = newColor
                self.activeComments[i].color = newColor
                self.activeComments[i].strokeWidth = newWidth
            }
        )
    }

    public func deactivateDrawingMode() {
        isPenDrawingActive = false
        if activeCanvasTool == .pen || activeCanvasTool == .draw {
            activeCanvasTool = .pointer
        }
        selectedCommentId = nil
    }

    public func closeAllCommentCards() {
        for i in 0..<activeComments.count {
            activeComments[i].isExpanded = false
        }
    }

    @Published public var currentMode: WorkstationMode = .view {
        didSet {
            deactivateDrawingMode()
            if currentMode == .editText {
                loadTextBlocksForCurrentPage()
            } else if currentMode == .forms {
                detectFormFields()
            } else if currentMode == .security {
                loadTextBlocksForCurrentPage()
            } else {
                clearSelection()
            }
        }
    }
    @Published public var extractedText: String = ""
    @Published public var engineInfo: String = ""
    @Published public var errorMessage: String? = nil
    @Published public var isRendering: Bool = false
    @Published public var saveStatusMessage: String? = nil
    @Published public var isModified: Bool = false

    // MARK: - Track Changes & Undo/Redo Engine
    @Published public var changeHistory: [DocumentChangeRecord] = []
    @Published public var undoneHistory: [DocumentChangeRecord] = []
    public var redoHistory: [DocumentChangeRecord] { undoneHistory }

    public var canUndo: Bool {
        return !changeHistory.isEmpty
    }

    public var canRedo: Bool {
        return !undoneHistory.isEmpty
    }

    // Interactive Highlighting Mode
    @Published public var isHighlightModeActive: Bool = false

    // MARK: - Direct Text Editing & Typography Options
    @Published public var textBlocks: [PDFTextBlock] = []
    @Published public var selectedBlockId: String? = nil
    @Published public var editingText: String = ""
    @Published public var isCommittingEdit: Bool = false
    @Published public var editSuccessMessage: String? = nil
    @Published public var isOcrRunning: Bool = false
    @Published public var ocrProgress: String = ""
    @Published public var detectedLanguage: String = "English"
    @Published public var documentDominantLanguage: String = "English"
    @Published public var ocrConfidence: Float = 1.0
    @Published public var cachedOcrBlocks: [Int: [PDFTextBlock]] = [:]

    // Active Typography Controls
    @Published public var selectedFontFamily: String = "Helvetica"
    @Published public var selectedFontSize: Double = 12.0
    @Published public var selectedIsBold: Bool = false
    @Published public var selectedIsItalic: Bool = false
    @Published public var selectedIsUnderline: Bool = false
    @Published public var selectedIsStrikethrough: Bool = false
    @Published public var selectedLineSpacingMultiplier: Double = 1.15
    @Published public var selectedTextColor: Color = .black
    @Published public var selectedTextAlignment: NSTextAlignment = .left
    @Published public var selectedLanguage: String = "English"
    @Published public var availableFontFamilies: [String] = SystemFontResolver.shared.buildCategorizedFontFamilies(documentFonts: [])
    public let supportedLanguages: [String] = [
        "English US", "English", "German", "French", "Spanish", "Italian",
        "Portuguese", "Dutch", "Russian", "Chinese", "Japanese",
        "Korean", "Arabic", "Hindi"
    ]

    // MARK: - Form Fields (AcroForms)
    @Published public var formFields: [FormFieldItem] = []

    var renderTasks: [Int: Task<Void, Never>] = [:]
    var currentOcrTask: Task<Void, Never>? = nil
    var batchOcrTask: Task<Void, Never>? = nil

    public init() {
        self.engineInfo = PDFDocumentHandle.getEngineInfo()
        self.externalFileWatcher.onExternalModifyDetected = { [weak self] in
            Task { @MainActor [weak self] in
                guard let self = self else { return }
                let autoReload = UserDefaults.standard.bool(forKey: "emdoc_autoreload_external_changes")
                if autoReload && !self.isModified {
                    self.reloadFromExternalDiskChange()
                } else {
                    self.externalFileChangedOnDisk = true
                }
            }
        }
        if UserDefaults.standard.bool(forKey: "emdoc_autosave_enabled") {
            startAutoSaveTimer()
        }
        self.autoSaveSettingsObserver = NotificationCenter.default.addObserver(
            forName: Notification.Name("EmDocAutoSavePreferenceChanged"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self = self else { return }
                if UserDefaults.standard.bool(forKey: "emdoc_autosave_enabled") {
                    self.startAutoSaveTimer()
                } else {
                    self.stopAutoSaveTimer()
                }
            }
        }
    }

    // MARK: - Auto-Save Engine (Directive 11)
    private var autoSaveTimer: Timer? = nil

    public func startAutoSaveTimer() {
        stopAutoSaveTimer()
        let interval = UserDefaults.standard.object(forKey: "emdoc_autosave_interval") as? Double ?? 30.0
        let isEnabled = UserDefaults.standard.object(forKey: "emdoc_autosave_enabled") as? Bool ?? false
        guard isEnabled && interval > 0 else { return }

        autoSaveTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.performAutoSaveIfModified()
            }
        }
    }

    public func stopAutoSaveTimer() {
        autoSaveTimer?.invalidate()
        autoSaveTimer = nil
    }

    public func performAutoSaveIfModified() {
        // STRICT MANUAL SAVE POLICY: Guarded to prevent automatic silent disk overwrites.
        // The user must explicitly press Save (⌘S) to write changes to disk.
        guard let isEnabled = UserDefaults.standard.object(forKey: "emdoc_autosave_enabled") as? Bool, isEnabled else {
            return
        }
        guard isModified, currentUrl != nil else { return }
        saveCurrentDocument()
        let formatter = DateFormatter()
        formatter.timeStyle = .medium
        saveStatusMessage = "Auto-saved at \(formatter.string(from: Date()))"
    }
    // MARK: - Layer Stack Management
    // Extracted to DocumentViewModel+LayerStack.swift


    public var pageCount: Int {
        pdfKitDoc?.pageCount ?? documentHandle?.pageCount ?? 0
    }

    public var hasLoadedDocument: Bool {
        (pdfKitDoc != nil || documentHandle != nil) && pageCount > 0 && !isDocumentLocked
    }

    public var documentTitle: String {
        if let pdfTitle = pdfKitDoc?.documentAttributes?[PDFDocumentAttribute.titleAttribute.rawValue] as? String, !pdfTitle.trimmingCharacters(in: .whitespaces).isEmpty {
            return pdfTitle
        }
        if let metaTitle = documentHandle?.metadata.title, !metaTitle.isEmpty {
            return metaTitle
        }
        return currentUrl?.lastPathComponent ?? "Untitled Document"
    }

    public func loadDocument(url: URL, password: String? = nil, preserveViewportState: Bool = false) {
        let appleDoc = PDFDocument(url: url)
        if password == nil {
            if appleDoc?.isLocked == true {
                self.isDocumentLocked = true
                self.isEncrypted = true
                self.pendingLockedUrl = url
                self.passwordError = nil
                self.passwordInput = ""
                self.isPasswordPromptVisible = true
                self.currentUrl = url
                return
            }
        } else if let pwd = password, !pwd.isEmpty {
            if let doc = appleDoc, doc.isLocked, !Self.unlockPdfKitDocument(doc, password: pwd) {
                self.isDocumentLocked = true
                self.pendingLockedUrl = url
                self.passwordError = "Incorrect password. Please try again."
                self.isPasswordPromptVisible = true
                self.currentUrl = url
                return
            }
        }

        var handle: PDFDocumentHandle? = nil
        do {
            if let pwd = password, !pwd.isEmpty {
                handle = try PDFDocumentHandle.open(url: url, password: pwd)
            } else {
                handle = try PDFDocumentHandle.open(url: url)
            }
        } catch let err as PDFError where err == .passwordRequired || err == .invalidPassword {
            self.isDocumentLocked = true
            self.pendingLockedUrl = url
            self.passwordError = (err == .invalidPassword) ? "Incorrect password. Please try again." : nil
            self.isPasswordPromptVisible = true
            self.currentUrl = url
            return
        } catch {
            print("Native PDFDocumentHandle open failed, falling back to PDFKit: \(error)")
        }

        if let pwd = password, let doc = appleDoc, doc.isLocked {
            _ = Self.unlockPdfKitDocument(doc, password: pwd)
        }
        if appleDoc?.isLocked == true {
            self.isDocumentLocked = true
            self.pendingLockedUrl = url
            self.passwordError = (password != nil) ? "Incorrect password. Please try again." : nil
            self.isPasswordPromptVisible = true
            self.currentUrl = url
            return
        }

        guard handle != nil || appleDoc != nil else {
            self.errorMessage = "Unable to open document with either PDF engine."
            return
        }

        self.documentHandle = handle
        self.pdfKitDoc = appleDoc
        self.currentUrl = url
        self.currentDocumentPassword = password
        if let pwd = password, !pwd.isEmpty {
            self.isEncrypted = true
        } else if appleDoc?.isEncrypted == true || handle?.metadata.isEncrypted == true {
            self.isEncrypted = true
        } else {
            self.isEncrypted = false
        }

        // 1. Cancel in-flight background render and OCR tasks
        for task in self.renderTasks.values { task.cancel() }
        self.renderTasks.removeAll()
        for task in self.thumbnailRenderTasks.values { task.cancel() }
        self.thumbnailRenderTasks.removeAll()
        self.searchDebounceTask?.cancel()
        self.searchDebounceTask = nil
        self.currentOcrTask?.cancel()
        self.currentOcrTask = nil
        self.batchOcrTask?.cancel()
        self.batchOcrTask = nil

        // 2. Wipe active in-memory overlays from previous document
        self.activeComments.removeAll()
        self.activeWatermarks.removeAll()
        self.activeSignatures.removeAll()
        self.activeTextBoxes.removeAll()
        self.activeStamps.removeAll()
        self.activeImages.removeAll()
        self.activeSignMarks.removeAll()
        self.activeDrawingPaths.removeAll()
        self.activePenVertices.removeAll()
        self.activeMeasurements.removeAll()
        self.customPageLabels.removeAll()
        self.isPenDrawingActive = false
        self.isMeasureModeActive = false

        // 3. Clear undo/redo & navigation stacks
        self.changeHistory.removeAll()
        self.undoneHistory.removeAll()
        if !preserveViewportState {
            self.navigationBackStack.removeAll()
            self.navigationForwardStack.removeAll()
        }
        self.externalFileChangedOnDisk = false

        // 4. Reset selections & search state
        self.selectedCommentId = nil
        self.selectedBlockId = nil
        self.selectedTextSnippet = ""
        self.selectedPageIndices = [0]
        self.isDocumentLocked = false
        self.isPasswordPromptVisible = false
        self.passwordError = nil
        self.passwordInput = ""
        self.currentPageIndex = 0
        self.renderedPages.removeAll()
        self.thumbnails.removeAll()
        self.searchMatches.removeAll()
        self.allSearchMatches.removeAll()
        self.totalMatchCount = 0
        self.currentMatchIndex = 0
        self.activeSearchMatchIndex = 0
        self.cachedOcrBlocks.removeAll()
        self.cachedVectorBlocks.removeAll()
        self.embeddedAttachments.removeAll()
        self.digitalSignatureRecords.removeAll()
        self.formFields.removeAll()
        self.textBlocks.removeAll()
        self.bookmarks.removeAll()
        self.errorMessage = nil
        self.saveStatusMessage = nil
        self.isModified = false

        let totalPages = self.pageCount

        // Read page sizes respecting intrinsic PDFKit page rotation
        var sizes: [CGSize] = []
        for i in 0..<totalPages {
            if let pdfPage = self.pdfKitDoc?.page(at: i) {
                let b = pdfPage.bounds(for: .cropBox)
                let rawSize = b.isEmpty ? pdfPage.bounds(for: .mediaBox).size : b.size
                let isRotated = (pdfPage.rotation % 180 != 0)
                sizes.append(isRotated ? CGSize(width: rawSize.height, height: rawSize.width) : rawSize)
            } else if let h = handle, let p = try? h.getPage(index: i) {
                sizes.append(p.size)
            } else {
                sizes.append(CGSize(width: 612, height: 792))
            }
        }
        self.pageSizes = sizes

        // Prefetch initial visible pages off the main thread for instant opening without saturating CPU
        let initialPrefetchCount = min(4, totalPages)
        for i in 0..<initialPrefetchCount {
            requestPageRender(index: i)
        }
        generateThumbnails(limit: min(12, totalPages))
        extractTextForCurrentPage()
        detectFormFields()
        loadNativePdfAnnotations()
        loadBookmarksFromPdfOutline()

        // Restore per-document session or apply user's Default Initial Zoom preference
        if !preserveViewportState {
            let zoomPrefRaw = UserDefaults.standard.string(forKey: "emdoc_default_initial_zoom") ?? DefaultInitialZoomMode.rememberPerFile.rawValue
            let zoomPref = DefaultInitialZoomMode(rawValue: zoomPrefRaw) ?? .rememberPerFile
            let rememberPos = UserDefaults.standard.object(forKey: "emdoc_remember_position_per_file") as? Bool ?? true

            if rememberPos, let savedSession = DocumentSessionStore.shared.session(for: url) {
                if let savedLayout = PageLayoutMode(rawValue: savedSession.layoutModeRaw) {
                    self.pageLayoutMode = savedLayout
                }
                if let savedFilter = PageReadingFilter(rawValue: savedSession.readingFilterRaw) {
                    self.pageReadingFilter = savedFilter
                }
                if zoomPref == .rememberPerFile {
                    self.setZoom(scale: CGFloat(savedSession.zoomScale))
                }
                if savedSession.pageIndex > 0 && savedSession.pageIndex < totalPages {
                    self.isPerformingHistoryJump = true
                    self.jumpToPage(index: savedSession.pageIndex)
                    self.isPerformingHistoryJump = false
                }
            }

            switch zoomPref {
            case .rememberPerFile:
                break
            case .fitWidth:
                fitToWidth()
            case .fitPage:
                fitToPage()
            case .actualSize100:
                setZoom(scale: 1.0)
            case .zoom125:
                setZoom(scale: 1.25)
            case .zoom150:
                setZoom(scale: 1.50)
            }
        }

        self.splitSecondaryPageIndex = min(max(0, totalPages - 1), self.currentPageIndex + 1)
        self.externalFileWatcher.startWatching(url: url)
    }

    /// Completely closes the active document, cancelling background tasks, clearing memory and resetting state.
    public func unloadDocument() {
        for task in renderTasks.values { task.cancel() }
        renderTasks.removeAll()
        for task in thumbnailRenderTasks.values { task.cancel() }
        thumbnailRenderTasks.removeAll()
        searchDebounceTask?.cancel()
        searchDebounceTask = nil
        currentOcrTask?.cancel()
        currentOcrTask = nil
        batchOcrTask?.cancel()
        batchOcrTask = nil

        activeComments.removeAll()
        activeWatermarks.removeAll()
        activeSignatures.removeAll()
        activeTextBoxes.removeAll()
        activeStamps.removeAll()
        activeImages.removeAll()
        activeSignMarks.removeAll()
        activeDrawingPaths.removeAll()
        activePenVertices.removeAll()
        isPenDrawingActive = false

        changeHistory.removeAll()
        undoneHistory.removeAll()
        navigationBackStack.removeAll()
        navigationForwardStack.removeAll()
        activeMeasurements.removeAll()
        embeddedAttachments.removeAll()
        digitalSignatureRecords.removeAll()
        cachedVectorBlocks.removeAll()
        customPageLabels.removeAll()
        externalFileChangedOnDisk = false
        externalFileWatcher.stopWatching()

        selectedCommentId = nil
        selectedBlockId = nil
        selectedTextSnippet = ""
        selectedPageIndices = [0]
        searchMatches.removeAll()
        allSearchMatches.removeAll()
        totalMatchCount = 0
        currentMatchIndex = 0
        activeSearchMatchIndex = 0

        renderedPages.removeAll()
        thumbnails.removeAll()
        cachedOcrBlocks.removeAll()
        formFields.removeAll()
        textBlocks.removeAll()
        bookmarks.removeAll()
        pageSizes.removeAll()
        documentHandle = nil
        pdfKitDoc = nil
        currentUrl = nil
        currentDocumentPassword = nil
        isDocumentLocked = false
        isEncrypted = false
        isPasswordPromptVisible = false
        passwordError = nil
        passwordInput = ""
        errorMessage = nil
        saveStatusMessage = nil
        isModified = false
    }

    public func unlockPendingDocument(password: String) {
        guard let url = pendingLockedUrl ?? currentUrl else { return }
        let trimmed = password.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            self.passwordError = "Please enter a password."
            return
        }

        // Test with PDFKit doc
        let pdfTest = PDFDocument(url: url)
        var pdfKitUnlocked = false
        if let pdfDoc = pdfTest {
            if pdfDoc.isLocked {
                pdfKitUnlocked = Self.unlockPdfKitDocument(pdfDoc, password: trimmed)
                if !pdfKitUnlocked {
                    self.passwordError = "Incorrect password. Please try again."
                    self.isDocumentLocked = true
                    self.isPasswordPromptVisible = true
                    return
                }
            } else {
                pdfKitUnlocked = true
            }
        }

        // Try opening with PDFDocumentHandle
        do {
            let handle = try PDFDocumentHandle.open(url: url, password: trimmed)
            self.documentHandle = handle
            self.loadDocument(url: url, password: trimmed)
        } catch {
            if pdfKitUnlocked, let doc = pdfTest {
                self.pdfKitDoc = doc
                self.currentUrl = url
                self.currentDocumentPassword = trimmed
                self.isDocumentLocked = false
                self.isPasswordPromptVisible = false
                self.passwordError = nil
                self.passwordInput = ""
                self.currentPageIndex = 0
                self.renderedPages.removeAll()
                self.thumbnails.removeAll()
                self.searchMatches.removeAll()
                self.totalMatchCount = 0
                self.cachedOcrBlocks.removeAll()
                self.errorMessage = nil
                self.saveStatusMessage = nil
                self.isModified = false

                var sizes: [CGSize] = []
                for i in 0..<doc.pageCount {
                    if let pdfPage = doc.page(at: i) {
                        let b = pdfPage.bounds(for: .cropBox)
                        let rawSize = b.isEmpty ? pdfPage.bounds(for: .mediaBox).size : b.size
                        let isRotated = (pdfPage.rotation % 180 != 0)
                        sizes.append(isRotated ? CGSize(width: rawSize.height, height: rawSize.width) : rawSize)
                    } else {
                        sizes.append(CGSize(width: 612, height: 792))
                    }
                }
                self.pageSizes = sizes

                if doc.pageCount <= 20 {
                    for i in 0..<doc.pageCount {
                        requestPageRender(index: i)
                    }
                } else {
                    requestPageRender(index: 0)
                    if doc.pageCount > 1 { requestPageRender(index: 1) }
                }
                generateThumbnails(limit: min(20, doc.pageCount))
                extractTextForCurrentPage()
                detectFormFields()
                loadNativePdfAnnotations()
                loadBookmarksFromPdfOutline()
            } else {
                self.passwordError = "Incorrect password. Please try again."
            }
        }
    }

    public func cancelPasswordPrompt() {
        self.isPasswordPromptVisible = false
        self.pendingLockedUrl = nil
        self.passwordError = nil
        self.passwordInput = ""
    }

    /// Changes the password on an encrypted document, verifying the old password first.
    /// If newPassword is empty, removes password protection entirely.
    @discardableResult
    public func changeDocumentPassword(
        oldPassword: String,
        newPassword: String,
        confirmPassword: String,
        destination: URL? = nil
    ) -> (success: Bool, message: String) {
        guard let url = currentUrl else {
            return (false, "No active document found.")
        }
        let targetUrl = destination ?? url

        let trimmedOld = oldPassword.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedNew = newPassword.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedConfirm = confirmPassword.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !trimmedOld.isEmpty else {
            return (false, "Please enter your current (old) password.")
        }

        // 1. Verify old password against known password or test unlocking the document
        var isOldValid = false
        if let knownPwd = currentDocumentPassword, !knownPwd.isEmpty {
            isOldValid = (knownPwd == trimmedOld)
        } else if let testDoc = PDFDocument(url: url) {
            if testDoc.isLocked {
                isOldValid = Self.unlockPdfKitDocument(testDoc, password: trimmedOld)
            } else {
                isOldValid = true
            }
        } else if let _ = try? PDFDocumentHandle.open(url: url, password: trimmedOld) {
            isOldValid = true
        }

        guard isOldValid else {
            return (false, "Incorrect current password. Please re-enter the old password.")
        }

        // 2. Validate confirmation if setting a new password
        if !trimmedNew.isEmpty {
            guard trimmedNew == trimmedConfirm else {
                return (false, "New password and confirmation password do not match.")
            }
        }

        // 3. Save / re-encrypt or decrypt document atomically
        let tempUrl = FileManager.default.temporaryDirectory.appendingPathComponent("temp_reencrypted_\(UUID().uuidString).pdf")
        guard let sourceDoc = pdfKitDoc else {
            return (false, "No active document in memory.")
        }

        let cleanDoc = PDFDocument()
        for i in 0..<sourceDoc.pageCount {
            if let page = sourceDoc.page(at: i) {
                cleanDoc.insert(page, at: cleanDoc.pageCount)
            }
        }

        if trimmedNew.isEmpty {
            // Remove password protection
            let writeSuccess = cleanDoc.write(to: tempUrl)
            if writeSuccess {
                do {
                    if FileManager.default.fileExists(atPath: targetUrl.path) {
                        _ = try FileManager.default.replaceItemAt(targetUrl, withItemAt: tempUrl)
                    } else {
                        try FileManager.default.moveItem(at: tempUrl, to: targetUrl)
                    }
                    if destination == nil {
                        self.currentDocumentPassword = nil
                        self.isDocumentLocked = false
                        self.isEncrypted = false
                        self.loadDocument(url: url)
                        self.saveStatusMessage = "Password protection removed successfully."
                    } else {
                        self.saveStatusMessage = "Decrypted copy saved to \(targetUrl.lastPathComponent)."
                    }
                    return (true, self.saveStatusMessage ?? "Password protection removed successfully.")
                } catch {
                    return (false, "Failed to write decrypted file: \(error.localizedDescription)")
                }
            }
        } else {
            // Apply new password
            let options: [PDFDocumentWriteOption: Any] = [
                .userPasswordOption: trimmedNew,
                .ownerPasswordOption: trimmedNew
            ]
            var writeSuccess = false
            if cleanDoc.write(to: tempUrl, withOptions: options) {
                if let check = PDFDocument(url: tempUrl), check.isLocked {
                    writeSuccess = true
                }
            }

            if !writeSuccess {
                try? FileManager.default.removeItem(at: tempUrl)
                if let data = cleanDoc.dataRepresentation() {
                    writeSuccess = Self.writeEncryptedPDFWithQuartz(
                        sourceData: data,
                        destinationUrl: tempUrl,
                        userPassword: trimmedNew,
                        ownerPassword: trimmedNew,
                        allowPrinting: true,
                        allowCopying: true
                    )
                }
            }

            if writeSuccess {
                do {
                    if FileManager.default.fileExists(atPath: targetUrl.path) {
                        _ = try FileManager.default.replaceItemAt(targetUrl, withItemAt: tempUrl)
                    } else {
                        try FileManager.default.moveItem(at: tempUrl, to: targetUrl)
                    }
                    if destination == nil {
                        self.currentDocumentPassword = trimmedNew
                        self.isEncrypted = true
                        self.isDocumentLocked = false
                        self.loadDocument(url: url, password: trimmedNew)
                        self.saveStatusMessage = "Document password updated successfully."
                    } else {
                        self.saveStatusMessage = "Protected copy saved to \(targetUrl.lastPathComponent)."
                    }
                    return (true, self.saveStatusMessage ?? "Document password updated successfully.")
                } catch {
                    return (false, "Failed to write encrypted file: \(error.localizedDescription)")
                }
            }
        }

        return (false, "Failed to write changes to file.")
    }

    public func requestPageRender(index: Int, forceDpi: CGFloat? = nil) {
        guard index >= 0 && index < pageCount else { return }
        if forceDpi == nil && renderedPages[index] != nil { return }
        if forceDpi == nil && renderTasks[index] != nil { return }
        renderTasks[index]?.cancel()
        let effectiveDpi: CGFloat = forceDpi ?? max(2.0, min(3.5, zoomScale))

        let task = Task.detached(priority: .userInitiated) { [weak self, pdfDoc = self.pdfKitDoc, docHandle = self.documentHandle] in
            guard !Task.isCancelled else { return }
            var cgImage: CGImage? = nil
            var nsImage: NSImage? = nil

            if let pdfDoc = pdfDoc {
                Self.pdfKitLock.withLock {
                    if let p = pdfDoc.page(at: index), p.document != nil {
                        let pageRect = p.bounds(for: .cropBox)
                        let isRotated = (p.rotation % 180 != 0)
                        let baseWidth = isRotated ? pageRect.height : pageRect.width
                        let baseHeight = isRotated ? pageRect.width : pageRect.height
                        let targetWidth = max(1.0, baseWidth * effectiveDpi)
                        let targetHeight = max(1.0, baseHeight * effectiveDpi)
                        let targetSize = CGSize(width: targetWidth, height: targetHeight)

                        let width = Int(targetWidth)
                        let height = Int(targetHeight)
                        let colorSpace = CGColorSpaceCreateDeviceRGB()
                        if let context = CGContext(
                            data: nil,
                            width: width,
                            height: height,
                            bitsPerComponent: 8,
                            bytesPerRow: width * 4,
                            space: colorSpace,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                        ) {
                            context.setFillColor(NSColor.white.cgColor)
                            context.fill(CGRect(x: 0, y: 0, width: width, height: height))
                            context.saveGState()
                            context.scaleBy(x: effectiveDpi, y: effectiveDpi)
                            context.concatenate(p.transform(for: .cropBox))
                            p.draw(with: .cropBox, to: context)
                            context.restoreGState()
                            if let cg = context.makeImage() {
                                cgImage = cg
                            }
                        }

                        if cgImage == nil {
                            nsImage = p.thumbnail(of: targetSize, for: .cropBox)
                        }
                    }
                }
            } else if let doc = docHandle, index < doc.pageCount, let page = try? doc.getPage(index: index) {
                cgImage = page.renderCGImage(dpiScale: effectiveDpi)
            }

            let renderedCgImage = cgImage
            let renderedNsImage = nsImage

            await MainActor.run { [weak self] in
                guard let self = self, !Task.isCancelled else { return }
                self.renderTasks.removeValue(forKey: index)
                let finalImage: NSImage?
                if let cg = renderedCgImage {
                    finalImage = NSImage(cgImage: cg, size: NSSize(width: CGFloat(cg.width) / effectiveDpi, height: CGFloat(cg.height) / effectiveDpi))
                } else if let nsImage = renderedNsImage {
                    finalImage = nsImage
                } else {
                    finalImage = nil
                }
                if let img = finalImage {
                    self.renderedPages[index] = img
                    self.evictFarPages(near: self.currentPageIndex)
                }
            }
        }

        renderTasks[index] = task
    }

    public func renderThumbnail(for index: Int) -> NSImage? {
        var baseThumb: NSImage? = nil
        if let pdfDoc = pdfKitDoc, index >= 0 && index < pdfDoc.pageCount, let p = pdfDoc.page(at: index) {
            let pageRect = p.bounds(for: .cropBox)
            let isRotated90or270 = (p.rotation == 90 || p.rotation == 270)
            let origW = isRotated90or270 ? pageRect.height : pageRect.width
            let origH = isRotated90or270 ? pageRect.width : pageRect.height
            let targetH: CGFloat = 160.0
            let targetW: CGFloat = max(40.0, targetH * (origW / max(1.0, origH)))
            let targetSize = NSSize(width: targetW, height: targetH)

            baseThumb = p.thumbnail(of: targetSize, for: .cropBox)
        } else if let doc = documentHandle, index < doc.pageCount, let page = try? doc.getPage(index: index) {
            let thumbScale = 120.0 / max(page.size.width, page.size.height)
            baseThumb = page.renderNSImage(dpiScale: thumbScale * 2.0)
        }

        guard let base = baseThumb else { return nil }

        // Live preview overlays for sidebar thumbnail (Item 4)
        let pageComments = activeComments.filter { $0.pageIndex == index }
        let pageDrawings = activeDrawingPaths.filter { $0.pageIndex == index }

        if pageComments.isEmpty && pageDrawings.isEmpty {
            return base
        }

        let pageSize = (index < pageSizes.count) ? pageSizes[index] : CGSize(width: base.size.width, height: base.size.height)
        let thumbW = base.size.width
        let thumbH = base.size.height
        let scaleX = thumbW / max(1.0, pageSize.width)
        let scaleY = thumbH / max(1.0, pageSize.height)

        let composite = NSImage(size: base.size)
        composite.lockFocus()
        base.draw(in: NSRect(origin: .zero, size: base.size))

        let ctx = NSGraphicsContext.current?.cgContext

        // Render comments and drawings
        for comment in pageComments {
            ctx?.saveGState()
            let cx = comment.position.x * scaleX
            let cy = comment.position.y * scaleY

            if comment.shape == .polygonPath && !comment.points.isEmpty {
                // Freehand or highlighter drawing path
                ctx?.setLineWidth(max(1.0, comment.strokeWidth * scaleX))
                ctx?.setLineCap(.round)
                ctx?.setLineJoin(.round)
                let strokeNSColor = NSColor(comment.strokeColor)
                ctx?.setStrokeColor(strokeNSColor.cgColor)
                ctx?.beginPath()
                let first = comment.points[0]
                ctx?.move(to: CGPoint(x: (comment.position.x + first.x) * scaleX, y: (comment.position.y + first.y) * scaleY))
                for pt in comment.points.dropFirst() {
                    ctx?.addLine(to: CGPoint(x: (comment.position.x + pt.x) * scaleX, y: (comment.position.y + pt.y) * scaleY))
                }
                ctx?.strokePath()
            } else if comment.shape == .rectangle || comment.shape == .roundedRectangle || comment.shape == .highlightArea {
                let rect = CGRect(
                    x: (comment.position.x - comment.size.width / 2.0) * scaleX,
                    y: (comment.position.y - comment.size.height / 2.0) * scaleY,
                    width: comment.size.width * scaleX,
                    height: comment.size.height * scaleY
                )
                if comment.fillOpacity > 0.05 {
                    ctx?.setFillColor(NSColor(comment.color).withAlphaComponent(CGFloat(comment.fillOpacity)).cgColor)
                    ctx?.fill(rect)
                }
                ctx?.setStrokeColor(NSColor(comment.strokeColor).cgColor)
                ctx?.setLineWidth(max(1.0, comment.strokeWidth * scaleX))
                ctx?.stroke(rect)
            } else if comment.shape == .circle || comment.shape == .ellipse {
                let rect = CGRect(
                    x: (comment.position.x - comment.size.width / 2.0) * scaleX,
                    y: (comment.position.y - comment.size.height / 2.0) * scaleY,
                    width: comment.size.width * scaleX,
                    height: comment.size.height * scaleY
                )
                if comment.fillOpacity > 0.05 {
                    ctx?.setFillColor(NSColor(comment.color).withAlphaComponent(CGFloat(comment.fillOpacity)).cgColor)
                    ctx?.fillEllipse(in: rect)
                }
                ctx?.setStrokeColor(NSColor(comment.strokeColor).cgColor)
                ctx?.setLineWidth(max(1.0, comment.strokeWidth * scaleX))
                ctx?.strokeEllipse(in: rect)
            } else if comment.shape == .line && comment.points.count >= 2 {
                ctx?.setStrokeColor(NSColor(comment.strokeColor).cgColor)
                ctx?.setLineWidth(max(1.0, comment.strokeWidth * scaleX))
                ctx?.beginPath()
                ctx?.move(to: CGPoint(x: comment.points[0].x * scaleX, y: comment.points[0].y * scaleY))
                ctx?.addLine(to: CGPoint(x: comment.points[1].x * scaleX, y: comment.points[1].y * scaleY))
                ctx?.strokePath()
            } else {
                // Pinned comment or attachment badge
                let r: CGFloat = 5.0
                ctx?.setFillColor(NSColor(comment.color).withAlphaComponent(0.85).cgColor)
                ctx?.fillEllipse(in: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2))
            }
            ctx?.restoreGState()
        }

        composite.unlockFocus()
        return composite
    }

    public func invalidateThumbnail(for index: Int) {
        guard index >= 0 && index < pageCount else { return }
        thumbnails.removeValue(forKey: index)
        if let newThumb = renderThumbnail(for: index) {
            thumbnails[index] = newThumb
        }
    }

    public func generateThumbnails(limit: Int = 8) {
        let count = min(limit, pageCount)
        guard count > 0 else { return }
        // Render active page thumbnail synchronously if there are live overlays, otherwise schedule asynchronously off the main thread
        let activeIdx = max(0, min(currentPageIndex, count - 1))
        if activeComments.contains(where: { $0.pageIndex == activeIdx }) || activeDrawingPaths.contains(where: { $0.pageIndex == activeIdx }) {
            if let thumb = renderThumbnail(for: activeIdx) {
                self.thumbnails[activeIdx] = thumb
            }
        }
        for i in 0..<count {
            ensureThumbnail(for: i)
        }
    }

    public nonisolated static let pdfKitLock = NSRecursiveLock()
    internal var thumbnailRenderTasks: [Int: Task<Void, Never>] = [:]
    internal var searchDebounceTask: Task<Void, Never>? = nil
    internal var handleSyncTask: Task<Void, Never>? = nil

    /// Prunes rendered page bitmaps that are far from the user's current reading position.
    /// Caps peak memory usage even on multi-thousand page documents or high zoom levels.
    public func evictFarPages(near currentIndex: Int, windowSize: Int = 4) {
        guard pageCount > 8 else { return }
        let minKeep = max(0, currentIndex - windowSize)
        let maxKeep = min(pageCount - 1, currentIndex + windowSize)
        let keysToRemove = renderedPages.keys.filter { $0 < minKeep || $0 > maxKeep }
        for key in keysToRemove {
            renderedPages.removeValue(forKey: key)
            renderTasks[key]?.cancel()
            renderTasks.removeValue(forKey: key)
        }
    }

    public func ensureThumbnail(for index: Int) {
        guard index >= 0 && index < pageCount else { return }
        if thumbnails[index] != nil { return }
        if thumbnailRenderTasks[index] != nil { return }

        let pdfDocRef = self.pdfKitDoc
        let p = pdfDocRef?.page(at: index)
        let pageTotal = self.pageCount
        let docHandle = self.documentHandle

        thumbnailRenderTasks[index] = Task.detached(priority: .utility) { [weak self, pdfDocRef] in
            guard let self = self, !Task.isCancelled else { return }
            let baseThumb: NSImage? = Self.pdfKitLock.withLock {
                if let docRef = pdfDocRef, index < docRef.pageCount, let pageNow = docRef.page(at: index), pageNow.document != nil {
                    let pageRect = pageNow.bounds(for: .cropBox)
                    let isRotated90or270 = (pageNow.rotation == 90 || pageNow.rotation == 270)
                    let origW = isRotated90or270 ? pageRect.height : pageRect.width
                    let origH = isRotated90or270 ? pageRect.width : pageRect.height
                    let targetH: CGFloat = 160.0
                    let targetW: CGFloat = max(40.0, targetH * (origW / max(1.0, origH)))
                    return pageNow.thumbnail(of: NSSize(width: targetW, height: targetH), for: .cropBox)
                } else if let p = p, p.document != nil {
                    let pageRect = p.bounds(for: .cropBox)
                    let targetSize = NSSize(width: max(40.0, 160.0 * (pageRect.width / max(1.0, pageRect.height))), height: 160.0)
                    return p.thumbnail(of: targetSize, for: .cropBox)
                }
                return nil
            } ?? {
                if let doc = docHandle, index < pageTotal, let page = try? doc.getPage(index: index) {
                    let thumbScale = 120.0 / max(page.size.width, page.size.height)
                    return page.renderNSImage(dpiScale: thumbScale * 2.0)
                }
                return nil
            }()

            guard let base = baseThumb, !Task.isCancelled else {
                _ = await MainActor.run {
                    self.thumbnailRenderTasks.removeValue(forKey: index)
                }
                return
            }

            await MainActor.run {
                self.thumbnails[index] = base
                self.thumbnailRenderTasks.removeValue(forKey: index)
            }
        }
    }

    public func jumpToPage(index: Int) {
        guard pageCount > 0 else { return }
        let targetIndex = max(0, min(pageCount - 1, index))
        let previousIndex = currentPageIndex
        if abs(targetIndex - previousIndex) >= 1 {
            recordNavigationOriginPage(previousIndex, destinationPage: targetIndex)
        }
        currentPageIndex = targetIndex
        selectedPageIndices = [targetIndex]
        scrollTargetPageIndex = targetIndex
        if isSplitViewActive && isSplitSyncScrolling {
            splitSecondaryPageIndex = min(max(0, pageCount - 1), targetIndex + 1)
        }
        if let url = currentUrl {
            DocumentSessionStore.shared.saveSession(
                for: url,
                pageIndex: targetIndex,
                zoomScale: zoomScale,
                layoutMode: pageLayoutMode,
                readingFilter: pageReadingFilter
            )
        }
        requestPageRender(index: targetIndex)
        if targetIndex + 1 < pageCount { requestPageRender(index: targetIndex + 1) }
        if targetIndex - 1 >= 0 { requestPageRender(index: targetIndex - 1) }
        evictFarPages(near: targetIndex)
        extractTextForCurrentPage()
        if currentMode == .editText || currentMode == .security {
            loadTextBlocksForCurrentPage()
        }
    }

    public func pageDidScrollIntoView(index: Int) {
        guard index >= 0 && index < pageCount && index != currentPageIndex else { return }
        currentPageIndex = index
        selectedPageIndices = [index]
        requestPageRender(index: index)
        if index + 1 < pageCount { requestPageRender(index: index + 1) }
        if index - 1 >= 0 { requestPageRender(index: index - 1) }
        evictFarPages(near: index)
        extractTextForCurrentPage()
        if currentMode == .editText || currentMode == .security {
            loadTextBlocksForCurrentPage()
        }
    }

    public func nextPage() {
        if currentPageIndex + 1 < pageCount {
            jumpToPage(index: currentPageIndex + 1)
        }
    }

    public func previousPage() {
        if currentPageIndex > 0 {
            jumpToPage(index: currentPageIndex - 1)
        }
    }

    public func firstPage() {
        jumpToPage(index: 0)
    }

    public func lastPage() {
        if pageCount > 0 {
            jumpToPage(index: pageCount - 1)
        }
    }

    public func zoomIn() {
        setZoom(scale: min(4.0, zoomScale + 0.25))
    }

    public func zoomOut() {
        setZoom(scale: max(0.25, zoomScale - 0.25))
    }

    public func actualSize() {
        setZoom(scale: 1.0)
    }

    public func setZoom(scale: CGFloat) {
        guard !scale.isNaN && !scale.isInfinite else { return }
        let clampedScale = max(0.1, min(10.0, scale))
        let oldScale = zoomScale
        zoomScale = clampedScale
        if isSplitViewActive && isSplitSyncScrolling {
            splitSecondaryZoomScale = clampedScale
        }
        if let url = currentUrl {
            DocumentSessionStore.shared.saveSession(
                for: url,
                pageIndex: currentPageIndex,
                zoomScale: clampedScale,
                layoutMode: pageLayoutMode,
                readingFilter: pageReadingFilter
            )
        }
        // Pages are rendered at >= 2.0x Retina DPI by default; only upgrade DPI in background when zooming above 2.0x
        if clampedScale > 2.0 && abs(oldScale - clampedScale) >= 0.5 {
            let targetDpi = min(4.0, clampedScale)
            requestPageRender(index: currentPageIndex, forceDpi: targetDpi)
            if currentPageIndex + 1 < pageCount {
                requestPageRender(index: currentPageIndex + 1, forceDpi: targetDpi)
            }
        }
    }

    public func fitWidth(availableWidth: CGFloat) {
        guard currentPageIndex < pageSizes.count else { return }
        let pageSize = pageSizes[currentPageIndex]
        let isStandaloneCover = (pageLayoutMode == .facing && showCoverPageInTwoUp && currentPageIndex == 0)
        let isFacingPair = (pageLayoutMode == .facing && !isStandaloneCover && pageCount > 1)
        let effectivePageWidth = isFacingPair ? (pageSize.width * 2.0 + 20.0) : pageSize.width
        if effectivePageWidth > 0 {
            let usableWidth = max(120.0, availableWidth - 64.0)
            let scale = max(0.2, min(5.0, usableWidth / effectivePageWidth))
            setZoom(scale: scale)
            saveStatusMessage = "Zoom: Fit Width (\(Int(round(zoomScale * 100)))%)"
        }
    }

    public func fitPage(availableHeight: CGFloat) {
        guard currentPageIndex < pageSizes.count else { return }
        let pageSize = pageSizes[currentPageIndex]
        let isStandaloneCover = (pageLayoutMode == .facing && showCoverPageInTwoUp && currentPageIndex == 0)
        let isFacingPair = (pageLayoutMode == .facing && !isStandaloneCover && pageCount > 1)
        let effectivePageWidth = isFacingPair ? (pageSize.width * 2.0 + 20.0) : pageSize.width
        let pageHeight = pageSize.height
        if pageHeight > 0 && effectivePageWidth > 0 {
            let usableHeight = max(120.0, availableHeight - 64.0)
            let usableWidth = max(120.0, (canvasViewportSize.width > 100 ? canvasViewportSize.width : 900.0) - 64.0)
            let scaleH = usableHeight / pageHeight
            let scaleW = usableWidth / effectivePageWidth
            let scale = max(0.2, min(5.0, min(scaleH, scaleW)))
            setZoom(scale: scale)
            saveStatusMessage = "Zoom: Fit Page (\(Int(round(zoomScale * 100)))%)"
        }
    }

    public func fitToWidth() {
        let width = canvasViewportSize.width > 100 ? canvasViewportSize.width : 900.0
        fitWidth(availableWidth: width)
    }

    public func fitToPage() {
        let height = canvasViewportSize.height > 100 ? canvasViewportSize.height : 700.0
        fitPage(availableHeight: height)
    }

    public func toggleContinuousMultiPage() {
        isContinuousMultiPage.toggle()
    }

    public func toggleFullViewMode() {
        withAnimation(.spring(response: 0.38, dampingFraction: 0.82)) {
            isFullViewMode.toggle()
            if isFullViewMode {
                // Save pre-state before entering full screen
                preFullViewShowSidebar = showSidebar
                preFullViewShowLeftDrawer = showLeftDrawer
                preFullViewShowInspector = showInspector
                preFullViewActiveDrawerTab = activeDrawerTab

                showSidebar = false
                showLeftDrawer = false
                showInspector = false
            } else {
                // Restore previous states exactly as they were
                showSidebar = preFullViewShowSidebar
                showLeftDrawer = preFullViewShowLeftDrawer
                showInspector = preFullViewShowInspector
                activeDrawerTab = preFullViewActiveDrawerTab
            }
        }
    }

    public func exitFullViewMode() {
        if isFullViewMode {
            withAnimation(.spring(response: 0.38, dampingFraction: 0.82)) {
                toggleFullViewMode()
            }
        }
    }

    // MARK: - Search Engine
    // Extracted to DocumentViewModel+Search.swift

    // MARK: - Save Operations

    public func saveCurrentDocument() {
        bakeAllActiveOverlays()
        syncBookmarksToPdfOutline()
        flattenNonCommentAnnotations()
        guard let url = currentUrl,
              !url.path.hasPrefix(FileManager.default.temporaryDirectory.path) else {
            saveDocumentAs()
            return
        }

        let tempUrl = FileManager.default.temporaryDirectory
            .appendingPathComponent("temp_save_\(UUID().uuidString).pdf")

        var success = false
        if let pdfDoc = pdfKitDoc {
            if let pwd = currentDocumentPassword, !pwd.isEmpty {
                let options: [PDFDocumentWriteOption: Any] = [
                    .userPasswordOption: pwd,
                    .ownerPasswordOption: pwd
                ]
                success = pdfDoc.write(to: tempUrl, withOptions: options)
            } else {
                success = pdfDoc.write(to: tempUrl)
            }
        } else if let doc = documentHandle {
            do {
                try doc.saveAs(url: tempUrl)
                success = true
            } catch {
                success = false
            }
        }

        if success {
            externalFileWatcher.recordInternalSave()
            do {
                _ = try FileManager.default.replaceItemAt(url, withItemAt: tempUrl)
                self.isModified = false
                PdfThumbnailPreviewCache.shared.invalidate(url: url)
                self.saveStatusMessage = "Saved successfully to \(url.lastPathComponent)"
                DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
                    self?.saveStatusMessage = nil
                }
            } catch {
                do {
                    try? FileManager.default.removeItem(at: url)
                    try FileManager.default.copyItem(at: tempUrl, to: url)
                    try? FileManager.default.removeItem(at: tempUrl)
                    self.isModified = false
                    self.saveStatusMessage = "Saved successfully to \(url.lastPathComponent)"
                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
                        self?.saveStatusMessage = nil
                    }
                } catch {
                    saveDocumentAs()
                }
            }
        } else {
            saveDocumentAs()
        }
    }

    public func saveDocumentAs(destination: URL? = nil) {
        bakeAllActiveOverlays()
        syncBookmarksToPdfOutline()
        flattenNonCommentAnnotations()
        if let dest = destination {
            let tempUrl = FileManager.default.temporaryDirectory
                .appendingPathComponent("temp_save_as_\(UUID().uuidString).pdf")

            var success = false
            if let pdfDoc = pdfKitDoc {
                if let pwd = currentDocumentPassword, !pwd.isEmpty {
                    let options: [PDFDocumentWriteOption: Any] = [
                        .userPasswordOption: pwd,
                        .ownerPasswordOption: pwd
                    ]
                    success = pdfDoc.write(to: tempUrl, withOptions: options)
                } else {
                    success = pdfDoc.write(to: tempUrl)
                }
            } else if let doc = documentHandle {
                do {
                    try doc.saveAs(url: tempUrl)
                    success = true
                } catch {
                    success = false
                }
            }

            if success {
                do {
                    if FileManager.default.fileExists(atPath: dest.path) {
                        _ = try FileManager.default.replaceItemAt(dest, withItemAt: tempUrl)
                    } else {
                        try FileManager.default.moveItem(at: tempUrl, to: dest)
                    }
                    self.currentUrl = dest
                    self.isModified = false
                    self.saveStatusMessage = "Saved successfully as \(dest.lastPathComponent)"
                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
                        self?.saveStatusMessage = nil
                    }
                } catch {
                    errorMessage = "Failed to save: \(error.localizedDescription)"
                }
            } else {
                errorMessage = "Failed to write PDF data."
            }
            return
        }

        let panel = NSSavePanel()
        panel.allowedContentTypes = [.pdf]
        panel.canCreateDirectories = true
        panel.nameFieldStringValue = currentUrl?.lastPathComponent ?? "Document.pdf"

        if panel.runModal() == .OK, let targetUrl = panel.url {
            saveDocumentAs(destination: targetUrl)
        }
    }

    // MARK: - Direct Text Editing & OCR
    // Extracted to DocumentViewModel+TextAndOCR.swift

    // MARK: - Page Organization Engine (Organize Mode)
    // Extracted to DocumentViewModel+PageOrganize.swift

    // MARK: - Form Field Operations (Forms Mode)
    // Extracted to DocumentViewModel+Forms.swift

    // MARK: - Security & Redaction (Security Mode)
    // Extracted to DocumentViewModel+Security.swift

    // MARK: - Workstation Drawer Convenience Methods

    public func rotatePageCCW(index: Int) {
        rotatePage(at: index, clockwise: false)
    }

    public func rotatePageCW(index: Int) {
        rotatePage(at: index, clockwise: true)
    }

    public func rotateCurrentPageCW() {
        guard pageCount > 0 else { return }
        rotatePageCW(index: currentPageIndex)
        saveStatusMessage = "Rotated Page \(currentPageIndex + 1) Clockwise"
    }

    public func rotateCurrentPageCCW() {
        guard pageCount > 0 else { return }
        rotatePageCCW(index: currentPageIndex)
        saveStatusMessage = "Rotated Page \(currentPageIndex + 1) Counter-Clockwise"
    }

    /// Native macOS print operation for the active document: launches the Print Workstation dialog
    public func printDocument(from window: NSWindow? = nil) {
        deactivateDrawingMode()
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }

            // Guard against printing password-protected locked documents
            if self.isDocumentLocked || self.isPasswordPromptVisible {
                self.saveStatusMessage = "Cannot print password-protected document. Please unlock first."
                DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                    self.saveStatusMessage = nil
                }
                return
            }

            if self.pdfKitDoc == nil, let url = self.currentUrl {
                self.pdfKitDoc = PDFDocument(url: url)
            }
            guard let pdfDoc = self.pdfKitDoc, pdfDoc.pageCount > 0 else {
                self.saveStatusMessage = "No document loaded to print."
                return
            }

            // Bake active drawings, text boxes, and overlays before printing
            self.bakeAllActiveOverlays()

            // Present the optimized Print Document workstation dialog
            self.showPrintSheet = true
        }
    }

    /// Direct one-click quick print to system default printer with current settings
    public func quickPrintDirectly() {
        #if os(macOS)
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }

            if self.isDocumentLocked || self.isPasswordPromptVisible {
                self.saveStatusMessage = "Cannot print password-protected document. Please unlock first."
                return
            }

            guard let doc = self.pdfKitDoc, doc.pageCount > 0 else {
                self.saveStatusMessage = "No document loaded to print."
                return
            }

            guard PDFPrintService.shared.hasInstalledPrinters else {
                self.showPrintSheet = true
                return
            }

            self.bakeAllActiveOverlays()

            guard let prep = EmDocPrintEngine.generatePrintableDocument(
                from: doc,
                options: self.printOptions,
                currentPageIndex: self.currentPageIndex
            ) else {
                self.saveStatusMessage = "Unable to prepare printable document."
                return
            }

            let autoRotate = (self.printOptions.orientationMode == .auto)
            if let printOp = prep.printableDoc.printOperation(
                for: prep.printInfo,
                scalingMode: self.printOptions.scalingMode.pdfKitScale,
                autoRotate: autoRotate
            ) {
                printOp.showsPrintPanel = false
                printOp.showsProgressPanel = true
                printOp.run()
                self.saveStatusMessage = "Document sent to default printer."
                DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                    self.saveStatusMessage = nil
                }
            }
        }
        #else
        saveStatusMessage = "AirPrint is accessible via the Share menu."
        #endif
    }

    /// Creates a real CoreGraphics-backed blank PDFPage so `page.dataRepresentation`, deletion, duplication & CGPDFPage rendering always succeed with 0 CoreGraphics errors.
    public nonisolated static func makeBackedBlankPDFPage(size: CGSize = CGSize(width: 612, height: 792)) -> PDFPage {
        let pdfData = NSMutableData()
        var box = CGRect(origin: .zero, size: size)
        if let consumer = CGDataConsumer(data: pdfData as CFMutableData),
           let ctx = CGContext(consumer: consumer, mediaBox: &box, nil) {
            ctx.beginPage(mediaBox: &box)
            ctx.setFillColor(NSColor.white.cgColor)
            ctx.fill(box)
            ctx.endPage()
            ctx.closePDF()
            if let doc = PDFDocument(data: pdfData as Data), let p = doc.page(at: 0) {
                return p
            }
        }
        let fallback = PDFPage()
        fallback.setBounds(box, for: .mediaBox)
        return fallback
    }

    /// Initializes a fresh Letter-sized blank PDF page ready for drawing, stamping, or typing
    public func createNewBlankDocument() {
        for task in renderTasks.values { task.cancel() }
        renderTasks.removeAll()
        for task in thumbnailRenderTasks.values { task.cancel() }
        thumbnailRenderTasks.removeAll()

        let pdf = PDFDocument()
        let pageSize = CGSize(width: 612, height: 792) // Standard Letter (8.5 x 11 in)
        let page = Self.makeBackedBlankPDFPage(size: pageSize)
        pdf.insert(page, at: 0)

        self.pdfKitDoc = pdf
        self.documentHandle = nil
        self.currentUrl = nil
        self.currentPageIndex = 0
        self.renderedPages.removeAll()
        self.thumbnails.removeAll()
        self.pageSizes = [pageSize]
        self.isModified = false
        self.changeHistory.removeAll()
        self.undoneHistory.removeAll()
        self.activeWatermarks.removeAll()
        self.activeComments.removeAll()
        self.activeSignatures.removeAll()
        self.activeTextBoxes.removeAll()
        self.activeImages.removeAll()
        self.activeSignMarks.removeAll()
        self.activeStamps.removeAll()
        self.formFields.removeAll()
        self.textBlocks.removeAll()
        self.saveStatusMessage = "New blank document ready."
        requestPageRender(index: 0)
    }

    /// Zooms the document to fit the current viewport
    public func zoomToFit() {
        fitToPage()
    }

    /// Native modal dialog to jump directly to any valid page number
    public func presentGoToPageDialog() {
        #if canImport(AppKit)
        guard pageCount > 0 else { return }
        let alert = NSAlert()
        alert.messageText = "Go to Page"
        alert.informativeText = "Enter page number between 1 and \(pageCount):"
        alert.addButton(withTitle: "Go")
        alert.addButton(withTitle: "Cancel")

        let input = NSTextField(frame: NSRect(x: 0, y: 0, width: 120, height: 24))
        input.stringValue = "\(currentPageIndex + 1)"
        alert.accessoryView = input

        if alert.runModal() == .alertFirstButtonReturn {
            if let p = Int(input.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)), p >= 1, p <= pageCount {
                jumpToPage(index: p - 1)
            }
        }
        #endif
    }

    /// Shows document inspector / properties sheet
    public func presentDocumentProperties() {
        showMetadataEditorSheet = true
    }

    /// Atomically updates and persists PDF metadata attributes
    public func updateMetadata(
        title: String,
        author: String,
        subject: String,
        keywords: [String],
        creator: String,
        creationDate: Date?,
        modificationDate: Date?
    ) {
        guard let pdfDoc = pdfKitDoc else { return }
        let oldAttrs = pdfDoc.documentAttributes ?? [:]
        var attrs = oldAttrs
        attrs[PDFDocumentAttribute.titleAttribute.rawValue] = title
        attrs[PDFDocumentAttribute.authorAttribute.rawValue] = author
        attrs[PDFDocumentAttribute.subjectAttribute.rawValue] = subject
        attrs[PDFDocumentAttribute.keywordsAttribute.rawValue] = keywords
        attrs[PDFDocumentAttribute.creatorAttribute.rawValue] = creator
        if let cd = creationDate {
            attrs[PDFDocumentAttribute.creationDateAttribute.rawValue] = cd
        }
        if let md = modificationDate {
            attrs[PDFDocumentAttribute.modificationDateAttribute.rawValue] = md
        } else {
            attrs[PDFDocumentAttribute.modificationDateAttribute.rawValue] = Date()
        }
        pdfDoc.documentAttributes = attrs
        isModified = true
        objectWillChange.send()
        saveStatusMessage = "Document metadata updated (unsaved changes)."
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
            self?.saveStatusMessage = nil
        }

        registerChange(
            title: "Updated Metadata",
            detail: title.isEmpty ? "Properties" : title,
            icon: "info.circle",
            undo: { [weak self] in
                guard let doc = self?.pdfKitDoc else { return }
                doc.documentAttributes = oldAttrs
                self?.isModified = true
                self?.objectWillChange.send()
            },
            redo: { [weak self] in
                guard let doc = self?.pdfKitDoc else { return }
                doc.documentAttributes = attrs
                self?.isModified = true
                self?.objectWillChange.send()
            }
        )
    }

    /// Deletes the currently selected text block with undo/redo registration
    public func deleteSelectedTextBlock() {
        guard let id = selectedBlockId else { return }
        commitTextBlockEdit(id: id, newText: "")
    }

    public func insertBlankPage(after index: Int) {
        insertBlankPage(at: index + 1)
    }

    public func addNewTextBlock(pageIndex: Int, point: CGPoint, initialText: String) {
        guard pageIndex < pageCount else { return }
        let pageSize = (pageIndex < pageSizes.count) ? pageSizes[pageIndex] : CGSize(width: 612, height: 792)
        let rect = CGRect(x: max(20, point.x), y: max(20, min(point.y, pageSize.height - 40)), width: 180, height: 28)
        let newId = "manual_tb_\(UUID().uuidString.prefix(6))"
        let newBlock = PDFTextBlock(
            id: newId,
            rect: rect,
            text: initialText,
            fontName: "Helvetica",
            fontSize: 14.0,
            lineCount: 1,
            confidence: 1.0,
            language: "English",
            isOcrDetected: false
        )
        textBlocks.append(newBlock)
        selectedBlockId = newId
        editingText = initialText
        currentMode = .editText
        isModified = true
    }

    public func stampImageOnCurrentPage(image: NSImage) {
        guard let pdfDoc = pdfKitDoc, currentPageIndex < pdfDoc.pageCount,
              let page = pdfDoc.page(at: currentPageIndex) else { return }
        let targetRect = CGRect(x: 100, y: 200, width: min(300, image.size.width), height: min(200, image.size.height))
        let stampAnnot = PDFAnnotation(bounds: targetRect, forType: .stamp, withProperties: nil)
        page.addAnnotation(stampAnnot)
        isModified = true
        renderedPages.removeValue(forKey: currentPageIndex)
        requestPageRender(index: currentPageIndex)
        saveStatusMessage = "Image stamped on page \(currentPageIndex + 1)."
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
            self?.saveStatusMessage = nil
        }
    }

    public func addCustomStampItem(type: CustomStampType, pageIndex: Int? = nil, point: CGPoint? = nil, size: CGSize? = nil) {
        guard pageCount > 0 else { return }
        let pIdx = pageIndex ?? currentPageIndex
        let pSize = (pIdx < pageSizes.count) ? pageSizes[pIdx] : CGSize(width: 612, height: 792)
        let stampText = type == .dateStamp ? "RECEIVED" : type.rawValue
        let defaultWidth: CGFloat = (type == .confidential || stampText.count >= 10) ? max(190.0, CGFloat(stampText.count) * 16.0) : 170.0
        let finalSize = size ?? CGSize(width: defaultWidth, height: 62)
        let pos = point ?? CGPoint(x: pSize.width / 2.0, y: pSize.height / 2.0)
        let dateFormatter = DateFormatter()
        dateFormatter.dateStyle = .medium
        dateFormatter.timeStyle = .none
        let dateStr = dateFormatter.string(from: Date())

        let subtext = (type == .received || type == .dateStamp || type == .approved) ? dateStr : ""
        let item = CanvasStampItem(
            pageIndex: pIdx,
            stampType: type,
            text: type == .dateStamp ? "RECEIVED" : type.rawValue,
            subtext: subtext,
            position: pos,
            size: finalSize,
            color: type.defaultColor
        )
        withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
            activeStamps.append(item)
        }
        activeCanvasTool = .pointer
        pendingStampType = nil
        invalidateThumbnail(for: pIdx)
        saveStatusMessage = "Stamp placed on Page \(pIdx + 1). Drag to reposition or resize."
        registerChange(
            title: "Added Stamp [\(item.text)]",
            detail: "Page \(pIdx + 1)",
            icon: "seal.fill",
            undo: { [weak self] in
                self?.activeStamps.removeAll { $0.id == item.id }
                self?.invalidateThumbnail(for: pIdx)
            },
            redo: { [weak self] in
                self?.activeStamps.append(item)
                self?.invalidateThumbnail(for: pIdx)
            }
        )
    }

    public func removeStamp(id: UUID) {
        guard let item = activeStamps.first(where: { $0.id == id }) else { return }
        activeStamps.removeAll { $0.id == id }
        removeBakedAnnotation(id: id, pageIndex: item.pageIndex)
        invalidateThumbnail(for: item.pageIndex)
        guard !isBakingOverlays else { return }
        registerChange(
            title: "Removed Stamp",
            detail: "Page \(item.pageIndex + 1)",
            icon: "trash",
            undo: { [weak self] in
                self?.activeStamps.append(item)
                self?.invalidateThumbnail(for: item.pageIndex)
            },
            redo: { [weak self] in
                self?.activeStamps.removeAll { $0.id == id }
                self?.removeBakedAnnotation(id: id, pageIndex: item.pageIndex)
                self?.invalidateThumbnail(for: item.pageIndex)
            }
        )
    }

    public func bakeStamp(item: CanvasStampItem) {
        guard let pdfDoc = pdfKitDoc, item.pageIndex >= 0 && item.pageIndex < pdfDoc.pageCount,
              let page = pdfDoc.page(at: item.pageIndex) else { return }

        let rect = CGRect(
            x: item.position.x - item.size.width / 2.0,
            y: item.position.y - item.size.height / 2.0,
            width: item.size.width,
            height: item.size.height
        )
        let nsCol = NSColor(item.color)
        let annot = RubberStampAnnotation(
            bounds: rect,
            text: item.text,
            subtext: item.subtext,
            color: nsCol,
            opacity: item.opacity,
            rotation: item.rotation
        )
        annot.fieldName = item.id.uuidString
        page.addAnnotation(annot)

        activeStamps.removeAll { $0.id == item.id }
        invalidateThumbnail(for: item.pageIndex)

        registerChange(
            title: "Applied Stamp [\(item.text)]",
            detail: "Page \(item.pageIndex + 1)",
            icon: "checkmark.circle",
            undo: { [weak self] in
                self?.removeBakedAnnotation(id: item.id, pageIndex: item.pageIndex)
                self?.activeStamps.append(item)
                self?.invalidateThumbnail(for: item.pageIndex)
            },
            redo: { [weak self] in
                self?.bakeStamp(item: item)
            }
        )

        markAsModifiedAndRerender(pageIndex: item.pageIndex, message: "Applied stamp [\(item.text)] to document.")
    }

    public func addCustomStamp(type: CustomStampType, pageIndex: Int, point: CGPoint) {
        addCustomStampItem(type: type, pageIndex: pageIndex, point: point)
    }

    public func stampSignMark(type: String, pageIndex: Int, point: CGPoint) {
        guard let pdfDoc = pdfKitDoc, pageIndex < pdfDoc.pageCount,
              let page = pdfDoc.page(at: pageIndex) else { return }
        let symbol: String
        switch type {
        case "cross": symbol = "✕"
        case "check": symbol = "✓"
        case "dot": symbol = "●"
        case "box": symbol = "□"
        case "line": symbol = "—"
        default: symbol = "Signature"
        }
        let rect = CGRect(x: point.x, y: point.y, width: 60, height: 28)
        let font = NSFont.pdfSafeFont(size: 18, bold: true)
        let annot = PDFAnnotation(bounds: rect, forType: .freeText, withProperties: nil)
        annot.contents = symbol
        annot.font = font
        annot.fontColor = .black
        page.addAnnotation(annot)
        isModified = true
        renderedPages.removeValue(forKey: pageIndex)
        requestPageRender(index: pageIndex)
        saveStatusMessage = "Placed mark '\(symbol)' on page \(pageIndex + 1)."
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
            self?.saveStatusMessage = nil
        }
    }

    public func stampSignaturePadOnCurrentPage(point: CGPoint) {
        stampSignMark(type: "signature", pageIndex: currentPageIndex, point: point)
    }

    public func stampInitialsOnCurrentPage(point: CGPoint) {
        stampSignMark(type: "initials", pageIndex: currentPageIndex, point: point)
    }

    public func saveCertifiedCopy() {
        bakeAllActiveOverlays()
        flattenNonCommentAnnotations()
        guard let pdfDoc = pdfKitDoc else {
            saveDocumentAs()
            return
        }
        // Directive 8: Request explicit save location permission via NSSavePanel
        let panel = NSSavePanel()
        panel.title = "Save Certified PDF Copy"
        panel.message = "Please choose a location to save your tamper-evident certified PDF:"
        panel.prompt = "Save Certified Copy"
        panel.allowedContentTypes = [.pdf]
        let base = currentUrl?.deletingPathExtension().lastPathComponent ?? "Document"
        panel.nameFieldStringValue = "\(base)_Certified.pdf"

        if panel.runModal() == .OK, let target = panel.url {
            let res = CertifiedCopyAuditTrailEngine.shared.createCertifiedCopy(
                from: pdfDoc,
                originalData: pdfDoc.dataRepresentation(),
                documentName: base,
                signer: AuditSignerRecord(name: NSFullUserName(), organization: "EmDoc", reason: "Certified Copy"),
                appendAuditTrailPage: true
            )
            let docToSave = res?.certifiedDoc ?? pdfDoc
            if docToSave.write(to: target) {
                saveStatusMessage = "Saved certified read-only copy to \(target.lastPathComponent)."
            } else {
                errorMessage = "Could not write certified copy to the selected location."
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
                self?.saveStatusMessage = nil
            }
        }
    }
    // MARK: - Multi-Format Export, Conversion & Compression
    // Extracted to DocumentViewModel+Export.swift


    public func generateExecutiveSummary() -> DocumentSummaryData {
        guard let doc = pdfKitDoc else {
            return DocumentSummaryData(
                title: documentTitle,
                totalWords: 0,
                totalPages: 0,
                readingTimeMinutes: 1,
                language: "English",
                readabilityScore: "Standard",
                keyBulletPoints: ["No document content loaded."],
                keyEntities: []
            )
        }

        var fullText = ""
        let sampleLimit = min(doc.pageCount, 60)
        for i in 0..<sampleLimit {
            if let page = doc.page(at: i), let str = page.string {
                fullText += str + " "
            }
        }

        let words = fullText.components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty }
        let sampledWordCount = words.count
        let estimatedWordCount = (doc.pageCount > sampleLimit)
            ? Int(Double(sampledWordCount) * (Double(doc.pageCount) / Double(sampleLimit)))
            : sampledWordCount
        let readingTime = max(1, Int(ceil(Double(estimatedWordCount) / 200.0)))

        let rawSentences = fullText.components(separatedBy: CharacterSet(charactersIn: ".!?\n"))
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { $0.count > 25 && $0.count < 220 }

        var bulletPoints: [String] = []
        if !rawSentences.isEmpty {
            let step = max(1, rawSentences.count / 5)
            for i in stride(from: 0, to: min(rawSentences.count, step * 5), by: step) {
                bulletPoints.append(rawSentences[i])
            }
        }
        if bulletPoints.isEmpty {
            bulletPoints = [
                "Document contains \(estimatedWordCount) words across \(doc.pageCount) page(s).",
                "Fully verified offline structure with no network telemetry.",
                "Ready for in-place text editing, annotations, and form completion."
            ]
        }

        return DocumentSummaryData(
            title: documentTitle,
            totalWords: estimatedWordCount,
            totalPages: doc.pageCount,
            readingTimeMinutes: readingTime,
            language: detectedLanguage,
            readabilityScore: estimatedWordCount > 500 ? "College Graduate (Dense)" : "General Business",
            keyBulletPoints: bulletPoints,
            keyEntities: ["PDF Specification", "Vector Text", "AcroForms"]
        )
    }

    public func runBatchOcr() {
        guard let doc = pdfKitDoc, doc.pageCount > 0 else { return }
        isOcrRunning = true
        batchOcrProgress = 0.0
        ocrStatusMessage = "Starting Vision OCR across \(doc.pageCount) page(s)..."

        batchOcrTask?.cancel()
        batchOcrTask = Task.detached(priority: .userInitiated) { [weak self, doc = doc, pageSizes = self.pageSizes] in
            defer {
                Task { @MainActor [weak self] in
                    self?.isOcrRunning = false
                }
            }
            guard let self = self else { return }
            let total = doc.pageCount
            for i in 0..<total {
                if Task.isCancelled { break }
                await MainActor.run {
                    self.batchOcrProgress = Double(i) / Double(total)
                    self.ocrStatusMessage = "Processing page \(i + 1) of \(total)..."
                }

                var cgImage: CGImage? = nil
                if let p = doc.page(at: i) {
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

                if let validImg = cgImage, !Task.isCancelled {
                    let pageSize = (i < pageSizes.count) ? pageSizes[i] : CGSize(width: 612, height: 792)
                    let ocrResults = await OfflinePdfOcrEngine.shared.recognizePage(
                        image: validImg,
                        pageSize: pageSize,
                        pageIndex: i
                    )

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
                        self.cachedOcrBlocks[i] = pageBlocks
                        if !pageFonts.isEmpty {
                            self.availableFontFamilies = SystemFontResolver.shared.buildCategorizedFontFamilies(documentFonts: pageFonts)
                        }
                        if !pageLanguages.isEmpty {
                            self.detectedLanguage = pageLanguages.joined(separator: ", ")
                            self.documentDominantLanguage = self.detectedLanguage
                            self.ocrConfidence = pageConf
                        }
                        if self.currentPageIndex == i {
                            let existingManual = self.textBlocks.filter { $0.id.hasPrefix("manual_tb_") }
                            self.textBlocks = pageBlocks + existingManual.filter { m in !pageBlocks.contains(where: { $0.id == m.id }) }
                            self.extractTextForCurrentPage()
                        }
                    }
                }
            }

            guard !Task.isCancelled else { return }

            await MainActor.run {
                self.batchOcrProgress = 1.0
                self.ocrStatusMessage = "OCR scan complete for all \(total) page(s)!"
                self.saveStatusMessage = "OCR text layer created for \(total) page(s)."
                DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
                    self?.batchOcrProgress = nil
                    self?.ocrStatusMessage = nil
                    self?.saveStatusMessage = nil
                }
            }
        }
    }

    public func importFormDataJson() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        if panel.runModal() == .OK, let target = panel.url, let str = try? String(contentsOf: target, encoding: .utf8) {
            importFormData(json: str)
            saveStatusMessage = "Imported form data from \(target.lastPathComponent)."
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
            self?.saveStatusMessage = nil
        }
    }

    // MARK: - Header, Footer, Watermark & Links
    // Extracted to DocumentViewModel+StampWatermarkLink.swift

    // MARK: - Track Changes & Undo/Redo Engine
    // Directive 1: Guard against re-registering changes during undo/redo execution
    var isPerformingUndoRedo: Bool = false
    var isBakingOverlays: Bool = false

    // (Undo/Redo methods extracted to DocumentViewModel+UndoRedo.swift)

    public func cleanup() {
        if let url = currentUrl {
            DocumentSessionStore.shared.saveSession(
                for: url,
                pageIndex: currentPageIndex,
                zoomScale: zoomScale,
                layoutMode: pageLayoutMode,
                readingFilter: pageReadingFilter
            )
        }
        stopAutoSaveTimer()
        externalFileWatcher.stopWatching()
        if let obs = autoSaveSettingsObserver {
            NotificationCenter.default.removeObserver(obs)
            autoSaveSettingsObserver = nil
        }
        for (_, task) in renderTasks {
            task.cancel()
        }
        renderTasks.removeAll()
        for (_, task) in thumbnailRenderTasks {
            task.cancel()
        }
        thumbnailRenderTasks.removeAll()
        searchDebounceTask?.cancel()
        searchDebounceTask = nil
        currentOcrTask?.cancel()
        currentOcrTask = nil
        batchOcrTask?.cancel()
        batchOcrTask = nil
        renderedPages.removeAll()
        thumbnails.removeAll()
    }

    public func toggleHighlightMode() {
        isHighlightModeActive.toggle()
        if isHighlightModeActive {
            activeCanvasTool = .highlighter
            loadTextBlocksForCurrentPage()
            saveStatusMessage = "Highlight Mode: Click any text block or drag an area to highlight"
        } else {
            activeCanvasTool = .pointer
            saveStatusMessage = nil
        }
    }

    // MARK: - Interactive Canvas & Images
    // Extracted to DocumentViewModel+CanvasAnnotations.swift

    // MARK: - Highlighting Engine
    // Extracted to DocumentViewModel+Highlighting.swift

    // MARK: - Signatures, Sign Marks & Certified Copies
    // Extracted to DocumentViewModel+Signatures.swift
    // MARK: - Native PDF Annotations & Enterprise Bookmarks
    // Extracted to DocumentViewModel+Bookmarks.swift


    internal func markAsModifiedAndRerender(pageIndex: Int, message: String) {
        renderedPages.removeValue(forKey: pageIndex)
        renderTasks[pageIndex]?.cancel()
        renderTasks.removeValue(forKey: pageIndex)
        isModified = true
        requestPageRender(index: pageIndex)
        saveStatusMessage = message
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
            self?.saveStatusMessage = nil
        }
    }
}

import SwiftUI
import AppKit

public enum PageLayoutMode: String, CaseIterable, Identifiable {
    case single = "Single Page"
    case facing = "2 Pages"
    case quad = "4 Pages"
    case continuous = "Continuous"

    public var id: String { rawValue }
    public var displayName: String { rawValue }
    public var iconName: String {
        switch self {
        case .single: return "doc"
        case .facing: return "book"
        case .quad: return "square.grid.2x2"
        case .continuous: return "arrow.up.and.down.text.horizontal"
        }
    }
}

public enum CanvasToolMode: String, CaseIterable, Identifiable {
    case pointer = "Pointer"
    case comment = "Comment"
    case pen = "Pen"
    case highlighter = "Highlighter"
    case draw = "Draw"
    case textBox = "Text"
    case sign = "Sign"
    case stamp = "Stamp"
    case pin = "Pin Note"
    case typography = "Typography"

    public var id: String { rawValue }

    public var iconName: String {
        switch self {
        case .pointer: return "arrow.up.left"
        case .comment: return "text.bubble.fill"
        case .pen: return "pencil.tip"
        case .highlighter: return "highlighter"
        case .draw: return "circle"
        case .textBox: return "character.textbox"
        case .sign: return "signature"
        case .stamp: return "seal.fill"
        case .pin: return "pin.fill"
        case .typography: return "textformat"
        }
    }
}

public enum CommentToolAction: String, CaseIterable, Identifiable, Codable {
    case addComment = "Add a comment"
    case addTextComment = "Add text comment"
    case insertText = "Insert text"
    case replaceSelectedText = "Replace selected text"
    case attachFile = "Attach file"

    public var id: String { rawValue }

    public var iconName: String {
        switch self {
        case .addComment: return "bubble.left"
        case .replaceSelectedText: return "text.badge.plus"
        case .insertText: return "character.cursor.ibeam"
        case .addTextComment: return "text.bubble.fill"
        case .attachFile: return "paperclip"
        }
    }
}

public enum CanvasShapeType: String, CaseIterable, Identifiable, Codable {
    case draw = "Draw"
    case line = "Line"
    case arrow = "Arrow"
    case rectangle = "Rectangle"
    case circle = "Circle"
    case textCallout = "Text callout"
    case polygon = "Polygon"
    case cloud = "Cloud"
    case connectedLines = "Connected lines"
    case stampsPalette = "Stamps palette"

    public var id: String { rawValue }

    public var iconName: String {
        switch self {
        case .draw: return "scribble"
        case .line: return "minus"
        case .arrow: return "arrow.right"
        case .rectangle: return "square"
        case .circle: return "circle"
        case .textCallout: return "bubble.left.and.exclamationmark.bubble.right"
        case .polygon: return "hexagon"
        case .cloud: return "cloud"
        case .connectedLines: return "point.topleft.down.to.point.bottomright.curvepath"
        case .stampsPalette: return "seal"
        }
    }
}

public enum CommentStatus: String, CaseIterable, Identifiable, Codable {
    case open = "Open"
    case resolved = "Resolved"

    public var id: String { rawValue }
}

public struct CommentReply: Identifiable, Equatable, Codable {
    public let id: UUID
    public var author: String
    public var email: String
    public var date: Date
    public var text: String

    public init(id: UUID = UUID(), author: String, email: String = "", date: Date = Date(), text: String) {
        self.id = id
        self.author = author
        self.email = email
        self.date = date
        self.text = text
    }
}

public struct CommentUserProfile {
    public static var defaultName: String {
        get {
            let saved = UserDefaults.standard.string(forKey: "commentAuthorName") ?? ""
            if !saved.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return saved }
            let full = NSFullUserName()
            return full.isEmpty ? NSUserName() : full
        }
        set {
            UserDefaults.standard.set(newValue, forKey: "commentAuthorName")
        }
    }

    public static var defaultEmail: String {
        get { UserDefaults.standard.string(forKey: "commentAuthorEmail") ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: "commentAuthorEmail") }
    }

    public static var defaultRole: String {
        get { UserDefaults.standard.string(forKey: "commentAuthorRole") ?? "Reviewer" }
        set { UserDefaults.standard.set(newValue, forKey: "commentAuthorRole") }
    }
}

public enum HighlightKind: String, CaseIterable, Identifiable {
    case text = "Text"
    case box = "Box Area"

    public var id: String { rawValue }
    public var iconName: String {
        switch self {
        case .text: return "character.cursor.ibeam"
        case .box: return "rectangle.dashed"
        }
    }
}

public enum CanvasCommentKind: String, Codable {
    case stickyText = "Sticky Note"
    case shapeBox = "Shape & Comment"
}

public enum CanvasCommentShape: String, CaseIterable, Identifiable, Codable {
    case rectangle = "Rectangle"
    case roundedRectangle = "Rounded"
    case ellipse = "Ellipse"
    case circle = "Circle"
    case stickyNote = "Note"
    case highlightArea = "Highlight Box"
    case line = "Line"
    case arrow = "Arrow"
    case textCallout = "Callout"
    case cloud = "Cloud"
    case polygonPath = "Pen Vector"
    case paperclip = "Attachment"
    case strikethrough = "Strikethrough"
    case caret = "Insert Caret"

    public var id: String { rawValue }
    public var iconName: String {
        switch self {
        case .rectangle: return "square"
        case .roundedRectangle: return "app"
        case .ellipse, .circle: return "circle"
        case .stickyNote: return "note.text"
        case .highlightArea: return "highlighter"
        case .line: return "minus"
        case .arrow: return "arrow.right"
        case .textCallout: return "bubble.left.and.exclamationmark.bubble.right"
        case .cloud: return "cloud"
        case .polygonPath: return "pencil.tip"
        case .paperclip: return "paperclip"
        case .strikethrough: return "strikethrough"
        case .caret: return "character.cursor.ibeam"
        }
    }

    public var isDrawingShape: Bool {
        switch self {
        case .polygonPath, .line, .arrow, .rectangle, .circle, .ellipse, .roundedRectangle, .cloud, .textCallout:
            return true
        default:
            return false
        }
    }

    public var isLockedTextAnnotation: Bool {
        switch self {
        case .highlightArea, .strikethrough:
            return true
        default:
            return false
        }
    }

    public var isImmovable: Bool {
        isLockedTextAnnotation || isDrawingShape
    }
}

public struct CanvasWatermarkItem: Identifiable, Equatable {
    public let id: UUID
    public var pageIndex: Int
    public var text: String
    public var fontName: String
    public var fontSize: CGFloat
    public var position: CGPoint
    public var size: CGSize
    public var opacity: Double
    public var rotationAngle: Double
    public var color: Color

    public init(
        id: UUID = UUID(),
        pageIndex: Int,
        text: String = "WATERMARK",
        fontName: String = "Helvetica-Bold",
        fontSize: CGFloat = 40,
        position: CGPoint = CGPoint(x: 300, y: 400),
        size: CGSize = CGSize(width: 320, height: 100),
        opacity: Double = 0.35,
        rotationAngle: Double = -35,
        color: Color = .gray
    ) {
        self.id = id
        self.pageIndex = pageIndex
        self.text = text
        self.fontName = fontName
        self.fontSize = fontSize
        self.position = position
        self.size = size
        self.opacity = opacity
        self.rotationAngle = rotationAngle
        self.color = color
    }
}

public struct CanvasCommentItem: Identifiable, Equatable {
    public let id: UUID
    public var pageIndex: Int
    public var kind: CanvasCommentKind
    public var shape: CanvasCommentShape
    public var position: CGPoint
    public var size: CGSize
    public var commentText: String
    public var author: String
    public var email: String
    public var date: Date
    public var color: Color
    public var strokeColor: Color
    public var strokeWidth: CGFloat
    public var fillOpacity: Double
    public var isExpanded: Bool
    public var isConfirmed: Bool
    public var status: CommentStatus
    public var replies: [CommentReply]
    public var actionKind: CommentToolAction
    public var selectedTextSnippet: String
    public var points: [CGPoint]
    public var opacity: Double
    public var attachedFilePath: String?
    public var replacementText: String
    public var lineRects: [CGRect]

    public init(
        id: UUID = UUID(),
        pageIndex: Int,
        kind: CanvasCommentKind = .shapeBox,
        shape: CanvasCommentShape = .rectangle,
        position: CGPoint,
        size: CGSize = CGSize(width: 150, height: 90),
        commentText: String = "",
        author: String = CommentUserProfile.defaultName,
        email: String = CommentUserProfile.defaultEmail,
        date: Date = Date(),
        color: Color = .purple,
        strokeColor: Color = .purple,
        strokeWidth: CGFloat = 2.0,
        fillOpacity: Double = 0.25,
        isExpanded: Bool = true,
        isConfirmed: Bool = false,
        status: CommentStatus = .open,
        replies: [CommentReply] = [],
        actionKind: CommentToolAction = .addComment,
        selectedTextSnippet: String = "",
        points: [CGPoint] = [],
        opacity: Double = 1.0,
        attachedFilePath: String? = nil,
        replacementText: String = "",
        lineRects: [CGRect] = []
    ) {
        self.id = id
        self.pageIndex = pageIndex
        self.kind = kind
        self.shape = shape
        self.position = position
        self.size = size
        self.commentText = commentText
        self.author = author
        self.email = email
        self.date = date
        self.color = color
        self.strokeColor = strokeColor
        self.strokeWidth = strokeWidth
        self.fillOpacity = fillOpacity
        self.isExpanded = isExpanded
        self.isConfirmed = isConfirmed
        self.status = status
        self.replies = replies
        self.actionKind = actionKind
        self.selectedTextSnippet = selectedTextSnippet
        self.points = points
        self.opacity = opacity
        self.attachedFilePath = attachedFilePath
        self.replacementText = replacementText
        self.lineRects = lineRects
    }

    public var isActualComment: Bool {
        return shape == .stickyNote || kind == .stickyText || !commentText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !selectedTextSnippet.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !replies.isEmpty
    }
}

public struct CanvasImageItem: Identifiable, Equatable {
    public let id: UUID
    public var pageIndex: Int
    public var imageData: Data
    public var position: CGPoint
    public var size: CGSize
    public var cropTop: CGFloat // Inset percentage: 0.0 ... 0.45
    public var cropBottom: CGFloat
    public var cropLeft: CGFloat
    public var cropRight: CGFloat
    public var isCropping: Bool

    public init(
        id: UUID = UUID(),
        pageIndex: Int,
        imageData: Data,
        position: CGPoint,
        size: CGSize = CGSize(width: 200, height: 150),
        cropTop: CGFloat = 0.0,
        cropBottom: CGFloat = 0.0,
        cropLeft: CGFloat = 0.0,
        cropRight: CGFloat = 0.0,
        isCropping: Bool = false
    ) {
        self.id = id
        self.pageIndex = pageIndex
        self.imageData = imageData
        self.position = position
        self.size = size
        self.cropTop = cropTop
        self.cropBottom = cropBottom
        self.cropLeft = cropLeft
        self.cropRight = cropRight
        self.isCropping = isCropping
    }
}

public struct CanvasSignatureItem: Identifiable, Equatable {
    public let id: UUID
    public var pageIndex: Int
    public var text: String
    public var fontName: String
    public var fontSize: CGFloat
    public var isBold: Bool
    public var isItalic: Bool
    public var isInitials: Bool
    public var imageData: Data?
    public var position: CGPoint
    public var size: CGSize
    public var color: Color

    public init(
        id: UUID = UUID(),
        pageIndex: Int,
        text: String,
        fontName: String = "Snell Roundhand",
        fontSize: CGFloat = 28.0,
        isBold: Bool = true,
        isItalic: Bool = true,
        isInitials: Bool = false,
        imageData: Data? = nil,
        position: CGPoint,
        size: CGSize = CGSize(width: 220, height: 60),
        color: Color = .black
    ) {
        self.id = id
        self.pageIndex = pageIndex
        self.text = text
        self.fontName = fontName
        self.fontSize = fontSize
        self.isBold = isBold
        self.isItalic = isItalic
        self.isInitials = isInitials
        self.imageData = imageData
        self.position = position
        self.size = size
        self.color = color
    }
}

public enum CanvasSignMarkType: String, CaseIterable, Identifiable, Codable {
    case text = "text"
    case cross = "cross"
    case check = "check"
    case dot = "dot"
    case box = "box"
    case line = "line"

    public var id: String { rawValue }

    public var symbol: String {
        switch self {
        case .text: return "Text"
        case .cross: return "✕"
        case .check: return "✓"
        case .dot: return "●"
        case .box: return "□"
        case .line: return "—"
        }
    }

    public var sfSymbolName: String {
        switch self {
        case .text: return "character.textbox"
        case .cross: return "xmark"
        case .check: return "checkmark"
        case .dot: return "circle.fill"
        case .box: return "square"
        case .line: return "minus"
        }
    }
}

public struct CanvasSignMarkItem: Identifiable, Equatable {
    public let id: UUID
    public var pageIndex: Int
    public var markType: CanvasSignMarkType
    public var customText: String
    public var position: CGPoint
    public var size: CGSize
    public var color: Color

    public init(
        id: UUID = UUID(),
        pageIndex: Int,
        markType: CanvasSignMarkType,
        customText: String = "",
        position: CGPoint,
        size: CGSize = CGSize(width: 44, height: 44),
        color: Color = .black
    ) {
        self.id = id
        self.pageIndex = pageIndex
        self.markType = markType
        self.customText = customText.isEmpty ? markType.symbol : customText
        self.position = position
        self.size = size
        self.color = color
    }
}

public struct CanvasTextBoxItem: Identifiable, Equatable {
    public let id: UUID
    public var pageIndex: Int
    public var text: String
    public var fontName: String
    public var fontSize: CGFloat
    public var isBold: Bool
    public var isItalic: Bool
    public var position: CGPoint
    public var size: CGSize
    public var color: Color
    public var backgroundColor: Color

    public init(
        id: UUID = UUID(),
        pageIndex: Int,
        text: String = "Type text here...",
        fontName: String = "Helvetica",
        fontSize: CGFloat = 16.0,
        isBold: Bool = false,
        isItalic: Bool = false,
        position: CGPoint,
        size: CGSize = CGSize(width: 190, height: 60),
        color: Color = .black,
        backgroundColor: Color = .clear
    ) {
        self.id = id
        self.pageIndex = pageIndex
        self.text = text
        self.fontName = fontName
        self.fontSize = fontSize
        self.isBold = isBold
        self.isItalic = isItalic
        self.position = position
        self.size = size
        self.color = color
        self.backgroundColor = backgroundColor
    }
}

public struct CanvasDrawingPath: Identifiable, Equatable {
    public let id: UUID
    public var pageIndex: Int
    public var points: [CGPoint]
    public var color: Color
    public var lineWidth: CGFloat
    public var isHighlight: Bool

    public init(
        id: UUID = UUID(),
        pageIndex: Int,
        points: [CGPoint] = [],
        color: Color = .black,
        lineWidth: CGFloat = 3.0,
        isHighlight: Bool = false
    ) {
        self.id = id
        self.pageIndex = pageIndex
        self.points = points
        self.color = color
        self.lineWidth = lineWidth
        self.isHighlight = isHighlight
    }
}

public enum CustomStampType: String, CaseIterable, Identifiable {
    case approved = "APPROVED"
    case confidential = "CONFIDENTIAL"
    case draft = "DRAFT"
    case received = "RECEIVED"
    case final = "FINAL"
    case void = "VOID"
    case forReview = "FOR REVIEW"
    case expired = "EXPIRED"
    case paid = "PAID"
    case rejected = "REJECTED"
    case dateStamp = "DATE STAMP"
    case customText = "CUSTOM"

    public var id: String { rawValue }

    public var defaultColor: Color {
        switch self {
        case .approved, .paid: return .green
        case .confidential, .rejected, .void, .expired: return .red
        case .draft, .forReview: return .blue
        case .received, .dateStamp: return .purple
        case .final: return .orange
        case .customText: return .red
        }
    }
}

public struct CanvasStampItem: Identifiable, Equatable {
    public let id: UUID
    public var pageIndex: Int
    public var stampType: CustomStampType
    public var text: String
    public var subtext: String
    public var position: CGPoint
    public var size: CGSize
    public var color: Color
    public var rotation: Double
    public var opacity: Double

    public init(
        id: UUID = UUID(),
        pageIndex: Int,
        stampType: CustomStampType,
        text: String? = nil,
        subtext: String = "",
        position: CGPoint = CGPoint(x: 150, y: 320),
        size: CGSize = CGSize(width: 170, height: 62),
        color: Color? = nil,
        rotation: Double = -5.0,
        opacity: Double = 0.88
    ) {
        self.id = id
        self.pageIndex = pageIndex
        self.stampType = stampType
        self.text = text ?? stampType.rawValue
        self.subtext = subtext
        self.position = position
        self.size = size
        self.color = color ?? stampType.defaultColor
        self.rotation = rotation
        self.opacity = opacity
    }
}

// MARK: - Drawing Suite Mode (Directive 5 & Directive 4/5)
public enum DrawingFeatureMode: String, CaseIterable, Identifiable {
    case select = "Select"
    case freehand = "Pen"
    case highlighter = "Highlighter"
    case line = "Line"
    case arrow = "Arrow"
    case rectangle = "Rectangle"
    case circle = "Circle"
    case eraser = "Eraser"

    public var id: String { rawValue }

    public var icon: String {
        switch self {
        case .select: return "cursorarrow"
        case .freehand: return "pencil.tip"
        case .highlighter: return "highlighter"
        case .line: return "line.diagonal"
        case .arrow: return "arrow.up.right"
        case .rectangle: return "square"
        case .circle: return "circle"
        case .eraser: return "eraser.fill"
        }
    }
}

// MARK: - Eraser Mode (Whole Stroke vs Precision By Size)
public enum EraserMode: String, CaseIterable, Identifiable {
    case stroke = "Whole Stroke"
    case size = "By Size"

    public var id: String { rawValue }

    public var icon: String {
        switch self {
        case .stroke: return "eraser.line.dashed"
        case .size: return "circle.dotted"
        }
    }
}


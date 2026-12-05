import SwiftUI
import UniformTypeIdentifiers
import AppKit

public typealias PlatformImage = NSImage
public typealias PlatformColor = NSColor
public typealias PlatformFont = NSFont
public typealias PlatformView = NSView
public typealias PlatformBezierPath = NSBezierPath
public typealias PlatformRect = NSRect
public typealias PlatformPoint = NSPoint
public typealias PlatformSize = NSSize

// MARK: - macOS Pasteboard
public struct PlatformPasteboard {
    public static func setString(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    public static func getString() -> String? {
        return NSPasteboard.general.string(forType: .string)
    }
}

// MARK: - SwiftUI Image & Color Conveniences
extension Image {
    public init(platformImage: PlatformImage) {
        self.init(nsImage: platformImage)
    }
}

extension Color {
    public init(platformColor: PlatformColor) {
        self.init(nsColor: platformColor)
    }

    public var platformColor: PlatformColor {
        return PlatformColor(self)
    }

    public init?(hex: String) {
        var cleanHex = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleanHex.hasPrefix("#") { cleanHex.removeFirst() }
        guard cleanHex.count == 6 || cleanHex.count == 8,
              let intVal = UInt64(cleanHex, radix: 16) else { return nil }
        let r, g, b, a: Double
        if cleanHex.count == 6 {
            r = Double((intVal >> 16) & 0xFF) / 255.0
            g = Double((intVal >> 8) & 0xFF) / 255.0
            b = Double(intVal & 0xFF) / 255.0
            a = 1.0
        } else {
            r = Double((intVal >> 24) & 0xFF) / 255.0
            g = Double((intVal >> 16) & 0xFF) / 255.0
            b = Double((intVal >> 8) & 0xFF) / 255.0
            a = Double(intVal & 0xFF) / 255.0
        }
        self.init(.sRGB, red: r, green: g, blue: b, opacity: a)
    }

    public func toHex() -> String? {
        let ns = self.platformColor
        if let rgb = ns.usingColorSpace(.deviceRGB) ?? ns.usingColorSpace(.sRGB) {
            let r = max(0, min(255, Int(rgb.redComponent * 255.0)))
            let g = max(0, min(255, Int(rgb.greenComponent * 255.0)))
            let b = max(0, min(255, Int(rgb.blueComponent * 255.0)))
            return String(format: "#%02X%02X%02X", r, g, b)
        }
        return nil
    }
}

// MARK: - Canvas Background Themes
public enum CanvasTheme: String, CaseIterable, Identifiable {
    case system = "system"
    case light = "light"
    case dark = "dark"
    case midnight = "midnight"
    case sepia = "sepia"
    case white = "white"
    case custom = "custom"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .system: return "System Match"
        case .light: return "Paper Gray"
        case .dark: return "Studio Dark"
        case .midnight: return "Midnight Blue"
        case .sepia: return "Warm Sepia"
        case .white: return "Pure White"
        case .custom: return "Custom Color"
        }
    }

    public var previewColor: Color {
        switch self {
        case .system:
            return Color(NSColor.underPageBackgroundColor)
        case .light:
            return Color(red: 0.90, green: 0.91, blue: 0.93)
        case .dark:
            return Color(red: 0.17, green: 0.18, blue: 0.20)
        case .midnight:
            return Color(red: 0.08, green: 0.11, blue: 0.16)
        case .sepia:
            return Color(red: 0.95, green: 0.92, blue: 0.87)
        case .white:
            return Color.white
        case .custom:
            return Color.accentColor
        }
    }

    public func resolveColor(customHex: String = "") -> Color {
        if self == .custom, !customHex.isEmpty, let customClr = Color(hex: customHex) {
            return customClr
        }
        return previewColor
    }
}

// MARK: - Image Data Representation
extension PlatformImage {
    public func pngData() -> Data? {
        guard let tiffRepresentation = self.tiffRepresentation,
              let bitmapImage = NSBitmapImageRep(data: tiffRepresentation) else { return nil }
        return bitmapImage.representation(using: .png, properties: [:])
    }

    public func jpegData(compressionQuality: CGFloat = 0.85) -> Data? {
        guard let tiffRepresentation = self.tiffRepresentation,
              let bitmapImage = NSBitmapImageRep(data: tiffRepresentation) else { return nil }
        return bitmapImage.representation(using: .jpeg, properties: [.compressionFactor: compressionQuality])
    }
}

// MARK: - PostScript & PDFKit Safe Fonts
extension NSFont {
    /// Returns a PostScript-safe font for PDF annotations and PDFKit content streams.
    /// This prevents CoreText from throwing fallback warnings when private system UI fonts
    /// like `.SFNS...` or `.AppleSystemUIFont` are embedded in PDF dictionaries.
    public static func pdfSafeFont(name: String? = nil, size: CGFloat, bold: Bool = false, italic: Bool = false) -> NSFont {
        var baseFont: NSFont?
        if let name = name, !name.isEmpty, !name.hasPrefix("."), !name.hasPrefix("/") {
            baseFont = NSFont(name: name, size: size)
        }
        if baseFont == nil {
            let preferredName = bold ? (italic ? "Helvetica-BoldOblique" : "Helvetica-Bold") : (italic ? "Helvetica-Oblique" : "Helvetica")
            baseFont = NSFont(name: preferredName, size: size) ?? NSFont.userFont(ofSize: size) ?? NSFont.systemFont(ofSize: size)
        }
        guard var result = baseFont else { return NSFont.systemFont(ofSize: size) }

        if bold && !result.fontDescriptor.symbolicTraits.contains(.bold) {
            result = NSFontManager.shared.convert(result, toHaveTrait: .boldFontMask)
        }
        if italic && !result.fontDescriptor.symbolicTraits.contains(.italic) {
            result = NSFontManager.shared.convert(result, toHaveTrait: .italicFontMask)
        }

        // If the resulting font still uses a private system name, fallback to standard Helvetica
        if result.fontName.hasPrefix(".") || result.fontName.hasPrefix("/") {
            let fallbackName = bold ? (italic ? "Helvetica-BoldOblique" : "Helvetica-Bold") : (italic ? "Helvetica-Oblique" : "Helvetica")
            return NSFont(name: fallbackName, size: size) ?? result
        }
        return result
    }
}

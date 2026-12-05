import AppKit
import Foundation

public nonisolated struct ResolvedFontInfo: Sendable, Equatable {
    public let fontFamily: String
    public let isBold: Bool
    public let isItalic: Bool
    public let isMonospaced: Bool
    public let isSerif: Bool

    public init(
        fontFamily: String,
        isBold: Bool = false,
        isItalic: Bool = false,
        isMonospaced: Bool = false,
        isSerif: Bool = false
    ) {
        self.fontFamily = fontFamily
        self.isBold = isBold
        self.isItalic = isItalic
        self.isMonospaced = isMonospaced
        self.isSerif = isSerif
    }
}

public nonisolated final class SystemFontResolver: @unchecked Sendable {
    public static let shared = SystemFontResolver()

    private let systemFamilies: [String]
    private let systemFamiliesSet: Set<String>

    public let standardFamilies: [String] = [
        "Helvetica", "Arial", "Times New Roman", "Courier New", "Georgia",
        "Menlo", "Verdana", "Trebuchet MS", "Palatino", "Baskerville",
        "Futura", "Avenir", "Gill Sans", "Optima", "Didot"
    ]

    private init() {
        let families = NSFontManager.shared.availableFontFamilies.sorted {
            $0.localizedCaseInsensitiveCompare($1) == .orderedAscending
        }
        self.systemFamilies = families
        self.systemFamiliesSet = Set(families.map { $0.lowercased() })
    }

    /// Returns all font families installed on the current macOS system.
    public var allSystemFamilies: [String] {
        return systemFamilies
    }

    /// Cleans and extracts the true font name from PDF font descriptors.
    /// E.g., "ABCDEF+Calibri-Bold" -> "Calibri", "BAAAAA+TimesNewRomanPS-BoldItalicMT" -> "Times New Roman"
    public func cleanPdfFontName(_ rawName: String) -> String {
        var clean = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        if clean.isEmpty { return "Helvetica" }

        // Strip leading slash if any
        if clean.hasPrefix("/") {
            clean = String(clean.dropFirst())
        }

        // Strip 6-letter subset prefix: "ABCDEF+FontName"
        if let plusIdx = clean.firstIndex(of: "+"), clean.distance(from: clean.startIndex, to: plusIdx) == 6 {
            clean = String(clean[clean.index(after: plusIdx)...])
        }

        // Strip trailing PostScript suffix: "PSMT", "MT", "PS", "-Identity-H"
        let suffixesToRemove = ["-identity-h", "-identity-v", "psmt", "mt", "ps"]
        for s in suffixesToRemove {
            if clean.lowercased().hasSuffix(s) && clean.count > s.count + 2 {
                clean = String(clean.dropLast(s.count))
            }
        }

        return clean
    }

    /// Resolves an embedded PDF font name to an available macOS system font family with bold/italic traits.
    public func resolveFont(pdfFontName: String, fallbackFamily: String = "Helvetica") -> ResolvedFontInfo {
        let clean = cleanPdfFontName(pdfFontName)
        let lower = clean.lowercased()

        // Detect traits from font name
        let isBold = lower.contains("bold") || lower.contains("heavy") || lower.contains("black") ||
                     lower.contains("semibold") || lower.contains("demibold") || lower.contains("w6") || lower.contains("w7")
        let isItalic = lower.contains("italic") || lower.contains("oblique") || lower.contains("slant")
        let isMonospaced = lower.contains("mono") || lower.contains("courier") || lower.contains("consolas") ||
                           lower.contains("menlo") || lower.contains("fixed")
        let isSerif = lower.contains("times") || lower.contains("georgia") || lower.contains("palatino") ||
                      lower.contains("serif") || lower.contains("cambria") || lower.contains("baskerville") ||
                      lower.contains("didot") || lower.contains("garamond")

        // 1. Direct match with installed system font families
        for fam in systemFamilies {
            if fam.localizedCaseInsensitiveCompare(clean) == .orderedSame {
                return ResolvedFontInfo(fontFamily: fam, isBold: isBold, isItalic: isItalic, isMonospaced: isMonospaced, isSerif: isSerif)
            }
        }

        // 2. Check if clean name starts with or contains any system family
        for fam in systemFamilies {
            if lower.hasPrefix(fam.lowercased()) || clean.localizedCaseInsensitiveContains(fam) {
                return ResolvedFontInfo(fontFamily: fam, isBold: isBold, isItalic: isItalic, isMonospaced: isMonospaced, isSerif: isSerif)
            }
        }

        // 3. Known cross-platform PDF font aliases
        if lower.contains("times") {
            let fam = systemFamiliesSet.contains("times new roman") ? "Times New Roman" : (systemFamiliesSet.contains("times") ? "Times" : "Georgia")
            return ResolvedFontInfo(fontFamily: fam, isBold: isBold, isItalic: isItalic, isMonospaced: false, isSerif: true)
        } else if lower.contains("courier") {
            let fam = systemFamiliesSet.contains("courier new") ? "Courier New" : (systemFamiliesSet.contains("courier") ? "Courier" : "Menlo")
            return ResolvedFontInfo(fontFamily: fam, isBold: isBold, isItalic: isItalic, isMonospaced: true, isSerif: false)
        } else if lower.contains("arial") {
            let fam = systemFamiliesSet.contains("arial") ? "Arial" : "Helvetica"
            return ResolvedFontInfo(fontFamily: fam, isBold: isBold, isItalic: isItalic, isMonospaced: false, isSerif: false)
        } else if lower.contains("helvetica") {
            let fam = systemFamiliesSet.contains("helvetica neue") ? "Helvetica Neue" : "Helvetica"
            return ResolvedFontInfo(fontFamily: fam, isBold: isBold, isItalic: isItalic, isMonospaced: false, isSerif: false)
        } else if lower.contains("calibri") {
            let fam = systemFamiliesSet.contains("calibri") ? "Calibri" : "Helvetica"
            return ResolvedFontInfo(fontFamily: fam, isBold: isBold, isItalic: isItalic, isMonospaced: false, isSerif: false)
        } else if lower.contains("cambria") {
            let fam = systemFamiliesSet.contains("cambria") ? "Cambria" : (systemFamiliesSet.contains("georgia") ? "Georgia" : "Times New Roman")
            return ResolvedFontInfo(fontFamily: fam, isBold: isBold, isItalic: isItalic, isMonospaced: false, isSerif: true)
        } else if lower.contains("consolas") {
            let fam = systemFamiliesSet.contains("consolas") ? "Consolas" : "Menlo"
            return ResolvedFontInfo(fontFamily: fam, isBold: isBold, isItalic: isItalic, isMonospaced: true, isSerif: false)
        } else if lower.contains("georgia") {
            return ResolvedFontInfo(fontFamily: "Georgia", isBold: isBold, isItalic: isItalic, isMonospaced: false, isSerif: true)
        } else if lower.contains("menlo") {
            return ResolvedFontInfo(fontFamily: "Menlo", isBold: isBold, isItalic: isItalic, isMonospaced: true, isSerif: false)
        } else if lower.contains("palatino") {
            return ResolvedFontInfo(fontFamily: "Palatino", isBold: isBold, isItalic: isItalic, isMonospaced: false, isSerif: true)
        } else if lower.contains("baskerville") {
            return ResolvedFontInfo(fontFamily: "Baskerville", isBold: isBold, isItalic: isItalic, isMonospaced: false, isSerif: true)
        } else if lower.contains("verdana") {
            return ResolvedFontInfo(fontFamily: "Verdana", isBold: isBold, isItalic: isItalic, isMonospaced: false, isSerif: false)
        } else if lower.contains("tahoma") {
            return ResolvedFontInfo(fontFamily: "Tahoma", isBold: isBold, isItalic: isItalic, isMonospaced: false, isSerif: false)
        } else if lower.contains("trebuchet") {
            return ResolvedFontInfo(fontFamily: "Trebuchet MS", isBold: isBold, isItalic: isItalic, isMonospaced: false, isSerif: false)
        } else if lower.contains("sfpro") || lower.contains("sf pro") || lower.contains("system") {
            return ResolvedFontInfo(fontFamily: "Helvetica", isBold: isBold, isItalic: isItalic, isMonospaced: false, isSerif: false)
        }

        // 4. Fallback based on serif / mono traits
        if isMonospaced {
            return ResolvedFontInfo(fontFamily: "Menlo", isBold: isBold, isItalic: isItalic, isMonospaced: true, isSerif: false)
        }
        if isSerif {
            return ResolvedFontInfo(fontFamily: "Times New Roman", isBold: isBold, isItalic: isItalic, isMonospaced: false, isSerif: true)
        }

        let chosenFallback = systemFamiliesSet.contains(fallbackFamily.lowercased()) ? fallbackFamily : "Helvetica"
        return ResolvedFontInfo(fontFamily: chosenFallback, isBold: isBold, isItalic: isItalic, isMonospaced: false, isSerif: false)
    }

    /// Builds a deduplicated, structured list of font families for the UI picker:
    /// 1. Document Fonts (detected in the active PDF)
    /// 2. Standard macOS Typography
    /// 3. All System Fonts
    public func buildCategorizedFontFamilies(documentFonts: [String]) -> [String] {
        var result: [String] = []
        var seen = Set<String>()

        // 1. Document fonts first
        for font in documentFonts {
            let clean = font.trimmingCharacters(in: .whitespacesAndNewlines)
            if !clean.isEmpty && !seen.contains(clean.lowercased()) {
                seen.insert(clean.lowercased())
                result.append(clean)
            }
        }

        // 2. Standard macOS families
        for font in standardFamilies {
            if !seen.contains(font.lowercased()) && systemFamiliesSet.contains(font.lowercased()) {
                seen.insert(font.lowercased())
                result.append(font)
            }
        }

        // 3. All remaining installed system families
        for font in systemFamilies {
            if !seen.contains(font.lowercased()) {
                seen.insert(font.lowercased())
                result.append(font)
            }
        }

        return result
    }
}

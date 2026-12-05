import Foundation
import CoreGraphics
import AppKit

// MARK: - Low-level C Declarations

nonisolated public struct PDFCRect: Sendable {
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double
}

nonisolated public struct PDFCMetadata: @unchecked Sendable {
    public var title: UnsafePointer<CChar>? = nil
    public var author: UnsafePointer<CChar>? = nil
    public var subject: UnsafePointer<CChar>? = nil
    public var creator: UnsafePointer<CChar>? = nil
    public var producer: UnsafePointer<CChar>? = nil
    public var pageCount: Int32 = 0
    public var isEncrypted: Int32 = 0

    public init() {}
}

@_silgen_name("pdf_init")
nonisolated func c_pdf_init() -> Int32

@_silgen_name("pdf_shutdown")
nonisolated func c_pdf_shutdown()

@_silgen_name("pdf_get_engine_info")
nonisolated func c_pdf_get_engine_info() -> UnsafePointer<CChar>?

@_silgen_name("pdf_document_open")
nonisolated func c_pdf_document_open(
    _ filePath: UnsafePointer<CChar>?,
    _ password: UnsafePointer<CChar>?,
    _ outDoc: UnsafeMutablePointer<OpaquePointer?>?
) -> Int32

@_silgen_name("pdf_document_open_memory")
nonisolated func c_pdf_document_open_memory(
    _ data: UnsafePointer<UInt8>?,
    _ size: Int,
    _ password: UnsafePointer<CChar>?,
    _ outDoc: UnsafeMutablePointer<OpaquePointer?>?
) -> Int32

@_silgen_name("pdf_document_close")
nonisolated func c_pdf_document_close(_ doc: OpaquePointer?)

@_silgen_name("pdf_document_get_page_count")
nonisolated func c_pdf_document_get_page_count(_ doc: OpaquePointer?) -> Int32

@_silgen_name("pdf_document_get_metadata")
nonisolated func c_pdf_document_get_metadata(_ doc: OpaquePointer?, _ outMeta: UnsafeMutablePointer<PDFCMetadata>?) -> Int32

@_silgen_name("pdf_document_save_as")
nonisolated func c_pdf_document_save_as(_ doc: OpaquePointer?, _ destPath: UnsafePointer<CChar>?) -> Int32

@_silgen_name("pdf_document_get_page")
nonisolated func c_pdf_document_get_page(
    _ doc: OpaquePointer?,
    _ pageIndex: Int32,
    _ outPage: UnsafeMutablePointer<OpaquePointer?>?
) -> Int32

@_silgen_name("pdf_page_close")
nonisolated func c_pdf_page_close(_ page: OpaquePointer?)

@_silgen_name("pdf_page_get_size")
nonisolated func c_pdf_page_get_size(
    _ page: OpaquePointer?,
    _ outWidth: UnsafeMutablePointer<Double>?,
    _ outHeight: UnsafeMutablePointer<Double>?
) -> Int32

@_silgen_name("pdf_page_get_rotation")
nonisolated func c_pdf_page_get_rotation(_ page: OpaquePointer?) -> Int32

@_silgen_name("pdf_page_render_rgba")
nonisolated func c_pdf_page_render_rgba(
    _ page: OpaquePointer?,
    _ dpiScale: Double,
    _ bgColor: UInt32,
    _ outWidth: UnsafeMutablePointer<Int32>?,
    _ outHeight: UnsafeMutablePointer<Int32>?,
    _ outStride: UnsafeMutablePointer<Int32>?,
    _ outPixels: UnsafeMutablePointer<UnsafePointer<UInt8>?>?,
    _ outSize: UnsafeMutablePointer<Int>?
) -> Int32

@_silgen_name("pdf_page_free_bitmap")
nonisolated func c_pdf_page_free_bitmap(_ pixels: UnsafePointer<UInt8>?)

@_silgen_name("pdf_page_extract_text")
nonisolated func c_pdf_page_extract_text(
    _ page: OpaquePointer?,
    _ outText: UnsafeMutablePointer<UnsafeMutablePointer<CChar>?>?
) -> Int32

@_silgen_name("pdf_free_string")
nonisolated func c_pdf_free_string(_ str: UnsafeMutablePointer<CChar>?)

@_silgen_name("pdf_page_search")
nonisolated func c_pdf_page_search(
    _ page: OpaquePointer?,
    _ query: UnsafePointer<CChar>?,
    _ matchCase: Int32,
    _ outRects: UnsafeMutablePointer<UnsafeMutablePointer<PDFCRect>?>?,
    _ outCount: UnsafeMutablePointer<Int32>?
) -> Int32

@_silgen_name("pdf_free_rects")
nonisolated func c_pdf_free_rects(_ rects: UnsafeMutablePointer<PDFCRect>?)

nonisolated public struct PDFCTextBlock: @unchecked Sendable {
    public var id: UnsafePointer<CChar>? = nil
    public var bounds: PDFCRect = PDFCRect(x: 0, y: 0, width: 0, height: 0)
    public var text: UnsafePointer<CChar>? = nil
    public var font_name: UnsafePointer<CChar>? = nil
    public var font_size: Double = 0.0
    public var line_count: Int32 = 0

    public init() {}
}

@_silgen_name("pdf_page_get_text_blocks")
nonisolated func c_pdf_page_get_text_blocks(
    _ page: OpaquePointer?,
    _ outBlocks: UnsafeMutablePointer<UnsafeMutablePointer<PDFCTextBlock>?>?,
    _ outCount: UnsafeMutablePointer<Int32>?
) -> Int32

@_silgen_name("pdf_page_free_text_blocks")
nonisolated func c_pdf_page_free_text_blocks(
    _ blocks: UnsafeMutablePointer<PDFCTextBlock>?,
    _ count: Int32
)

@_silgen_name("pdf_page_update_text_block")
nonisolated func c_pdf_page_update_text_block(
    _ page: OpaquePointer?,
    _ blockId: UnsafePointer<CChar>?,
    _ newText: UnsafePointer<CChar>?
) -> Int32

// MARK: - Swift Public Model Types

public enum PDFError: Error, LocalizedError {
    case fileNotFound
    case invalidFormat
    case passwordRequired
    case invalidPassword
    case pageNotFound
    case renderFailed
    case writeFailed
    case internalError

    static func from(code: Int32) -> PDFError {
        switch code {
        case 1: return .fileNotFound
        case 2: return .invalidFormat
        case 3: return .passwordRequired
        case 4: return .invalidPassword
        case 5: return .pageNotFound
        case 6: return .renderFailed
        case 7: return .writeFailed
        default: return .internalError
        }
    }

    public var errorDescription: String? {
        switch self {
        case .fileNotFound: return "PDF file not found."
        case .invalidFormat: return "Invalid or corrupted PDF file."
        case .passwordRequired: return "This PDF document is password protected."
        case .invalidPassword: return "The password entered is incorrect."
        case .pageNotFound: return "Requested PDF page could not be located."
        case .renderFailed: return "Failed to render PDF page."
        case .writeFailed: return "Failed to save or write PDF document."
        case .internalError: return "Internal PDF engine error."
        }
    }
}

public struct PDFDocumentMetadata: Sendable {
    public let title: String
    public let author: String
    public let subject: String
    public let creator: String
    public let producer: String
    public let pageCount: Int
    public let isEncrypted: Bool
}

public struct PDFTextBlock: Identifiable, Equatable, Sendable {
    public let id: String
    public var rect: CGRect
    public var bounds: CGRect {
        get { rect }
        set { rect = newValue }
    }
    public var text: String
    public var fontName: String
    public var fontSize: Double
    public let lineCount: Int
    public let confidence: Float
    public var language: String
    public let isOcrDetected: Bool
    public var isBold: Bool
    public var isItalic: Bool
    public var textColorHex: String
    public var isHandwritten: Bool
    public var backgroundColorHex: String
    public var isUnderline: Bool = false
    public var isStrikethrough: Bool = false
    public var lineSpacingMultiplier: Double = 1.15

    public var fontFamily: String {
        return SystemFontResolver.shared.resolveFont(pdfFontName: fontName).fontFamily
    }

    public var textColor: NSColor {
        if textColorHex.hasPrefix("#") && textColorHex.count == 7 {
            let hex = String(textColorHex.dropFirst())
            if let intVal = UInt64(hex, radix: 16) {
                let r = CGFloat((intVal >> 16) & 0xFF) / 255.0
                let g = CGFloat((intVal >> 8) & 0xFF) / 255.0
                let b = CGFloat(intVal & 0xFF) / 255.0
                return NSColor(srgbRed: r, green: g, blue: b, alpha: 1.0)
            }
        }
        return .black
    }

    nonisolated public init(
        id: String,
        rect: CGRect,
        text: String,
        fontName: String,
        fontSize: Double,
        lineCount: Int,
        confidence: Float = 1.0,
        language: String = "English",
        isOcrDetected: Bool = false,
        isBold: Bool = false,
        isItalic: Bool = false,
        textColorHex: String = "#000000",
        isHandwritten: Bool = false,
        backgroundColorHex: String = "#FFFFFF",
        isUnderline: Bool = false,
        isStrikethrough: Bool = false,
        lineSpacingMultiplier: Double = 1.15
    ) {
        self.id = id
        self.rect = rect
        self.text = text
        self.fontName = fontName
        self.fontSize = fontSize
        self.lineCount = lineCount
        self.confidence = confidence
        self.language = language
        self.isOcrDetected = isOcrDetected
        self.isBold = isBold
        self.isItalic = isItalic
        self.textColorHex = textColorHex
        self.isHandwritten = isHandwritten
        self.backgroundColorHex = backgroundColorHex
        self.isUnderline = isUnderline
        self.isStrikethrough = isStrikethrough
        self.lineSpacingMultiplier = lineSpacingMultiplier
    }
}

// MARK: - Swift High-Level Classes

nonisolated public final class PDFPageHandle: @unchecked Sendable {
    nonisolated(unsafe) private var rawPage: OpaquePointer?
    public let index: Int
    public let size: CGSize
    public let rotation: Int

    init(raw: OpaquePointer, index: Int) {
        self.rawPage = raw
        self.index = index

        var w = 0.0, h = 0.0
        _ = c_pdf_page_get_size(raw, &w, &h)
        self.size = CGSize(width: w, height: h)
        self.rotation = Int(c_pdf_page_get_rotation(raw))
    }

    deinit {
        if let raw = rawPage {
            c_pdf_page_close(raw)
            rawPage = nil
        }
    }

    public nonisolated func renderCGImage(dpiScale: CGFloat = 2.0, backgroundColor: UInt32 = 0xFFFFFFFF) -> CGImage? {
        guard let raw = rawPage else { return nil }

        var w: Int32 = 0
        var h: Int32 = 0
        var stride: Int32 = 0
        var pixels: UnsafePointer<UInt8>? = nil
        var size: Int = 0

        let res = c_pdf_page_render_rgba(raw, Double(dpiScale), backgroundColor, &w, &h, &stride, &pixels, &size)
        guard res == 0, let p = pixels, size > 0 else {
            return nil
        }
        defer { c_pdf_page_free_bitmap(p) }

        let data = Data(bytes: p, count: size)
        guard let provider = CGDataProvider(data: data as CFData) else { return nil }

        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue)

        return CGImage(
            width: Int(w),
            height: Int(h),
            bitsPerComponent: 8,
            bitsPerPixel: 32,
            bytesPerRow: Int(stride),
            space: colorSpace,
            bitmapInfo: bitmapInfo,
            provider: provider,
            decode: nil,
            shouldInterpolate: true,
            intent: .defaultIntent
        )
    }

    public nonisolated func renderNSImage(dpiScale: CGFloat = 2.0) -> NSImage? {
        guard let cg = renderCGImage(dpiScale: dpiScale) else { return nil }
        let pointSize = NSSize(width: size.width, height: size.height)
        return NSImage(cgImage: cg, size: pointSize)
    }

    public nonisolated func renderPlatformImage(dpiScale: CGFloat = 2.0) -> PlatformImage? {
        return renderNSImage(dpiScale: dpiScale)
    }

    public nonisolated func extractText() -> String {
        guard let raw = rawPage else { return "" }
        var cStr: UnsafeMutablePointer<CChar>? = nil
        let res = c_pdf_page_extract_text(raw, &cStr)
        guard res == 0, let s = cStr else { return "" }
        defer { c_pdf_free_string(s) }
        return String(cString: s)
    }

    public func search(query: String, matchCase: Bool = false) -> [CGRect] {
        guard let raw = rawPage, !query.isEmpty else { return [] }
        var rects: UnsafeMutablePointer<PDFCRect>? = nil
        var count: Int32 = 0

        let res = query.withCString { qPtr in
            c_pdf_page_search(raw, qPtr, matchCase ? 1 : 0, &rects, &count)
        }

        guard res == 0, let rList = rects, count > 0 else { return [] }
        defer { c_pdf_free_rects(rList) }

        var result: [CGRect] = []
        result.reserveCapacity(Int(count))
        for i in 0..<Int(count) {
            let r = rList[i]
            result.append(CGRect(x: r.x, y: r.y, width: r.width, height: r.height))
        }
        return result
    }

    public nonisolated func getTextBlocks() -> [PDFTextBlock] {
        guard let raw = rawPage else { return [] }
        var blocksPtr: UnsafeMutablePointer<PDFCTextBlock>? = nil
        var count: Int32 = 0
        let res = c_pdf_page_get_text_blocks(raw, &blocksPtr, &count)
        guard res == 0, let ptr = blocksPtr, count > 0 else {
            return []
        }
        defer {
            c_pdf_page_free_text_blocks(ptr, count)
        }

        var results: [PDFTextBlock] = []
        results.reserveCapacity(Int(count))
        for i in 0..<Int(count) {
            let item = ptr[i]
            let idStr = item.id.flatMap { String(cString: $0) } ?? ""
            let textStr = item.text.flatMap { String(cString: $0) } ?? ""
            let fontStr = item.font_name.flatMap { String(cString: $0) } ?? "Helvetica"
            let rect = CGRect(x: item.bounds.x, y: item.bounds.y, width: item.bounds.width, height: item.bounds.height)
            results.append(PDFTextBlock(
                id: idStr,
                rect: rect,
                text: textStr,
                fontName: fontStr,
                fontSize: item.font_size,
                lineCount: Int(item.line_count)
            ))
        }
        return results
    }

    public nonisolated func updateTextBlock(blockId: String, newText: String) throws {
        guard let raw = rawPage else { throw PDFError.internalError }
        let res = blockId.withCString { bId in
            newText.withCString { nTxt in
                c_pdf_page_update_text_block(raw, bId, nTxt)
            }
        }
        if res != 0 {
            throw PDFError.from(code: res)
        }
    }
}

nonisolated public final class PDFDocumentHandle: @unchecked Sendable {
    nonisolated(unsafe) private var rawDoc: OpaquePointer?
    public let filePath: String
    public let pageCount: Int
    public let metadata: PDFDocumentMetadata

    private init(raw: OpaquePointer, path: String) {
        self.rawDoc = raw
        self.filePath = path
        self.pageCount = Int(c_pdf_document_get_page_count(raw))

        var cMeta = PDFCMetadata()
        _ = c_pdf_document_get_metadata(raw, &cMeta)

        let titleStr = cMeta.title.flatMap { String(cString: $0) } ?? ""
        let authorStr = cMeta.author.flatMap { String(cString: $0) } ?? ""
        let subjectStr = cMeta.subject.flatMap { String(cString: $0) } ?? ""
        let creatorStr = cMeta.creator.flatMap { String(cString: $0) } ?? ""
        let producerStr = cMeta.producer.flatMap { String(cString: $0) } ?? ""

        self.metadata = PDFDocumentMetadata(
            title: titleStr,
            author: authorStr,
            subject: subjectStr,
            creator: creatorStr,
            producer: producerStr,
            pageCount: Int(cMeta.pageCount),
            isEncrypted: cMeta.isEncrypted != 0
        )
    }

    deinit {
        if let raw = rawDoc {
            c_pdf_document_close(raw)
            rawDoc = nil
        }
    }

    public static func open(url: URL, password: String? = nil) throws -> PDFDocumentHandle {
        _ = c_pdf_init()
        var raw: OpaquePointer? = nil
        let path = url.path

        let code = path.withCString { pStr in
            if let pwd = password {
                return pwd.withCString { pwdStr in
                    c_pdf_document_open(pStr, pwdStr, &raw)
                }
            } else {
                return c_pdf_document_open(pStr, nil, &raw)
            }
        }

        guard code == 0, let validRaw = raw else {
            throw PDFError.from(code: code)
        }

        return PDFDocumentHandle(raw: validRaw, path: path)
    }

    public static func open(data: Data, password: String? = nil) throws -> PDFDocumentHandle {
        _ = c_pdf_init()
        var raw: OpaquePointer? = nil

        let code = data.withUnsafeBytes { buffer -> Int32 in
            guard let baseAddress = buffer.baseAddress?.assumingMemoryBound(to: UInt8.self) else {
                return 2 // Invalid format
            }
            if let pwd = password {
                return pwd.withCString { pwdStr in
                    c_pdf_document_open_memory(baseAddress, buffer.count, pwdStr, &raw)
                }
            } else {
                return c_pdf_document_open_memory(baseAddress, buffer.count, nil, &raw)
            }
        }

        guard code == 0, let validRaw = raw else {
            throw PDFError.from(code: code)
        }

        return PDFDocumentHandle(raw: validRaw, path: "memory://buffer.pdf")
    }

    public nonisolated func getPage(index: Int) throws -> PDFPageHandle {
        guard let raw = rawDoc else { throw PDFError.internalError }
        guard index >= 0 && index < pageCount else { throw PDFError.pageNotFound }

        var rawPage: OpaquePointer? = nil
        let code = c_pdf_document_get_page(raw, Int32(index), &rawPage)
        guard code == 0, let validPage = rawPage else {
            throw PDFError.from(code: code)
        }

        return PDFPageHandle(raw: validPage, index: index)
    }

    public nonisolated func saveAs(url: URL) throws {
        guard let raw = rawDoc else { throw PDFError.internalError }
        let code = url.path.withCString { cPath in
            c_pdf_document_save_as(raw, cPath)
        }
        if code != 0 {
            throw PDFError.from(code: code)
        }
    }

    public nonisolated func saveAsEncrypted(
        url: URL,
        userPassword: String?,
        ownerPassword: String?,
        allowPrinting: Bool = true,
        allowCopying: Bool = true
    ) throws {
        let tempUrl = FileManager.default.temporaryDirectory.appendingPathComponent("core_tmp_\(UUID().uuidString).pdf")
        try self.saveAs(url: tempUrl)
        defer { try? FileManager.default.removeItem(at: tempUrl) }

        guard let data = try? Data(contentsOf: tempUrl) else {
            throw PDFError.writeFailed
        }

        let success = DocumentViewModel.writeEncryptedPDFWithQuartz(
            sourceData: data,
            destinationUrl: url,
            userPassword: userPassword,
            ownerPassword: ownerPassword,
            allowPrinting: allowPrinting,
            allowCopying: allowCopying
        )

        if !success {
            throw PDFError.writeFailed
        }
    }

    public static func getEngineInfo() -> String {
        _ = c_pdf_init()
        guard let info = c_pdf_get_engine_info() else { return "Unknown" }
        return String(cString: info)
    }
}

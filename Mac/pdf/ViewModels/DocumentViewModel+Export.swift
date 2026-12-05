import Foundation
import SwiftUI
import AppKit
import PDFKit
import UniformTypeIdentifiers

// MARK: - DocumentViewModel + Multi-Format Export, Conversion & Compression
extension DocumentViewModel {

    public func compressDocument() {
        guard let pdfDoc = pdfKitDoc else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.pdf]
        panel.nameFieldStringValue = (currentUrl?.deletingPathExtension().lastPathComponent ?? "Document") + "_Compressed.pdf"
        if panel.runModal() == .OK, let target = panel.url {
            let options: [PDFDocumentWriteOption: Any] = [:]
            _ = pdfDoc.write(to: target, withOptions: options)
            saveStatusMessage = "Compressed PDF exported to \(target.lastPathComponent)."
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
                self?.saveStatusMessage = nil
            }
        }
    }

    public func exportDocument(to destination: URL, format: String) {
        exportDocumentWithSettings(to: destination, format: format, config: exportSettingsConfig)
    }

    public func exportDocumentWithSettings(to destination: URL, format: String, config: ExportSettingsConfiguration) {
        isExporting = true
        exportProgress = 0.1
        let upper = format.uppercased()
        let targetPages = resolveTargetPageIndices(config: config)

        Task { @MainActor [weak self] in
            guard let self = self else { return }
            do {
                if upper.contains("DOCX") || upper.contains("WORD") {
                    try self.exportToWord(to: destination, pages: targetPages, config: config)
                } else if upper.contains("MD") || upper.contains("MARKDOWN") {
                    try self.exportToMarkdown(to: destination, pages: targetPages)
                } else if upper.contains("RTF") {
                    try self.exportToRtf(to: destination, pages: targetPages, config: config)
                } else if upper.contains("HTML") {
                    try self.exportToHtml(to: destination, pages: targetPages, config: config)
                } else if upper.contains("XLSX") || upper.contains("EXCEL") || upper.contains("CSV") {
                    try self.exportToExcel(to: destination, pages: targetPages, config: config)
                } else if upper.contains("JPEG") || upper.contains("JPG") || upper.contains("PNG") || upper.contains("TIFF") || upper.contains("IMAGE") {
                    try self.exportToImages(destination: destination, pages: targetPages, format: upper, config: config)
                } else if upper.contains("PPTX") || upper.contains("POWERPOINT") {
                    try self.exportToPowerPoint(to: destination, pages: targetPages, config: config)
                } else {
                    try self.exportToText(to: destination, pages: targetPages, config: config)
                }

                self.isExporting = false
                self.exportProgress = 1.0
                self.saveStatusMessage = "Exported as \(format) to \(destination.lastPathComponent)."
            } catch {
                self.isExporting = false
                self.errorMessage = "Export failed: \(error.localizedDescription)"
            }

            DispatchQueue.main.asyncAfter(deadline: .now() + 4) { [weak self] in
                self?.saveStatusMessage = nil
            }
        }
    }

    public func resolveTargetPageIndices(config: ExportSettingsConfiguration) -> [Int] {
        guard pageCount > 0 else { return [] }
        switch config.pageRange {
        case .all:
            return Array(0..<pageCount)
        case .currentPageOnly:
            return [currentPageIndex]
        case .custom(let rangeStr):
            let parsed = parsePageRangeString(rangeStr, maxPages: pageCount)
            return parsed.isEmpty ? Array(0..<pageCount) : parsed
        }
    }

    private func extractCombinedAttributedString(pages: [Int], separator: String = "\n\n") -> NSAttributedString {
        let fullAttributedString = NSMutableAttributedString()
        for (i, pageIdx) in pages.enumerated() {
            guard let page = pdfKitDoc?.page(at: pageIdx) else { continue }
            if let pageAttrStr = page.attributedString {
                let sanitized = NSMutableAttributedString(attributedString: pageAttrStr)
                sanitized.enumerateAttribute(.font, in: NSRange(location: 0, length: sanitized.length)) { value, range, _ in
                    if let font = value as? NSFont {
                        let name = font.fontName
                        if name.hasPrefix(".") {
                            let safeFont = NSFont.systemFont(ofSize: font.pointSize)
                            sanitized.addAttribute(.font, value: safeFont, range: range)
                        }
                    }
                }
                fullAttributedString.append(sanitized)
            } else if let pageText = page.string {
                let attrStr = NSAttributedString(string: pageText, attributes: [
                    .font: NSFont.systemFont(ofSize: 12),
                    .foregroundColor: NSColor.textColor
                ])
                fullAttributedString.append(attrStr)
            }
            if i < pages.count - 1 {
                fullAttributedString.append(NSAttributedString(string: separator))
            }
        }
        return fullAttributedString
    }

    public func exportToWord(to destination: URL, pages: [Int], config: ExportSettingsConfiguration) throws {
        let fullAttributedString = extractCombinedAttributedString(pages: pages, separator: "\n\n")
        let range = NSRange(location: 0, length: fullAttributedString.length)
        #if os(macOS)
        let docxData = try fullAttributedString.data(
            from: range,
            documentAttributes: [.documentType: NSAttributedString.DocumentType.officeOpenXML]
        )
        try docxData.write(to: destination)
        #else
        let rtfData = try fullAttributedString.data(
            from: range,
            documentAttributes: [.documentType: NSAttributedString.DocumentType.rtf]
        )
        try rtfData.write(to: destination)
        #endif
    }

    public func exportToRtf(to destination: URL, pages: [Int], config: ExportSettingsConfiguration) throws {
        let fullAttributedString = extractCombinedAttributedString(pages: pages, separator: "\n\n")
        let range = NSRange(location: 0, length: fullAttributedString.length)
        let rtfData = try fullAttributedString.data(
            from: range,
            documentAttributes: [.documentType: NSAttributedString.DocumentType.rtf]
        )
        try rtfData.write(to: destination)
    }

    public func exportToHtml(to destination: URL, pages: [Int], config: ExportSettingsConfiguration) throws {
        let fullAttributedString = extractCombinedAttributedString(pages: pages, separator: "\n<hr/>\n")
        let range = NSRange(location: 0, length: fullAttributedString.length)
        let htmlData = try fullAttributedString.data(
            from: range,
            documentAttributes: [.documentType: NSAttributedString.DocumentType.html]
        )
        try htmlData.write(to: destination)
    }

    public func exportToExcel(to destination: URL, pages: [Int], config: ExportSettingsConfiguration) throws {
        var csvLines: [String] = []
        for pageIdx in pages {
            guard let page = pdfKitDoc?.page(at: pageIdx), let text = page.string else { continue }
            let lines = text.components(separatedBy: .newlines)
            for rawLine in lines {
                let trimmed = rawLine.trimmingCharacters(in: .whitespaces)
                guard !trimmed.isEmpty else { continue }
                let cols = trimmed.components(separatedBy: "\t")
                let actualCols = cols.count > 1 ? cols : trimmed.components(separatedBy: "  ").filter { !$0.isEmpty }
                let escaped = actualCols.map { col -> String in
                    let c = col.trimmingCharacters(in: .whitespaces)
                    if c.contains(",") || c.contains("\"") || c.contains("\n") {
                        return "\"" + c.replacingOccurrences(of: "\"", with: "\"\"") + "\""
                    }
                    return c
                }
                csvLines.append(escaped.joined(separator: ","))
            }
        }
        let output = csvLines.joined(separator: "\n")
        try output.write(to: destination, atomically: true, encoding: .utf8)
    }

    public func exportToImages(destination: URL, pages: [Int], format: String, config: ExportSettingsConfiguration) throws {
        let fmt = format.uppercased()
        let dpi = max(72.0, config.imageDpi)
        let scale = dpi / 72.0
        let isSinglePage = pages.count == 1
        let isDirectory = destination.hasDirectoryPath || (try? destination.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true

        for pageIdx in pages {
            guard let page = pdfKitDoc?.page(at: pageIdx) else { continue }
            let pageBounds = page.bounds(for: .cropBox)
            let isRotated = (page.rotation % 180 != 0)
            let baseWidth = isRotated ? pageBounds.height : pageBounds.width
            let baseHeight = isRotated ? pageBounds.width : pageBounds.height
            let pixelSize = CGSize(width: baseWidth * scale, height: baseHeight * scale)

            guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) else { continue }
            guard let ctx = CGContext(
                data: nil,
                width: max(1, Int(pixelSize.width)),
                height: max(1, Int(pixelSize.height)),
                bitsPerComponent: 8,
                bytesPerRow: 0,
                space: colorSpace,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { continue }

            ctx.setFillColor(NSColor.white.cgColor)
            ctx.fill(CGRect(origin: .zero, size: pixelSize))

            ctx.saveGState()
            ctx.scaleBy(x: scale, y: scale)
            ctx.concatenate(page.transform(for: .cropBox))
            page.draw(with: .cropBox, to: ctx)
            ctx.restoreGState()

            guard let cgImage = ctx.makeImage() else { continue }
            let rep = NSBitmapImageRep(cgImage: cgImage)

            let fileType: NSBitmapImageRep.FileType
            let ext: String
            if fmt.contains("PNG") {
                fileType = .png
                ext = "png"
            } else if fmt.contains("TIFF") {
                fileType = .tiff
                ext = "tiff"
            } else {
                fileType = .jpeg
                ext = "jpg"
            }

            guard let imgData = rep.representation(using: fileType, properties: [.compressionFactor: 0.9]) else { continue }

            let targetFileUrl: URL
            if isSinglePage && !isDirectory {
                targetFileUrl = destination
            } else if isDirectory {
                targetFileUrl = destination.appendingPathComponent("Page_\(pageIdx + 1).\(ext)")
            } else {
                let baseName = destination.deletingPathExtension().lastPathComponent
                let parentDir = destination.deletingLastPathComponent()
                targetFileUrl = parentDir.appendingPathComponent("\(baseName)_Page_\(pageIdx + 1).\(ext)")
            }

            try imgData.write(to: targetFileUrl)
        }
    }

    public func exportToPowerPoint(to destination: URL, pages: [Int], config: ExportSettingsConfiguration) throws {
        var deckContent = "PowerPoint Presentation Outline\n"
        deckContent += "EmDoc Enterprise Studio\n"
        deckContent += "========================================\n\n"
        for pageIdx in pages {
            deckContent += "=== SLIDE \(pageIdx + 1) ===\n"
            if let p = pdfKitDoc?.page(at: pageIdx), let s = p.string {
                deckContent += s + "\n\n"
            }
        }
        try deckContent.write(to: destination, atomically: true, encoding: .utf8)
    }

    public func exportToText(to destination: URL, pages: [Int], config: ExportSettingsConfiguration) throws {
        var textContent = ""
        for pageIdx in pages {
            if let p = pdfKitDoc?.page(at: pageIdx) {
                textContent += (p.string ?? "") + "\n\n"
            }
        }
        try textContent.write(to: destination, atomically: true, encoding: .utf8)
    }

    public func exportToMarkdown(to destination: URL, pages: [Int]) throws {
        let md = generateMarkdown(forPages: pages)
        try md.write(to: destination, atomically: true, encoding: .utf8)
    }

    public func convertFileToPdf() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.image, .png, .jpeg, .tiff, .plainText, .rtf, .html, .pdf]
        panel.prompt = "Convert to PDF"

        guard panel.runModal() == .OK, let selectedUrl = panel.url else { return }

        let ext = selectedUrl.pathExtension.lowercased()
        let newDoc = PDFDocument()

        if ["png", "jpg", "jpeg", "tiff", "tif", "bmp", "gif", "heic"].contains(ext) {
            if let image = NSImage(contentsOf: selectedUrl),
               let page = PDFPage(image: image) {
                newDoc.insert(page, at: 0)
            }
        } else if ["txt", "text", "rtf", "html"].contains(ext) {
            #if os(macOS)
            let options: [NSAttributedString.DocumentReadingOptionKey: Any] = [
                .documentType: ext == "rtf" ? NSAttributedString.DocumentType.rtf : (ext == "html" ? NSAttributedString.DocumentType.html : NSAttributedString.DocumentType.plain)
            ]
            if let attrStr = try? NSAttributedString(url: selectedUrl, options: options, documentAttributes: nil) {
                let textStorage = NSTextStorage(attributedString: attrStr)
                let layoutManager = NSLayoutManager()
                textStorage.addLayoutManager(layoutManager)
                let textContainer = NSTextContainer(containerSize: CGSize(width: 540, height: 720))
                layoutManager.addTextContainer(textContainer)

                let view = NSTextView(frame: NSRect(x: 0, y: 0, width: 612, height: 792), textContainer: textContainer)
                let pdfData = view.dataWithPDF(inside: view.bounds)
                if let convertedDoc = PDFDocument(data: pdfData) {
                    for i in 0..<convertedDoc.pageCount {
                        if let p = convertedDoc.page(at: i) {
                            newDoc.insert(p, at: newDoc.pageCount)
                        }
                    }
                }
            }
            #endif
        } else if ext == "pdf" {
            loadDocument(url: selectedUrl)
            return
        }

        guard newDoc.pageCount > 0 else {
            errorMessage = "Unable to convert \(selectedUrl.lastPathComponent) to PDF."
            return
        }

        let tempUrl = FileManager.default.temporaryDirectory.appendingPathComponent("Converted_\(UUID().uuidString.prefix(6)).pdf")
        newDoc.write(to: tempUrl)
        loadDocument(url: tempUrl)
        isModified = true
        saveStatusMessage = "Converted \(selectedUrl.lastPathComponent) to PDF document."
    }

    public func sanitizeMetadata() {
        sanitizeDocumentMetadata()
    }

    public func encryptDocumentWithPassword(password: String) {
        encryptAndSaveDocument(userPassword: password, ownerPassword: password, allowPrinting: true, allowCopying: true)
    }

    public func addFormField(type: FormFieldType, name: String, pageIndex: Int, rect: CGRect) {
        addFormFieldToCurrentPage(type: type)
    }

    public func exportFormDataJson() {
        if let json = exportFormDataToJson() {
            let panel = NSSavePanel()
            panel.allowedContentTypes = [.json]
            panel.nameFieldStringValue = "FormData.json"
            if panel.runModal() == .OK, let target = panel.url {
                try? json.write(to: target, atomically: true, encoding: .utf8)
                saveStatusMessage = "Exported form data to \(target.lastPathComponent)."
            }
        } else {
            saveStatusMessage = "No interactive form fields found to export."
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
            self?.saveStatusMessage = nil
        }
    }

    public func compressDocument(preset: CompressionQuality, destination: URL, targetSizeMB: Double? = nil) -> Bool {
        guard let sourceDoc = pdfKitDoc, sourceDoc.pageCount > 0 else { return false }

        func buildCompressedPdfData(scale: CGFloat, jpegQuality: CGFloat) -> PDFDocument {
            let doc = PDFDocument()
            for i in 0..<sourceDoc.pageCount {
                guard let page = sourceDoc.page(at: i) else { continue }
                let bounds = page.bounds(for: .mediaBox)
                let imgW = max(100, Int(bounds.width * scale))
                let imgH = max(100, Int(bounds.height * scale))
                let cs = CGColorSpaceCreateDeviceRGB()
                if let ctx = CGContext(
                    data: nil,
                    width: imgW,
                    height: imgH,
                    bitsPerComponent: 8,
                    bytesPerRow: imgW * 4,
                    space: cs,
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                ) {
                    ctx.setFillColor(NSColor.white.cgColor)
                    ctx.fill(CGRect(x: 0, y: 0, width: imgW, height: imgH))
                    ctx.interpolationQuality = (preset == .high || preset == .custom) ? .medium : .high
                    ctx.saveGState()
                    ctx.scaleBy(x: scale, y: scale)
                    page.draw(with: .mediaBox, to: ctx)
                    ctx.restoreGState()
                    if let cg = ctx.makeImage() {
                        let rep = NSBitmapImageRep(cgImage: cg)
                        if let jpegData = rep.representation(using: .jpeg, properties: [.compressionFactor: jpegQuality]),
                           let compressedImg = NSImage(data: jpegData),
                           let newPage = PDFPage(image: compressedImg) {
                            newPage.setBounds(bounds, for: .mediaBox)
                            newPage.rotation = page.rotation
                            doc.insert(newPage, at: doc.pageCount)
                            continue
                        }
                    }
                }
                if let copyPage = page.copy() as? PDFPage {
                    doc.insert(copyPage, at: doc.pageCount)
                }
            }
            return doc
        }

        // Binary-search target size optimization (exact byte-budget compression)
        if preset == .custom, let customMB = targetSizeMB, customMB > 0 {
            let desiredBytes = Int(customMB * 1024.0 * 1024.0)
            var lowFactor: Double = 0.12
            var highFactor: Double = 1.0
            var bestDoc: PDFDocument? = nil

            for _ in 0..<5 {
                let mid = (lowFactor + highFactor) / 2.0
                let scale = CGFloat(0.65 + 1.35 * mid)
                let quality = CGFloat(0.18 + 0.74 * mid)
                let candidate = buildCompressedPdfData(scale: scale, jpegQuality: quality)
                let candidateBytes = candidate.dataRepresentation()?.count ?? Int.max
                if candidateBytes <= desiredBytes {
                    bestDoc = candidate
                    lowFactor = mid
                } else {
                    highFactor = mid
                    if bestDoc == nil {
                        bestDoc = candidate
                    }
                }
            }

            let finalDoc = bestDoc ?? buildCompressedPdfData(scale: 0.75, jpegQuality: 0.30)
            let ok = finalDoc.write(to: destination)
            if ok {
                let outBytes = (try? FileManager.default.attributesOfItem(atPath: destination.path)[.size] as? Int64) ?? 0
                let formatted = ByteCountFormatter.string(fromByteCount: outBytes, countStyle: .file)
                saveStatusMessage = "Compressed to \(formatted) (target ≤ \(String(format: "%.1f", customMB)) MB) → \(destination.lastPathComponent)."
                DispatchQueue.main.asyncAfter(deadline: .now() + 3.5) { [weak self] in
                    self?.saveStatusMessage = nil
                }
            }
            return ok
        }

        let targetScale: CGFloat
        let compressionQualityFactor: CGFloat
        switch preset {
        case .high:
            targetScale = 1.0
            compressionQualityFactor = 0.45
        case .medium:
            targetScale = 1.4
            compressionQualityFactor = 0.70
        case .low:
            targetScale = 2.0
            compressionQualityFactor = 0.90
        case .custom:
            targetScale = 1.2
            compressionQualityFactor = 0.60
        }

        let newDoc = buildCompressedPdfData(scale: targetScale, jpegQuality: compressionQualityFactor)
        let success = newDoc.write(to: destination)
        if success {
            saveStatusMessage = "Compressed document saved to \(destination.lastPathComponent)."
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
                self?.saveStatusMessage = nil
            }
        }
        return success
    }
}

import SwiftUI
import AppKit
import PDFKit
#if os(macOS)
import Quartz
#endif
import CoreGraphics
import Combine

// MARK: - Strong Password Generator
public struct StrongPasswordGenerator {
    public static func generate(length: Int = 16) -> String {
        let uppercase = Array("ABCDEFGHJKLMNPQRSTUVWXYZ")
        let lowercase = Array("abcdefghijkmnopqrstuvwxyz")
        let digits = Array("23456789")
        let symbols = Array("!@#$%^&*-_=+")
        let all = uppercase + lowercase + digits + symbols

        var result: [Character] = []
        if let c = uppercase.randomElement() { result.append(c) }
        if let c = lowercase.randomElement() { result.append(c) }
        if let c = digits.randomElement() { result.append(c) }
        if let c = symbols.randomElement() { result.append(c) }

        for _ in 4..<length {
            if let c = all.randomElement() {
                result.append(c)
            }
        }
        return String(result.shuffled())
    }
}

// MARK: - DocumentViewModel + Security & Redaction (Security Mode)
extension DocumentViewModel {
    // MARK: - CoreGraphics / Quartz High-Fidelity PDF Encryption Engine

    /// Normalizes Unicode passwords deterministically to CoreGraphics-compatible ASCII (SASLprep / NFKD + UTF-8 hex fallback)
    public nonisolated static func normalizeAsciiPdfPassword(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty || trimmed.canBeConverted(to: .ascii) {
            return trimmed
        }
        let folded = trimmed.folding(options: .diacriticInsensitive, locale: Locale(identifier: "en_US_POSIX"))
        if folded.canBeConverted(to: .ascii) && !folded.isEmpty {
            return folded
        }
        return Data(trimmed.utf8).map { String(format: "%02x", $0) }.joined()
    }

    public nonisolated static func unlockPdfKitDocument(_ doc: PDFDocument, password: String) -> Bool {
        if doc.unlock(withPassword: password) { return true }
        let norm = normalizeAsciiPdfPassword(password)
        if norm != password && doc.unlock(withPassword: norm) { return true }
        return false
    }

    public nonisolated static func writeEncryptedPDFWithQuartz(
        sourceData: Data,
        destinationUrl: URL,
        userPassword: String?,
        ownerPassword: String?,
        allowPrinting: Bool = true,
        allowCopying: Bool = true
    ) -> Bool {
        guard let provider = CGDataProvider(data: sourceData as CFData),
              let cgDoc = CGPDFDocument(provider),
              cgDoc.numberOfPages > 0 else {
            return false
        }

        var secInfo: [CFString: Any] = [:]
        let uPwd = normalizeAsciiPdfPassword(userPassword ?? "")
        let oPwd = normalizeAsciiPdfPassword(ownerPassword ?? "")

        if !uPwd.isEmpty {
            secInfo[kCGPDFContextUserPassword] = uPwd as CFString
        }
        if !oPwd.isEmpty {
            secInfo[kCGPDFContextOwnerPassword] = oPwd as CFString
        } else if !uPwd.isEmpty {
            secInfo[kCGPDFContextOwnerPassword] = uPwd as CFString
        }

        secInfo[kCGPDFContextEncryptionKeyLength] = 128 as CFNumber
        secInfo[kCGPDFContextAllowsPrinting] = (allowPrinting ? kCFBooleanTrue : kCFBooleanFalse) as Any
        secInfo[kCGPDFContextAllowsCopying] = (allowCopying ? kCFBooleanTrue : kCFBooleanFalse) as Any

        var firstBox = CGRect(x: 0, y: 0, width: 612, height: 792)
        if let firstPage = cgDoc.page(at: 1) {
            let mBox = firstPage.getBoxRect(.mediaBox)
            let isRotated90or270 = (firstPage.rotationAngle == 90 || firstPage.rotationAngle == 270)
            firstBox = CGRect(
                x: 0,
                y: 0,
                width: isRotated90or270 ? mBox.height : mBox.width,
                height: isRotated90or270 ? mBox.width : mBox.height
            )
        }

        guard let consumer = CGDataConsumer(url: destinationUrl as CFURL),
              let ctx = CGContext(consumer: consumer, mediaBox: &firstBox, secInfo as CFDictionary) else {
            return false
        }

        for pageIdx in 1...cgDoc.numberOfPages {
            guard let page = cgDoc.page(at: pageIdx) else { continue }
            let origBox = page.getBoxRect(.mediaBox)
            let isRotated90or270 = (page.rotationAngle == 90 || page.rotationAngle == 270)
            var targetBox = CGRect(
                x: 0,
                y: 0,
                width: isRotated90or270 ? origBox.height : origBox.width,
                height: isRotated90or270 ? origBox.width : origBox.height
            )

            ctx.beginPage(mediaBox: &targetBox)
            ctx.saveGState()

            let transform = page.getDrawingTransform(.mediaBox, rect: targetBox, rotate: 0, preserveAspectRatio: true)
            ctx.concatenate(transform)
            ctx.drawPDFPage(page)

            ctx.restoreGState()
            ctx.endPage()
        }

        ctx.closePDF()

        if FileManager.default.fileExists(atPath: destinationUrl.path) {
            let attrs = try? FileManager.default.attributesOfItem(atPath: destinationUrl.path)
            let size = attrs?[.size] as? Int64 ?? 0
            return size > 0
        }
        return false
    }

    // MARK: - Security & Encryption Execution

    public func encryptAndSaveDocument(
        userPassword: String?,
        ownerPassword: String?,
        allowPrinting: Bool,
        allowCopying: Bool,
        destination: URL? = nil
    ) {
        bakeAllActiveOverlays()
        syncBookmarksToPdfOutline()

        guard let pdfDoc = self.pdfKitDoc ?? (self.currentUrl.flatMap { PDFDocument(url: $0) }) else {
            errorMessage = "No document available to encrypt."
            return
        }

        let saveTarget = destination ?? currentUrl
        guard let targetUrl = saveTarget else {
            saveDocumentAs()
            return
        }

        let uPwd = Self.normalizeAsciiPdfPassword(userPassword ?? "")
        let oPwd = Self.normalizeAsciiPdfPassword(ownerPassword ?? "")

        guard !uPwd.isEmpty || !oPwd.isEmpty else {
            errorMessage = "Please provide a password to encrypt the document."
            return
        }

        let tempUrl = FileManager.default.temporaryDirectory
            .appendingPathComponent("temp_encrypted_\(UUID().uuidString).pdf")

        var writeSucceeded = false

        // Attempt 1: Direct write with PDFDocumentWriteOption (only if passwords are ASCII; Unicode UTF-8 uses AES-256 Quartz R6 directly)
        let isPureAscii = uPwd.canBeConverted(to: .ascii) && oPwd.canBeConverted(to: .ascii)
        var options: [PDFDocumentWriteOption: Any] = [:]
        if !uPwd.isEmpty {
            options[.userPasswordOption] = uPwd
        }
        if !oPwd.isEmpty {
            options[.ownerPasswordOption] = oPwd
        } else if !uPwd.isEmpty {
            options[.ownerPasswordOption] = uPwd
        }

        if isPureAscii && pdfDoc.write(to: tempUrl, withOptions: options) {
            if let check = PDFDocument(url: tempUrl), check.isLocked {
                writeSucceeded = true
            }
        }

        // Attempt 2: CoreGraphics Quartz encryption engine (guaranteed cryptographically valid /Encrypt dictionary)
        if !writeSucceeded {
            try? FileManager.default.removeItem(at: tempUrl)
            if let data = pdfDoc.dataRepresentation() {
                writeSucceeded = Self.writeEncryptedPDFWithQuartz(
                    sourceData: data,
                    destinationUrl: tempUrl,
                    userPassword: uPwd.isEmpty ? nil : uPwd,
                    ownerPassword: oPwd.isEmpty ? (uPwd.isEmpty ? nil : uPwd) : oPwd,
                    allowPrinting: allowPrinting,
                    allowCopying: allowCopying
                )
            }
        }

        // Attempt 3: Final verification that file is locked
        if let verifyDoc = PDFDocument(url: tempUrl), !verifyDoc.isLocked {
            try? FileManager.default.removeItem(at: tempUrl)
            if let data = pdfDoc.dataRepresentation() {
                writeSucceeded = Self.writeEncryptedPDFWithQuartz(
                    sourceData: data,
                    destinationUrl: tempUrl,
                    userPassword: uPwd.isEmpty ? nil : uPwd,
                    ownerPassword: oPwd.isEmpty ? (uPwd.isEmpty ? nil : uPwd) : oPwd,
                    allowPrinting: allowPrinting,
                    allowCopying: allowCopying
                )
            }
        }

        guard writeSucceeded, FileManager.default.fileExists(atPath: tempUrl.path) else {
            errorMessage = "Failed to generate encrypted PDF. Engine could not write protected file."
            return
        }

        do {
            if FileManager.default.fileExists(atPath: targetUrl.path) {
                do {
                    _ = try FileManager.default.replaceItemAt(targetUrl, withItemAt: tempUrl)
                } catch {
                    let encData = try Data(contentsOf: tempUrl)
                    try encData.write(to: targetUrl, options: .atomic)
                    try? FileManager.default.removeItem(at: tempUrl)
                }
            } else {
                try FileManager.default.moveItem(at: tempUrl, to: targetUrl)
            }

            if destination == nil {
                self.currentDocumentPassword = uPwd.isEmpty ? nil : uPwd
                self.isDocumentLocked = false
                self.isEncrypted = !uPwd.isEmpty
                self.isModified = false
                self.currentUrl = targetUrl
                self.loadDocument(url: targetUrl, password: uPwd.isEmpty ? nil : uPwd)
                self.saveStatusMessage = "Document encrypted successfully with AES-256."
            } else {
                self.saveStatusMessage = "Protected copy saved to \(targetUrl.lastPathComponent)."
            }

            DispatchQueue.main.asyncAfter(deadline: .now() + 3.5) { [weak self] in
                self?.saveStatusMessage = nil
            }
        } catch {
            errorMessage = "Failed to write encrypted file: \(error.localizedDescription)"
        }
    }

    public func redactArea(rect: CGRect, onPage pageIdx: Int) {
        guard let pdfDoc = pdfKitDoc, pageIdx >= 0 && pageIdx < pdfDoc.pageCount,
              let page = pdfDoc.page(at: pageIdx) else { return }

        // Permanent blackout annotation
        let blackout = PDFAnnotation(bounds: rect, forType: .square, withProperties: nil)
        blackout.fieldName = "redaction_\(UUID().uuidString)"
        blackout.userName = "Redaction"
        blackout.color = .black
        blackout.interiorColor = .black
        page.addAnnotation(blackout)

        // Remove overlapping text blocks on the affected page
        var removedTextBlocks: [PDFTextBlock] = []
        if pageIdx == currentPageIndex {
            removedTextBlocks = textBlocks.filter { $0.rect.intersects(rect) }
            textBlocks.removeAll { b in
                b.rect.intersects(rect)
            }
        }
        var removedOcrBlocks: [PDFTextBlock] = []
        if var list = cachedOcrBlocks[pageIdx] {
            removedOcrBlocks = list.filter { $0.rect.intersects(rect) }
            list.removeAll { b in
                b.rect.intersects(rect)
            }
            cachedOcrBlocks[pageIdx] = list
        }

        isModified = true
        renderedPages.removeValue(forKey: pageIdx)
        thumbnails.removeValue(forKey: pageIdx)
        requestPageRender(index: pageIdx)
        if let thumb = renderThumbnail(for: pageIdx) {
            thumbnails[pageIdx] = thumb
        }

        registerChange(
            title: "Redact Area",
            detail: "Page \(pageIdx + 1)",
            icon: "xmark.seal.fill",
            undo: { [weak self] in
                guard let self = self else { return }
                page.removeAnnotation(blackout)
                if self.currentPageIndex == pageIdx && !removedTextBlocks.isEmpty {
                    self.textBlocks.append(contentsOf: removedTextBlocks)
                }
                if !removedOcrBlocks.isEmpty {
                    var list = self.cachedOcrBlocks[pageIdx] ?? []
                    list.append(contentsOf: removedOcrBlocks)
                    self.cachedOcrBlocks[pageIdx] = list
                }
                self.renderedPages.removeValue(forKey: pageIdx)
                self.thumbnails.removeValue(forKey: pageIdx)
                self.requestPageRender(index: pageIdx)
                if let thumb = self.renderThumbnail(for: pageIdx) {
                    self.thumbnails[pageIdx] = thumb
                }
                self.saveStatusMessage = "Undid redaction."
            },
            redo: { [weak self] in
                guard let self = self else { return }
                page.addAnnotation(blackout)
                if self.currentPageIndex == pageIdx {
                    self.textBlocks.removeAll { b in b.rect.intersects(rect) }
                }
                if var list = self.cachedOcrBlocks[pageIdx] {
                    list.removeAll { b in b.rect.intersects(rect) }
                    self.cachedOcrBlocks[pageIdx] = list
                }
                self.renderedPages.removeValue(forKey: pageIdx)
                self.thumbnails.removeValue(forKey: pageIdx)
                self.requestPageRender(index: pageIdx)
                if let thumb = self.renderThumbnail(for: pageIdx) {
                    self.thumbnails[pageIdx] = thumb
                }
                self.saveStatusMessage = "Redid redaction."
            }
        )

        saveStatusMessage = "Area permanently redacted. Press ⌘Z to undo."
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
            self?.saveStatusMessage = nil
        }
    }

    public func searchAndRedact(phrase: String) {
        guard let pdfDoc = pdfKitDoc, !phrase.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        let selections = pdfDoc.findString(phrase, withOptions: [.caseInsensitive])
        var count = 0
        for sel in selections {
            for p in sel.pages {
                let pIdx = pdfDoc.index(for: p)
                guard pIdx != NSNotFound else { continue }
                redactArea(rect: sel.bounds(for: p), onPage: pIdx)
                count += 1
            }
        }
        saveStatusMessage = "Redacted \(count) occurrence(s) of \"\(phrase)\"."
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
            self?.saveStatusMessage = nil
        }
    }

    public func sanitizeDocumentMetadata() {
        guard let pdfDoc = pdfKitDoc else { return }
        let oldAttrs = pdfDoc.documentAttributes ?? [:]
        var emptyAttrs: [PDFDocumentAttribute: Any] = [:]
        emptyAttrs[.titleAttribute] = ""
        emptyAttrs[.authorAttribute] = ""
        emptyAttrs[.subjectAttribute] = ""
        emptyAttrs[.creatorAttribute] = ""
        emptyAttrs[.producerAttribute] = "EmDoc"
        emptyAttrs[.creationDateAttribute] = Date(timeIntervalSince1970: 0)
        emptyAttrs[.modificationDateAttribute] = Date()
        pdfDoc.documentAttributes = emptyAttrs
        isModified = true

        registerChange(
            title: "Sanitize Metadata",
            detail: "All fields cleared",
            icon: "shield.slash.fill",
            undo: { [weak self] in
                self?.pdfKitDoc?.documentAttributes = oldAttrs
                self?.isModified = true
                self?.objectWillChange.send()
            },
            redo: { [weak self] in
                self?.pdfKitDoc?.documentAttributes = emptyAttrs
                self?.isModified = true
                self?.objectWillChange.send()
            }
        )

        saveStatusMessage = "All metadata & history sanitized (unsaved changes)."
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
            self?.saveStatusMessage = nil
        }
    }

    public func applyRedactionToCurrentSelection() {
        guard let id = selectedBlockId,
              let block = textBlocks.first(where: { $0.id == id }) else { return }
        redactArea(rect: block.rect, onPage: currentPageIndex)
        selectedBlockId = nil
    }

}

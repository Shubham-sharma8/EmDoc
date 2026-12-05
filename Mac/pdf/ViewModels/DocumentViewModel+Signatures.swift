import SwiftUI
import AppKit
import PDFKit
import UniformTypeIdentifiers

// MARK: - DocumentViewModel + Signatures, Sign Marks & Certified Copies
extension DocumentViewModel {
    public func placeCurrentCursiveSignature(at point: CGPoint) {
        guard pageCount > 0 else { return }
        let pIndex = max(0, min(pageCount - 1, currentPageIndex))
        let font = NSFont.pdfSafeFont(name: signatureFontName, size: signatureFontSize, bold: signatureIsBold, italic: signatureIsItalic)
        let attrs: [NSAttributedString.Key: Any] = [.font: font]
        let textSize = (signatureTextInput as NSString).size(withAttributes: attrs)
        let dynamicWidth = max(110.0, textSize.width + 24.0)
        let dynamicHeight = max(40.0, textSize.height + 16.0)

        let item = CanvasSignatureItem(
            pageIndex: pIndex,
            text: signatureTextInput,
            fontName: signatureFontName,
            fontSize: signatureFontSize,
            isBold: signatureIsBold,
            isItalic: signatureIsItalic,
            position: point,
            size: CGSize(width: dynamicWidth, height: dynamicHeight),
            color: activeInkColor
        )
        activeSignatures.append(item)
        activeCanvasTool = .pointer
        saveStatusMessage = "Signature placed. Drag to move or resize."
        registerChange(
            title: "Placed Signature",
            detail: "\"\(item.text)\" on Page \(pIndex + 1)",
            icon: "signature",
            undo: { [weak self] in
                self?.activeSignatures.removeAll { $0.id == item.id }
                self?.invalidateThumbnail(for: pIndex)
            },
            redo: { [weak self] in
                self?.activeSignatures.append(item)
                self?.invalidateThumbnail(for: pIndex)
            }
        )
    }

    public func placeDrawnSignature(imageData: Data, at point: CGPoint, size: CGSize? = nil) {
        guard pageCount > 0 else { return }
        let pIndex = max(0, min(pageCount - 1, currentPageIndex))
        let finalSize: CGSize
        if let sz = size {
            finalSize = sz
        } else if let nsImg = NSImage(data: imageData) {
            let originalSize = nsImg.size
            if originalSize.width > 0 && originalSize.height > 0 {
                let maxW: CGFloat = 200.0
                let maxH: CGFloat = 80.0
                let scale = min(maxW / originalSize.width, maxH / originalSize.height, 1.0)
                finalSize = CGSize(width: max(80.0, originalSize.width * scale), height: max(36.0, originalSize.height * scale))
            } else {
                finalSize = CGSize(width: 180, height: 60)
            }
        } else {
            finalSize = CGSize(width: 180, height: 60)
        }

        let item = CanvasSignatureItem(
            pageIndex: pIndex,
            text: "",
            imageData: imageData,
            position: point,
            size: finalSize,
            color: activeInkColor
        )
        activeSignatures.append(item)
        activeCanvasTool = .pointer
        saveStatusMessage = "Signature placed. Drag to move or resize."
        registerChange(
            title: "Placed Signature",
            detail: "Drawn / Image on Page \(pIndex + 1)",
            icon: "signature",
            undo: { [weak self] in
                self?.activeSignatures.removeAll { $0.id == item.id }
                self?.invalidateThumbnail(for: pIndex)
            },
            redo: { [weak self] in
                self?.activeSignatures.append(item)
                self?.invalidateThumbnail(for: pIndex)
            }
        )
    }

    public func removeSignature(id: UUID) {
        guard let item = activeSignatures.first(where: { $0.id == id }) else { return }
        activeSignatures.removeAll { $0.id == id }
        removeBakedAnnotation(id: id, pageIndex: item.pageIndex)
        invalidateThumbnail(for: item.pageIndex)
        guard !isBakingOverlays else { return }
        registerChange(
            title: "Removed Signature",
            detail: "Page \(item.pageIndex + 1)",
            icon: "trash",
            undo: { [weak self] in
                self?.activeSignatures.append(item)
                self?.invalidateThumbnail(for: item.pageIndex)
            },
            redo: { [weak self] in
                self?.removeSignature(id: id)
            }
        )
    }

    public func bakeSignature(item: CanvasSignatureItem) {
        guard let pdfDoc = pdfKitDoc, item.pageIndex >= 0 && item.pageIndex < pdfDoc.pageCount,
              let page = pdfDoc.page(at: item.pageIndex) else { return }

        let rect = CGRect(
            x: item.position.x - item.size.width / 2.0,
            y: item.position.y - item.size.height / 2.0,
            width: item.size.width,
            height: item.size.height
        )

        let annot = CursiveSignatureAnnotation(
            bounds: rect,
            text: item.text,
            fontName: item.fontName,
            fontSize: item.fontSize,
            isBold: item.isBold,
            isItalic: item.isItalic,
            color: NSColor(item.color),
            imageData: item.imageData
        )
        annot.fieldName = item.id.uuidString
        annot.shouldPrint = true
        annot.shouldDisplay = true
        page.addAnnotation(annot)

        activeSignatures.removeAll { $0.id == item.id }
        invalidateThumbnail(for: item.pageIndex)

        registerChange(
            title: "Applied Signature",
            detail: "Page \(item.pageIndex + 1)",
            icon: "checkmark.circle",
            undo: { [weak self] in
                self?.removeBakedAnnotation(id: item.id, pageIndex: item.pageIndex)
                self?.activeSignatures.append(item)
                self?.invalidateThumbnail(for: item.pageIndex)
            },
            redo: { [weak self] in
                self?.bakeSignature(item: item)
            }
        )

        markAsModifiedAndRerender(pageIndex: item.pageIndex, message: "Applied cursive signature.")
    }

    public func placeCursiveInitials(at point: CGPoint) {
        guard pageCount > 0 else { return }
        let pIndex = max(0, min(pageCount - 1, currentPageIndex))
        let text = savedInitialsText.isEmpty ? (initialsTextInput.isEmpty ? "JS" : initialsTextInput) : savedInitialsText
        let item = CanvasSignatureItem(
            pageIndex: pIndex,
            text: text,
            fontName: savedInitialsFont.isEmpty ? signatureFontName : savedInitialsFont,
            fontSize: signatureFontSize,
            isBold: signatureIsBold,
            isItalic: signatureIsItalic,
            isInitials: true,
            position: point,
            size: CGSize(width: 100, height: 50),
            color: activeInkColor
        )
        activeSignatures.append(item)
        activeCanvasTool = .pointer
        saveStatusMessage = "Initials placed. Drag to move or resize."
        registerChange(
            title: "Placed Initials",
            detail: "\"\(item.text)\" on Page \(pIndex + 1)",
            icon: "signature",
            undo: { [weak self] in
                self?.activeSignatures.removeAll { $0.id == item.id }
                self?.invalidateThumbnail(for: pIndex)
            },
            redo: { [weak self] in
                self?.activeSignatures.append(item)
                self?.invalidateThumbnail(for: pIndex)
            }
        )
    }

    public func startDraggableSignMark(type: CanvasSignMarkType, pageIndex: Int, point: CGPoint? = nil) {
        guard pageCount > 0 else { return }
        let pIndex = max(0, min(pageCount - 1, pageIndex))
        let pageSize = (pIndex < pageSizes.count) ? pageSizes[pIndex] : CGSize(width: 612, height: 792)
        let pt = point ?? CGPoint(x: pageSize.width / 2.0, y: pageSize.height / 2.0)
        let defaultSize: CGSize = (type == .text) ? CGSize(width: 140, height: 36) : ((type == .line) ? CGSize(width: 80, height: 20) : CGSize(width: 36, height: 36))

        let item = CanvasSignMarkItem(
            pageIndex: pIndex,
            markType: type,
            customText: type == .text ? "Type text" : type.symbol,
            position: pt,
            size: defaultSize,
            color: activeInkColor
        )
        activeSignMarks.append(item)
        activeCanvasTool = .pointer
        saveStatusMessage = "Placed mark '\(type.symbol)'. Drag to move or resize."
        registerChange(
            title: "Placed Mark",
            detail: "\(type.symbol) on Page \(pIndex + 1)",
            icon: "checkmark",
            undo: { [weak self] in
                self?.activeSignMarks.removeAll { $0.id == item.id }
                self?.invalidateThumbnail(for: pIndex)
            },
            redo: { [weak self] in
                self?.activeSignMarks.append(item)
                self?.invalidateThumbnail(for: pIndex)
            }
        )
    }

    public func removeSignMark(id: UUID) {
        guard let item = activeSignMarks.first(where: { $0.id == id }) else { return }
        activeSignMarks.removeAll { $0.id == id }
        removeBakedAnnotation(id: id, pageIndex: item.pageIndex)
        invalidateThumbnail(for: item.pageIndex)
        guard !isBakingOverlays else { return }
        registerChange(
            title: "Removed Mark",
            detail: "Page \(item.pageIndex + 1)",
            icon: "trash",
            undo: { [weak self] in
                self?.activeSignMarks.append(item)
                self?.invalidateThumbnail(for: item.pageIndex)
            },
            redo: { [weak self] in
                self?.removeSignMark(id: id)
            }
        )
    }

    public func bakeSignMark(item: CanvasSignMarkItem) {
        guard let pdfDoc = pdfKitDoc, item.pageIndex >= 0 && item.pageIndex < pdfDoc.pageCount,
              let page = pdfDoc.page(at: item.pageIndex) else { return }

        let rect = CGRect(
            x: item.position.x - item.size.width / 2.0,
            y: item.position.y - item.size.height / 2.0,
            width: item.size.width,
            height: item.size.height
        )

        let annot = SignMarkAnnotation(
            bounds: rect,
            markType: item.markType,
            text: item.customText,
            color: NSColor(item.color)
        )
        annot.fieldName = item.id.uuidString
        page.addAnnotation(annot)

        activeSignMarks.removeAll { $0.id == item.id }
        invalidateThumbnail(for: item.pageIndex)

        registerChange(
            title: "Applied '\(item.markType.symbol)' Mark",
            detail: "Page \(item.pageIndex + 1)",
            icon: "checkmark.circle",
            undo: { [weak self] in
                self?.removeBakedAnnotation(id: item.id, pageIndex: item.pageIndex)
                self?.activeSignMarks.append(item)
                self?.invalidateThumbnail(for: item.pageIndex)
            },
            redo: { [weak self] in
                self?.bakeSignMark(item: item)
            }
        )

        markAsModifiedAndRerender(pageIndex: item.pageIndex, message: "Applied '\(item.markType.symbol)' mark.")
    }

    public func saveCertifiedCopyWithAuditTrail(signer: AuditSignerRecord, appendAuditTrail: Bool) {
        guard let pdfDoc = pdfKitDoc else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.pdf]
        let base = currentUrl?.deletingPathExtension().lastPathComponent ?? "Document"
        panel.nameFieldStringValue = "\(base)_Certified.pdf"

        if panel.runModal() == .OK, let target = panel.url {
            let rawData = pdfDoc.dataRepresentation()
            let res = CertifiedCopyAuditTrailEngine.shared.createCertifiedCopy(
                from: pdfDoc,
                originalData: rawData,
                documentName: base,
                signer: signer,
                appendAuditTrailPage: appendAuditTrail
            )
            if let certifiedDoc = res?.certifiedDoc {
                _ = certifiedDoc.write(to: target)
                saveStatusMessage = "Certified copy saved to \(target.lastPathComponent)."
            } else {
                _ = pdfDoc.write(to: target)
                saveStatusMessage = "Exported certified PDF to \(target.lastPathComponent)."
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
                self?.saveStatusMessage = nil
            }
        }
    }

}

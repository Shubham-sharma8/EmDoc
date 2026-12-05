import SwiftUI
import AppKit
import PDFKit

// MARK: - DocumentViewModel + Selective Vector Content Stream Flattening
extension DocumentViewModel {

    /// Determines whether an annotation should remain an interactive annotation in `/Annots`
    /// (e.g. genuine review comments with sticky notes/notes/replies, form field widgets, hyperlinks)
    /// versus being burned into the PDF page's native vector content stream (`/Contents`).
    public func shouldPreserveAnnotation(_ annot: PDFAnnotation) -> Bool {
        // 1. Standard PDF Sticky Note / Text Comment
        if annot.type == "Text" {
            return true
        }

        // 2. Interactive Form Field Widgets must stay interactive widgets
        if annot.type == "Widget" {
            return true
        }

        // 3. Interactive Hyperlinks must stay clickable
        if annot.type == "Link" {
            return true
        }

        // 4. Comment note attached to a visual shape (e.g. "<uuid>_text")
        if let name = annot.fieldName, name.hasSuffix("_text") {
            return true
        }

        // 5. Check if matching an active comment in memory
        if let name = annot.fieldName, let uuid = UUID(uuidString: name) {
            if let comment = activeComments.first(where: { $0.id == uuid }) {
                return comment.isActualComment
            }
        }

        // 6. Custom annotations that are explicitly visual document elements
        if annot is SignMarkAnnotation ||
           annot is RubberStampAnnotation ||
           annot is ImageStampAnnotation ||
           annot is WatermarkAnnotation ||
           annot is CursiveSignatureAnnotation {
            return false
        }

        // 7. Non-comment shape types (rectangles, circles, lines, pen ink drawings)
        let nonCommentTypes = ["Square", "Circle", "Line", "Ink", "Stamp"]
        if let type = annot.type, nonCommentTypes.contains(type) {
            // If it has non-empty contents AND a reviewer user name, it's a review note
            if let contents = annot.contents?.trimmingCharacters(in: .whitespacesAndNewlines), !contents.isEmpty,
               let user = annot.userName?.trimmingCharacters(in: .whitespacesAndNewlines), !user.isEmpty {
                return true
            }
            return false
        }

        // 8. FreeText annotations (text boxes, cursive signatures, headers/footers)
        if annot.type == "FreeText" {
            // Check if matching an active comment with actual comment status
            if let name = annot.fieldName, let uuid = UUID(uuidString: name),
               let comment = activeComments.first(where: { $0.id == uuid }) {
                return comment.isActualComment
            }
            // All baked text boxes, signatures, dates, header/footers are page content
            return false
        }

        // 9. Markings (Highlight, StrikeOut, Underline)
        if annot.type == "Highlight" || annot.type == "StrikeOut" || annot.type == "Underline" {
            if let name = annot.fieldName, let baseId = name.components(separatedBy: "_").first,
               let uuid = UUID(uuidString: baseId),
               let comment = activeComments.first(where: { $0.id == uuid }) {
                return comment.isActualComment
            }
            return false
        }

        return false
    }

    /// Selectively burns non-comment annotations (geometric shapes, lines, arrows, pen drawings,
    /// sign marks, cursive signatures, text boxes, stamps, watermarks) directly into the PDF page's
    /// native vector content stream (`/Contents`) using `CGPDFContext`.
    ///
    /// Once flattened, these items become permanent vector page content across all ISO 32000 PDF viewers,
    /// eliminating extraneous comment entries and reply threads while preserving genuine review comments in `/Annots`.
    public func flattenNonCommentAnnotations(pageIndex: Int? = nil) {
        guard let doc = pdfKitDoc else { return }

        let targetIndices: [Int]
        if let idx = pageIndex {
            guard idx >= 0 && idx < doc.pageCount else { return }
            targetIndices = [idx]
        } else {
            targetIndices = Array(0..<doc.pageCount)
        }

        for pIdx in targetIndices {
            guard let page = doc.page(at: pIdx) else { continue }

            var toFlatten: [PDFAnnotation] = []
            var toKeep: [PDFAnnotation] = []

            for annot in page.annotations {
                if shouldPreserveAnnotation(annot) {
                    toKeep.append(annot)
                } else {
                    toFlatten.append(annot)
                }
            }

            guard !toFlatten.isEmpty else { continue }

            let pageBounds = page.bounds(for: .cropBox)
            var mediaBox = page.bounds(for: .mediaBox)
            if mediaBox.isEmpty || mediaBox.width <= 0 { mediaBox = pageBounds }

            // Temporarily remove all annotations so page.draw(with:to:) only outputs clean page content
            for a in toFlatten { page.removeAnnotation(a) }
            for a in toKeep { page.removeAnnotation(a) }

            let pageData = NSMutableData()
            guard let consumer = CGDataConsumer(data: pageData as CFMutableData),
                  let ctx = CGContext(consumer: consumer, mediaBox: &mediaBox, nil) else {
                for a in toFlatten + toKeep { page.addAnnotation(a) }
                continue
            }

            ctx.beginPDFPage(nil)

            // Draw base vector page contents
            page.draw(with: .cropBox, to: ctx)

            // Draw non-comment annotations into the native PDF vector context
            let nsCtx = NSGraphicsContext(cgContext: ctx, flipped: false)
            let oldNsCtx = NSGraphicsContext.current
            NSGraphicsContext.current = nsCtx

            for annot in toFlatten {
                drawAnnotationToVectorContext(annot, context: ctx, box: .cropBox)
            }

            NSGraphicsContext.current = oldNsCtx
            ctx.endPDFPage()
            ctx.closePDF()

            // Reconstruct the PDF page from the newly flattened vector data
            if let newDoc = PDFDocument(data: pageData as Data), let newPage = newDoc.page(at: 0) {
                // Re-add ONLY preserved review comments, interactive form fields, and hyperlinks
                for keepAnnot in toKeep {
                    newPage.addAnnotation(keepAnnot)
                }

                newPage.rotation = page.rotation

                // Replace page in active document
                doc.removePage(at: pIdx)
                doc.insert(newPage, at: pIdx)
            } else {
                for a in toFlatten + toKeep { page.addAnnotation(a) }
            }
        }

        renderedPages.removeAll()
        thumbnails.removeAll()
    }

    /// Renders an individual annotation directly into a `CGPDFContext` vector stream.
    private func drawAnnotationToVectorContext(_ annot: PDFAnnotation, context: CGContext, box: PDFDisplayBox) {
        if annot is SignMarkAnnotation ||
           annot is RubberStampAnnotation ||
           annot is ImageStampAnnotation ||
           annot is WatermarkAnnotation ||
           annot is CursiveSignatureAnnotation ||
           annot is EmDocInlineTextAnnotation {
            annot.draw(with: box, in: context)
            return
        }

        if annot.type == "FreeText" {
            if let contents = annot.contents, !contents.isEmpty {
                let b = annot.bounds
                if annot.color != .clear {
                    context.saveGState()
                    context.setFillColor(annot.color.cgColor)
                    context.fill(b)
                    context.restoreGState()
                }
                let font = annot.font ?? NSFont.systemFont(ofSize: 14)
                let color = annot.fontColor ?? NSColor.black
                let paragraphStyle = NSMutableParagraphStyle()
                paragraphStyle.alignment = annot.alignment
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: font,
                    .foregroundColor: color,
                    .paragraphStyle: paragraphStyle
                ]
                let attrStr = NSAttributedString(string: contents, attributes: attrs)
                attrStr.draw(in: b)
                return
            }
        }

        if annot.type == "Square" {
            let b = annot.bounds
            context.saveGState()
            if annot.color != .clear {
                context.setFillColor(annot.color.cgColor)
                context.fill(b)
            }
            let strokeColor = annot.color
            let lineWidth = annot.border?.lineWidth ?? 2.0
            if lineWidth > 0 {
                context.setStrokeColor(strokeColor.cgColor)
                context.setLineWidth(lineWidth)
                context.stroke(b)
            }
            context.restoreGState()
            return
        }

        if annot.type == "Circle" {
            let b = annot.bounds
            context.saveGState()
            if annot.color != .clear {
                context.setFillColor(annot.color.cgColor)
                context.fillEllipse(in: b)
            }
            let strokeColor = annot.color
            let lineWidth = annot.border?.lineWidth ?? 2.0
            if lineWidth > 0 {
                context.setStrokeColor(strokeColor.cgColor)
                context.setLineWidth(lineWidth)
                context.strokeEllipse(in: b)
            }
            context.restoreGState()
            return
        }

        if annot.type == "Line" {
            let start = annot.startPoint
            let end = annot.endPoint
            let strokeColor = annot.color
            let lineWidth = annot.border?.lineWidth ?? 2.0
            context.saveGState()
            context.setStrokeColor(strokeColor.cgColor)
            context.setLineWidth(lineWidth)
            context.beginPath()
            context.move(to: start)
            context.addLine(to: end)
            context.strokePath()

            if annot.endLineStyle == .openArrow || annot.endLineStyle == .closedArrow {
                let dx = end.x - start.x
                let dy = end.y - start.y
                let angle = atan2(dy, dx)
                let arrowLength: CGFloat = max(10, lineWidth * 4)
                let arrowAngle: CGFloat = .pi / 6.0
                let p1 = CGPoint(x: end.x - arrowLength * cos(angle - arrowAngle), y: end.y - arrowLength * sin(angle - arrowAngle))
                let p2 = CGPoint(x: end.x - arrowLength * cos(angle + arrowAngle), y: end.y - arrowLength * sin(angle + arrowAngle))
                context.beginPath()
                context.move(to: end)
                context.addLine(to: p1)
                context.move(to: end)
                context.addLine(to: p2)
                context.strokePath()
            }
            context.restoreGState()
            return
        }

        if annot.type == "Ink" {
            context.saveGState()
            let strokeColor = annot.color
            let lineWidth = annot.border?.lineWidth ?? 2.0
            context.setStrokeColor(strokeColor.cgColor)
            context.setLineWidth(lineWidth)
            if let paths = annot.paths {
                for p in paths {
                    p.stroke()
                }
            } else {
                annot.draw(with: box, in: context)
            }
            context.restoreGState()
            return
        }

        // Default fallback for any other annotation
        annot.draw(with: box, in: context)
    }
}

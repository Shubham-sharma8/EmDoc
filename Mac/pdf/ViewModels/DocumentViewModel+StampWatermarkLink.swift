import SwiftUI
import AppKit
import PDFKit
import Combine

// MARK: - DocumentViewModel + Stamp, Watermark & Link Engine
extension DocumentViewModel {
    // MARK: - Header & Footer Stamping
    public func applyHeaderFooter(config: HeaderFooterConfiguration) {
        guard let pdfDoc = pdfKitDoc, pdfDoc.pageCount > 0 else { return }

        let totalPages = pdfDoc.pageCount
        let dateFormatter = DateFormatter()
        dateFormatter.dateStyle = .medium
        dateFormatter.timeStyle = .none
        let dateStr = dateFormatter.string(from: Date())
        let docTitle = currentUrl?.deletingPathExtension().lastPathComponent ?? "Document"

        let targetIndices: [Int]
        switch config.pageRange {
        case .all:
            targetIndices = Array(0..<totalPages)
        case .oddOnly:
            targetIndices = Array(0..<totalPages).filter { ($0 + 1) % 2 != 0 }
        case .evenOnly:
            targetIndices = Array(0..<totalPages).filter { ($0 + 1) % 2 == 0 }
        case .custom(let rangeStr):
            targetIndices = parsePageRangeString(rangeStr, maxPages: totalPages)
        }

        let font = NSFont.pdfSafeFont(name: config.fontName, size: config.fontSize)
        let nsColor = NSColor(config.fontColor)

        let longDateFormatter = DateFormatter()
        longDateFormatter.dateStyle = .long
        longDateFormatter.timeStyle = .none
        let longDateStr = longDateFormatter.string(from: Date())

        let timeFormatter = DateFormatter()
        timeFormatter.dateStyle = .none
        timeFormatter.timeStyle = .short
        let timeStr = timeFormatter.string(from: Date())

        let isoFormatter = ISO8601DateFormatter()
        let isoStr = isoFormatter.string(from: Date())

        let fileName = currentUrl?.lastPathComponent ?? "Document.pdf"
        let author = NSFullUserName().isEmpty ? "EmDoc Author" : NSFullUserName()

        var addedAnnotations: [(PDFPage, PDFAnnotation)] = []

        for pageIdx in targetIndices {
            guard let page = pdfDoc.page(at: pageIdx) else { continue }
            let bounds = page.bounds(for: .cropBox)
            let pageNum = pageIdx + config.startPageNumber

            func replaceMacros(_ str: String) -> String {
                return str
                    .replacingOccurrences(of: "<<PageOfPages>>", with: "Page \(pageNum) of \(totalPages)")
                    .replacingOccurrences(of: "<<Page>>", with: "\(pageNum)")
                    .replacingOccurrences(of: "<<Pages>>", with: "\(totalPages)")
                    .replacingOccurrences(of: "<<Date>>", with: dateStr)
                    .replacingOccurrences(of: "<<LongDate>>", with: longDateStr)
                    .replacingOccurrences(of: "<<Time>>", with: timeStr)
                    .replacingOccurrences(of: "<<Title>>", with: docTitle)
                    .replacingOccurrences(of: "<<Author>>", with: author)
                    .replacingOccurrences(of: "<<FileName>>", with: fileName)
                    .replacingOccurrences(of: "<<Confidential>>", with: "CONFIDENTIAL")
                    .replacingOccurrences(of: "<<Draft>>", with: "DRAFT")
                    .replacingOccurrences(of: "<<ISO8601>>", with: isoStr)
            }

            let hL = replaceMacros(config.headerLeft)
            let hC = replaceMacros(config.headerCenter)
            let hR = replaceMacros(config.headerRight)
            let fL = replaceMacros(config.footerLeft)
            let fC = replaceMacros(config.footerCenter)
            let fR = replaceMacros(config.footerRight)

            let headerY = bounds.height - config.topMargin - config.fontSize
            let footerY = config.bottomMargin

            func addTextAnnotation(text: String, x: CGFloat, y: CGFloat, width: CGFloat, alignment: NSTextAlignment) {
                guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
                let rect = CGRect(x: x, y: y, width: width, height: config.fontSize + 6)
                let annotation = PDFAnnotation(bounds: rect, forType: .freeText, withProperties: nil)
                annotation.contents = text
                annotation.font = font
                annotation.fontColor = nsColor
                annotation.color = NSColor.clear
                annotation.alignment = alignment
                annotation.shouldPrint = true
                annotation.shouldDisplay = true
                page.addAnnotation(annotation)
                addedAnnotations.append((page, annotation))
            }

            let availableWidth = bounds.width - (config.sideMargin * 2)
            let colWidth = availableWidth / 3.0

            addTextAnnotation(text: hL, x: config.sideMargin, y: headerY, width: colWidth, alignment: .left)
            addTextAnnotation(text: hC, x: config.sideMargin + colWidth, y: headerY, width: colWidth, alignment: .center)
            addTextAnnotation(text: hR, x: config.sideMargin + (colWidth * 2), y: headerY, width: colWidth, alignment: .right)

            addTextAnnotation(text: fL, x: config.sideMargin, y: footerY, width: colWidth, alignment: .left)
            addTextAnnotation(text: fC, x: config.sideMargin + colWidth, y: footerY, width: colWidth, alignment: .center)
            addTextAnnotation(text: fR, x: config.sideMargin + (colWidth * 2), y: footerY, width: colWidth, alignment: .right)
        }

        registerChange(
            title: "Header & Footer",
            detail: "\(targetIndices.count) page(s)",
            icon: "doc.text.fill",
            undo: { [weak self] in
                for (p, annot) in addedAnnotations {
                    p.removeAnnotation(annot)
                }
                self?.renderedPages.removeAll()
                self?.thumbnails.removeAll()
                self?.isModified = true
                self?.objectWillChange.send()
            },
            redo: { [weak self] in
                for (p, annot) in addedAnnotations {
                    p.addAnnotation(annot)
                }
                self?.renderedPages.removeAll()
                self?.thumbnails.removeAll()
                self?.isModified = true
                self?.objectWillChange.send()
            }
        )

        renderedPages.removeAll()
        thumbnails.removeAll()
        isModified = true
        saveStatusMessage = "Applied headers and footers to \(targetIndices.count) page(s)."
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
            self?.saveStatusMessage = nil
        }
    }

    public func parsePageRangeString(_ str: String, maxPages: Int) -> [Int] {
        var result = Set<Int>()
        let parts = str.components(separatedBy: ",")
        for part in parts {
            let trimmed = part.trimmingCharacters(in: .whitespaces)
            if trimmed.contains("-") {
                let rangeComponents = trimmed.components(separatedBy: "-")
                if rangeComponents.count == 2,
                   let start = Int(rangeComponents[0].trimmingCharacters(in: .whitespaces)),
                   let end = Int(rangeComponents[1].trimmingCharacters(in: .whitespaces)) {
                    let s = max(1, min(start, end))
                    let e = min(maxPages, max(start, end))
                    if s <= e {
                        for p in s...e {
                            result.insert(p - 1)
                        }
                    }
                }
            } else if let single = Int(trimmed), single >= 1 && single <= maxPages {
                result.insert(single - 1)
            }
        }
        return result.sorted()
    }

    // MARK: - Watermark Stamping
    public func applyWatermark(config: WatermarkConfiguration) {
        guard let pdfDoc = pdfKitDoc, pdfDoc.pageCount > 0 else { return }

        let targetIndices: [Int]
        switch config.pageRange {
        case .all:
            targetIndices = Array(0..<pdfDoc.pageCount)
        case .current:
            targetIndices = [currentPageIndex]
        case .custom(let rangeStr):
            targetIndices = parsePageRangeString(rangeStr, maxPages: pdfDoc.pageCount)
        }

        let font = NSFont(name: config.fontName, size: config.fontSize) ?? NSFont.boldSystemFont(ofSize: config.fontSize)
        let baseColor = NSColor(config.fontColor)
        let watermarkColor = baseColor.withAlphaComponent(CGFloat(config.opacity))

        var addedWatermarks: [(PDFPage, PDFAnnotation)] = []
        for pageIdx in targetIndices {
            guard let page = pdfDoc.page(at: pageIdx) else { continue }
            let bounds = page.bounds(for: .cropBox)

            let annotation = WatermarkAnnotation(
                bounds: bounds,
                text: config.text,
                font: font,
                color: watermarkColor,
                angleDegrees: config.rotationAngleDegrees,
                centerPoint: CGPoint(x: bounds.midX, y: bounds.midY)
            )
            annotation.fieldName = "watermark_\(UUID().uuidString)"
            page.addAnnotation(annotation)
            addedWatermarks.append((page, annotation))
        }

        registerChange(
            title: "Watermark",
            detail: "\(targetIndices.count) page(s)",
            icon: "drop.fill",
            undo: { [weak self] in
                for (p, annot) in addedWatermarks {
                    p.removeAnnotation(annot)
                }
                self?.renderedPages.removeAll()
                self?.thumbnails.removeAll()
                self?.isModified = true
                self?.objectWillChange.send()
            },
            redo: { [weak self] in
                for (p, annot) in addedWatermarks {
                    p.addAnnotation(annot)
                }
                self?.renderedPages.removeAll()
                self?.thumbnails.removeAll()
                self?.isModified = true
                self?.objectWillChange.send()
            }
        )

        renderedPages.removeAll()
        thumbnails.removeAll()
        isModified = true
        saveStatusMessage = "Applied watermark to \(targetIndices.count) page(s)."
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
            self?.saveStatusMessage = nil
        }
    }

    // MARK: - Hyperlinks & Internal Page Jumps
    public func addLinkAnnotation(config: LinkConfiguration, onPage pageIdx: Int) {
        guard let pdfDoc = pdfKitDoc, pageIdx >= 0 && pageIdx < pdfDoc.pageCount,
              let page = pdfDoc.page(at: pageIdx) else { return }

        let annotation = PDFAnnotation(bounds: config.rect, forType: .link, withProperties: nil)
        let linkId = UUID()
        annotation.fieldName = linkId.uuidString

        switch config.linkType {
        case .webUrl:
            let trimmed = config.urlString.trimmingCharacters(in: .whitespacesAndNewlines)
            let formatted = trimmed.hasPrefix("http://") || trimmed.hasPrefix("https://") ? trimmed : "https://\(trimmed)"
            if let url = URL(string: formatted) {
                let action = PDFActionURL(url: url)
                annotation.action = action
            }
        case .pageJump:
            let targetIdx = max(0, min(config.targetPageNumber - 1, pdfDoc.pageCount - 1))
            if let destPage = pdfDoc.page(at: targetIdx) {
                let destination = PDFDestination(page: destPage, at: CGPoint(x: 0, y: destPage.bounds(for: .cropBox).height))
                let action = PDFActionGoTo(destination: destination)
                annotation.action = action
            }
        }

        let border = PDFBorder()
        border.lineWidth = 1.0
        border.style = .dashed
        border.dashPattern = [4, 4]
        annotation.border = border
        annotation.color = NSColor.systemBlue.withAlphaComponent(0.2)

        page.addAnnotation(annotation)
        renderedPages.removeValue(forKey: pageIdx)
        isModified = true

        registerChange(
            title: "Added \(config.linkType.rawValue) Link",
            detail: "Page \(pageIdx + 1)",
            icon: "link",
            undo: { [weak self] in
                page.removeAnnotation(annotation)
                self?.renderedPages.removeValue(forKey: pageIdx)
                self?.requestPageRender(index: pageIdx)
                self?.isModified = true
            },
            redo: { [weak self] in
                page.addAnnotation(annotation)
                self?.renderedPages.removeValue(forKey: pageIdx)
                self?.requestPageRender(index: pageIdx)
                self?.isModified = true
            }
        )

        saveStatusMessage = "Added \(config.linkType.rawValue) link annotation to Page \(pageIdx + 1)."
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
            self?.saveStatusMessage = nil
        }
    }

}

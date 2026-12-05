import SwiftUI
import AppKit
import PDFKit
import UniformTypeIdentifiers

// MARK: - DocumentViewModel + Interactive Drag & Drop Canvas & Image Engine
extension DocumentViewModel {
    // MARK: - Interactive Drag & Drop Canvas Engine

    public func startDraggableWatermark(
        text: String = "CONFIDENTIAL",
        fontName: String = "Helvetica-Bold",
        fontSize: CGFloat = 48.0,
        rotationAngle: Double = -45.0,
        color: Color = .red,
        opacity: Double = 0.35
    ) {
        let pageSize = (currentPageIndex < pageSizes.count) ? pageSizes[currentPageIndex] : CGSize(width: 612, height: 792)
        let initialPos = CGPoint(x: pageSize.width / 2.0, y: pageSize.height / 2.0)
        let item = CanvasWatermarkItem(
            pageIndex: currentPageIndex,
            text: text,
            fontName: fontName,
            fontSize: fontSize,
            position: initialPos,
            size: CGSize(width: 260, height: 80),
            opacity: opacity,
            rotationAngle: rotationAngle,
            color: color
        )
        activeWatermarks.append(item)
        activeCanvasTool = .pointer
        saveStatusMessage = "Watermark added. Drag to reposition, rotate, or resize."
        registerChange(
            title: "Added Watermark",
            detail: "\"\(item.text)\" on Page \(currentPageIndex + 1)",
            icon: "water.waves",
            undo: { [weak self] in
                self?.activeWatermarks.removeAll { $0.id == item.id }
            },
            redo: { [weak self] in
                self?.activeWatermarks.append(item)
            }
        )
    }

    public func removeWatermark(id: UUID) {
        guard let item = activeWatermarks.first(where: { $0.id == id }) else { return }
        activeWatermarks.removeAll { $0.id == id }
        guard !isBakingOverlays else { return }
        registerChange(
            title: "Removed Watermark",
            detail: "\"\(item.text)\" on Page \(item.pageIndex + 1)",
            icon: "trash",
            undo: { [weak self] in
                self?.activeWatermarks.append(item)
            },
            redo: { [weak self] in
                self?.activeWatermarks.removeAll { $0.id == item.id }
            }
        )
    }

    public func bakeWatermark(item: CanvasWatermarkItem) {
        guard let pdfDoc = pdfKitDoc, item.pageIndex >= 0 && item.pageIndex < pdfDoc.pageCount,
              let page = pdfDoc.page(at: item.pageIndex) else { return }

        let pageBounds = page.bounds(for: .cropBox)
        let font = NSFont(name: item.fontName, size: item.fontSize) ?? NSFont.boldSystemFont(ofSize: item.fontSize)
        let annot = WatermarkAnnotation(
            bounds: pageBounds,
            text: item.text,
            font: font,
            color: NSColor(item.color).withAlphaComponent(CGFloat(item.opacity)),
            angleDegrees: item.rotationAngle,
            centerPoint: item.position
        )
        annot.fieldName = item.id.uuidString
        page.addAnnotation(annot)

        activeWatermarks.removeAll { $0.id == item.id }
        invalidateThumbnail(for: item.pageIndex)

        registerChange(
            title: "Baked Watermark",
            detail: "Page \(item.pageIndex + 1)",
            icon: "checkmark.circle",
            undo: { [weak self] in
                self?.removeBakedAnnotation(id: item.id, pageIndex: item.pageIndex)
                self?.activeWatermarks.append(item)
                self?.invalidateThumbnail(for: item.pageIndex)
            },
            redo: { [weak self] in
                self?.bakeWatermark(item: item)
            }
        )

        markAsModifiedAndRerender(pageIndex: item.pageIndex, message: "Baked watermark into PDF.")
    }

    public func addComment(
        at point: CGPoint,
        kind: CanvasCommentKind,
        snippet: String = "",
        pageIndex: Int? = nil,
        shape: CanvasCommentShape? = nil,
        actionKind: CommentToolAction? = nil
    ) {
        let pIndex = pageIndex ?? currentPageIndex
        closeAllCommentCards()
        let resolvedAction = actionKind ?? activeCommentAction
        let defaultShape: CanvasCommentShape = {
            if let shape = shape { return shape }
            if resolvedAction == .insertText { return .caret }
            if resolvedAction == .replaceSelectedText { return .strikethrough }
            if resolvedAction == .attachFile { return .paperclip }
            return kind == .shapeBox ? .rectangle : .stickyNote
        }()
        let itemSize: CGSize = {
            if defaultShape == .caret {
                return CGSize(width: 16, height: 20)
            }
            if defaultShape == .paperclip {
                return CGSize(width: 28, height: 28)
            }
            return kind == .shapeBox ? CGSize(width: 160, height: 100) : CGSize(width: 140, height: 80)
        }()
        let item = CanvasCommentItem(
            pageIndex: pIndex,
            kind: kind,
            shape: defaultShape,
            position: point,
            size: itemSize,
            commentText: "",
            author: CommentUserProfile.defaultName,
            email: CommentUserProfile.defaultEmail,
            color: activeInkColor == .black ? .yellow : activeInkColor,
            isExpanded: true,
            actionKind: resolvedAction,
            selectedTextSnippet: snippet
        )
        activeComments.append(item)
        selectedCommentId = item.id
        activeCanvasTool = .pointer
        invalidateThumbnail(for: pIndex)
        registerChange(
            title: "Added Comment",
            detail: "Page \(pIndex + 1)",
            icon: "text.bubble",
            undo: { [weak self] in
                self?.activeComments.removeAll { $0.id == item.id }
                self?.invalidateThumbnail(for: pIndex)
            },
            redo: { [weak self] in
                self?.activeComments.append(item)
                self?.invalidateThumbnail(for: pIndex)
            }
        )
    }

    public func addCommentBox(
        at point: CGPoint,
        size: CGSize,
        shape: CanvasCommentShape = .rectangle,
        snippet: String = "",
        pageIndex: Int? = nil,
        actionKind: CommentToolAction? = nil,
        lineRects: [CGRect] = []
    ) {
        let pIndex = pageIndex ?? currentPageIndex
        closeAllCommentCards()
        let resolvedAction = actionKind ?? activeCommentAction
        let item = CanvasCommentItem(
            pageIndex: pIndex,
            kind: .shapeBox,
            shape: shape,
            position: point,
            size: size,
            commentText: "",
            author: CommentUserProfile.defaultName,
            email: CommentUserProfile.defaultEmail,
            color: activeInkColor == .black ? .yellow : activeInkColor,
            isExpanded: true,
            actionKind: resolvedAction,
            selectedTextSnippet: snippet,
            lineRects: lineRects
        )
        activeComments.append(item)
        selectedCommentId = item.id
        activeCanvasTool = .pointer
        invalidateThumbnail(for: pIndex)
        registerChange(
            title: "Added Comment Box",
            detail: "Page \(pIndex + 1)",
            icon: "rectangle.badge.plus",
            undo: { [weak self] in
                self?.activeComments.removeAll { $0.id == item.id }
                self?.invalidateThumbnail(for: pIndex)
            },
            redo: { [weak self] in
                self?.activeComments.append(item)
                self?.invalidateThumbnail(for: pIndex)
            }
        )
    }

    public func attachFileToComment() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.message = "Choose a file to attach as a comment note"
        if panel.runModal() == .OK, let url = panel.url {
            let pageSize = (currentPageIndex < pageSizes.count)
                ? pageSizes[currentPageIndex]
                : CGSize(width: 612, height: 792)
            closeAllCommentCards()
            let pIndex = currentPageIndex
            let item = CanvasCommentItem(
                pageIndex: pIndex,
                kind: .stickyText,
                shape: .paperclip,
                position: CGPoint(x: pageSize.width / 2.0, y: pageSize.height / 2.0),
                size: CGSize(width: 140, height: 80),
                commentText: "Attachment: \(url.lastPathComponent)",
                author: CommentUserProfile.defaultName,
                email: CommentUserProfile.defaultEmail,
                color: .orange,
                strokeColor: .orange,
                isExpanded: true,
                actionKind: .attachFile,
                selectedTextSnippet: url.path,
                attachedFilePath: url.path
            )
            activeComments.append(item)
            invalidateThumbnail(for: pIndex)
            saveStatusMessage = "Attached \(url.lastPathComponent) to comment."
            registerChange(
                title: "Attached File",
                detail: url.lastPathComponent,
                icon: "paperclip",
                undo: { [weak self] in
                    self?.activeComments.removeAll { $0.id == item.id }
                    self?.invalidateThumbnail(for: pIndex)
                },
                redo: { [weak self] in
                    self?.activeComments.append(item)
                    self?.invalidateThumbnail(for: pIndex)
                }
            )
        }
    }

    public func addGeometricShape(shape: CanvasShapeType, at point: CGPoint) {
        let mappedShape: CanvasCommentShape
        switch shape {
        case .draw:
            return
        case .line:
            mappedShape = .line
        case .arrow:
            mappedShape = .arrow
        case .rectangle:
            mappedShape = .rectangle
        case .circle:
            mappedShape = .circle
        case .textCallout:
            mappedShape = .textCallout
        case .polygon:
            mappedShape = .roundedRectangle
        case .cloud:
            mappedShape = .cloud
        case .connectedLines:
            mappedShape = .line
        case .stampsPalette:
            return
        }

        closeAllCommentCards()
        let item = CanvasCommentItem(
            pageIndex: currentPageIndex,
            kind: .shapeBox,
            shape: mappedShape,
            position: point,
            size: CGSize(width: 140, height: 70),
            commentText: (shape == .textCallout ? "Callout text" : ""),
            author: CommentUserProfile.defaultName,
            email: CommentUserProfile.defaultEmail,
            color: activeInkColor,
            strokeColor: activeInkColor,
            isExpanded: (shape == .textCallout)
        )
        activeComments.append(item)
        registerChange(
            title: "Added \(shape.rawValue)",
            detail: "Page \(currentPageIndex + 1)",
            icon: shape.iconName,
            undo: { [weak self] in
                self?.activeComments.removeAll { $0.id == item.id }
            },
            redo: { [weak self] in
                self?.activeComments.append(item)
            }
        )
    }

    public func addReplyToComment(commentId: UUID, text: String) {
        guard let idx = activeComments.firstIndex(where: { $0.id == commentId }) else { return }
        let reply = CommentReply(
            author: CommentUserProfile.defaultName,
            email: CommentUserProfile.defaultEmail,
            date: Date(),
            text: text
        )
        activeComments[idx].replies.append(reply)
    }

    public func toggleCommentStatus(commentId: UUID) {
        guard let idx = activeComments.firstIndex(where: { $0.id == commentId }) else { return }
        activeComments[idx].status = (activeComments[idx].status == .open) ? .resolved : .open
    }

    public func removeComment(id: UUID) {
        if selectedCommentId == id {
            selectedCommentId = nil
        }
        guard let item = activeComments.first(where: { $0.id == id }) else { return }
        activeComments.removeAll { $0.id == id }
        invalidateThumbnail(for: item.pageIndex)
        guard !isBakingOverlays else { return }
        registerChange(
            title: "Deleted Comment",
            detail: "Page \(item.pageIndex + 1)",
            icon: "trash",
            undo: { [weak self] in
                self?.activeComments.append(item)
                self?.invalidateThumbnail(for: item.pageIndex)
            },
            redo: { [weak self] in
                if self?.selectedCommentId == item.id {
                    self?.selectedCommentId = nil
                }
                self?.activeComments.removeAll { $0.id == item.id }
                self?.invalidateThumbnail(for: item.pageIndex)
            }
        )
    }

    public func bakeComment(item: CanvasCommentItem) {
        guard let pdfDoc = pdfKitDoc, item.pageIndex >= 0 && item.pageIndex < pdfDoc.pageCount,
              let page = pdfDoc.page(at: item.pageIndex) else { return }

        // Remove any previous annotation for this item to prevent duplicate layers across saves
        let targetPrefix = item.id.uuidString
        let existing = page.annotations.filter {
            guard let name = $0.fieldName else { return false }
            return name == targetPrefix || name.hasPrefix("\(targetPrefix)_")
        }
        for old in existing {
            page.removeAnnotation(old)
        }

        let rect = CGRect(
            x: item.position.x - item.size.width / 2.0,
            y: item.position.y - item.size.height / 2.0,
            width: item.size.width,
            height: item.size.height
        )

        if item.shape == .stickyNote || item.kind == .stickyText {
            // Standard ISO 32000 Text Annotation (Sticky Note / Comment icon)
            let pinRect = CGRect(x: item.position.x - 12, y: item.position.y - 12, width: 24, height: 24)
            let textAnnot = PDFAnnotation(bounds: pinRect, forType: .text, withProperties: nil)
            var body = item.commentText
            if !item.replies.isEmpty {
                body += "\n\n--- Replies ---\n" + item.replies.map { "[\($0.author)]: \($0.text)" }.joined(separator: "\n")
            }
            textAnnot.contents = body
            textAnnot.userName = item.author
            textAnnot.modificationDate = item.date
            textAnnot.color = NSColor(item.color).withAlphaComponent(CGFloat(item.opacity))
            textAnnot.fieldName = item.id.uuidString
            textAnnot.shouldPrint = true
            textAnnot.shouldDisplay = true
            page.addAnnotation(textAnnot)
        } else if (item.shape == .line || item.shape == .arrow) && item.points.count >= 2 {
            let annot = PDFAnnotation(bounds: rect, forType: .line, withProperties: nil)
            annot.startPoint = NSPoint(x: item.points[0].x, y: item.points[0].y)
            annot.endPoint = NSPoint(x: item.points[1].x, y: item.points[1].y)
            annot.startLineStyle = .none
            annot.endLineStyle = (item.shape == .arrow) ? .openArrow : .none
            annot.color = NSColor(item.strokeColor).withAlphaComponent(CGFloat(item.opacity))
            let border = PDFBorder()
            border.lineWidth = item.strokeWidth
            annot.border = border
            annot.fieldName = item.id.uuidString
            annot.shouldPrint = true
            annot.shouldDisplay = true
            page.addAnnotation(annot)
        } else if item.shape == .polygonPath && !item.points.isEmpty {
            // Standard ISO 32000 Ink Annotation (Vector pen stroke)
            let annot = PDFAnnotation(bounds: rect, forType: .ink, withProperties: nil)
            let path = NSBezierPath()
            let centerX = item.size.width / 2.0
            let centerY = item.size.height / 2.0
            path.move(to: NSPoint(x: centerX + item.points[0].x, y: centerY + item.points[0].y))
            for pt in item.points.dropFirst() {
                path.line(to: NSPoint(x: centerX + pt.x, y: centerY + pt.y))
            }
            if item.fillOpacity > 0.05 {
                path.close()
            }
            annot.add(path)
            annot.color = NSColor(item.strokeColor).withAlphaComponent(CGFloat(item.opacity))
            let border = PDFBorder()
            border.lineWidth = item.strokeWidth
            annot.border = border
            annot.fieldName = item.id.uuidString
            annot.shouldPrint = true
            annot.shouldDisplay = true
            page.addAnnotation(annot)
        } else if item.shape == .strikethrough {
            let targetRects = item.lineRects.isEmpty ? [rect] : item.lineRects
            for (idx, r) in targetRects.enumerated() {
                let p1 = NSPoint(x: r.minX, y: r.maxY)
                let p2 = NSPoint(x: r.maxX, y: r.maxY)
                let p3 = NSPoint(x: r.minX, y: r.minY)
                let p4 = NSPoint(x: r.maxX, y: r.minY)
                let annot = PDFAnnotation(bounds: r, forType: .strikeOut, withProperties: nil)
                annot.quadrilateralPoints = [NSValue(point: p1), NSValue(point: p2), NSValue(point: p3), NSValue(point: p4)]
                annot.color = NSColor.red
                annot.fieldName = "\(item.id.uuidString)_\(idx)"
                annot.shouldPrint = true
                annot.shouldDisplay = true
                page.addAnnotation(annot)
            }
        } else if item.shape == .highlightArea {
            let targetRects = item.lineRects.isEmpty ? [rect] : item.lineRects
            for (idx, r) in targetRects.enumerated() {
                let p1 = NSPoint(x: r.minX, y: r.maxY)
                let p2 = NSPoint(x: r.maxX, y: r.maxY)
                let p3 = NSPoint(x: r.minX, y: r.minY)
                let p4 = NSPoint(x: r.maxX, y: r.minY)
                let annot = PDFAnnotation(bounds: r, forType: .highlight, withProperties: nil)
                annot.quadrilateralPoints = [NSValue(point: p1), NSValue(point: p2), NSValue(point: p3), NSValue(point: p4)]
                annot.color = NSColor(item.color).withAlphaComponent(CGFloat(item.fillOpacity * item.opacity))
                annot.fieldName = "\(item.id.uuidString)_\(idx)"
                annot.shouldPrint = true
                annot.shouldDisplay = true
                page.addAnnotation(annot)
            }
        } else {
            // Standard PDF Shape Annotation (.circle or .square)
            let shapeType: PDFAnnotationSubtype = (item.shape == .ellipse) ? .circle : .square
            let shapeAnnot = PDFAnnotation(bounds: rect, forType: shapeType, withProperties: nil)
            shapeAnnot.color = NSColor(item.color).withAlphaComponent(CGFloat(item.fillOpacity * item.opacity))
            let border = PDFBorder()
            border.lineWidth = item.strokeWidth
            shapeAnnot.border = border
            shapeAnnot.fieldName = item.id.uuidString
            shapeAnnot.shouldPrint = true
            shapeAnnot.shouldDisplay = true
            page.addAnnotation(shapeAnnot)

            if !item.commentText.isEmpty {
                let textAnnot = PDFAnnotation(bounds: CGRect(x: rect.origin.x, y: rect.origin.y + rect.height, width: 20, height: 20), forType: .text, withProperties: nil)
                textAnnot.contents = "[\(item.author)]: \(item.commentText)"
                textAnnot.userName = item.author
                textAnnot.modificationDate = item.date
                textAnnot.color = NSColor(item.strokeColor).withAlphaComponent(CGFloat(item.opacity))
                textAnnot.fieldName = item.id.uuidString + "_text"
                textAnnot.shouldPrint = true
                textAnnot.shouldDisplay = true
                page.addAnnotation(textAnnot)
            }
        }

        if let idx = activeComments.firstIndex(where: { $0.id == item.id }) {
            activeComments[idx].isConfirmed = true
        }
        isModified = true
        saveStatusMessage = "Comment pinned to page."
    }

    // Directive 4: Cut selected comment (copies text to clipboard and removes it with undo support)
    public func cutSelectedComment() {
        guard let id = selectedCommentId ?? activeComments.last?.id,
              let item = activeComments.first(where: { $0.id == id }) else { return }
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(item.commentText.isEmpty ? (item.selectedTextSnippet.isEmpty ? "Comment" : item.selectedTextSnippet) : item.commentText, forType: .string)
        removeComment(id: item.id)
        selectedCommentId = nil
        saveStatusMessage = "Cut comment to clipboard."
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { [weak self] in
            self?.saveStatusMessage = nil
        }
    }

    // Directive 4: Vector Pen Drawing Methods (Image media_1788596033169.png)
    public func startPenDrawing() {
        activeCanvasTool = .pen
        isPenDrawingActive = true
        activePenVertices.removeAll()
        saveStatusMessage = "Click to draw straight lines. Drag for curves. Return to finish."
    }

    public func addPenVertex(_ point: CGPoint) {
        activePenVertices.append(point)
    }

    public func finishPenDrawing(closed: Bool = false) {
        guard activePenVertices.count >= 2 else {
            activePenVertices.removeAll()
            isPenDrawingActive = false
            return
        }

        var minX = activePenVertices[0].x
        var maxX = activePenVertices[0].x
        var minY = activePenVertices[0].y
        var maxY = activePenVertices[0].y

        for pt in activePenVertices {
            minX = min(minX, pt.x)
            maxX = max(maxX, pt.x)
            minY = min(minY, pt.y)
            maxY = max(maxY, pt.y)
        }

        let width = max(24.0, maxX - minX)
        let height = max(24.0, maxY - minY)
        let center = CGPoint(x: (minX + maxX) / 2.0, y: (minY + maxY) / 2.0)

        // Store vertices relative to center for moveable transform
        let normalizedPoints = activePenVertices.map { CGPoint(x: $0.x - center.x, y: $0.y - center.y) }

        let item = CanvasCommentItem(
            pageIndex: currentPageIndex,
            kind: .shapeBox,
            shape: .polygonPath,
            position: center,
            size: CGSize(width: width, height: height),
            commentText: "",
            author: CommentUserProfile.defaultName,
            email: CommentUserProfile.defaultEmail,
            color: activeInkColor,
            strokeColor: activeInkColor,
            strokeWidth: 2.5,
            fillOpacity: closed ? 0.2 : 0.0,
            isExpanded: false,
            points: normalizedPoints
        )

        activeComments.append(item)
        registerChange(
            title: closed ? "Added Closed Shape" : "Added Vector Path",
            detail: "\(activePenVertices.count) points on page \(currentPageIndex + 1)",
            icon: "pencil.tip",
            undo: { [weak self] in
                self?.activeComments.removeAll { $0.id == item.id }
            },
            redo: { [weak self] in
                self?.activeComments.append(item)
            }
        )

        activePenVertices.removeAll()
        isPenDrawingActive = false
        saveStatusMessage = "Pen shape added. You can now drag to move it."
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [weak self] in
            self?.saveStatusMessage = nil
        }
    }

    public func cancelPenDrawing() {
        activePenVertices.removeAll()
        isPenDrawingActive = false
    }

    public func addTextBox(at point: CGPoint? = nil, size: CGSize? = nil, text: String = "Type text here...", pageIndex: Int? = nil, fontSize: Double = 16.0) {
        let pIdx = pageIndex ?? currentPageIndex
        let pageSize = (pIdx < pageSizes.count) ? pageSizes[pIdx] : CGSize(width: 612, height: 792)
        let finalSize: CGSize
        if let customSize = size, customSize.width > 10 && customSize.height > 10 {
            finalSize = customSize
        } else {
            let calculatedWidth = max(120.0, CGFloat(text.count) * CGFloat(fontSize) * 0.65 + 30.0)
            finalSize = CGSize(width: min(pageSize.width - 40.0, calculatedWidth), height: max(32.0, CGFloat(fontSize) * 2.0))
        }

        let pos: CGPoint
        if let pt = point {
            if size != nil {
                // Dragged box: point is already center
                pos = pt
            } else {
                // Clicked point: anchor top-left of text box directly to the clicked point
                pos = CGPoint(x: pt.x + finalSize.width / 2.0, y: pt.y - finalSize.height / 2.0)
            }
        } else {
            pos = CGPoint(x: pageSize.width / 2.0, y: pageSize.height / 2.0)
        }
        let item = CanvasTextBoxItem(
            pageIndex: pIdx,
            text: text,
            fontName: "Helvetica",
            fontSize: fontSize,
            isBold: false,
            isItalic: false,
            position: pos,
            size: finalSize,
            color: activeInkColor == .clear ? .black : activeInkColor,
            backgroundColor: .clear
        )
        activeTextBoxes.append(item)
        activeCanvasTool = .pointer
        invalidateThumbnail(for: pIdx)
        saveStatusMessage = "Text block added. Drag to move, edit text, or format font."
        registerChange(
            title: "Added Text Box",
            detail: "Page \(pIdx + 1)",
            icon: "character.cursor.ibeam",
            undo: { [weak self] in
                self?.activeTextBoxes.removeAll { $0.id == item.id }
                self?.invalidateThumbnail(for: pIdx)
            },
            redo: { [weak self] in
                self?.activeTextBoxes.append(item)
                self?.invalidateThumbnail(for: pIdx)
            }
        )
    }

    public func removeTextBox(id: UUID) {
        guard let item = activeTextBoxes.first(where: { $0.id == id }) else { return }
        activeTextBoxes.removeAll { $0.id == id }
        removeBakedAnnotation(id: id, pageIndex: item.pageIndex)
        invalidateThumbnail(for: item.pageIndex)
        guard !isBakingOverlays else { return }
        registerChange(
            title: "Removed Text Box",
            detail: "Page \(item.pageIndex + 1)",
            icon: "trash",
            undo: { [weak self] in
                self?.activeTextBoxes.append(item)
                self?.invalidateThumbnail(for: item.pageIndex)
            },
            redo: { [weak self] in
                self?.activeTextBoxes.removeAll { $0.id == item.id }
                self?.removeBakedAnnotation(id: id, pageIndex: item.pageIndex)
                self?.invalidateThumbnail(for: item.pageIndex)
            }
        )
    }

    public func bakeTextBox(item: CanvasTextBoxItem) {
        guard let pdfDoc = pdfKitDoc, item.pageIndex >= 0 && item.pageIndex < pdfDoc.pageCount,
              let page = pdfDoc.page(at: item.pageIndex) else { return }

        let rect = CGRect(
            x: item.position.x - item.size.width / 2.0,
            y: item.position.y - item.size.height / 2.0,
            width: item.size.width,
            height: item.size.height
        )

        let font = NSFont.pdfSafeFont(name: item.fontName, size: item.fontSize, bold: item.isBold, italic: item.isItalic)
        let annot = PDFAnnotation(bounds: rect, forType: .freeText, withProperties: nil)
        annot.contents = item.text
        annot.font = font
        annot.fontColor = NSColor(item.color)
        annot.color = item.backgroundColor == .clear ? NSColor.clear : NSColor(item.backgroundColor)
        annot.fieldName = item.id.uuidString
        annot.shouldPrint = true
        annot.shouldDisplay = true
        page.addAnnotation(annot)

        activeTextBoxes.removeAll { $0.id == item.id }
        invalidateThumbnail(for: item.pageIndex)

        registerChange(
            title: "Applied Text Box",
            detail: "Page \(item.pageIndex + 1)",
            icon: "checkmark.circle",
            undo: { [weak self] in
                self?.removeBakedAnnotation(id: item.id, pageIndex: item.pageIndex)
                self?.activeTextBoxes.append(item)
                self?.invalidateThumbnail(for: item.pageIndex)
            },
            redo: { [weak self] in
                self?.bakeTextBox(item: item)
            }
        )

        markAsModifiedAndRerender(pageIndex: item.pageIndex, message: "Applied text box to document.")
    }

    // MARK: - Interactive Image Engine (Drag, Resize, Crop & Bake)

    public func presentImagePicker(at point: CGPoint? = nil) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.png, .jpeg, .tiff]
        panel.prompt = "Insert Image"

        if panel.runModal() == .OK, let url = panel.url, let image = NSImage(contentsOf: url) {
            addImage(image: image, at: point)
        }
    }

    public func addImage(image: NSImage, pageIndex: Int? = nil, at point: CGPoint? = nil) {
        guard let tiffData = image.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiffData),
              let pngData = bitmap.representation(using: .png, properties: [:]) else { return }

        let targetPage = pageIndex ?? currentPageIndex
        let pageSize = (targetPage < pageSizes.count) ? pageSizes[targetPage] : CGSize(width: 612, height: 792)
        let initialPos = point ?? CGPoint(x: pageSize.width / 2.0, y: pageSize.height / 2.0)

        let origW = image.size.width > 0 ? image.size.width : 200
        let origH = image.size.height > 0 ? image.size.height : 150
        let aspect = origW / origH
        let targetW: CGFloat = 220
        let targetH = targetW / aspect

        let item = CanvasImageItem(
            pageIndex: targetPage,
            imageData: pngData,
            position: initialPos,
            size: CGSize(width: targetW, height: min(targetH, 300))
        )
        activeImages.append(item)
        activeCanvasTool = .pointer
        saveStatusMessage = "Image added. Drag to position, resize with handle, or crop."
        registerChange(
            title: "Added Image",
            detail: "Page \(targetPage + 1)",
            icon: "photo",
            undo: { [weak self] in
                self?.activeImages.removeAll { $0.id == item.id }
            },
            redo: { [weak self] in
                self?.activeImages.append(item)
            }
        )
    }

    public func removeImage(id: UUID) {
        guard let item = activeImages.first(where: { $0.id == id }) else { return }
        activeImages.removeAll { $0.id == id }
        removeBakedAnnotation(id: id, pageIndex: item.pageIndex)
        guard !isBakingOverlays else { return }
        registerChange(
            title: "Removed Image",
            detail: "Page \(item.pageIndex + 1)",
            icon: "trash",
            undo: { [weak self] in
                self?.activeImages.append(item)
            },
            redo: { [weak self] in
                self?.activeImages.removeAll { $0.id == item.id }
                self?.removeBakedAnnotation(id: id, pageIndex: item.pageIndex)
            }
        )
    }

    public func bakeImage(item: CanvasImageItem) {
        guard let pdfDoc = pdfKitDoc, item.pageIndex >= 0 && item.pageIndex < pdfDoc.pageCount,
              let page = pdfDoc.page(at: item.pageIndex),
              let originalImage = NSImage(data: item.imageData) else { return }

        let rect = CGRect(
            x: item.position.x - item.size.width / 2.0,
            y: item.position.y - item.size.height / 2.0,
            width: item.size.width,
            height: item.size.height
        )

        var finalImage = originalImage
        var finalRect = rect
        if item.cropTop > 0 || item.cropBottom > 0 || item.cropLeft > 0 || item.cropRight > 0 {
            let origSize = originalImage.size
            let cropRect = CGRect(
                x: origSize.width * item.cropLeft,
                y: origSize.height * item.cropBottom,
                width: max(1.0, origSize.width * (1.0 - item.cropLeft - item.cropRight)),
                height: max(1.0, origSize.height * (1.0 - item.cropTop - item.cropBottom))
            )
            let cropped = NSImage(size: cropRect.size)
            cropped.lockFocus()
            originalImage.draw(in: CGRect(origin: .zero, size: cropRect.size), from: cropRect, operation: .copy, fraction: 1.0)
            cropped.unlockFocus()
            finalImage = cropped

            // Adjust the annotation bounds on PDF page to match the cropped area
            let leftOffset = item.size.width * item.cropLeft
            let bottomOffset = item.size.height * item.cropBottom
            let croppedW = max(1.0, item.size.width * (1.0 - item.cropLeft - item.cropRight))
            let croppedH = max(1.0, item.size.height * (1.0 - item.cropTop - item.cropBottom))
            let originX = (item.position.x - item.size.width / 2.0) + leftOffset
            let originY = (item.position.y - item.size.height / 2.0) + bottomOffset
            finalRect = CGRect(x: originX, y: originY, width: croppedW, height: croppedH)
        }

        let stamp = ImageStampAnnotation(bounds: finalRect, image: finalImage)
        stamp.fieldName = item.id.uuidString
        stamp.shouldPrint = true
        stamp.shouldDisplay = true
        page.addAnnotation(stamp)

        activeImages.removeAll { $0.id == item.id }
        invalidateThumbnail(for: item.pageIndex)

        registerChange(
            title: "Placed Image",
            detail: "Page \(item.pageIndex + 1)",
            icon: "checkmark.circle",
            undo: { [weak self] in
                self?.removeBakedAnnotation(id: item.id, pageIndex: item.pageIndex)
                self?.activeImages.append(item)
                self?.invalidateThumbnail(for: item.pageIndex)
            },
            redo: { [weak self] in
                self?.bakeImage(item: item)
            }
        )

        markAsModifiedAndRerender(pageIndex: item.pageIndex, message: "Placed image onto document.")
    }

}

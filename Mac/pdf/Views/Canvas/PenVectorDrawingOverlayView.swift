import SwiftUI
import AppKit

// MARK: - Pen Vector Drawing Overlay (Direct 1:1 Canvas with zero frame offset)
struct PenVectorDrawingOverlayView: View {
    let pageSize: CGSize
    let scale: CGFloat
    let pageIndex: Int
    @ObservedObject var viewModel: DocumentViewModel

    @State private var liveStrokePoints: [CGPoint] = []
    @State private var dragStart: CGPoint? = nil
    @State private var dragCurrent: CGPoint? = nil
    @State private var hoverLocation: CGPoint? = nil

    var body: some View {
        let displayWidth = pageSize.width * scale
        let displayHeight = pageSize.height * scale
        let drawMode = viewModel.drawingFeatureMode
        let selectedColor = viewModel.drawingColor
        let strokeWidth = viewModel.drawingStrokeWidth

        ZStack(alignment: .topLeading) {
            Canvas { context, size in
            // A. Live Freehand / Highlighter Stroke (Smoothed with quadratic curves)
            if (drawMode == .freehand || drawMode == .highlighter) && liveStrokePoints.count >= 2 {
                var path = Path()
                path.move(to: liveStrokePoints[0])
                if liveStrokePoints.count == 2 {
                    path.addLine(to: liveStrokePoints[1])
                } else {
                    for i in 1..<liveStrokePoints.count - 1 {
                        let cur = liveStrokePoints[i]
                        let nxt = liveStrokePoints[i + 1]
                        let mid = CGPoint(x: (cur.x + nxt.x) / 2.0, y: (cur.y + nxt.y) / 2.0)
                        path.addQuadCurve(to: mid, control: cur)
                    }
                    if let last = liveStrokePoints.last {
                        path.addLine(to: last)
                    }
                }
                if drawMode == .highlighter {
                    context.stroke(
                        path,
                        with: .color(selectedColor.opacity(0.4)),
                        style: StrokeStyle(lineWidth: max(16.0, strokeWidth * 2.8), lineCap: .round, lineJoin: .round)
                    )
                } else {
                    context.stroke(
                        path,
                        with: .color(selectedColor),
                        style: StrokeStyle(lineWidth: strokeWidth, lineCap: .round, lineJoin: .round)
                    )
                }
            }

            // B. Live Line / Arrow / Rect / Circle Rubberbanding
            if let start = dragStart, let curr = dragCurrent {
                switch drawMode {
                case .line:
                    var line = Path()
                    line.move(to: start)
                    line.addLine(to: curr)
                    context.stroke(line, with: .color(selectedColor), style: StrokeStyle(lineWidth: strokeWidth, lineCap: .round))
                case .arrow:
                    drawArrow(from: start, to: curr, in: context, color: selectedColor, width: strokeWidth)
                case .rectangle:
                    let rect = CGRect(
                        x: min(start.x, curr.x),
                        y: min(start.y, curr.y),
                        width: abs(curr.x - start.x),
                        height: abs(curr.y - start.y)
                    )
                    context.stroke(Path(rect), with: .color(selectedColor), lineWidth: strokeWidth)
                case .circle:
                    let rect = CGRect(
                        x: min(start.x, curr.x),
                        y: min(start.y, curr.y),
                        width: abs(curr.x - start.x),
                        height: abs(curr.y - start.y)
                    )
                    context.stroke(Path(ellipseIn: rect), with: .color(selectedColor), lineWidth: strokeWidth)
                default:
                    break
                }
            }
        }

        // Live Circular Eraser Cursor for Precision Sizing Eraser
        if drawMode == .eraser && viewModel.eraserMode == .size {
            let cursorPt = dragCurrent ?? hoverLocation
            if let pt = cursorPt {
                Circle()
                    .stroke(Color.primary.opacity(0.75), style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                    .background(Circle().fill(Color.primary.opacity(0.10)))
                    .frame(width: viewModel.eraserSize, height: viewModel.eraserSize)
                    .position(pt)
                    .allowsHitTesting(false)
            }
        }
    }
        .frame(width: displayWidth, height: displayHeight)
        .contentShape(Rectangle())
        .allowsHitTesting(viewModel.drawingFeatureMode != .select)
        .onContinuousHover { phase in
            switch phase {
            case .active(let location):
                hoverLocation = location
            case .ended:
                hoverLocation = nil
            }
        }
        .highPriorityGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    let loc = value.location
                    hoverLocation = loc
                    // 1. Sanitize point: Clamp strictly within canvas view bounds
                    let clampedX = min(displayWidth, max(0, loc.x))
                    let clampedY = min(displayHeight, max(0, loc.y))
                    let validLoc = CGPoint(x: clampedX, y: clampedY)

                    // 2. Filter Cocoa origin glitch / corner dropouts
                    // In Cocoa AppKit, (0, 0) is the bottom-left window origin, which maps to (0, displayHeight)
                    // in SwiftUI local coordinates. Spurious events during gesture init fire at this corner.
                    let isCornerGlitch = (validLoc.x <= 2.5 && (validLoc.y >= displayHeight - 4.0 || validLoc.y <= 4.0))
                    if isCornerGlitch { return }

                    let mode = viewModel.drawingFeatureMode
                    if mode == .freehand || mode == .highlighter {
                        // 3. Performance decimation & jump anomaly rejection
                        if let last = liveStrokePoints.last {
                            let dx = validLoc.x - last.x
                            let dy = validLoc.y - last.y
                            let distSq = dx * dx + dy * dy
                            // Discard single-frame jumps across the canvas (> 120pt in a single event)
                            if distSq > (120.0 * 120.0) {
                                return
                            }
                            if distSq >= 9.0 {
                                liveStrokePoints.append(validLoc)
                            }
                        } else {
                            liveStrokePoints.append(validLoc)
                        }
                    } else if mode == .eraser {
                        dragCurrent = validLoc
                        eraseDrawingsAt(point: validLoc)
                    } else {
                        if dragStart == nil {
                            let startLoc = value.startLocation
                            let isStartGlitch = (startLoc.x <= 2.5 && (startLoc.y >= displayHeight - 4.0 || startLoc.y <= 4.0))
                            dragStart = isStartGlitch ? validLoc : CGPoint(x: min(displayWidth, max(0, startLoc.x)), y: min(displayHeight, max(0, startLoc.y)))
                        }
                        dragCurrent = validLoc
                    }
                }
                .onEnded { value in
                    let mode = viewModel.drawingFeatureMode
                    if mode == .freehand || mode == .highlighter {
                        commitFreehandStroke(displayWidth: displayWidth, displayHeight: displayHeight)
                    } else if mode == .eraser {
                        eraseDrawingsAt(point: value.location)
                    } else if let start = dragStart, let curr = dragCurrent {
                        commitGeometricShape(from: start, to: curr, displayWidth: displayWidth, displayHeight: displayHeight)
                    }
                    liveStrokePoints.removeAll()
                    dragStart = nil
                    dragCurrent = nil
                }
        )
    }

    private func simplifyPoints(_ points: [CGPoint], epsilon: CGFloat = 1.0) -> [CGPoint] {
        guard points.count > 2, let first = points.first, let last = points.last else { return points }
        var dmax: CGFloat = 0.0
        var index = 0
        for i in 1..<(points.count - 1) {
            let d = perpendicularDistance(point: points[i], lineStart: first, lineEnd: last)
            if d > dmax {
                index = i
                dmax = d
            }
        }
        if dmax > epsilon {
            let res1 = simplifyPoints(Array(points[0...index]), epsilon: epsilon)
            let res2 = simplifyPoints(Array(points[index..<points.count]), epsilon: epsilon)
            return Array(res1.dropLast()) + res2
        } else {
            return [first, last]
        }
    }

    private func perpendicularDistance(point: CGPoint, lineStart: CGPoint, lineEnd: CGPoint) -> CGFloat {
        let dx = lineEnd.x - lineStart.x
        let dy = lineEnd.y - lineStart.y
        let lenSq = dx * dx + dy * dy
        if lenSq == 0 { return hypot(point.x - lineStart.x, point.y - lineStart.y) }
        let t = max(0.0, min(1.0, ((point.x - lineStart.x) * dx + (point.y - lineStart.y) * dy) / lenSq))
        let projX = lineStart.x + t * dx
        let projY = lineStart.y + t * dy
        return hypot(point.x - projX, point.y - projY)
    }

    private func commitFreehandStroke(displayWidth: CGFloat, displayHeight: CGFloat) {
        // Sanitize captured points: filter out any corner dropouts or out-of-bounds points
        let sanitizedPoints = liveStrokePoints.filter { pt in
            let isCorner = (pt.x <= 2.5 && (pt.y >= displayHeight - 4.0 || pt.y <= 4.0))
            return !isCorner && pt.x >= 0 && pt.y >= 0 && pt.x <= displayWidth && pt.y <= displayHeight
        }
        guard sanitizedPoints.count >= 2 else { return }

        // Verify minimum path length so accidental single taps or tiny jitter don't leave phantom artifacts
        var totalDist: CGFloat = 0.0
        for i in 1..<sanitizedPoints.count {
            let dx = sanitizedPoints[i].x - sanitizedPoints[i - 1].x
            let dy = sanitizedPoints[i].y - sanitizedPoints[i - 1].y
            totalDist += hypot(dx, dy)
        }
        guard totalDist >= 4.0 else { return }

        // Use natural captured points (already distance-filtered to >= 3pt in live capture)
        // Avoiding destructive Douglas-Peucker polyline reduction ensures smooth cubic/quadratic curves
        let strokePoints = sanitizedPoints

        // Compute bounding box in view coordinates
        var minX = strokePoints[0].x
        var maxX = strokePoints[0].x
        var minY = strokePoints[0].y
        var maxY = strokePoints[0].y
        for pt in strokePoints {
            minX = min(minX, pt.x)
            maxX = max(maxX, pt.x)
            minY = min(minY, pt.y)
            maxY = max(maxY, pt.y)
        }

        let rawWidth = max(2.0, (maxX - minX) / scale)
        let rawHeight = max(2.0, (maxY - minY) / scale)
        let centerView = CGPoint(x: (minX + maxX) / 2.0, y: (minY + maxY) / 2.0)
        let centerPDF = CGPoint(x: centerView.x / scale, y: pageSize.height - (centerView.y / scale))

        // Normalized relative to center for moveable transform
        let normalizedPoints = strokePoints.map { pt in
            CGPoint(
                x: (pt.x - centerView.x) / scale,
                y: -((pt.y - centerView.y) / scale)
            )
        }

        let isHigh = (viewModel.drawingFeatureMode == .highlighter)
        let selectedColor = viewModel.drawingColor
        let strokeWidth = viewModel.drawingStrokeWidth
        let finalWidth = isHigh ? max(14.0, strokeWidth * 2.5) : strokeWidth
        let finalColor = isHigh ? selectedColor.opacity(0.45) : selectedColor

        let item = CanvasCommentItem(
            pageIndex: pageIndex,
            kind: .shapeBox,
            shape: .polygonPath,
            position: centerPDF,
            size: CGSize(width: rawWidth, height: rawHeight),
            commentText: "",
            author: CommentUserProfile.defaultName,
            email: CommentUserProfile.defaultEmail,
            color: selectedColor,
            strokeColor: finalColor,
            strokeWidth: finalWidth,
            fillOpacity: 0.0,
            isExpanded: false,
            points: normalizedPoints
        )

        viewModel.activeComments.append(item)
        viewModel.selectedCommentId = item.id
        viewModel.invalidateThumbnail(for: pageIndex)
        viewModel.registerChange(
            title: isHigh ? "Highlighter Drawing" : "Freehand Drawing",
            detail: "Page \(pageIndex + 1)",
            icon: isHigh ? "highlighter" : "pencil.tip",
            undo: { [weak viewModel] in
                viewModel?.activeComments.removeAll { $0.id == item.id }
                viewModel?.invalidateThumbnail(for: pageIndex)
            },
            redo: { [weak viewModel] in
                viewModel?.activeComments.append(item)
                viewModel?.invalidateThumbnail(for: pageIndex)
            }
        )
    }

    private func commitGeometricShape(from start: CGPoint, to end: CGPoint, displayWidth: CGFloat, displayHeight: CGFloat) {
        let isStartCorner = (start.x <= 2.5 && (start.y >= displayHeight - 4.0 || start.y <= 4.0))
        let isEndCorner = (end.x <= 2.5 && (end.y >= displayHeight - 4.0 || end.y <= 4.0))
        guard !isStartCorner && !isEndCorner else { return }

        let realW = abs(end.x - start.x)
        let realH = abs(end.y - start.y)
        guard realW >= 3.0 || realH >= 3.0 else { return }

        let centerView = CGPoint(x: (start.x + end.x) / 2.0, y: (start.y + end.y) / 2.0)
        let centerPDF = CGPoint(x: centerView.x / scale, y: pageSize.height - (centerView.y / scale))
        let pdfSize = CGSize(width: max(2.0, realW) / scale, height: max(2.0, realH) / scale)

        let drawMode = viewModel.drawingFeatureMode
        let selectedColor = viewModel.drawingColor
        let strokeWidth = viewModel.drawingStrokeWidth

        let mappedShape: CanvasCommentShape
        switch drawMode {
        case .line: mappedShape = .line
        case .arrow: mappedShape = .arrow
        case .rectangle: mappedShape = .rectangle
        case .circle: mappedShape = .circle
        default: return
        }

        let startPDF = CGPoint(x: start.x / scale, y: pageSize.height - (start.y / scale))
        let endPDF = CGPoint(x: end.x / scale, y: pageSize.height - (end.y / scale))
        let shapePoints: [CGPoint] = (mappedShape == .line || mappedShape == .arrow) ? [startPDF, endPDF] : []

        let item = CanvasCommentItem(
            pageIndex: pageIndex,
            kind: .shapeBox,
            shape: mappedShape,
            position: centerPDF,
            size: pdfSize,
            commentText: "",
            author: CommentUserProfile.defaultName,
            email: CommentUserProfile.defaultEmail,
            color: selectedColor,
            strokeColor: selectedColor,
            strokeWidth: strokeWidth,
            fillOpacity: 0.0,
            isExpanded: false,
            points: shapePoints
        )

        viewModel.activeComments.append(item)
        viewModel.selectedCommentId = item.id
        viewModel.invalidateThumbnail(for: pageIndex)
        viewModel.registerChange(
            title: "Added \(drawMode.rawValue)",
            detail: "Page \(pageIndex + 1)",
            icon: drawMode.icon,
            undo: { [weak viewModel] in
                viewModel?.activeComments.removeAll { $0.id == item.id }
                viewModel?.invalidateThumbnail(for: pageIndex)
            },
            redo: { [weak viewModel] in
                viewModel?.activeComments.append(item)
                viewModel?.invalidateThumbnail(for: pageIndex)
            }
        )
    }

    private func eraseDrawingsAt(point: CGPoint) {
        let pdfPoint = CGPoint(x: point.x / scale, y: pageSize.height - (point.y / scale))
        if viewModel.eraserMode == .size {
            let radius = (viewModel.eraserSize / 2.0) / scale
            viewModel.eraseDrawingPoints(at: pdfPoint, radius: radius, pageIndex: pageIndex)
            return
        }

        let threshold: CGFloat = 24.0 / scale
        let targets = viewModel.activeComments.filter { item in
            guard item.pageIndex == pageIndex else { return false }
            let isDrawingShape = (item.shape == .polygonPath || item.shape == .line || item.shape == .arrow || item.shape == .rectangle || item.shape == .roundedRectangle || item.shape == .circle || item.shape == .ellipse || item.shape == .cloud)
            guard isDrawingShape else { return false }
            let dx = abs(item.position.x - pdfPoint.x)
            let dy = abs(item.position.y - pdfPoint.y)
            return dx < (item.size.width / 2.0 + threshold) && dy < (item.size.height / 2.0 + threshold)
        }

        guard !targets.isEmpty else { return }
        for t in targets {
            viewModel.activeComments.removeAll { $0.id == t.id }
            viewModel.removeBakedAnnotation(id: t.id, pageIndex: t.pageIndex)
        }
        viewModel.invalidateThumbnail(for: pageIndex)
        viewModel.requestPageRender(index: pageIndex)
        viewModel.registerChange(
            title: "Erased Drawing",
            detail: "\(targets.count) item(s) on page \(pageIndex + 1)",
            icon: "eraser.fill",
            undo: { [weak viewModel] in
                let restored = targets.map { t -> CanvasCommentItem in
                    var r = t
                    r.isConfirmed = false
                    return r
                }
                viewModel?.activeComments.append(contentsOf: restored)
                viewModel?.invalidateThumbnail(for: pageIndex)
                viewModel?.requestPageRender(index: pageIndex)
            },
            redo: { [weak viewModel] in
                for t in targets {
                    viewModel?.activeComments.removeAll { $0.id == t.id }
                    viewModel?.removeBakedAnnotation(id: t.id, pageIndex: t.pageIndex)
                }
                viewModel?.invalidateThumbnail(for: pageIndex)
                viewModel?.requestPageRender(index: pageIndex)
            }
        )
    }

    private func drawArrow(from start: CGPoint, to end: CGPoint, in context: GraphicsContext, color: Color, width: CGFloat) {
        var path = Path()
        path.move(to: start)
        path.addLine(to: end)
        context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round))

        let dx = end.x - start.x
        let dy = end.y - start.y
        let angle = atan2(dy, dx)
        let arrowLength: CGFloat = max(10.0, width * 3.2)
        let arrowAngle: CGFloat = .pi / 6.0

        var arrowHead = Path()
        let p1 = CGPoint(
            x: end.x - arrowLength * cos(angle - arrowAngle),
            y: end.y - arrowLength * sin(angle - arrowAngle)
        )
        let p2 = CGPoint(
            x: end.x - arrowLength * cos(angle + arrowAngle),
            y: end.y - arrowLength * sin(angle + arrowAngle)
        )
        arrowHead.move(to: end)
        arrowHead.addLine(to: p1)
        arrowHead.addLine(to: p2)
        arrowHead.closeSubpath()
        context.fill(arrowHead, with: .color(color))
    }
}


import SwiftUI
import AppKit

public struct CalloutConnectorShape: Shape {
    public var startPoint: CGPoint
    public var endTop: CGPoint
    public var endBottom: CGPoint

    public func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: startPoint)
        path.addLine(to: endTop)
        path.addLine(to: endBottom)
        path.closeSubpath()
        return path
    }
}

fileprivate struct EmptyHitShape: Shape {
    func path(in rect: CGRect) -> Path {
        Path()
    }
}

// MARK: - 3. Draggable Comments Overlay (Enterprise Callout & Review Card)
public struct DraggableCommentOverlayView: View {
    @Binding var item: CanvasCommentItem
    let pageSize: CGSize
    let scale: CGFloat
    var viewModel: DocumentViewModel? = nil
    let onBake: () -> Void
    let onRemove: () -> Void

    @State private var dragOffset: CGSize = .zero
    @State private var isDragging: Bool = false
    @State private var isHovered: Bool = false
    @State private var isButtonHovered: Bool = false
    @State private var hoverExitTask: Task<Void, Never>? = nil
    @State private var showOptions: Bool = false
    @State private var showIdentitySheet: Bool = false
    @State private var showDeleteConfirmation: Bool = false
    @State private var isEditing: Bool = true
    @State private var replyInput: String = ""
    @State private var accumulatedCardOffset: CGSize = .zero
    @State private var activeCardDragOffset: CGSize = .zero
    @State private var isShapeResizing: Bool = false
    @State private var resizeStartSize: CGSize = .zero
    @State private var resizeStartPosition: CGPoint = .zero

    @State private var authorNameInput: String = CommentUserProfile.defaultName
    @State private var authorEmailInput: String = CommentUserProfile.defaultEmail
    @State private var authorRoleInput: String = CommentUserProfile.defaultRole

    private let colorChoices: [Color] = [.purple, .blue, .green, .orange, .red, .yellow]

    public var body: some View {
        let isSelected = (viewModel?.selectedCommentId == item.id)
        let isDrawingStroke = (item.shape == .polygonPath || item.shape == .line || item.shape == .arrow)
        let isHighlight = (item.shape == .highlightArea)
        let isStrikethrough = (item.shape == .strikethrough)
        let vw = isDrawingStroke ? max(2.0, item.size.width * scale) : ((isHighlight || isStrikethrough) ? max(4.0, item.size.width * scale) : max(12.0, item.size.width * scale))
        let vh = isDrawingStroke ? max(2.0, item.size.height * scale) : ((isHighlight || isStrikethrough) ? max(2.0, item.size.height * scale) : max(12.0, item.size.height * scale))

        let halfW = (item.shape == .stickyNote || item.shape == .paperclip) ? 14.0 : (vw / 2.0)
        let halfH = (item.shape == .stickyNote || item.shape == .paperclip) ? 14.0 : (vh / 2.0)

        // Strict PDF boundary clamping for live drag position
        let rawVx = (item.position.x * scale) + dragOffset.width
        let rawVy = ((pageSize.height - item.position.y) * scale) + dragOffset.height
        let minX = halfW
        let maxX = max(halfW, (pageSize.width * scale) - halfW)
        let minY = halfH
        let maxY = max(halfH, (pageSize.height * scale) - halfH)
        let isFreeformDrawing = (item.shape == .polygonPath || item.shape == .line || item.shape == .arrow)
        let vx = (isFreeformDrawing && !isDragging) ? rawVx : min(maxX, max(minX, rawVx))
        let vy = (isFreeformDrawing && !isDragging) ? rawVy : min(maxY, max(minY, rawVy))

        let cardWidth: CGFloat = min(360.0, max(300.0, pageSize.width * scale * 0.45))
        let estimatedCardHeight: CGFloat = 230.0

        // Non-obstructive positioning: Place card in margin or outside the annotated text/shape
        let rightRoom = (pageSize.width * scale) - (vx + halfW)
        let leftRoom = vx - halfW
        let bottomRoom = (pageSize.height * scale) - (vy + halfH)
        let topRoom = vy - halfH

        let cardXBase: CGFloat = {
            if rightRoom >= cardWidth + 24 {
                return min((pageSize.width * scale) - cardWidth - 12, vx + halfW + 18)
            } else if leftRoom >= cardWidth + 24 {
                return max(12.0, vx - halfW - cardWidth - 18)
            } else {
                return max(12.0, min((pageSize.width * scale) - cardWidth - 12, vx - cardWidth / 2.0))
            }
        }()

        // Dynamic vertical flipping: flip ABOVE when moving near bottom edge to prevent hiding comment icon
        let cardYBase: CGFloat = {
            if rightRoom < cardWidth + 24 && leftRoom < cardWidth + 24 {
                // Stack vertically
                if bottomRoom >= estimatedCardHeight + 20 {
                    return vy + halfH + 16
                } else {
                    return max(12.0, vy - halfH - estimatedCardHeight - 16)
                }
            } else {
                // In horizontal margin
                if bottomRoom < estimatedCardHeight + 20 && topRoom > bottomRoom {
                    return max(12.0, vy - halfH - estimatedCardHeight - 16)
                } else {
                    return max(12.0, min((pageSize.height * scale) - estimatedCardHeight - 12, vy - 24))
                }
            }
        }()

        let finalCardX = max(12.0, min((pageSize.width * scale) - cardWidth - 12, (cardXBase + accumulatedCardOffset.width + activeCardDragOffset.width).rounded()))
        let finalCardY = max(12.0, min((pageSize.height * scale) - estimatedCardHeight - 12, (cardYBase + accumulatedCardOffset.height + activeCardDragOffset.height).rounded()))

        ZStack(alignment: .topLeading) {
            // 1. Dynamic Callout Connector (Image media_1788593859094.png)
            if item.isExpanded {
                Path { path in
                    path.move(to: CGPoint(x: vx, y: vy))
                    let attachX = (finalCardX > vx) ? finalCardX : (finalCardX + cardWidth)
                    let attachY = max(finalCardY + 14, min(finalCardY + 120, vy))
                    path.addLine(to: CGPoint(x: attachX, y: attachY))
                }
                .stroke(Color.purple.opacity(0.45), style: StrokeStyle(lineWidth: 1.5, dash: [4, 2]))
            }

            // 2. Vector Shape on Page (Centered at vx, vy)
            if item.shape != .stickyNote {
                ZStack {
                    vectorShapeView(vw: vw, vh: vh, isSelected: isSelected, isHovered: isHovered)
                }
                .frame(width: vw, height: vh)
                .opacity(item.opacity)
                .contentShape(Rectangle())
                .overlay(
                    RoundedRectangle(cornerRadius: 4)
                        .strokeBorder(Color.blue.opacity(0.85), style: StrokeStyle(lineWidth: 1.5, dash: [4, 2]))
                        .opacity((!item.shape.isLockedTextAnnotation && (isSelected || isHovered || isButtonHovered || isDragging)) ? 1.0 : 0.0)
                )
                .overlay(alignment: .bottomTrailing) {
                    let isGeometric = (item.shape == .rectangle || item.shape == .roundedRectangle || item.shape == .circle || item.shape == .ellipse)
                    if isGeometric && (isSelected || isHovered || isButtonHovered || isDragging) {
                        Circle()
                            .fill(Color.blue)
                            .frame(width: 14, height: 14)
                            .overlay(Circle().stroke(Color.white, lineWidth: 1.5))
                            .offset(x: 5, y: 5)
                            .gesture(
                                DragGesture()
                                    .onChanged { val in
                                        if !isShapeResizing {
                                            isShapeResizing = true
                                            resizeStartSize = item.size
                                            resizeStartPosition = item.position
                                        }
                                        let requestedW = max(16.0, resizeStartSize.width + (val.translation.width / scale))
                                        let requestedH = max(16.0, resizeStartSize.height + (val.translation.height / scale))
                                        let leftEdge = resizeStartPosition.x - (resizeStartSize.width / 2.0)
                                        let topEdge = resizeStartPosition.y + (resizeStartSize.height / 2.0)
                                        let maxAllowedW = max(16.0, pageSize.width - leftEdge)
                                        let maxAllowedH = max(16.0, topEdge)
                                        let newW = min(maxAllowedW, requestedW)
                                        let newH = min(maxAllowedH, requestedH)
                                        item.size = CGSize(width: newW, height: newH)
                                        item.position.x = leftEdge + (newW / 2.0)
                                        item.position.y = topEdge - (newH / 2.0)
                                    }
                                    .onEnded { _ in
                                        let oldSize = resizeStartSize
                                        let oldPos = resizeStartPosition
                                        let newSize = item.size
                                        let newPos = item.position
                                        let itemId = item.id
                                        let pageIdx = item.pageIndex
                                        let vm = viewModel
                                        isShapeResizing = false
                                        vm?.isModified = true
                                        vm?.invalidateThumbnail(for: pageIdx)
                                        if oldSize != newSize {
                                            vm?.registerChange(
                                                title: "Resized Shape",
                                                detail: "Page \(pageIdx + 1)",
                                                icon: "arrow.up.left.and.down.right.and.arrow.up.right.and.down.left",
                                                undo: { [weak vm] in
                                                    guard let idx = vm?.activeComments.firstIndex(where: { $0.id == itemId }) else { return }
                                                    vm?.activeComments[idx].size = oldSize
                                                    vm?.activeComments[idx].position = oldPos
                                                    vm?.invalidateThumbnail(for: pageIdx)
                                                },
                                                redo: { [weak vm] in
                                                    guard let idx = vm?.activeComments.firstIndex(where: { $0.id == itemId }) else { return }
                                                    vm?.activeComments[idx].size = newSize
                                                    vm?.activeComments[idx].position = newPos
                                                    vm?.invalidateThumbnail(for: pageIdx)
                                                }
                                            )
                                        }
                                    }
                            )
                    }
                }
                .overlay(alignment: .topTrailing) {
                    if isSelected || isHovered || isButtonHovered || isDragging {
                        let isImmovable = item.shape.isImmovable
                        HStack(spacing: 6) {
                            if !isImmovable {
                                // Move Handle Icon
                                Image(systemName: "arrow.up.and.down.and.arrow.left.and.right")
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundColor(.white)
                                    .frame(width: 20, height: 20)
                                    .background(Color.blue)
                                    .clipShape(Circle())
                                    .help("Drag anywhere on shape to move")
                            }

                            // Cancel / Cut Button
                            Button(action: {
                                onRemove()
                            }) {
                                Image(systemName: "xmark")
                                    .font(.system(size: 9, weight: .heavy))
                                    .foregroundColor(.white)
                                    .frame(width: 20, height: 20)
                                    .background(Color.red)
                                    .clipShape(Circle())
                                    .shadow(color: Color.black.opacity(0.25), radius: 3, x: 0, y: 1)
                            }
                            .buttonStyle(.plain)
                            .help(Text(verbatim: item.shape.isLockedTextAnnotation ? "Delete highlight / strikethrough" : "Cancel / Delete drawing (Cut)"))
                        }
                        .padding(8)
                        .background(Color.clear)
                        .contentShape(Rectangle())
                        .offset(x: 14, y: -26)
                        .onHover { bh in
                            isButtonHovered = bh
                            if bh {
                                hoverExitTask?.cancel()
                                hoverExitTask = nil
                                isHovered = true
                            } else if !isSelected {
                                hoverExitTask?.cancel()
                                hoverExitTask = Task {
                                    try? await Task.sleep(nanoseconds: 1_200_000_000)
                                    if !Task.isCancelled {
                                        await MainActor.run {
                                            if !isSelected {
                                                isHovered = false
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                .scaleEffect(isDragging ? 1.03 : 1.0)
                .shadow(color: Color.black.opacity(isDragging ? 0.35 : 0.0), radius: isDragging ? 10 : 0, x: 0, y: isDragging ? 6 : 0)
                .offset(x: vx - vw / 2.0, y: vy - vh / 2.0)
                .onHover { h in
                    if h {
                        hoverExitTask?.cancel()
                        hoverExitTask = nil
                        isHovered = true
                    } else if !isSelected {
                        hoverExitTask?.cancel()
                        hoverExitTask = Task {
                            try? await Task.sleep(nanoseconds: 1_200_000_000)
                            if !Task.isCancelled {
                                await MainActor.run {
                                    if !isButtonHovered && !isSelected {
                                        isHovered = false
                                    }
                                }
                            }
                        }
                    }
                }
                .onTapGesture {
                    viewModel?.selectComment(id: item.id)
                }
                .allowsHitTesting({
                    let isDrawingActive = (viewModel?.isPenDrawingActive == true || viewModel?.activeCanvasTool == .pen || viewModel?.activeCanvasTool == .draw)
                    if isDrawingActive {
                        return viewModel?.drawingFeatureMode == .select
                    }
                    return true
                }())
                .gesture(
                    DragGesture(minimumDistance: 3)
                        .onChanged { val in
                            guard !item.shape.isImmovable else { return }
                            isDragging = true
                            dragOffset = val.translation
                            if viewModel?.selectedCommentId != item.id {
                                viewModel?.selectComment(id: item.id)
                            }
                        }
                        .onEnded { val in
                            guard !item.shape.isImmovable else { return }
                            let dx = val.translation.width / scale
                            let dy = -val.translation.height / scale
                            guard abs(dx) > 0.5 || abs(dy) > 0.5 else {
                                dragOffset = .zero
                                isDragging = false
                                return
                            }
                            let oldPos = item.position
                            let oldPoints = item.points
                            let oldLineRects = item.lineRects
                            let itemId = item.id
                            let pageIdx = item.pageIndex

                            let halfPdfW = (item.shape == .stickyNote || item.shape == .paperclip) ? (14.0 / scale) : (item.size.width / 2.0)
                            let halfPdfH = (item.shape == .stickyNote || item.shape == .paperclip) ? (14.0 / scale) : (item.size.height / 2.0)
                            let targetX = min(pageSize.width - halfPdfW, max(halfPdfW, item.position.x + dx))
                            let targetY = min(pageSize.height - halfPdfH, max(halfPdfH, item.position.y + dy))
                            let effectiveDx = targetX - item.position.x
                            let effectiveDy = targetY - item.position.y

                            item.position = CGPoint(x: targetX, y: targetY)
                            if !item.points.isEmpty && (item.shape == .line || item.shape == .arrow) {
                                item.points = item.points.map { pt in
                                    CGPoint(x: pt.x + effectiveDx, y: pt.y + effectiveDy)
                                }
                            }
                            if !item.lineRects.isEmpty {
                                item.lineRects = item.lineRects.map { r in
                                    CGRect(x: r.origin.x + effectiveDx, y: r.origin.y + effectiveDy, width: r.width, height: r.height)
                                }
                            }
                            let newPos = item.position
                            let newPoints = item.points
                            let newLineRects = item.lineRects

                            dragOffset = .zero
                            isDragging = false
                            let vm = viewModel
                            vm?.isModified = true
                            vm?.invalidateThumbnail(for: pageIdx)
                            vm?.registerChange(
                                title: "Moved Annotation",
                                detail: "Page \(pageIdx + 1)",
                                icon: "arrow.up.and.down.and.arrow.left.and.right",
                                undo: { [weak vm] in
                                    guard let idx = vm?.activeComments.firstIndex(where: { $0.id == itemId }) else { return }
                                    vm?.activeComments[idx].position = oldPos
                                    vm?.activeComments[idx].points = oldPoints
                                    vm?.activeComments[idx].lineRects = oldLineRects
                                    vm?.invalidateThumbnail(for: pageIdx)
                                },
                                redo: { [weak vm] in
                                    guard let idx = vm?.activeComments.firstIndex(where: { $0.id == itemId }) else { return }
                                    vm?.activeComments[idx].position = newPos
                                    vm?.activeComments[idx].points = newPoints
                                    vm?.activeComments[idx].lineRects = newLineRects
                                    vm?.invalidateThumbnail(for: pageIdx)
                                }
                            )
                        }
                )
                .onTapGesture(count: 2) {
                    if item.shape != .stickyNote && item.shape != .paperclip {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                            let willExpand = !item.isExpanded
                            viewModel?.closeAllCommentCards()
                            item.isExpanded = willExpand
                        }
                    }
                }
            }

            // 3. Pinned Circular Badge (Speech Bubble or Paperclip)
            if item.shape == .paperclip || item.actionKind == .attachFile {
                Circle()
                    .fill(Color.orange)
                    .frame(width: 30, height: 30)
                    .overlay(
                        Image(systemName: "paperclip")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(.white)
                    )
                    .shadow(color: Color.black.opacity(isDragging ? 0.45 : 0.25), radius: isDragging ? 8 : 3, x: 0, y: isDragging ? 4 : 1)
                    .scaleEffect(isDragging ? 1.15 : 1.0)
                    .offset(x: vx - 15, y: vy - 15)
                    .onTapGesture(count: 2) {
                        if let path = item.attachedFilePath, !path.isEmpty {
                            let url = URL(fileURLWithPath: path)
                            if url.pathExtension.lowercased() == "pdf" {
                                NotificationCenter.default.post(name: NSNotification.Name("OpenDocumentInNewTab"), object: url)
                            } else {
                                NSWorkspace.shared.open(url)
                            }
                        }
                    }
                    .onTapGesture(count: 1) {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                            let willExpand = !item.isExpanded
                            viewModel?.closeAllCommentCards()
                            item.isExpanded = willExpand
                        }
                    }
                    .help("Double-click to open file. Single-click to view comment.")
                    .gesture(
                        DragGesture(minimumDistance: 1)
                            .onChanged { val in
                                isDragging = true
                                dragOffset = val.translation
                            }
                            .onEnded { val in
                                let dx = val.translation.width / scale
                                let dy = -val.translation.height / scale
                                guard abs(dx) > 0.5 || abs(dy) > 0.5 else {
                                    dragOffset = .zero
                                    isDragging = false
                                    return
                                }
                                let oldPos = item.position
                                let oldPoints = item.points
                                let oldLineRects = item.lineRects
                                let itemId = item.id
                                let pageIdx = item.pageIndex

                                item.position.x += dx
                                item.position.y += dy
                                if !item.points.isEmpty && (item.shape == .line || item.shape == .arrow) {
                                    item.points = item.points.map { pt in
                                        CGPoint(x: pt.x + dx, y: pt.y + dy)
                                    }
                                }
                                if !item.lineRects.isEmpty {
                                    item.lineRects = item.lineRects.map { r in
                                        CGRect(x: r.origin.x + dx, y: r.origin.y + dy, width: r.width, height: r.height)
                                    }
                                }
                                let newPos = item.position
                                let newPoints = item.points
                                let newLineRects = item.lineRects

                                dragOffset = .zero
                                isDragging = false
                                let vm = viewModel
                                vm?.isModified = true
                                vm?.invalidateThumbnail(for: pageIdx)
                                vm?.registerChange(
                                    title: "Moved Attachment",
                                    detail: "Page \(pageIdx + 1)",
                                    icon: "paperclip",
                                    undo: { [weak vm] in
                                        guard let idx = vm?.activeComments.firstIndex(where: { $0.id == itemId }) else { return }
                                        vm?.activeComments[idx].position = oldPos
                                        vm?.activeComments[idx].points = oldPoints
                                        vm?.activeComments[idx].lineRects = oldLineRects
                                        vm?.invalidateThumbnail(for: pageIdx)
                                    },
                                    redo: { [weak vm] in
                                        guard let idx = vm?.activeComments.firstIndex(where: { $0.id == itemId }) else { return }
                                        vm?.activeComments[idx].position = newPos
                                        vm?.activeComments[idx].points = newPoints
                                        vm?.activeComments[idx].lineRects = newLineRects
                                        vm?.invalidateThumbnail(for: pageIdx)
                                    }
                                )
                            }
                    )
            } else if item.shape == .stickyNote || item.kind == .stickyText || !item.commentText.isEmpty || (item.isExpanded && item.shape != .highlightArea) {
                Circle()
                    .fill(Color.purple)
                    .frame(width: 28, height: 28)
                    .overlay(
                        Image(systemName: "bubble.left.fill")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(.white)
                    )
                    .shadow(color: Color.black.opacity(isDragging ? 0.45 : 0.25), radius: isDragging ? 8 : 3, x: 0, y: isDragging ? 4 : 1)
                    .scaleEffect(isDragging ? 1.15 : 1.0)
                    .offset(x: vx - 14, y: vy - 14)
                    .zIndex(10)
                    .onTapGesture {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                            let willExpand = !item.isExpanded
                            viewModel?.closeAllCommentCards()
                            item.isExpanded = willExpand
                        }
                    }
                    .help("Click to toggle comment card")
                    .gesture(
                        DragGesture(minimumDistance: 1)
                            .onChanged { val in
                                isDragging = true
                                dragOffset = val.translation
                            }
                            .onEnded { val in
                                let dx = val.translation.width / scale
                                let dy = -val.translation.height / scale
                                guard abs(dx) > 0.5 || abs(dy) > 0.5 else {
                                    dragOffset = .zero
                                    isDragging = false
                                    return
                                }
                                let oldPos = item.position
                                let oldPoints = item.points
                                let oldLineRects = item.lineRects
                                let itemId = item.id
                                let pageIdx = item.pageIndex

                                let halfPdfW = 14.0 / scale
                                let halfPdfH = 14.0 / scale
                                let targetX = min(pageSize.width - halfPdfW, max(halfPdfW, item.position.x + dx))
                                let targetY = min(pageSize.height - halfPdfH, max(halfPdfH, item.position.y + dy))
                                let effectiveDx = targetX - item.position.x
                                let effectiveDy = targetY - item.position.y

                                item.position = CGPoint(x: targetX, y: targetY)
                                if !item.points.isEmpty && (item.shape == .line || item.shape == .arrow) {
                                    item.points = item.points.map { pt in
                                        CGPoint(x: pt.x + effectiveDx, y: pt.y + effectiveDy)
                                    }
                                }
                                if !item.lineRects.isEmpty {
                                    item.lineRects = item.lineRects.map { r in
                                        CGRect(x: r.origin.x + effectiveDx, y: r.origin.y + effectiveDy, width: r.width, height: r.height)
                                    }
                                }
                                let newPos = item.position
                                let newPoints = item.points
                                let newLineRects = item.lineRects

                                dragOffset = .zero
                                isDragging = false
                                let vm = viewModel
                                vm?.isModified = true
                                vm?.invalidateThumbnail(for: pageIdx)
                                vm?.registerChange(
                                    title: "Moved Comment",
                                    detail: "Page \(pageIdx + 1)",
                                    icon: "bubble.left.fill",
                                    undo: { [weak vm] in
                                        guard let idx = vm?.activeComments.firstIndex(where: { $0.id == itemId }) else { return }
                                        vm?.activeComments[idx].position = oldPos
                                        vm?.activeComments[idx].points = oldPoints
                                        vm?.activeComments[idx].lineRects = oldLineRects
                                        vm?.invalidateThumbnail(for: pageIdx)
                                    },
                                    redo: { [weak vm] in
                                        guard let idx = vm?.activeComments.firstIndex(where: { $0.id == itemId }) else { return }
                                        vm?.activeComments[idx].position = newPos
                                        vm?.activeComments[idx].points = newPoints
                                        vm?.activeComments[idx].lineRects = newLineRects
                                        vm?.invalidateThumbnail(for: pageIdx)
                                    }
                                )
                            }
                    )
            }

            // 4. Floating Enterprise Review Comment Card
            if item.isExpanded {
                VStack(alignment: .leading, spacing: 10) {
                    // Responsive Header: Row 1 (Author, Spacer, Action Buttons)
                    HStack(spacing: 6) {
                        Image(systemName: "line.3.horizontal")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(.secondary)
                            .help("Hold and drag to move comment box")

                        Text(item.author)
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(.primary)
                            .lineLimit(1)
                            .truncationMode(.tail)

                        Spacer()

                        // Directive 2: Cut Button (Copies text to clipboard and immediately removes comment)
                        Button(action: {
                            let pasteboard = NSPasteboard.general
                            pasteboard.clearContents()
                            let txt = item.commentText.isEmpty ? item.selectedTextSnippet : item.commentText
                            pasteboard.setString(txt.isEmpty ? "Comment" : txt, forType: .string)
                            onRemove()
                        }) {
                            Image(systemName: "scissors")
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                        }
                        .buttonStyle(.plain)
                        .help(Text(verbatim: "Cut comment (⌘X)"))

                        // Directive 4: Direct Delete Button with Confirmation
                        Button(action: {
                            showDeleteConfirmation = true
                        }) {
                            Image(systemName: "trash")
                                .font(.system(size: 11))
                                .foregroundColor(.red.opacity(0.85))
                        }
                        .buttonStyle(.plain)
                        .help("Delete comment")

                        // Three dots ... menu
                        Menu {
                            Button(action: {
                                item.status = (item.status == .open) ? .resolved : .open
                                onBake()
                            }) {
                                Label(
                                    item.status == .open ? "Mark as Resolved" : "Reopen Comment",
                                    systemImage: item.status == .open ? "checkmark.circle" : "arrow.uturn.backward"
                                )
                            }

                            Button(action: {
                                let pasteboard = NSPasteboard.general
                                pasteboard.clearContents()
                                let txt = item.commentText.isEmpty ? item.selectedTextSnippet : item.commentText
                                pasteboard.setString(txt.isEmpty ? "Comment" : txt, forType: .string)
                                onRemove()
                            }) {
                                Label("Cut Comment (⌘X)", systemImage: "scissors")
                            }

                            Button(action: {
                                showIdentitySheet = true
                            }) {
                                Label("Commenter Profile & Defaults...", systemImage: "person.crop.circle")
                            }

                            Divider()

                            Button(role: .destructive, action: {
                                showDeleteConfirmation = true
                            }) {
                                Label("Delete Comment", systemImage: "trash")
                            }
                        } label: {
                            Image(systemName: "ellipsis")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(.secondary)
                                .frame(width: 16, height: 16)
                        }
                        .menuStyle(.borderlessButton)

                        // Close ✕
                        Button(action: {
                            withAnimation {
                                item.isExpanded = false
                            }
                        }) {
                            Image(systemName: "xmark")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(.secondary)
                                .frame(width: 16, height: 16)
                        }
                        .buttonStyle(.plain)
                    }
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 1)
                            .onChanged { val in
                                activeCardDragOffset = val.translation
                            }
                            .onEnded { val in
                                accumulatedCardOffset.width += val.translation.width
                                accumulatedCardOffset.height += val.translation.height
                                activeCardDragOffset = .zero
                            }
                    )

                    // Responsive Header: Row 2 (Timestamp & Status Badge)
                    HStack(spacing: 8) {
                        Text(item.date, style: .time)
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)

                        // Status Badge Toggle (Open / Resolved)
                        Button(action: {
                            item.status = (item.status == .open) ? .resolved : .open
                            onBake()
                        }) {
                            Text(item.status.rawValue.uppercased())
                                .font(.system(size: 8, weight: .bold))
                                .padding(.horizontal, 5)
                                .padding(.vertical, 2)
                                .background(item.status == .open ? Color.orange.opacity(0.18) : Color.green.opacity(0.18))
                                .foregroundColor(item.status == .open ? .orange : .green)
                                .cornerRadius(3)
                        }
                        .buttonStyle(.plain)
                        .help("Click to toggle Open / Resolved")

                        Spacer()
                    }

                    // Selected text snippet quote (if comment was attached to text)
                    if !item.selectedTextSnippet.isEmpty && item.actionKind != .replaceSelectedText && item.actionKind != .attachFile && item.actionKind != .insertText {
                        HStack(alignment: .top, spacing: 6) {
                            Capsule()
                                .fill(Color.purple)
                                .frame(width: 3)
                            Text("\"\(item.selectedTextSnippet)\"")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(.secondary)
                                .lineLimit(3)
                        }
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.vertical, 2)
                    }

                    // Insert text dedicated UI banner
                    if item.actionKind == .insertText {
                        HStack(spacing: 5) {
                            Image(systemName: "character.cursor.ibeam")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(.blue)
                            Text("Insert text at cursor")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(.secondary)
                        }
                        .padding(.vertical, 2)
                    }

                    // Replace text dedicated UI (Item 7)
                    if item.actionKind == .replaceSelectedText {
                        VStack(alignment: .leading, spacing: 6) {
                            if !item.selectedTextSnippet.isEmpty {
                                HStack(alignment: .top, spacing: 4) {
                                    Text("Original:")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundColor(.red)
                                    Text(item.selectedTextSnippet)
                                        .font(.system(size: 11))
                                        .strikethrough(true, color: .red)
                                        .foregroundColor(.secondary)
                                        .lineLimit(2)
                                }
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Replace with:")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundColor(.green)
                                TextField("Enter replacement text...", text: $item.replacementText)
                                    .textFieldStyle(.roundedBorder)
                                    .font(.system(size: 11))
                                    .onSubmit {
                                        commitPost()
                                    }
                            }
                        }
                        .padding(6)
                        .background(Color.secondary.opacity(0.08))
                        .cornerRadius(6)
                    }

                    // Attach file dedicated UI (Item 7)
                    if item.actionKind == .attachFile || item.attachedFilePath != nil {
                        if let path = item.attachedFilePath, !path.isEmpty {
                            let url = URL(fileURLWithPath: path)
                            HStack(spacing: 8) {
                                Image(systemName: "paperclip")
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundColor(.orange)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(url.lastPathComponent)
                                        .font(.system(size: 11, weight: .semibold))
                                        .lineLimit(1)
                                    Text("Double-click pin or click Open")
                                        .font(.system(size: 9))
                                        .foregroundColor(.secondary)
                                }
                                Spacer()
                                Button("Open") {
                                    if url.pathExtension.lowercased() == "pdf" {
                                        NotificationCenter.default.post(name: NSNotification.Name("OpenDocumentInNewTab"), object: url)
                                    } else {
                                        NSWorkspace.shared.open(url)
                                    }
                                }
                                .buttonStyle(.borderedProminent)
                                .controlSize(.small)
                            }
                            .padding(6)
                            .background(Color.orange.opacity(0.12))
                            .cornerRadius(6)
                        }
                    }

                    // Main Comment Text Entry Area (Image media_1788593859094.png)
                    if !item.isConfirmed {
                        VStack(alignment: .leading, spacing: 4) {
                            TextField(item.actionKind == .insertText ? "Type text to insert..." : "Add a comment...", text: $item.commentText, axis: .vertical)
                                .textFieldStyle(.plain)
                                .font(.system(size: 12))
                                .lineLimit(2...6)
                                .padding(8)
                                .background(Color(NSColor.textBackgroundColor))
                                .cornerRadius(6)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 6)
                                        .stroke(Color.blue.opacity(0.85), lineWidth: 1.5)
                                )
                                .onSubmit {
                                    commitPost()
                                }
                        }
                    } else {
                        // Confirmed / Posted Comment Message Body
                        if !item.commentText.isEmpty {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(item.commentText)
                                    .font(.system(size: 12))
                                    .foregroundColor(.primary)
                                    .padding(8)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(Color(NSColor.controlBackgroundColor).opacity(0.5))
                                    .cornerRadius(6)
                            }
                        }
                    }

                    // Threaded Replies (Enterprise Feature)
                    if !item.replies.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            Divider()
                            ForEach(item.replies) { reply in
                                VStack(alignment: .leading, spacing: 2) {
                                    HStack {
                                        Text(reply.author)
                                            .font(.system(size: 11, weight: .bold))
                                        Spacer()
                                        Text(reply.date, style: .time)
                                            .font(.system(size: 9))
                                            .foregroundColor(.secondary)
                                    }
                                    Text(reply.text)
                                        .font(.system(size: 11))
                                        .foregroundColor(.primary)
                                }
                                .padding(6)
                                .background(Color.secondary.opacity(0.06))
                                .cornerRadius(4)
                            }
                        }
                    }

                    // Inline Reply Box (if comment is confirmed/posted)
                    if item.isConfirmed {
                        HStack(spacing: 6) {
                            TextField("Reply...", text: $replyInput)
                                .textFieldStyle(.roundedBorder)
                                .font(.system(size: 11))
                                .onSubmit {
                                    addReply()
                                }

                            Button("Reply") {
                                addReply()
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .disabled(replyInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        }
                    }

                    // Footer Buttons: Cancel & Post (ONLY before confirmed/posted!)
                    if !item.isConfirmed {
                        HStack(spacing: 8) {
                            Spacer()

                            Button("Cancel") {
                                if item.commentText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !item.isConfirmed {
                                    onRemove()
                                } else {
                                    withAnimation {
                                        item.isExpanded = false
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)

                            let canPost = !item.commentText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                                          (item.actionKind == .replaceSelectedText && !item.replacementText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) ||
                                          item.attachedFilePath != nil

                            Button(action: {
                                commitPost()
                            }) {
                                Text("Post")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 5)
                                    .background(
                                        RoundedRectangle(cornerRadius: 4)
                                            .fill(canPost ? Color.blue : Color.gray)
                                     )
                            }
                            .buttonStyle(.plain)
                            .disabled(!canPost)
                        }
                    }
                }
                .padding(14)
                .frame(width: cardWidth)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color(NSColor.windowBackgroundColor))
                        .shadow(color: Color.black.opacity(0.2), radius: 10, x: 2, y: 4)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(Color.secondary.opacity(0.2), lineWidth: 1)
                        )
                )
                .offset(x: finalCardX, y: finalCardY)
                .animation(nil, value: activeCardDragOffset)
                .animation(nil, value: accumulatedCardOffset)
                .popover(isPresented: $showIdentitySheet) {
                    identityProfilePopover
                }
                .alert("Delete Comment?", isPresented: $showDeleteConfirmation) {
                    Button("Delete", role: .destructive) {
                        onRemove()
                    }
                    Button("Cancel", role: .cancel) { }
                } message: {
                    Text("Are you sure you want to delete this comment and its replies?")
                }
            }
        }
        .frame(width: pageSize.width * scale, height: pageSize.height * scale, alignment: .topLeading)
        .onHover { h in isHovered = h }
    }

    private func addReply() {
        let clean = replyInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        let reply = CommentReply(
            author: CommentUserProfile.defaultName,
            email: CommentUserProfile.defaultEmail,
            date: Date(),
            text: clean
        )
        item.replies.append(reply)
        replyInput = ""
        viewModel?.isModified = true
    }

    private func commitPost() {
        let hasComment = !item.commentText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let hasReplacement = !item.replacementText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        guard hasComment || hasReplacement || item.attachedFilePath != nil else { return }

        withAnimation(.easeInOut(duration: 0.2)) {
            item.isConfirmed = true
            item.isExpanded = true // Keep card open so user sees their posted comment and thread!
        }

        // If replaceSelectedText and replacement text provided:
        if item.actionKind == .replaceSelectedText && hasReplacement {
            // Keep original text strikethrough
            item.shape = .strikethrough
            // Insert replacement text as a moveable text item right above or below
            let textPos = CGPoint(x: item.position.x, y: item.position.y - 14.0)
            viewModel?.addTextBox(at: textPos, text: item.replacementText, pageIndex: item.pageIndex, fontSize: 13.0)
        }

        // If insertText and text provided:
        if item.actionKind == .insertText && hasComment {
            let textPos = CGPoint(x: item.position.x, y: item.position.y)
            viewModel?.addTextBox(at: textPos, text: item.commentText, pageIndex: item.pageIndex, fontSize: 13.0)
        }

        viewModel?.isModified = true
    }

    // Enterprise Profile & Identity Settings (Directive 7)
    private var identityProfilePopover: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Commenter Profile")
                .font(.system(size: 13, weight: .bold))

            Text("Set default identity details included when adding comments across documents.")
                .font(.system(size: 11))
                .foregroundColor(.secondary)

            VStack(alignment: .leading, spacing: 4) {
                Text("Name").font(.system(size: 10, weight: .semibold)).foregroundColor(.secondary)
                TextField("Full Name", text: $authorNameInput)
                    .textFieldStyle(.roundedBorder)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("Email").font(.system(size: 10, weight: .semibold)).foregroundColor(.secondary)
                TextField("name@company.com", text: $authorEmailInput)
                    .textFieldStyle(.roundedBorder)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("Role / Organization").font(.system(size: 10, weight: .semibold)).foregroundColor(.secondary)
                TextField("e.g. Legal, Reviewer", text: $authorRoleInput)
                    .textFieldStyle(.roundedBorder)
            }

            HStack {
                Spacer()
                Button("Save Defaults") {
                    CommentUserProfile.defaultName = authorNameInput
                    CommentUserProfile.defaultEmail = authorEmailInput
                    CommentUserProfile.defaultRole = authorRoleInput
                    item.author = authorNameInput
                    item.email = authorEmailInput
                    showIdentitySheet = false
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
            }
        }
        .padding(14)
        .frame(width: 240)
    }

    private var commentOptionsPopover: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Comment Shape & Style")
                .font(.system(size: 12, weight: .bold))

            // Shape Selector
            VStack(alignment: .leading, spacing: 4) {
                Text("SHAPE").font(.system(size: 9, weight: .bold)).foregroundColor(.secondary)
                Picker("", selection: $item.shape) {
                    ForEach(CanvasCommentShape.allCases) { s in
                        Label(s.rawValue, systemImage: s.iconName).tag(s)
                    }
                }
                .pickerStyle(.menu)
            }

            // Fill Color Palette
            VStack(alignment: .leading, spacing: 4) {
                Text("FILL COLOR").font(.system(size: 9, weight: .bold)).foregroundColor(.secondary)
                HStack(spacing: 6) {
                    ForEach(0..<colorChoices.count, id: \.self) { idx in
                        let c = colorChoices[idx]
                        Circle()
                            .fill(c)
                            .frame(width: 18, height: 18)
                            .overlay(Circle().stroke(Color.primary, lineWidth: item.color == c ? 2 : 0))
                            .onTapGesture {
                                item.color = c
                                item.strokeColor = c
                            }
                    }
                    CustomColorWheelButton(selection: $item.color)
                }
            }

            // Transparency / Opacity Slider
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("TRANSPARENCY:").font(.system(size: 9, weight: .bold)).foregroundColor(.secondary)
                    Spacer()
                    Text("\(Int(item.fillOpacity * 100))%").font(.system(size: 10, weight: .medium))
                }
                Slider(value: $item.fillOpacity, in: 0.05...1.0, step: 0.05)
            }

            // Border Stroke Width
            VStack(alignment: .leading, spacing: 4) {
                Text("BORDER WIDTH").font(.system(size: 9, weight: .bold)).foregroundColor(.secondary)
                HStack(spacing: 8) {
                    ForEach([1.0, 2.0, 3.0, 5.0], id: \.self) { w in
                        Button(action: { item.strokeWidth = CGFloat(w) }) {
                            Text("\(Int(w))pt")
                                .font(.system(size: 10, weight: item.strokeWidth == CGFloat(w) ? .bold : .regular))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 3)
                                .background(item.strokeWidth == CGFloat(w) ? Color.accentColor.opacity(0.2) : Color.secondary.opacity(0.1))
                                .cornerRadius(4)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(14)
        .frame(width: 230)
    }

    private func makePolygonPath(points: [CGPoint], scale: CGFloat, vw: CGFloat, vh: CGFloat, fillOpacity: Double) -> Path {
        var p = Path()
        guard let first = points.first else { return p }
        let p0 = CGPoint(x: first.x * scale + vw / 2.0, y: -(first.y * scale) + vh / 2.0)
        p.move(to: p0)
        if points.count == 2 {
            let p1 = CGPoint(x: points[1].x * scale + vw / 2.0, y: -(points[1].y * scale) + vh / 2.0)
            p.addLine(to: p1)
        } else {
            for i in 1..<points.count - 1 {
                let curPt = points[i]
                let nxtPt = points[i + 1]
                let curX = curPt.x * scale + vw / 2.0
                let curY = -(curPt.y * scale) + vh / 2.0
                let nxtX = nxtPt.x * scale + vw / 2.0
                let nxtY = -(nxtPt.y * scale) + vh / 2.0
                let cur = CGPoint(x: curX, y: curY)
                let mid = CGPoint(x: (curX + nxtX) / 2.0, y: (curY + nxtY) / 2.0)
                p.addQuadCurve(to: mid, control: cur)
            }
            if let last = points.last {
                let pLast = CGPoint(x: last.x * scale + vw / 2.0, y: -(last.y * scale) + vh / 2.0)
                p.addLine(to: pLast)
            }
        }
        if fillOpacity > 0.05 {
            p.closeSubpath()
        }
        return p
    }

    private func computeLineEndpoints(vw: CGFloat, vh: CGFloat) -> (CGPoint, CGPoint) {
        if item.points.count >= 2 {
            let p0 = item.points[0]
            let p1 = item.points[1]
            let x0: CGFloat = (vw / 2.0) + (p0.x - item.position.x) * scale
            let y0: CGFloat = (vh / 2.0) - (p0.y - item.position.y) * scale
            let x1: CGFloat = (vw / 2.0) + (p1.x - item.position.x) * scale
            let y1: CGFloat = (vh / 2.0) - (p1.y - item.position.y) * scale
            return (CGPoint(x: x0, y: y0), CGPoint(x: x1, y: y1))
        } else {
            return (CGPoint(x: 0, y: vh), CGPoint(x: vw, y: 0))
        }
    }

    @ViewBuilder
    private func lineShapeView(vw: CGFloat, vh: CGFloat) -> some View {
        let strokeStyle = StrokeStyle(lineWidth: max(1.0, item.strokeWidth * scale), lineCap: .round)
        let strokeHitStyle = StrokeStyle(lineWidth: max(24.0, item.strokeWidth * scale), lineCap: .round)
        let endpoints = computeLineEndpoints(vw: vw, vh: vh)
        let linePath = Path { p in
            p.move(to: endpoints.0)
            p.addLine(to: endpoints.1)
        }
        linePath
            .stroke(item.strokeColor, style: strokeStyle)
            .contentShape(linePath.stroke(style: strokeHitStyle))
    }

    @ViewBuilder
    private func arrowShapeView(vw: CGFloat, vh: CGFloat) -> some View {
        let strokeStyle = StrokeStyle(lineWidth: max(1.0, item.strokeWidth * scale), lineCap: .round)
        let strokeHitStyle = StrokeStyle(lineWidth: max(24.0, item.strokeWidth * scale), lineCap: .round)
        let (startPt, endPt) = computeLineEndpoints(vw: vw, vh: vh)
        let linePath = Path { p in
            p.move(to: startPt)
            p.addLine(to: endPt)
        }
        let arrowHead = Path { p in
            let dx = endPt.x - startPt.x
            let dy = endPt.y - startPt.y
            let angle = atan2(dy, dx)
            let arrowLength: CGFloat = max(10.0, item.strokeWidth * scale * 3.0)
            let arrowAngle: CGFloat = .pi / 6.0
            let p1 = CGPoint(x: endPt.x - arrowLength * cos(angle - arrowAngle), y: endPt.y - arrowLength * sin(angle - arrowAngle))
            let p2 = CGPoint(x: endPt.x - arrowLength * cos(angle + arrowAngle), y: endPt.y - arrowLength * sin(angle + arrowAngle))
            p.move(to: endPt)
            p.addLine(to: p1)
            p.addLine(to: p2)
            p.closeSubpath()
        }
        ZStack {
            linePath.stroke(item.strokeColor, style: strokeStyle)
            arrowHead.fill(item.strokeColor)
        }
        .contentShape(linePath.stroke(style: strokeHitStyle))
    }

    @ViewBuilder
    private func highlightAreaShapeView(originX: CGFloat, topY: CGFloat, isSelected: Bool, isHovered: Bool) -> some View {
        let borderOpacity: Double = (isSelected || isHovered) ? 0.8 : 0.0
        let strokeCol: Color = item.strokeColor.opacity(borderOpacity)
        let fillCol: Color = item.color.opacity(item.fillOpacity)
        if !item.lineRects.isEmpty {
            ZStack {
                ForEach(Array(item.lineRects.enumerated()), id: \.offset) { _, r in
                    let localX = (r.origin.x - originX) * scale
                    let localY = (topY - (r.origin.y + r.size.height)) * scale
                    let localW = max(4.0, r.size.width * scale)
                    let localH = max(2.0, r.size.height * scale)
                    RoundedRectangle(cornerRadius: 2)
                        .fill(fillCol)
                        .frame(width: localW, height: localH)
                        .position(x: localX + localW / 2.0, y: localY + localH / 2.0)
                }
            }
        } else {
            RoundedRectangle(cornerRadius: 3)
                .strokeBorder(strokeCol, style: StrokeStyle(lineWidth: 1.0))
                .background(RoundedRectangle(cornerRadius: 3).fill(fillCol))
        }
    }

    @ViewBuilder
    private func strikethroughShapeView(originX: CGFloat, topY: CGFloat) -> some View {
        let strokeH = max(2.0, item.strokeWidth * scale)
        if !item.lineRects.isEmpty {
            ZStack {
                ForEach(Array(item.lineRects.enumerated()), id: \.offset) { _, r in
                    let localX = (r.origin.x - originX) * scale
                    let localY = (topY - (r.origin.y + r.size.height)) * scale
                    let localW = max(4.0, r.size.width * scale)
                    let localH = max(2.0, r.size.height * scale)
                    ZStack {
                        Rectangle().fill(Color.red.opacity(0.18))
                        Rectangle().fill(Color.red).frame(height: strokeH)
                    }
                    .frame(width: localW, height: localH)
                    .position(x: localX + localW / 2.0, y: localY + localH / 2.0)
                }
            }
        } else {
            ZStack {
                Rectangle().fill(Color.red.opacity(0.18))
                Rectangle().fill(Color.red).frame(height: strokeH)
            }
        }
    }

    @ViewBuilder
    private func vectorShapeView(vw: CGFloat, vh: CGFloat, isSelected: Bool, isHovered: Bool) -> some View {
        switch item.shape {
        case .line:
            lineShapeView(vw: vw, vh: vh)
        case .arrow:
            arrowShapeView(vw: vw, vh: vh)
        case .rectangle:
            ZStack(alignment: .topLeading) {
                Rectangle()
                    .strokeBorder(item.strokeColor, lineWidth: max(1.0, item.strokeWidth))
                    .background(Rectangle().fill(item.color.opacity(item.fillOpacity > 0 ? item.fillOpacity : 0.05)))
            }
        case .roundedRectangle:
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(item.strokeColor, lineWidth: item.strokeWidth)
                .background(RoundedRectangle(cornerRadius: 8).fill(item.color.opacity(item.fillOpacity)))
        case .ellipse, .circle:
            Ellipse()
                .strokeBorder(item.strokeColor, lineWidth: item.strokeWidth)
                .background(Ellipse().fill(item.color.opacity(item.fillOpacity)))
        case .highlightArea:
            let originX = item.position.x - item.size.width / 2.0
            let topY = item.position.y + item.size.height / 2.0
            highlightAreaShapeView(originX: originX, topY: topY, isSelected: isSelected, isHovered: isHovered)
        case .polygonPath:
            if !item.points.isEmpty {
                let strokeStyle = StrokeStyle(lineWidth: max(1.0, item.strokeWidth * scale), lineCap: .round, lineJoin: .round)
                let strokeHitStyle = StrokeStyle(lineWidth: max(24.0, item.strokeWidth * scale), lineCap: .round, lineJoin: .round)
                let path = makePolygonPath(points: item.points, scale: scale, vw: vw, vh: vh, fillOpacity: item.fillOpacity)
                path
                    .stroke(item.strokeColor, style: strokeStyle)
                    .contentShape(path.stroke(style: strokeHitStyle))
            }
        case .strikethrough:
            let originX = item.position.x - item.size.width / 2.0
            let topY = item.position.y + item.size.height / 2.0
            strikethroughShapeView(originX: originX, topY: topY)
        case .caret:
            Path { p in
                let midX = vw / 2.0
                let topY = max(0.0, vh / 2.0 - 8.0)
                let botY = min(vh, vh / 2.0 + 8.0)
                p.move(to: CGPoint(x: midX - 6.0, y: botY))
                p.addLine(to: CGPoint(x: midX, y: topY))
                p.addLine(to: CGPoint(x: midX + 6.0, y: botY))
            }
            .stroke(Color.blue, style: StrokeStyle(lineWidth: 2.0, lineCap: .round, lineJoin: .round))
        case .paperclip:
            EmptyView()
        default:
            Rectangle()
                .strokeBorder(item.strokeColor, lineWidth: item.strokeWidth)
                .background(Rectangle().fill(item.color.opacity(item.fillOpacity)))
        }
    }
}


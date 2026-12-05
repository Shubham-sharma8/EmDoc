import SwiftUI
import AppKit
import UniformTypeIdentifiers


struct CanvasPageJumpField: View {
    @ObservedObject var viewModel: DocumentViewModel
    @State private var pageInput: String = "1"

    var body: some View {
        HStack(spacing: 4) {
            TextField("", text: $pageInput)
                .textFieldStyle(.plain)
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .multilineTextAlignment(.center)
                .frame(width: 28)
                .padding(.horizontal, 4)
                .padding(.vertical, 2)
                .background(Color.secondary.opacity(0.12))
                .cornerRadius(4)
                .onSubmit {
                    if let target = Int(pageInput), target >= 1 && target <= viewModel.pageCount {
                        viewModel.jumpToPage(index: target - 1)
                    } else {
                        pageInput = "\(viewModel.currentPageIndex + 1)"
                    }
                }

            Text("/ \(viewModel.pageCount)")
                .font(.system(size: 11, weight: .medium, design: .monospaced))
                .foregroundColor(.secondary)
        }
        .onAppear {
            pageInput = "\(viewModel.currentPageIndex + 1)"
        }
        .onChange(of: viewModel.currentPageIndex) { _, newIdx in
            pageInput = "\(newIdx + 1)"
        }
    }
}

struct SearchMatchHighlightView: View {
    let isActive: Bool
    let width: CGFloat
    let height: CGFloat
    let posX: CGFloat
    let posY: CGFloat

    var body: some View {
        let fillColor: Color = isActive ? Color.orange.opacity(0.7) : Color.yellow.opacity(0.42)
        let strokeColor: Color = isActive ? Color.red : Color.orange.opacity(0.8)
        let borderWidth: CGFloat = isActive ? 2.0 : 1.0

        Rectangle()
            .fill(fillColor)
            .border(strokeColor, width: borderWidth)
            .frame(width: width, height: height)
            .position(x: posX, y: posY)
    }
}

struct PageView: View {
    let pageIndex: Int
    @ObservedObject var viewModel: DocumentViewModel
    var viewportHeight: CGFloat = 800

    var body: some View {
        let pageSize = (pageIndex < viewModel.pageSizes.count)
            ? viewModel.pageSizes[pageIndex]
            : CGSize(width: 612, height: 792)

        let displayWidth = pageSize.width * viewModel.zoomScale
        let displayHeight = pageSize.height * viewModel.zoomScale

        ZStack {
            // Drop shadow card
            RoundedRectangle(cornerRadius: 2)
                .fill(Color.white)
                .applyPageReadingFilter(viewModel.pageReadingFilter)
                .shadow(color: Color.black.opacity(0.18), radius: 6, x: 0, y: 3)

            renderedPageLayer
                .applyPageReadingFilter(viewModel.pageReadingFilter)

            searchMatchesLayer(pageSize: pageSize)

            textSelectionLayer(pageSize: pageSize)

            formsLayer(pageSize: pageSize)

            editTextLayer(pageSize: pageSize)

            securityLayer(pageSize: pageSize)

            highlightLayer(pageSize: pageSize)

            commentPlacementLayer(pageSize: pageSize)

            stampPlacementLayer(pageSize: pageSize)

            overlaysLayer(pageSize: pageSize)

            penDrawingLayer(pageSize: pageSize)

            drawingCrossControlsLayer(pageSize: pageSize)

            MeasureCanvasOverlayView(pageIndex: pageIndex, pageSize: pageSize, viewModel: viewModel)
        }
        .frame(width: displayWidth, height: displayHeight)
        .background(
            GeometryReader { geo in
                Color.clear
                    .onChange(of: geo.frame(in: .named("CanvasViewportSpace")).midY) { _, _ in
                        guard viewModel.currentPageIndex != pageIndex else { return }
                        let frame = geo.frame(in: .named("CanvasViewportSpace"))
                        let center = viewportHeight / 2.0
                        if frame.minY <= center && frame.maxY >= center {
                            viewModel.pageDidScrollIntoView(index: pageIndex)
                        }
                    }
            }
        )
        .overlay(
            RoundedRectangle(cornerRadius: 3)
                .stroke(
                    (pageIndex == viewModel.currentPageIndex || viewModel.selectedPageIndices.contains(pageIndex))
                    ? Color.accentColor
                    : Color.gray.opacity(0.25),
                    lineWidth: (pageIndex == viewModel.currentPageIndex || viewModel.selectedPageIndices.contains(pageIndex)) ? 3 : 1
                )
        )
        .overlay(alignment: .topTrailing) {
            if pageIndex == viewModel.currentPageIndex || viewModel.selectedPageIndices.contains(pageIndex) {
                HStack(spacing: 4) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 10, weight: .bold))
                    if let customLbl = viewModel.customPageLabels[pageIndex] {
                        Text("\(customLbl) • Page \(pageIndex + 1)")
                            .font(.system(size: 10, weight: .bold))
                    } else {
                        Text("Page \(pageIndex + 1)")
                            .font(.system(size: 10, weight: .bold))
                    }
                }
                .foregroundColor(.white)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.accentColor)
                .cornerRadius(4)
                .shadow(color: Color.black.opacity(0.15), radius: 2, y: 1)
                .padding(8)
            }
        }
        .onDrop(of: [.fileURL, .image], isTargeted: nil) { providers, location in
            for provider in providers {
                provider.loadDataRepresentation(forTypeIdentifier: UTType.image.identifier) { data, _ in
                    if let d = data, let img = NSImage(data: d) {
                        DispatchQueue.main.async {
                            let scale = viewModel.zoomScale
                            let pdfX = min(pageSize.width - 50, max(50, location.x / scale))
                            let pdfY = min(pageSize.height - 50, max(50, pageSize.height - (location.y / scale)))
                            viewModel.addImage(image: img, pageIndex: pageIndex, at: CGPoint(x: pdfX, y: pdfY))
                        }
                    }
                }
                provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                    var targetUrl: URL? = nil
                    if let url = item as? URL {
                        targetUrl = url
                    } else if let data = item as? Data, let url = URL(dataRepresentation: data, relativeTo: nil) {
                        targetUrl = url
                    }

                    if let url = targetUrl {
                        if url.pathExtension.lowercased() == "pdf" {
                            DispatchQueue.main.async {
                                NotificationCenter.default.post(name: NSNotification.Name("OpenDocumentInNewTab"), object: url)
                            }
                            return
                        }
                        if ["png", "jpg", "jpeg", "tiff"].contains(url.pathExtension.lowercased()),
                           let img = NSImage(contentsOf: url) {
                            DispatchQueue.main.async {
                                let scale = viewModel.zoomScale
                                let pdfX = min(pageSize.width - 50, max(50, location.x / scale))
                                let pdfY = min(pageSize.height - 50, max(50, pageSize.height - (location.y / scale)))
                                viewModel.addImage(image: img, pageIndex: pageIndex, at: CGPoint(x: pdfX, y: pdfY))
                            }
                        }
                    }
                }
            }
            return true
        }
        .onTapGesture {
            viewModel.selectedPageIndices = [pageIndex]
            if viewModel.currentPageIndex != pageIndex {
                viewModel.jumpToPage(index: pageIndex)
            } else if viewModel.selectedBlockId != nil {
                viewModel.clearSelection()
            }
        }
    }

    @ViewBuilder
    private var renderedPageLayer: some View {
        if let image = viewModel.renderedPages[pageIndex] {
            Image(nsImage: image)
                .resizable()
                .interpolation(.high)
                .aspectRatio(contentMode: .fit)
        } else {
            VStack(spacing: 8) {
                ProgressView()
                    .scaleEffect(0.8)
                Text("Page \(pageIndex + 1)")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.secondary)
            }
            .onAppear {
                viewModel.requestPageRender(index: pageIndex)
            }
        }
    }

    @ViewBuilder
    private func searchMatchesLayer(pageSize: CGSize) -> some View {
        if let matches = viewModel.searchMatches[pageIndex], !matches.isEmpty {
            ForEach(0..<matches.count, id: \.self) { idx in
                let rect = matches[idx]
                let scale = viewModel.zoomScale
                let vx = rect.origin.x * scale
                let vy = (pageSize.height - (rect.origin.y + rect.size.height)) * scale
                let vw = rect.size.width * scale
                let vh = rect.size.height * scale
                let isActive: Bool = {
                    guard viewModel.activeSearchMatchIndex < viewModel.allSearchMatches.count else { return false }
                    let activeMatch = viewModel.allSearchMatches[viewModel.activeSearchMatchIndex]
                    return activeMatch.pageIndex == pageIndex && activeMatch.rect == rect
                }()

                SearchMatchHighlightView(
                    isActive: isActive,
                    width: vw,
                    height: vh,
                    posX: vx + (vw / 2.0),
                    posY: vy + (vh / 2.0)
                )
            }
        }
    }

    @ViewBuilder
    private func textSelectionLayer(pageSize: CGSize) -> some View {
        if viewModel.activeCanvasTool == .pointer &&
           (viewModel.currentMode == .view || viewModel.currentMode == .annotate) &&
           !viewModel.isPenDrawingActive &&
           !viewModel.isHighlightModeActive &&
           (pageIndex == viewModel.currentPageIndex || viewModel.isContinuousMultiPage) {
            PdfTextSelectionOverlayView(
                pageSize: pageSize,
                scale: viewModel.zoomScale,
                pageIndex: pageIndex,
                viewModel: viewModel
            )
        }
    }

    @ViewBuilder
    private func formsLayer(pageSize: CGSize) -> some View {
        if viewModel.currentMode == .forms {
            ForEach(viewModel.formFields.filter { $0.pageIndex == pageIndex }) { field in
                FormFieldCanvasItemView(
                    field: field,
                    pageSize: pageSize,
                    scale: viewModel.zoomScale,
                    viewModel: viewModel
                )
            }
        }
    }

    @ViewBuilder
    private func editTextLayer(pageSize: CGSize) -> some View {
        if viewModel.currentMode == .editText && pageIndex == viewModel.currentPageIndex {
            ForEach(viewModel.textBlocks.filter { viewModel.selectedBlockId == $0.id || !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) { block in
                TextBlockOverlayView(
                    block: block,
                    pageSize: pageSize,
                    scale: viewModel.zoomScale,
                    isSelected: viewModel.selectedBlockId == block.id,
                    onSelect: {
                        viewModel.selectTextBlock(id: block.id)
                    },
                    viewModel: viewModel,
                    onCommit: {
                        viewModel.commitCurrentTextBlockEdit()
                    },
                    onCancel: {
                        viewModel.clearSelection()
                    }
                )
            }
        }
    }

    @ViewBuilder
    private func securityLayer(pageSize: CGSize) -> some View {
        if viewModel.currentMode == .security && pageIndex == viewModel.currentPageIndex {
            SecurityRedactionCanvasView(
                pageSize: pageSize,
                scale: viewModel.zoomScale,
                pageIndex: pageIndex,
                viewModel: viewModel
            )
        }
    }

    @ViewBuilder
    private func highlightLayer(pageSize: CGSize) -> some View {
        if (viewModel.isHighlightModeActive || viewModel.activeCanvasTool == .highlighter) && (pageIndex == viewModel.currentPageIndex || viewModel.isContinuousMultiPage) {
            HighlightCanvasOverlayView(
                pageSize: pageSize,
                scale: viewModel.zoomScale,
                pageIndex: pageIndex,
                viewModel: viewModel
            )
        }
    }

    @ViewBuilder
    private func commentPlacementLayer(pageSize: CGSize) -> some View {
        if (viewModel.activeCanvasTool == .comment || viewModel.activeCanvasTool == .pin || viewModel.activeCanvasTool == .textBox) && (pageIndex == viewModel.currentPageIndex || viewModel.isContinuousMultiPage) {
            CommentCanvasPlacementOverlayView(
                pageSize: pageSize,
                scale: viewModel.zoomScale,
                pageIndex: pageIndex,
                viewModel: viewModel
            )
        }
    }

    @ViewBuilder
    private func stampPlacementLayer(pageSize: CGSize) -> some View {
        if viewModel.activeCanvasTool == .stamp,
           let stampType = viewModel.pendingStampType,
           (pageIndex == viewModel.currentPageIndex || viewModel.isContinuousMultiPage) {
            StampPlacementOverlayView(
                stampType: stampType,
                pageSize: pageSize,
                scale: viewModel.zoomScale,
                pageIndex: pageIndex,
                viewModel: viewModel
            )
        }
    }

    @ViewBuilder
    private func penDrawingLayer(pageSize: CGSize) -> some View {
        if (viewModel.activeCanvasTool == .pen || viewModel.activeCanvasTool == .draw || viewModel.isPenDrawingActive) && (pageIndex == viewModel.currentPageIndex || viewModel.isContinuousMultiPage) {
            PenVectorDrawingOverlayView(
                pageSize: pageSize,
                scale: viewModel.zoomScale,
                pageIndex: pageIndex,
                viewModel: viewModel
            )
        }
    }

    @ViewBuilder
    private func overlaysLayer(pageSize: CGSize) -> some View {
        Group {
            if !viewModel.activeWatermarks.isEmpty {
                ForEach($viewModel.activeWatermarks) { $wm in
                    if wm.pageIndex == pageIndex {
                        DraggableWatermarkOverlayView(
                            item: $wm,
                            pageSize: pageSize,
                            scale: viewModel.zoomScale,
                            onBake: { viewModel.bakeWatermark(item: wm) },
                            onRemove: { viewModel.removeWatermark(id: wm.id) }
                        )
                    }
                }
            }

            if !viewModel.activeSignatures.isEmpty {
                ForEach($viewModel.activeSignatures) { $sig in
                    if sig.pageIndex == pageIndex {
                        DraggableSignatureOverlayView(
                            item: $sig,
                            pageSize: pageSize,
                            scale: viewModel.zoomScale,
                            onBake: { viewModel.bakeSignature(item: sig) },
                            onRemove: { viewModel.removeSignature(id: sig.id) }
                        )
                    }
                }
            }

            if !viewModel.activeComments.isEmpty {
                ForEach($viewModel.activeComments) { $comment in
                    if comment.pageIndex == pageIndex {
                        DraggableCommentOverlayView(
                            item: $comment,
                            pageSize: pageSize,
                            scale: viewModel.zoomScale,
                            viewModel: viewModel,
                            onBake: { viewModel.bakeComment(item: comment) },
                            onRemove: { viewModel.removeComment(id: comment.id) }
                        )
                    }
                }
            }

            if !viewModel.activeTextBoxes.isEmpty {
                ForEach($viewModel.activeTextBoxes) { $box in
                    if box.pageIndex == pageIndex {
                        DraggableTextBoxOverlayView(
                            item: $box,
                            pageSize: pageSize,
                            scale: viewModel.zoomScale,
                            onBake: { viewModel.bakeTextBox(item: box) },
                            onRemove: { viewModel.removeTextBox(id: box.id) }
                        )
                    }
                }
            }

            if !viewModel.activeSignMarks.isEmpty {
                ForEach($viewModel.activeSignMarks) { $mark in
                    if mark.pageIndex == pageIndex {
                        DraggableSignMarkOverlayView(
                            item: $mark,
                            pageSize: pageSize,
                            scale: viewModel.zoomScale,
                            onBake: { viewModel.bakeSignMark(item: mark) },
                            onRemove: { viewModel.removeSignMark(id: mark.id) }
                        )
                    }
                }
            }

            if !viewModel.activeImages.isEmpty {
                ForEach($viewModel.activeImages) { $img in
                    if img.pageIndex == pageIndex {
                        DraggableImageOverlayView(
                            item: $img,
                            pageSize: pageSize,
                            scale: viewModel.zoomScale,
                            onBake: { viewModel.bakeImage(item: img) },
                            onRemove: { viewModel.removeImage(id: img.id) }
                        )
                    }
                }
            }

            if !viewModel.activeStamps.isEmpty {
                ForEach($viewModel.activeStamps) { $stamp in
                    if stamp.pageIndex == pageIndex {
                        DraggableStampOverlayView(
                            item: $stamp,
                            pageSize: pageSize,
                            scale: viewModel.zoomScale,
                            onBake: { viewModel.bakeStamp(item: stamp) },
                            onRemove: { viewModel.removeStamp(id: stamp.id) }
                        )
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func drawingCrossControlsLayer(pageSize: CGSize) -> some View {
        let isDrawingActive = (viewModel.isPenDrawingActive || viewModel.activeCanvasTool == .pen || viewModel.activeCanvasTool == .draw)
        if isDrawingActive && viewModel.drawingFeatureMode != .select {
            let drawingsOnPage = viewModel.activeComments.filter { item in
                item.pageIndex == pageIndex &&
                (item.shape == .polygonPath || item.shape == .line || item.shape == .arrow || item.shape == .rectangle || item.shape == .circle || item.shape == .roundedRectangle || item.shape == .cloud)
            }
            ForEach(drawingsOnPage) { drawing in
                let scale = viewModel.zoomScale
                let vx = drawing.position.x * scale
                let vy = (pageSize.height - drawing.position.y) * scale
                let halfW = max(16.0, (drawing.size.width * scale) / 2.0)
                let halfH = max(16.0, (drawing.size.height * scale) / 2.0)
                let crossX = min(pageSize.width * scale - 12.0, max(12.0, vx + halfW + 4.0))
                let crossY = max(12.0, min(pageSize.height * scale - 12.0, vy - halfH - 4.0))

                Button(action: {
                    viewModel.deleteCommentOrDrawing(id: drawing.id)
                }) {
                    Image(systemName: "xmark")
                        .font(.system(size: 8, weight: .heavy))
                        .foregroundColor(.white)
                        .frame(width: 18, height: 18)
                        .background(Color.red)
                        .clipShape(Circle())
                        .shadow(color: Color.black.opacity(0.35), radius: 3, x: 0, y: 1)
                }
                .buttonStyle(.plain)
                .help("Delete drawing (Cross)")
                .position(x: crossX, y: crossY)
            }
        }
    }
}

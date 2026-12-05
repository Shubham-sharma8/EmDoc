import SwiftUI
import AppKit

// MARK: - 4b. Draggable & Resizable Image Overlay with Interactive Crop
public struct DraggableImageOverlayView: View {
    @Binding var item: CanvasImageItem
    let pageSize: CGSize
    let scale: CGFloat
    let onBake: () -> Void
    let onRemove: () -> Void

    @State private var dragOffset: CGSize = .zero
    @State private var isHovered: Bool = false
    @State private var showCropPopover: Bool = false
    @State private var isResizing: Bool = false
    @State private var resizeStartSize: CGSize = .zero
    @State private var resizeStartPosition: CGPoint = .zero

    @State private var initialCropTop: CGFloat? = nil
    @State private var initialCropBottom: CGFloat? = nil
    @State private var initialCropLeft: CGFloat? = nil
    @State private var initialCropRight: CGFloat? = nil

    public var body: some View {
        let vw = max(60.0, item.size.width * scale)
        let vh = max(40.0, item.size.height * scale)
        let halfW = vw / 2.0
        let halfH = vh / 2.0

        let rawVx = (item.position.x * scale) + dragOffset.width
        let rawVy = ((pageSize.height - item.position.y) * scale) + dragOffset.height
        let minX = halfW
        let maxX = max(halfW, (pageSize.width * scale) - halfW)
        let minY = halfH
        let maxY = max(halfH, (pageSize.height * scale) - halfH)
        let vx = min(maxX, max(minX, rawVx))
        let vy = min(maxY, max(minY, rawVy))

        let cropW = max(1.0, vw * (1.0 - item.cropLeft - item.cropRight))
        let cropH = max(1.0, vh * (1.0 - item.cropTop - item.cropBottom))
        let cropMidX = vw * item.cropLeft + cropW / 2.0
        let cropMidY = vh * item.cropTop + cropH / 2.0

        ZStack {
            if let nsImage = NSImage(data: item.imageData) {
                // Dimmed background reference image when actively cropping
                if item.isCropping {
                    Image(nsImage: nsImage)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: vw, height: vh)
                        .opacity(0.3)
                }

                // Sharp cropped image content
                Image(nsImage: nsImage)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: vw, height: vh)
                    .mask(
                        Rectangle()
                            .frame(width: cropW, height: cropH)
                            .position(x: cropMidX, y: cropMidY)
                    )
            } else {
                Rectangle()
                    .fill(Color.gray.opacity(0.2))
                    .overlay(Image(systemName: "photo").foregroundColor(.secondary))
            }

            // Interactive Crop border guides & handles when cropping is enabled
            if item.isCropping {
                ZStack {
                    // Crop Boundary Box
                    Rectangle()
                        .strokeBorder(Color.orange, style: StrokeStyle(lineWidth: 2, dash: [4, 2]))
                        .frame(width: cropW, height: cropH)
                        .position(x: cropMidX, y: cropMidY)

                    // Top crop handle
                    Capsule()
                        .fill(Color.orange)
                        .frame(width: 28, height: 7)
                        .position(x: cropMidX, y: vh * item.cropTop + 3.5)
                        .gesture(
                            DragGesture()
                                .onChanged { val in
                                    if initialCropTop == nil { initialCropTop = item.cropTop }
                                    let delta = val.translation.height / max(1.0, vh)
                                    item.cropTop = min(0.45, max(0.0, (initialCropTop ?? 0.0) + delta))
                                }
                                .onEnded { _ in initialCropTop = nil }
                        )

                    // Bottom crop handle
                    Capsule()
                        .fill(Color.orange)
                        .frame(width: 28, height: 7)
                        .position(x: cropMidX, y: vh - (vh * item.cropBottom) - 3.5)
                        .gesture(
                            DragGesture()
                                .onChanged { val in
                                    if initialCropBottom == nil { initialCropBottom = item.cropBottom }
                                    let delta = -val.translation.height / max(1.0, vh)
                                    item.cropBottom = min(0.45, max(0.0, (initialCropBottom ?? 0.0) + delta))
                                }
                                .onEnded { _ in initialCropBottom = nil }
                        )

                    // Left crop handle
                    Capsule()
                        .fill(Color.orange)
                        .frame(width: 7, height: 28)
                        .position(x: vw * item.cropLeft + 3.5, y: cropMidY)
                        .gesture(
                            DragGesture()
                                .onChanged { val in
                                    if initialCropLeft == nil { initialCropLeft = item.cropLeft }
                                    let delta = val.translation.width / max(1.0, vw)
                                    item.cropLeft = min(0.45, max(0.0, (initialCropLeft ?? 0.0) + delta))
                                }
                                .onEnded { _ in initialCropLeft = nil }
                        )

                    // Right crop handle
                    Capsule()
                        .fill(Color.orange)
                        .frame(width: 7, height: 28)
                        .position(x: vw - (vw * item.cropRight) - 3.5, y: cropMidY)
                        .gesture(
                            DragGesture()
                                .onChanged { val in
                                    if initialCropRight == nil { initialCropRight = item.cropRight }
                                    let delta = -val.translation.width / max(1.0, vw)
                                    item.cropRight = min(0.45, max(0.0, (initialCropRight ?? 0.0) + delta))
                                }
                                .onEnded { _ in initialCropRight = nil }
                        )
                }
            }
        }
        .frame(width: vw, height: vh)
        .border(isHovered ? Color.blue : Color.clear, width: 1.5)
        .overlay(alignment: .bottomTrailing) {
            // Corner Resize Handle (Bottom-Right) - only when not cropping
            if (isHovered || showCropPopover) && !item.isCropping {
                Circle()
                    .fill(Color.blue)
                    .frame(width: 14, height: 14)
                    .overlay(Circle().stroke(Color.white, lineWidth: 1.5))
                    .offset(x: 5, y: 5)
                    .gesture(
                        DragGesture()
                            .onChanged { val in
                                if !isResizing {
                                    isResizing = true
                                    resizeStartSize = item.size
                                    resizeStartPosition = item.position
                                }
                                let requestedW = max(50.0, resizeStartSize.width + (val.translation.width / scale))
                                let requestedH = max(40.0, resizeStartSize.height + (val.translation.height / scale))
                                let leftEdge = resizeStartPosition.x - (resizeStartSize.width / 2.0)
                                let topEdge = resizeStartPosition.y + (resizeStartSize.height / 2.0)
                                let maxAllowedW = max(50.0, pageSize.width - leftEdge)
                                let maxAllowedH = max(40.0, topEdge)
                                let newW = min(maxAllowedW, requestedW)
                                let newH = min(maxAllowedH, requestedH)
                                item.size = CGSize(width: newW, height: newH)
                                item.position.x = leftEdge + (newW / 2.0)
                                item.position.y = topEdge - (newH / 2.0)
                            }
                            .onEnded { _ in
                                isResizing = false
                            }
                    )
            }
        }
        .overlay(alignment: .top) {
            // Quick Action Bar: Crop, Fine-Tune Sliders, Bake (✓) & Delete (✕)
            if isHovered || showCropPopover || item.isCropping {
                HStack(spacing: 5) {
                    Button(action: {
                        item.isCropping.toggle()
                    }) {
                        HStack(spacing: 3) {
                            Image(systemName: item.isCropping ? "checkmark.circle.fill" : "crop")
                                .font(.system(size: 10, weight: .bold))
                            if item.isCropping {
                                Text("Done")
                                    .font(.system(size: 9, weight: .bold))
                            }
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, item.isCropping ? 6 : 4)
                        .frame(minWidth: 18, minHeight: 18)
                        .background(item.isCropping ? Color.orange : Color.blue)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .help(item.isCropping ? "Done Cropping" : "Crop Image Boundaries")

                    Button(action: { showCropPopover.toggle() }) {
                        Image(systemName: "slider.horizontal.3")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundColor(.white)
                            .frame(width: 18, height: 18)
                            .background(Color.purple)
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .help("Adjust Crop Sliders")
                    .popover(isPresented: $showCropPopover) {
                        cropControlsPopover
                    }

                    if !item.isCropping {
                        Button(action: {
                            showCropPopover = false
                            DispatchQueue.main.async {
                                onBake()
                            }
                        }) {
                            Image(systemName: "checkmark")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundColor(.white)
                                .frame(width: 18, height: 18)
                                .background(Color.green)
                                .clipShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .help("Bake image into PDF")

                        Button(action: {
                            showCropPopover = false
                            DispatchQueue.main.async {
                                withAnimation(.easeOut(duration: 0.15)) {
                                    onRemove()
                                }
                            }
                        }) {
                            Image(systemName: "xmark")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundColor(.white)
                                .frame(width: 18, height: 18)
                                .background(Color.red)
                                .clipShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .help("Delete image")
                    }
                }
                .padding(4)
                .background(Capsule().fill(Color(NSColor.windowBackgroundColor)).shadow(radius: 3))
                .offset(y: -28)
            }
        }
        .position(x: vx, y: vy)
        .onHover { h in isHovered = h }
        .gesture(
            item.isCropping ? nil :
            DragGesture()
                .onChanged { val in
                    dragOffset = val.translation
                }
                .onEnded { val in
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                        let halfPdfW = item.size.width / 2.0
                        let halfPdfH = item.size.height / 2.0
                        let targetX = min(pageSize.width - halfPdfW, max(halfPdfW, item.position.x + val.translation.width / scale))
                        let targetY = min(pageSize.height - halfPdfH, max(halfPdfH, item.position.y - val.translation.height / scale))
                        item.position = CGPoint(x: targetX, y: targetY)
                        dragOffset = .zero
                    }
                }
        )
    }

    private var cropControlsPopover: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Crop Image")
                    .font(.system(size: 12, weight: .bold))
                Spacer()
                Button("Reset") {
                    item.cropTop = 0
                    item.cropBottom = 0
                    item.cropLeft = 0
                    item.cropRight = 0
                }
                .font(.caption2)
                .buttonStyle(.bordered)
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Top:").font(.caption2).frame(width: 44, alignment: .leading)
                    Slider(value: $item.cropTop, in: 0...0.4)
                }
                HStack {
                    Text("Bottom:").font(.caption2).frame(width: 44, alignment: .leading)
                    Slider(value: $item.cropBottom, in: 0...0.4)
                }
                HStack {
                    Text("Left:").font(.caption2).frame(width: 44, alignment: .leading)
                    Slider(value: $item.cropLeft, in: 0...0.4)
                }
                HStack {
                    Text("Right:").font(.caption2).frame(width: 44, alignment: .leading)
                    Slider(value: $item.cropRight, in: 0...0.4)
                }
            }

            Divider()
            HStack {
                Spacer()
                Button(action: {
                    showCropPopover = false
                }) {
                    HStack(spacing: 4) {
                        Image(systemName: "checkmark")
                        Text("Done")
                    }
                    .font(.system(size: 11, weight: .semibold))
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
            }
        }
        .padding(12)
        .frame(width: 200)
    }
}


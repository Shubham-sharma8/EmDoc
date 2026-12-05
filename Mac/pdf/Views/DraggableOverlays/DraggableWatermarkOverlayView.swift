import SwiftUI
import AppKit

// MARK: - 1. Draggable & Resizable Watermark Overlay
public struct DraggableWatermarkOverlayView: View {
    @Binding var item: CanvasWatermarkItem
    let pageSize: CGSize
    let scale: CGFloat
    let onBake: () -> Void
    let onRemove: () -> Void

    @State private var dragOffset: CGSize = .zero
    @State private var isHovered: Bool = false
    @State private var showSettings: Bool = false
    @State private var isResizing: Bool = false
    @State private var resizeStartSize: CGSize = .zero
    @State private var resizeStartPosition: CGPoint = .zero
    public var body: some View {
        let vw = max(100.0, item.size.width * scale)
        let vh = max(36.0, item.size.height * scale)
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

        ZStack {
            // Watermark stamp body
            ZStack {
                RoundedRectangle(cornerRadius: 6)
                    .strokeBorder(item.color.opacity(item.opacity * 0.8), style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
                    .background(
                        RoundedRectangle(cornerRadius: 6)
                            .fill(item.color.opacity(0.06))
                    )

                Text(item.text)
                    .font(.system(size: max(14, vh * 0.45), weight: .bold, design: .monospaced))
                    .foregroundColor(item.color.opacity(item.opacity))
                    .rotationEffect(.degrees(item.rotationAngle))
            }
            .frame(width: vw, height: vh)

            // Hover / Selected Controls
            if isHovered || showSettings {
                VStack {
                    HStack(spacing: 6) {
                        Button(action: { showSettings.toggle() }) {
                            Image(systemName: "slider.horizontal.3")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(.white)
                                .frame(width: 20, height: 20)
                                .background(Color.blue)
                                .clipShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .popover(isPresented: $showSettings) {
                            watermarkSettingsPopover
                        }

                        Button(action: onBake) {
                            Image(systemName: "checkmark")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(.white)
                                .frame(width: 20, height: 20)
                                .background(Color.green)
                                .clipShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .help("Bake Watermark into PDF")

                        Button(action: {
                            showSettings = false
                            DispatchQueue.main.async {
                                withAnimation(.easeOut(duration: 0.15)) {
                                    onRemove()
                                }
                            }
                        }) {
                            Image(systemName: "xmark")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(.white)
                                .frame(width: 20, height: 20)
                                .background(Color.red)
                                .clipShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .help("Remove Watermark")
                    }
                    .padding(4)
                    .background(Capsule().fill(Color(NSColor.windowBackgroundColor).opacity(0.95)).shadow(radius: 4))
                    .offset(y: -(vh / 2.0 + 18))

                    Spacer()

                    // Bottom-Right Corner Resize Handle
                    HStack {
                        Spacer()
                        Circle()
                            .fill(Color.blue)
                            .frame(width: 14, height: 14)
                            .overlay(Circle().stroke(Color.white, lineWidth: 1.5))
                            .offset(x: 7, y: 7)
                            .gesture(
                                DragGesture()
                                    .onChanged { val in
                                        if !isResizing {
                                            isResizing = true
                                            resizeStartSize = item.size
                                            resizeStartPosition = item.position
                                        }
                                        let requestedW = max(100.0, resizeStartSize.width + (val.translation.width / scale))
                                        let requestedH = max(36.0, resizeStartSize.height + (val.translation.height / scale))
                                        let leftEdge = resizeStartPosition.x - (resizeStartSize.width / 2.0)
                                        let topEdge = resizeStartPosition.y + (resizeStartSize.height / 2.0)
                                        let maxAllowedW = max(100.0, pageSize.width - leftEdge)
                                        let maxAllowedH = max(36.0, topEdge)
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
                .frame(width: vw, height: vh)
            }
        }
        .position(x: vx, y: vy)
        .onHover { h in isHovered = h }
        .gesture(
            DragGesture()
                .onChanged { val in
                    dragOffset = val.translation
                }
                .onEnded { val in
                    let halfPdfW = item.size.width / 2.0
                    let halfPdfH = item.size.height / 2.0
                    let targetX = min(pageSize.width - halfPdfW, max(halfPdfW, item.position.x + val.translation.width / scale))
                    let targetY = min(pageSize.height - halfPdfH, max(halfPdfH, item.position.y - val.translation.height / scale))
                    item.position = CGPoint(x: targetX, y: targetY)
                    dragOffset = .zero
                }
        )
    }

    private var watermarkSettingsPopover: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Watermark Settings")
                .font(.headline)

            TextField("Text", text: $item.text)
                .textFieldStyle(.roundedBorder)

            HStack {
                Text("Opacity:")
                    .font(.caption)
                Slider(value: $item.opacity, in: 0.1...1.0)
            }

            HStack {
                Text("Angle:")
                    .font(.caption)
                Slider(value: $item.rotationAngle, in: -90...90)
            }

            // Directive 3: Custom color button
            HStack(spacing: 6) {
                Text("Color:").font(.caption)
                ForEach([Color.gray, .red, .blue, .green, .purple, .black], id: \.self) { c in
                    Circle()
                        .fill(c)
                        .frame(width: 16, height: 16)
                        .overlay(Circle().stroke(Color.primary, lineWidth: item.color == c ? 2 : 0))
                        .onTapGesture { item.color = c }
                }
                CustomColorWheelButton(selection: $item.color)
            }
        }
        .padding(14)
        .frame(width: 230)
    }
}


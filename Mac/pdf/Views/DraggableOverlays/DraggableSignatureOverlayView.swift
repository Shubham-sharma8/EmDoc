import SwiftUI
import AppKit

// MARK: - 2. Draggable & Resizable Cursive Signature Overlay
public struct DraggableSignatureOverlayView: View {
    @Binding var item: CanvasSignatureItem
    let pageSize: CGSize
    let scale: CGFloat
    let onBake: () -> Void
    let onRemove: () -> Void

    @State private var dragOffset: CGSize = .zero
    @State private var isHovered: Bool = false
    @State private var isResizing: Bool = false
    @State private var resizeStartSize: CGSize = .zero
    @State private var resizeStartPosition: CGPoint = .zero

    private var signatureFont: Font {
        let clean = item.fontName.trimmingCharacters(in: .whitespacesAndNewlines)
        if clean.isEmpty || clean.hasPrefix(".") || clean.hasPrefix("/") {
            return Font.system(size: item.fontSize * scale, design: .serif)
        }
        return Font.custom(clean, size: item.fontSize * scale)
    }

    public var body: some View {
        let vw = max(60.0, item.size.width * scale)
        let vh = max(24.0, item.size.height * scale)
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
            RoundedRectangle(cornerRadius: 6)
                .strokeBorder(isHovered ? Color.blue.opacity(0.6) : Color.clear, lineWidth: 1.5)
                .background(isHovered ? Color.blue.opacity(0.04) : Color.clear)

            // Cursive / Drawn / Image signature display
            if let data = item.imageData, let nsImg = NSImage(data: data) {
                Image(nsImage: nsImg)
                    .resizable()
                    .scaledToFit()
                    .padding(4)
            } else {
                Text(item.text)
                    .font(signatureFont)
                    .fontWeight(item.isBold ? .bold : .regular)
                    .italic(item.isItalic)
                    .foregroundColor(item.color)
                    .padding(4)
            }

            if isHovered {
                VStack {
                    HStack(spacing: 6) {
                        Button(action: onBake) {
                            Image(systemName: "checkmark")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(.white)
                                .frame(width: 20, height: 20)
                                .background(Color.green)
                                .clipShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .help("Bake Signature into Document")

                        Button(action: {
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
                        .help("Remove Signature")
                    }
                    .padding(3)
                    .background(Capsule().fill(Color(NSColor.windowBackgroundColor)).shadow(radius: 3))
                    .offset(y: -(vh / 2.0 + 16))

                    Spacer()

                    // Resize handle
                    HStack {
                        Spacer()
                        Circle()
                            .fill(Color.blue)
                            .frame(width: 12, height: 12)
                            .overlay(Circle().stroke(Color.white, lineWidth: 1))
                            .offset(x: 6, y: 6)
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
                                        item.fontSize = max(14, newH * 0.45)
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
        .frame(width: vw, height: vh)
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
}


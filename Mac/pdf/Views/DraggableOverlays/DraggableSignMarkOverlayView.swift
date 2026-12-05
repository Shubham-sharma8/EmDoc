import SwiftUI
import AppKit

// MARK: - 5. Draggable Sign Mark Overlay ([A], ✕, ✓, ●, □, —)
public struct DraggableSignMarkOverlayView: View {
    @Binding var item: CanvasSignMarkItem
    let pageSize: CGSize
    let scale: CGFloat
    let onBake: () -> Void
    let onRemove: () -> Void

    @State private var dragOffset: CGSize = .zero
    @State private var isHovered: Bool = false
    @State private var isResizing: Bool = false
    @State private var resizeStartSize: CGSize = .zero
    @State private var resizeStartPosition: CGPoint = .zero

    public var body: some View {
        let vw = max(24.0, item.size.width * scale)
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
            if isHovered {
                RoundedRectangle(cornerRadius: 4)
                    .stroke(Color.accentColor.opacity(0.8), style: StrokeStyle(lineWidth: 1.5, dash: [4, 2]))
                    .background(Color.accentColor.opacity(0.04))
            }

            markContent(width: vw, height: vh)
        }
        .frame(width: vw, height: vh)
        .overlay(alignment: .bottomTrailing) {
            // Resize handle on bottom-right
            if isHovered {
                Image(systemName: "arrow.down.right.circle.fill")
                    .font(.system(size: 11))
                    .foregroundColor(.accentColor)
                    .offset(x: 4, y: 4)
                    .gesture(
                        DragGesture()
                            .onChanged { val in
                                if !isResizing {
                                    isResizing = true
                                    resizeStartSize = item.size
                                    resizeStartPosition = item.position
                                }
                                let requestedW = max(24.0, resizeStartSize.width + val.translation.width / scale)
                                let requestedH = max(24.0, resizeStartSize.height + val.translation.height / scale)
                                let leftEdge = resizeStartPosition.x - (resizeStartSize.width / 2.0)
                                let topEdge = resizeStartPosition.y + (resizeStartSize.height / 2.0)
                                let maxAllowedW = max(24.0, pageSize.width - leftEdge)
                                let maxAllowedH = max(24.0, topEdge)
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
            // Quick Action Bar: Bake (✓) & Delete (✕)
            if isHovered {
                HStack(spacing: 4) {
                    Button(action: onBake) {
                        Image(systemName: "checkmark")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundColor(.white)
                            .frame(width: 16, height: 16)
                            .background(Color.green)
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .help("Burn mark into PDF")

                    Button(action: onRemove) {
                        Image(systemName: "xmark")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundColor(.white)
                            .frame(width: 16, height: 16)
                            .background(Color.red)
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .help("Delete mark")
                }
                .offset(y: -24)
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

    @ViewBuilder
    private func markContent(width: CGFloat, height: CGFloat) -> some View {
        switch item.markType {
        case .text:
            TextField("Type here...", text: $item.customText)
                .textFieldStyle(.plain)
                .font(.system(size: max(11, height * 0.45), weight: .medium))
                .foregroundColor(item.color)
                .padding(4)
                .overlay(
                    RoundedRectangle(cornerRadius: 3)
                        .strokeBorder(Color.blue.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: [3, 2]))
                )
        case .cross:
            Image(systemName: "xmark")
                .resizable()
                .scaledToFit()
                .padding(width * 0.15)
                .foregroundColor(item.color)
        case .check:
            Image(systemName: "checkmark")
                .resizable()
                .scaledToFit()
                .padding(width * 0.15)
                .foregroundColor(item.color)
        case .dot:
            Circle()
                .fill(item.color)
                .padding(width * 0.25)
        case .box:
            RoundedRectangle(cornerRadius: 3)
                .stroke(item.color, lineWidth: max(1.5, width * 0.08))
                .padding(width * 0.15)
        case .line:
            Rectangle()
                .fill(item.color)
                .frame(height: max(2, height * 0.1))
                .padding(.horizontal, width * 0.1)
        }
    }
}


import SwiftUI
import AppKit

// MARK: - 6. Draggable & Resizable Rubber Stamp Overlay (Directive 7)
public struct DraggableStampOverlayView: View {
    @Binding var item: CanvasStampItem
    let pageSize: CGSize
    let scale: CGFloat
    let onBake: () -> Void
    let onRemove: () -> Void

    @State private var dragOffset: CGSize = .zero
    @State private var isDragging: Bool = false
    @State private var isHovered: Bool = false
    @State private var isSelected: Bool = true
    @State private var showSettings: Bool = false
    @State private var isResizing: Bool = false
    @State private var resizeStartSize: CGSize = .zero
    @State private var resizeStartPosition: CGPoint = .zero

    public var body: some View {
        let vw = max(110.0, item.size.width * scale)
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

        // Stamp Visual Body with classic rubber-stamp double border & rotation
        ZStack {
            RoundedRectangle(cornerRadius: 6)
                .strokeBorder(item.color.opacity(item.opacity), lineWidth: 3)
                .background(
                    RoundedRectangle(cornerRadius: 5)
                        .strokeBorder(item.color.opacity(item.opacity * 0.45), lineWidth: 1)
                        .padding(3)
                )
                .background(
                    RoundedRectangle(cornerRadius: 6)
                        .fill(item.color.opacity(item.opacity * 0.08))
                )

            VStack(spacing: 2) {
                Text(item.text)
                    .font(.system(size: max(12, vh * 0.36), weight: .heavy, design: .monospaced))
                    .foregroundColor(item.color.opacity(item.opacity))
                    .textCase(.uppercase)
                    .tracking(1.8)
                    .lineLimit(1)
                    .minimumScaleFactor(0.4)

                if !item.subtext.isEmpty {
                    Text(item.subtext)
                        .font(.system(size: max(8, vh * 0.22), weight: .bold))
                        .foregroundColor(item.color.opacity(item.opacity * 0.85))
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
        }
        .frame(width: vw, height: vh)
        .rotationEffect(.degrees(item.rotation))
        .scaleEffect(isDragging ? 1.03 : 1.0)
        .shadow(color: isDragging ? Color.black.opacity(0.25) : (isSelected ? Color.blue.opacity(0.2) : Color.clear), radius: isDragging ? 8 : 4)
        .overlay(alignment: .topTrailing) {
            // Directive 4: Permanent Close / Dismiss Cross (✕) until saved / baked
            Button(action: {
                showSettings = false
                withAnimation(.easeOut(duration: 0.15)) {
                    onRemove()
                }
            }) {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.red)
                    .background(Circle().fill(Color.white).frame(width: 14, height: 14))
                    .shadow(color: Color.black.opacity(0.35), radius: 3, x: 0, y: 1)
            }
            .buttonStyle(.plain)
            .offset(x: 8, y: -8)
            .help(Text(verbatim: "Remove stamp (until saved)"))
        }
        .overlay(alignment: .bottomTrailing) {
            // Corner Resize Handle (Bottom-Right)
            if isHovered || isSelected || showSettings {
                Circle()
                    .fill(item.color)
                    .frame(width: 13, height: 13)
                    .overlay(Circle().stroke(Color.white, lineWidth: 2))
                    .offset(x: 6, y: 6)
                    .gesture(
                        DragGesture()
                            .onChanged { val in
                                if !isResizing {
                                    isResizing = true
                                    resizeStartSize = item.size
                                    resizeStartPosition = item.position
                                }
                                let requestedW = max(90.0, resizeStartSize.width + (val.translation.width / scale))
                                let requestedH = max(32.0, resizeStartSize.height + (val.translation.height / scale))
                                let leftEdge = resizeStartPosition.x - (resizeStartSize.width / 2.0)
                                let topEdge = resizeStartPosition.y + (resizeStartSize.height / 2.0)
                                let maxAllowedW = max(90.0, pageSize.width - leftEdge)
                                let maxAllowedH = max(32.0, topEdge)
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
            // Quick Action Bar: Settings, Bake, Delete
            if isHovered || isSelected || showSettings {
                HStack(spacing: 5) {
                    Button(action: { showSettings.toggle() }) {
                        Image(systemName: "slider.horizontal.3")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundColor(.white)
                            .frame(width: 18, height: 18)
                            .background(Color.blue)
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .help("Stamp Properties")
                    .popover(isPresented: $showSettings) {
                        stampSettingsPopover
                    }

                    Button(action: {
                        showSettings = false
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
                    .help("Bake Stamp into PDF")

                    Button(action: {
                        showSettings = false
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
                    .help("Delete Stamp")
                }
                .padding(4)
                .background(Capsule().fill(Color(NSColor.windowBackgroundColor)).shadow(radius: 3))
                .offset(y: -28)
            }
        }
        .position(x: vx, y: vy)
        .contentShape(Rectangle())
        .onTapGesture { isSelected.toggle() }
        .onHover { h in isHovered = h }
        .gesture(
            DragGesture()
                .onChanged { val in
                    isSelected = true
                    isDragging = true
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
                        isDragging = false
                    }
                }
        )
    }

    private var stampSettingsPopover: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Stamp Customization").font(.system(size: 12, weight: .bold))

            // Stamp Template Picker
            VStack(alignment: .leading, spacing: 3) {
                Text("STAMP TYPE").font(.system(size: 9, weight: .bold)).foregroundColor(.secondary)
                Picker("", selection: $item.stampType) {
                    ForEach(CustomStampType.allCases) { t in
                        Text(t.rawValue).tag(t)
                    }
                }
                .pickerStyle(.menu)
                .onChange(of: item.stampType) { _, newType in
                    item.text = newType.rawValue
                    item.color = newType.defaultColor
                }
            }

            VStack(alignment: .leading, spacing: 3) {
                Text("MAIN TEXT").font(.system(size: 9, weight: .bold)).foregroundColor(.secondary)
                TextField("Stamp Text", text: $item.text)
                    .textFieldStyle(.roundedBorder)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text("SUBTEXT (DATE/NAME)").font(.system(size: 9, weight: .bold)).foregroundColor(.secondary)
                TextField("Date, signer name, etc.", text: $item.subtext)
                    .textFieldStyle(.roundedBorder)
            }

            HStack {
                Text("Opacity:").font(.caption)
                Slider(value: $item.opacity, in: 0.2...1.0)
                Text("\(Int(item.opacity * 100))%").font(.caption.monospaced())
            }

            HStack {
                Text("Angle:").font(.caption)
                Slider(value: $item.rotation, in: -45...45)
                Text("\(Int(item.rotation))°").font(.caption.monospaced())
            }

            // Stamp Color & Directive 3: Custom Color Wheel Button
            VStack(alignment: .leading, spacing: 3) {
                Text("COLOR").font(.system(size: 9, weight: .bold)).foregroundColor(.secondary)
                HStack(spacing: 6) {
                    ForEach([Color.green, .red, .blue, .purple, .orange, .black], id: \.self) { c in
                        Circle()
                            .fill(c)
                            .frame(width: 16, height: 16)
                            .overlay(Circle().stroke(Color.primary, lineWidth: item.color == c ? 2 : 0))
                            .onTapGesture { item.color = c }
                    }
                    CustomColorWheelButton(selection: $item.color, size: 16)
                }
            }

            Divider()
            HStack {
                Spacer()
                Button(action: {
                    showSettings = false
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
        .padding(14)
        .frame(width: 250)
    }
}

import SwiftUI
import AppKit

// MARK: - 4. Draggable Text Box Overlay (Font, Size, Bold/Italic, Color, Resize)
public struct DraggableTextBoxOverlayView: View {
    @Binding var item: CanvasTextBoxItem
    let pageSize: CGSize
    let scale: CGFloat
    let onBake: () -> Void
    let onRemove: () -> Void

    @State private var dragOffset: CGSize = .zero
    @State private var isDragging: Bool = false
    @State private var isHovered: Bool = false
    @State private var showFormatting: Bool = true // Directive 10: Open formatting dialogue box by default
    @State private var resizeStartSize: CGSize = .zero
    @State private var resizeStartPosition: CGPoint = .zero
    @State private var isResizing: Bool = false

    private let availableFonts = ["Helvetica", "Arial", "Times New Roman", "Courier", "Georgia", "Menlo", "SF Pro", "Palatino", "Verdana", "Trebuchet MS", "Futura"]
    private let textColors: [Color] = [.black, .red, .blue, .green, .purple, .white]

    private var displayFont: Font {
        let clean = item.fontName.trimmingCharacters(in: .whitespacesAndNewlines)
        if clean.isEmpty || clean.hasPrefix(".") || clean.hasPrefix("/") {
            return .system(size: item.fontSize * scale, weight: item.isBold ? .bold : .regular)
        }
        return .custom(clean, size: item.fontSize * scale)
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
            RoundedRectangle(cornerRadius: 4)
                .strokeBorder(isHovered ? Color.blue : Color.gray.opacity(0.4), style: StrokeStyle(lineWidth: 1.5, dash: [4, 2]))
                .background(item.backgroundColor)

            TextField("Type text here...", text: $item.text)
                .textFieldStyle(.plain)
                .font(displayFont)
                .bold(item.isBold)
                .italic(item.isItalic)
                .foregroundColor(item.color)
                .padding(.horizontal, 4)
                .padding(.vertical, 2)
                .onSubmit {
                    showFormatting = false
                }
        }
        .frame(width: vw, height: vh)
        .overlay(alignment: .bottomTrailing) {
            // Corner Resize Handle (Bottom-Right)
            if isHovered || showFormatting {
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
                                let requestedW = max(60.0, resizeStartSize.width + (val.translation.width / scale))
                                let requestedH = max(24.0, resizeStartSize.height + (val.translation.height / scale))
                                let leftEdge = resizeStartPosition.x - (resizeStartSize.width / 2.0)
                                let topEdge = resizeStartPosition.y + (resizeStartSize.height / 2.0)
                                let maxAllowedW = max(60.0, pageSize.width - leftEdge)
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
            // Quick Format Toolbar
            if isHovered || showFormatting {
                HStack(spacing: 5) {
                    // Move indicator
                    Image(systemName: "arrow.up.and.down.and.arrow.left.and.right")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(.white)
                        .frame(width: 18, height: 18)
                        .background(Color.blue)
                        .clipShape(Circle())
                        .help("Click and drag text box to move")

                    Button(action: { showFormatting.toggle() }) {
                        Image(systemName: "textformat")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundColor(.white)
                            .frame(width: 18, height: 18)
                            .background(Color.blue)
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .help("Font & Style Dialogue")
                    .popover(isPresented: $showFormatting) {
                        textFormattingPopover
                    }

                    Button(action: {
                        showFormatting = false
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
                    .help("Apply text box to PDF")

                    Button(action: {
                        showFormatting = false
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
                    .help("Delete text box")
                }
                .padding(4)
                .background(Capsule().fill(Color(NSColor.windowBackgroundColor)).shadow(radius: 3))
                .offset(y: -28)
            }
        }
        .position(x: vx, y: vy)
        .scaleEffect(isDragging ? 1.02 : 1.0)
        .shadow(color: Color.black.opacity(isDragging ? 0.25 : 0.05), radius: isDragging ? 8 : 2, x: 0, y: isDragging ? 4 : 1)
        .onHover { h in isHovered = h }
        .gesture(
            DragGesture()
                .onChanged { val in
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

    private var textFormattingPopover: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Text & Font Properties").font(.system(size: 12, weight: .bold))

            // Font Family
            VStack(alignment: .leading, spacing: 3) {
                Text("FONT FAMILY").font(.system(size: 9, weight: .bold)).foregroundColor(.secondary)
                Picker("", selection: $item.fontName) {
                    ForEach(availableFonts, id: \.self) { f in
                        Text(f).tag(f)
                    }
                }
                .pickerStyle(.menu)
            }

            // Font Size
            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text("FONT SIZE").font(.system(size: 9, weight: .bold)).foregroundColor(.secondary)
                    Spacer()
                    Text("\(Int(item.fontSize))pt").font(.caption.monospaced())
                }
                HStack(spacing: 8) {
                    Slider(value: $item.fontSize, in: 8...96, step: 1)
                    Stepper("", value: $item.fontSize, in: 8...120, step: 1)
                        .labelsHidden()
                }
            }

            // Bold & Italic & Background
            HStack(spacing: 8) {
                Toggle(isOn: $item.isBold) {
                    Image(systemName: "bold")
                }
                .toggleStyle(.button)
                .help("Bold")

                Toggle(isOn: $item.isItalic) {
                    Image(systemName: "italic")
                }
                .toggleStyle(.button)
                .help("Italic")

                Spacer()

                // Background fill toggle
                Button(action: {
                    item.backgroundColor = item.backgroundColor == .clear ? .white : .clear
                }) {
                    Text(item.backgroundColor == .clear ? "Fill BG" : "Clear BG")
                        .font(.caption2)
                }
                .buttonStyle(.bordered)

                if item.backgroundColor != .clear {
                    CustomColorWheelButton(selection: $item.backgroundColor, size: 16)
                }
            }

            // Text Color Palette + Directive 3: Custom Color Wheel Button
            VStack(alignment: .leading, spacing: 3) {
                Text("TEXT COLOR").font(.system(size: 9, weight: .bold)).foregroundColor(.secondary)
                HStack(spacing: 6) {
                    ForEach(0..<textColors.count, id: \.self) { idx in
                        let c = textColors[idx]
                        Circle()
                            .fill(c)
                            .frame(width: 16, height: 16)
                            .overlay(Circle().stroke(Color.gray, lineWidth: item.color == c ? 2 : 0.5))
                            .onTapGesture { item.color = c }
                    }
                    CustomColorWheelButton(selection: $item.color)
                }
            }

            Divider()
            HStack {
                Spacer()
                Button(action: {
                    showFormatting = false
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


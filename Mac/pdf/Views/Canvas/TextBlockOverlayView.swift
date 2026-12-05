import SwiftUI
import AppKit

struct TextBlockOverlayView: View {
    let block: PDFTextBlock
    let pageSize: CGSize
    let scale: CGFloat
    let isSelected: Bool
    let onSelect: () -> Void
    @ObservedObject var viewModel: DocumentViewModel
    let onCommit: () -> Void
    let onCancel: () -> Void

    // Hover & Drag State
    @State private var isHovered: Bool = false
    @State private var dragOffset: CGSize = .zero
    @State private var isRepositioning: Bool = false

    // Interactive Resize State
    @State private var resizeDeltaW: CGFloat = 0
    @State private var resizeDeltaH: CGFloat = 0
    @State private var resizeDeltaX: CGFloat = 0
    @State private var resizeDeltaY: CGFloat = 0
    @State private var isResizing: Bool = false
    @State private var activeHandleName: String = ""

    private func getEditorFont(family: String, size: CGFloat, isBold: Bool, isItalic: Bool) -> Font {
        let cleanFamily = family.trimmingCharacters(in: .whitespacesAndNewlines)
        var f: Font
        if cleanFamily.isEmpty || cleanFamily.hasPrefix(".") || cleanFamily.hasPrefix("/") {
            f = Font.system(size: size, weight: isBold ? .bold : .regular)
        } else {
            f = Font.custom(cleanFamily, size: size).weight(isBold ? .bold : .regular)
        }
        if isItalic {
            f = f.italic()
        }
        return f
    }

    var body: some View {
        let baseVw = max(20.0, block.bounds.size.width * scale)
        let baseVh = max(14.0, block.bounds.size.height * scale)

        let baseVx = (block.bounds.origin.x * scale) + dragOffset.width
        let baseVy = ((pageSize.height - (block.bounds.origin.y + block.bounds.size.height)) * scale) + dragOffset.height

        let minX: CGFloat = 0.0
        let maxX = max(0.0, (pageSize.width * scale) - baseVw)
        let minY: CGFloat = 0.0
        let maxY = max(0.0, (pageSize.height * scale) - baseVh)
        let effectiveVx = isRepositioning ? min(maxX, max(minX, baseVx)) : baseVx
        let effectiveVy = isRepositioning ? min(maxY, max(minY, baseVy)) : baseVy

        if isSelected {
            // Live resized dimensions
            let currentW = max(24.0, baseVw + resizeDeltaW)
            let currentH = max(14.0, baseVh + resizeDeltaH)
            let currentVx = effectiveVx + resizeDeltaX
            let currentVy = effectiveVy + resizeDeltaY

            let paperColor: Color = {
                if let hex = Color(hex: block.backgroundColorHex) {
                    return hex
                }
                return Color.white
            }()

            ZStack {
                // 1. IN-PLACE TEXT EDITOR CONTAINER WITH INTERACTIVE RESIZE HANDLES
                // Anchored EXACTLY over the original text bounding box
                ZStack(alignment: .topLeading) {
                    // Solid paper-tint masking layer: occludes underlying vector text completely!
                    RoundedRectangle(cornerRadius: 3)
                        .fill(paperColor)

                    // TextEditor with matched typography
                    TextEditor(text: $viewModel.editingText)
                        .font(getEditorFont(
                            family: viewModel.selectedFontFamily,
                            size: max(9.0, CGFloat(viewModel.selectedFontSize) * scale),
                            isBold: viewModel.selectedIsBold,
                            isItalic: viewModel.selectedIsItalic
                        ))
                        .foregroundColor(viewModel.selectedTextColor)
                        .padding(1)
                        .scrollContentBackground(.hidden)
                        .background(paperColor)
                        .cornerRadius(3)
                        .onExitCommand {
                            onCancel()
                        }

                    // Active Editor Border
                    RoundedRectangle(cornerRadius: 3)
                        .strokeBorder(
                            block.isOcrDetected ? Color.purple : Color.accentColor,
                            lineWidth: 1.5
                        )

                    // Interactive 8-Point Resize Handles
                    resizeHandlesOverlay(width: currentW, height: currentH)

                    // Live dimension tooltip badge during resize
                    if isResizing {
                        VStack {
                            Spacer()
                            HStack {
                                Spacer()
                                Text("\(Int(round(currentW / scale))) × \(Int(round(currentH / scale))) pt")
                                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 2)
                                    .background(Color.black.opacity(0.85))
                                    .cornerRadius(3)
                                    .offset(x: 4, y: 18)
                            }
                        }
                    }
                }
                .frame(width: currentW, height: currentH)
                .shadow(color: Color.black.opacity(0.18), radius: 6, x: 0, y: 2)
                .position(x: currentVx + currentW / 2.0, y: currentVy + currentH / 2.0)

                // 2. DECOUPLED FLOATING HUD MINI-TOOLBAR
                // Positioned outside the text box with solid opaque card styling (zero ghost text!)
                let hudWidth: CGFloat = 630.0
                let hudHeight: CGFloat = 34.0
                let minHudX = hudWidth / 2.0 + 8.0
                let maxHudX = max(minHudX, (pageSize.width * scale) - hudWidth / 2.0 - 8.0)
                let clampedHudX = min(maxHudX, max(minHudX, currentVx + currentW / 2.0))

                // Dock cleanly above text box if space permits; otherwise dock below
                let clampedHudY: CGFloat = (currentVy >= 44.0)
                    ? (currentVy - hudHeight / 2.0 - 8.0)
                    : (currentVy + currentH + hudHeight / 2.0 + 8.0)

                floatingToolbarHUD
                    .position(x: clampedHudX, y: clampedHudY)
            }
        } else {
            // UNSELECTED STATE: Zero clutter!
            // Pristine document appearance. Subtle translucent highlight on hover!
            let boxColor = block.isOcrDetected ? Color.purple : Color.accentColor
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(isRepositioning ? boxColor.opacity(0.22) : (isHovered ? boxColor.opacity(0.10) : Color.clear))
                    .overlay(
                        RoundedRectangle(cornerRadius: 2)
                            .strokeBorder(
                                isRepositioning ? boxColor.opacity(0.85) : (isHovered ? boxColor.opacity(0.45) : Color.clear),
                                style: StrokeStyle(lineWidth: 1.0, dash: isHovered ? [4, 2] : [])
                            )
                    )

                if isHovered && !isRepositioning {
                    HStack(spacing: 3) {
                        Image(systemName: block.isOcrDetected ? (block.isHandwritten ? "pencil.and.scribble" : "text.viewfinder") : "character.cursor.ibeam")
                            .font(.system(size: 7, weight: .bold))
                        Text("\(block.fontFamily) \(Int(block.fontSize))pt")
                            .font(.system(size: 7.5, weight: .semibold))
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 4)
                    .padding(.vertical, 1.5)
                    .background(boxColor.opacity(0.85))
                    .cornerRadius(2)
                    .offset(x: 2, y: -14)
                }
            }
            .contentShape(Rectangle())
            .frame(width: baseVw, height: baseVh)
            .onHover { h in
                isHovered = h
                if h {
                    NSCursor.iBeam.push()
                } else {
                    NSCursor.pop()
                }
            }
            .gesture(
                DragGesture(minimumDistance: 3)
                    .onChanged { val in
                        isRepositioning = true
                        dragOffset = val.translation
                    }
                    .onEnded { val in
                        isRepositioning = false
                        let dx = val.translation.width / scale
                        let dy = -val.translation.height / scale
                        let targetX = min(pageSize.width - block.bounds.width, max(0.0, block.bounds.origin.x + dx))
                        let targetY = min(pageSize.height - block.bounds.height, max(0.0, block.bounds.origin.y + dy))
                        let newBounds = CGRect(origin: CGPoint(x: targetX, y: targetY), size: block.bounds.size)
                        dragOffset = .zero
                        viewModel.updateTextBlockBounds(id: block.id, newBounds: newBounds)
                    }
            )
            .simultaneousGesture(
                TapGesture()
                    .onEnded {
                        if !isRepositioning {
                            onSelect()
                        }
                    }
            )
            .position(x: effectiveVx + baseVw / 2.0, y: effectiveVy + baseVh / 2.0)
            .help("Click to edit text (\(block.fontFamily), \(Int(block.fontSize))pt)")
        }
    }

    // MARK: - Interactive 8-Point Resize Handles Overlay
    @ViewBuilder
    private func resizeHandlesOverlay(width: CGFloat, height: CGFloat) -> some View {
        let handleColor = block.isOcrDetected ? Color.purple : Color.accentColor

        // 4 Corners: NW, NE, SW, SE
        resizeHandle(cursor: .crosshair, name: "NW", x: 0, y: 0, color: handleColor, w: width, h: height)
        resizeHandle(cursor: .crosshair, name: "NE", x: width, y: 0, color: handleColor, w: width, h: height)
        resizeHandle(cursor: .crosshair, name: "SW", x: 0, y: height, color: handleColor, w: width, h: height)
        resizeHandle(cursor: .crosshair, name: "SE", x: width, y: height, color: handleColor, w: width, h: height)

        // 4 Edge Midpoints: N, S, W, E
        resizeHandle(cursor: .resizeUpDown, name: "N", x: width / 2.0, y: 0, color: handleColor, w: width, h: height)
        resizeHandle(cursor: .resizeUpDown, name: "S", x: width / 2.0, y: height, color: handleColor, w: width, h: height)
        resizeHandle(cursor: .resizeLeftRight, name: "W", x: 0, y: height / 2.0, color: handleColor, w: width, h: height)
        resizeHandle(cursor: .resizeLeftRight, name: "E", x: width, y: height / 2.0, color: handleColor, w: width, h: height)
    }

    @ViewBuilder
    private func resizeHandle(cursor: NSCursor, name: String, x: CGFloat, y: CGFloat, color: Color, w: CGFloat, h: CGFloat) -> some View {
        let handleSize: CGFloat = 7.5
        Circle()
            .fill(Color.white)
            .frame(width: handleSize, height: handleSize)
            .overlay(
                Circle()
                    .stroke(color, lineWidth: 1.5)
            )
            .shadow(color: Color.black.opacity(0.35), radius: 2, x: 0, y: 1)
            .position(x: x, y: y)
            .onHover { h in
                if h {
                    cursor.push()
                } else {
                    NSCursor.pop()
                }
            }
            .gesture(
                DragGesture(minimumDistance: 1)
                    .onChanged { val in
                        isResizing = true
                        activeHandleName = name
                        applyResizeTranslation(handle: name, translation: val.translation)
                    }
                    .onEnded { val in
                        commitResize()
                    }
            )
    }

    private func applyResizeTranslation(handle: String, translation: CGSize) {
        let minW: CGFloat = 36.0
        let minH: CGFloat = 20.0
        let baseW = max(20.0, block.bounds.size.width * scale)
        let baseH = max(14.0, block.bounds.size.height * scale)

        switch handle {
        case "E":
            resizeDeltaW = max(minW - baseW, translation.width)
        case "W":
            let proposedW = max(minW, baseW - translation.width)
            resizeDeltaW = proposedW - baseW
            resizeDeltaX = baseW - proposedW
        case "S":
            resizeDeltaH = max(minH - baseH, translation.height)
        case "N":
            let proposedH = max(minH, baseH - translation.height)
            resizeDeltaH = proposedH - baseH
            resizeDeltaY = baseH - proposedH
        case "SE":
            resizeDeltaW = max(minW - baseW, translation.width)
            resizeDeltaH = max(minH - baseH, translation.height)
        case "SW":
            let proposedW = max(minW, baseW - translation.width)
            resizeDeltaW = proposedW - baseW
            resizeDeltaX = baseW - proposedW
            resizeDeltaH = max(minH - baseH, translation.height)
        case "NE":
            resizeDeltaW = max(minW - baseW, translation.width)
            let proposedH = max(minH, baseH - translation.height)
            resizeDeltaH = proposedH - baseH
            resizeDeltaY = baseH - proposedH
        case "NW":
            let proposedW = max(minW, baseW - translation.width)
            resizeDeltaW = proposedW - baseW
            resizeDeltaX = baseW - proposedW
            let proposedH = max(minH, baseH - translation.height)
            resizeDeltaH = proposedH - baseH
            resizeDeltaY = baseH - proposedH
        default:
            break
        }
    }

    private func commitResize() {
        isResizing = false
        activeHandleName = ""
        let baseW = max(20.0, block.bounds.size.width * scale)
        let baseH = max(14.0, block.bounds.size.height * scale)

        let finalW = max(36.0, baseW + resizeDeltaW)
        let finalH = max(20.0, baseH + resizeDeltaH)

        let baseVx = (block.bounds.origin.x * scale) + dragOffset.width
        let baseVy = ((pageSize.height - (block.bounds.origin.y + block.bounds.size.height)) * scale) + dragOffset.height

        let finalVx = baseVx + resizeDeltaX
        let finalVy = baseVy + resizeDeltaY

        // Convert back to PDF coordinate space (origin at bottom-left)
        let pdfW = finalW / scale
        let pdfH = finalH / scale
        let pdfX = finalVx / scale
        let pdfY = pageSize.height - ((finalVy + finalH) / scale)

        let clampedBounds = CGRect(
            x: max(0.0, min(pageSize.width - pdfW, pdfX)),
            y: max(0.0, min(pageSize.height - pdfH, pdfY)),
            width: max(20.0, pdfW),
            height: max(12.0, pdfH)
        )

        resizeDeltaW = 0
        resizeDeltaH = 0
        resizeDeltaX = 0
        resizeDeltaY = 0

        viewModel.updateTextBlockBounds(id: block.id, newBounds: clampedBounds)
    }

    // MARK: - Floating Typography Mini-Toolbar HUD (Zero Ghost Text Backdrop)
    private var floatingToolbarHUD: some View {
        HStack(spacing: 5) {
            // Drag Reposition Handle
            Image(systemName: "arrow.up.and.down.and.arrow.left.and.right")
                .font(.system(size: 8, weight: .bold))
                .foregroundColor(.white)
                .frame(width: 18, height: 18)
                .background(Color.blue)
                .clipShape(Circle())
                .help("Drag to reposition text block")
                .gesture(
                    DragGesture(minimumDistance: 1)
                        .onChanged { val in
                            isRepositioning = true
                            dragOffset = val.translation
                        }
                        .onEnded { val in
                            isRepositioning = false
                            let dx = val.translation.width / scale
                            let dy = -val.translation.height / scale
                            let targetX = min(pageSize.width - block.bounds.width, max(0.0, block.bounds.origin.x + dx))
                            let targetY = min(pageSize.height - block.bounds.height, max(0.0, block.bounds.origin.y + dy))
                            let newBounds = CGRect(origin: CGPoint(x: targetX, y: targetY), size: block.bounds.size)
                            dragOffset = .zero
                            viewModel.updateTextBlockBounds(id: block.id, newBounds: newBounds)
                        }
                )

            // Origin Badge: Document Text vs Neural OCR
            HStack(spacing: 2.5) {
                Image(systemName: block.isOcrDetected ? (block.isHandwritten ? "pencil.and.scribble" : "text.viewfinder") : "character.cursor.ibeam")
                    .font(.system(size: 7.5, weight: .bold))
                Text(block.isOcrDetected ? (block.isHandwritten ? "Handwriting" : "Scanned OCR") : "Text")
                    .font(.system(size: 8, weight: .bold))
            }
            .foregroundColor(block.isOcrDetected ? .purple : .accentColor)
            .padding(.horizontal, 4)
            .padding(.vertical, 2)
            .background((block.isOcrDetected ? Color.purple : Color.accentColor).opacity(0.12))
            .cornerRadius(3)

            Divider().frame(height: 12)

            // System Font Family Selector Menu
            Menu {
                let categorized = viewModel.availableFontFamilies
                ForEach(categorized, id: \.self) { fam in
                    Button(action: {
                        viewModel.selectedFontFamily = fam
                    }) {
                        HStack {
                            Text(fam)
                            if viewModel.selectedFontFamily == fam {
                                Spacer()
                                Image(systemName: "checkmark")
                            }
                        }
                    }
                }
            } label: {
                HStack(spacing: 2) {
                    Text(viewModel.selectedFontFamily)
                        .font(.system(size: 9.5, weight: .semibold))
                        .lineLimit(1)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 6.5))
                        .foregroundColor(.secondary)
                }
                .padding(.horizontal, 4)
                .padding(.vertical, 2)
                .background(Color.secondary.opacity(0.08))
                .cornerRadius(3)
            }
            .menuStyle(.borderlessButton)
            .frame(maxWidth: 95)

            // Font Size Controls: Step buttons + Presets Dropdown
            HStack(spacing: 1) {
                Button(action: { viewModel.decreaseFontSize() }) {
                    Text("−")
                        .font(.system(size: 9, weight: .bold))
                        .frame(width: 13, height: 16)
                }
                .buttonStyle(.plain)

                Menu {
                    ForEach([8, 9, 10, 11, 12, 14, 16, 18, 20, 24, 28, 32, 36, 48, 72], id: \.self) { sz in
                        Button("\(sz) pt") {
                            viewModel.setFontSize(size: Double(sz))
                        }
                    }
                } label: {
                    Text("\(Int(viewModel.selectedFontSize))")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .frame(width: 20)
                }
                .menuStyle(.borderlessButton)

                Button(action: { viewModel.increaseFontSize() }) {
                    Text("+")
                        .font(.system(size: 9, weight: .bold))
                        .frame(width: 13, height: 16)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 2)
            .background(Color.secondary.opacity(0.1))
            .cornerRadius(3)

            // Typography Styles: Bold, Italic, Underline, Strikethrough
            HStack(spacing: 1) {
                Button(action: { viewModel.toggleBold() }) {
                    Text("B")
                        .font(.system(size: 9.5, weight: .black))
                        .frame(width: 16, height: 16)
                        .background(viewModel.selectedIsBold ? Color.accentColor.opacity(0.25) : Color.clear)
                        .foregroundColor(viewModel.selectedIsBold ? .accentColor : .primary)
                        .cornerRadius(2.5)
                }
                .buttonStyle(.plain)
                .help("Bold (⌘B)")

                Button(action: { viewModel.toggleItalic() }) {
                    Text("I")
                        .font(.system(size: 9.5, weight: .regular))
                        .italic()
                        .frame(width: 16, height: 16)
                        .background(viewModel.selectedIsItalic ? Color.accentColor.opacity(0.25) : Color.clear)
                        .foregroundColor(viewModel.selectedIsItalic ? .accentColor : .primary)
                        .cornerRadius(2.5)
                }
                .buttonStyle(.plain)
                .help("Italic (⌘I)")

                Button(action: { viewModel.toggleUnderline() }) {
                    Text("U")
                        .font(.system(size: 9.5, weight: .regular))
                        .underline()
                        .frame(width: 16, height: 16)
                        .background(viewModel.selectedIsUnderline ? Color.accentColor.opacity(0.25) : Color.clear)
                        .foregroundColor(viewModel.selectedIsUnderline ? .accentColor : .primary)
                        .cornerRadius(2.5)
                }
                .buttonStyle(.plain)
                .help("Underline (⌘U)")

                Button(action: { viewModel.toggleStrikethrough() }) {
                    Text("S")
                        .font(.system(size: 9.5, weight: .regular))
                        .strikethrough()
                        .frame(width: 16, height: 16)
                        .background(viewModel.selectedIsStrikethrough ? Color.accentColor.opacity(0.25) : Color.clear)
                        .foregroundColor(viewModel.selectedIsStrikethrough ? .accentColor : .primary)
                        .cornerRadius(2.5)
                }
                .buttonStyle(.plain)
                .help("Strikethrough")
            }

            // Alignment Picker
            Menu {
                Button("Align Left") { viewModel.selectedTextAlignment = .left }
                Button("Align Center") { viewModel.selectedTextAlignment = .center }
                Button("Align Right") { viewModel.selectedTextAlignment = .right }
            } label: {
                Image(systemName: viewModel.selectedTextAlignment == .center ? "text.aligncenter" : (viewModel.selectedTextAlignment == .right ? "text.alignright" : "text.alignleft"))
                    .font(.system(size: 8.5))
                    .frame(width: 15, height: 15)
            }
            .menuStyle(.borderlessButton)

            // Line Spacing / Leading Selector
            Menu {
                Button("1.0x (Tight)") { viewModel.setLineSpacing(multiplier: 1.0) }
                Button("1.15x (Standard)") { viewModel.setLineSpacing(multiplier: 1.15) }
                Button("1.25x (Relaxed)") { viewModel.setLineSpacing(multiplier: 1.25) }
                Button("1.5x (Double)") { viewModel.setLineSpacing(multiplier: 1.5) }
            } label: {
                Image(systemName: "line.3.horizontal.decrease")
                    .font(.system(size: 8.5))
                    .frame(width: 15, height: 15)
            }
            .menuStyle(.borderlessButton)
            .help("Line Spacing (Leading)")

            // Quick Color Palette + Picker
            HStack(spacing: 2) {
                ForEach([Color.black, Color(red: 0.2, green: 0.2, blue: 0.2), Color(red: 0.1, green: 0.2, blue: 0.5), Color(red: 0.8, green: 0.15, blue: 0.15)], id: \.self) { c in
                    Circle()
                        .fill(c)
                        .frame(width: 9, height: 9)
                        .overlay(Circle().stroke(Color.secondary.opacity(0.3), lineWidth: 0.5))
                        .onTapGesture {
                            viewModel.selectedTextColor = c
                        }
                }
                ColorPicker("", selection: $viewModel.selectedTextColor)
                    .labelsHidden()
                    .scaleEffect(0.65)
                    .frame(width: 15, height: 15)
                    .help("Custom Text Color")
            }

            Divider().frame(height: 12)

            // Micro-Detail Actions: Split into lines, Auto-fit, Duplicate
            HStack(spacing: 2) {
                // Split Block into Lines (Granular Micro-Detail Editing)
                Button(action: {
                    viewModel.splitTextBlockIntoLines(id: block.id)
                }) {
                    Image(systemName: "square.split.1x2")
                        .font(.system(size: 8.5, weight: .medium))
                        .foregroundColor(.primary)
                        .frame(width: 15, height: 15)
                }
                .buttonStyle(.plain)
                .help("Split paragraph into single lines for minute details editing")

                // Auto-fit Width to Text
                Button(action: {
                    autoFitBoxWidth()
                }) {
                    Image(systemName: "arrow.left.and.right.to.lines")
                        .font(.system(size: 8.5, weight: .medium))
                        .foregroundColor(.primary)
                        .frame(width: 15, height: 15)
                }
                .buttonStyle(.plain)
                .help("Auto-fit width to text")

                // Duplicate Block (⌘D)
                Button(action: {
                    viewModel.duplicateTextBlock(id: block.id)
                }) {
                    Image(systemName: "plus.square.on.square")
                        .font(.system(size: 8.5, weight: .medium))
                        .foregroundColor(.primary)
                        .frame(width: 15, height: 15)
                }
                .buttonStyle(.plain)
                .help("Duplicate block (⌘D)")

                // Delete text block
                Button(action: {
                    viewModel.deleteSelectedTextBlock()
                }) {
                    Image(systemName: "trash")
                        .font(.system(size: 8.5, weight: .medium))
                        .foregroundColor(.red)
                        .frame(width: 15, height: 15)
                }
                .buttonStyle(.plain)
                .help("Delete text block")
            }

            Divider().frame(height: 12)

            // Apply Button
            Button(action: onCommit) {
                HStack(spacing: 2) {
                    Image(systemName: "checkmark")
                        .font(.system(size: 7.5, weight: .bold))
                    Text("Apply")
                        .font(.system(size: 8.5, weight: .bold))
                }
                .padding(.horizontal, 5)
                .padding(.vertical, 2)
                .background(Color.accentColor)
                .foregroundColor(.white)
                .cornerRadius(3)
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.return, modifiers: .command)
            .help("Apply changes (⌘Return)")

            // Cancel Button
            Button(action: onCancel) {
                Image(systemName: "xmark")
                    .font(.system(size: 7.5, weight: .bold))
                    .foregroundColor(.secondary)
                    .frame(width: 14, height: 14)
            }
            .buttonStyle(.plain)
            .help("Cancel edit (Esc)")
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 3.5)
        .background(
            // 100% Solid Opaque Card with Crisp Border and High-Elevation Shadow
            RoundedRectangle(cornerRadius: 6)
                .fill(Color(NSColor.windowBackgroundColor))
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(Color.secondary.opacity(0.22), lineWidth: 1)
                )
                .shadow(color: Color.black.opacity(0.28), radius: 8, x: 0, y: 3)
        )
    }

    private func autoFitBoxWidth() {
        let lines = viewModel.editingText.components(separatedBy: .newlines)
        let font = NSFont(name: viewModel.selectedFontFamily, size: CGFloat(viewModel.selectedFontSize))
            ?? NSFont.systemFont(ofSize: CGFloat(viewModel.selectedFontSize))
        var maxLineWidth: CGFloat = 24.0
        for line in lines {
            let attr = NSAttributedString(string: line, attributes: [.font: font])
            let size = attr.size()
            if size.width > maxLineWidth {
                maxLineWidth = size.width
            }
        }
        let targetW = max(24.0, min(pageSize.width - block.bounds.origin.x, ceil(maxLineWidth) + 6.0))
        let newBounds = CGRect(
            x: block.bounds.origin.x,
            y: block.bounds.origin.y,
            width: targetW,
            height: block.bounds.height
        )
        viewModel.updateTextBlockBounds(id: block.id, newBounds: newBounds)
    }
}

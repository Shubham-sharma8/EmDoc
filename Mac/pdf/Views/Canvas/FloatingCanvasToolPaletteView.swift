import SwiftUI
import AppKit

public enum CanvasPaletteTool: String, CaseIterable, Identifiable {
    case select = "Select"
    case comment = "Comment"
    case highlight = "Highlight"
    case draw = "Draw"
    case textBox = "Text Box"
    case signature = "Signature"

    public var id: String { rawValue }

    public var iconName: String {
        switch self {
        case .select: return "arrow.up.left"
        case .comment: return "text.bubble.fill"
        case .highlight: return "pencil.tip"
        case .draw: return "scribble"
        case .textBox: return "character.textbox"
        case .signature: return "signature"
        }
    }
}

public struct FloatingCanvasToolPaletteView: View {
    @ObservedObject var viewModel: DocumentViewModel
    @State private var activeTool: CanvasPaletteTool = .select
    @State private var selectedColor: Color = .black
    @State private var showColorPicker: Bool = false

    private let colorPalette: [Color] = [.black, .blue, .red, .green, .yellow, .purple]

    public var body: some View {
        VStack(spacing: 6) {
            // Drag grip indicator
            Capsule()
                .fill(Color.secondary.opacity(0.4))
                .frame(width: 20, height: 4)
                .padding(.top, 4)

            ForEach(CanvasPaletteTool.allCases) { tool in
                Button(action: {
                    activeTool = tool
                    switch tool {
                    case .select:
                        viewModel.clearSelection()
                    case .comment:
                        viewModel.currentMode = .annotate
                    case .highlight:
                        viewModel.currentMode = .annotate
                    case .draw:
                        viewModel.currentMode = .annotate
                    case .textBox:
                        viewModel.currentMode = .editText
                        viewModel.addNewTextBlock(pageIndex: viewModel.currentPageIndex, point: CGPoint(x: 150, y: 300), initialText: "Text")
                    case .signature:
                        viewModel.activeDrawerTab = .eSign
                        viewModel.showLeftDrawer = true
                    }
                }) {
                    Image(systemName: tool.iconName)
                        .font(.system(size: 13, weight: activeTool == tool ? .bold : .regular))
                        .foregroundColor(activeTool == tool ? .white : .primary)
                        .frame(width: 32, height: 32)
                        .background(activeTool == tool ? Color.accentColor : Color.clear)
                        .cornerRadius(6)
                }
                .buttonStyle(.plain)
                .help(tool.rawValue)
            }

            Divider().frame(width: 24)

            // Color Swatch Indicator & Popover
            Button(action: { showColorPicker.toggle() }) {
                Circle()
                    .fill(viewModel.activeToolColor)
                    .frame(width: 16, height: 16)
                    .padding(3)
                    .overlay(
                        Circle().stroke(Color.secondary.opacity(0.4), lineWidth: 1.5)
                    )
            }
            .buttonStyle(.plain)
            .help("Annotation & Text Color")
            .popover(isPresented: $showColorPicker, arrowEdge: .leading) {
                VStack(spacing: 8) {
                    Text("Select Color")
                        .font(.caption2)
                        .fontWeight(.bold)
                        .foregroundColor(.secondary)

                    HStack(spacing: 8) {
                        ForEach(0..<colorPalette.count, id: \.self) { idx in
                            let c = colorPalette[idx]
                            Button(action: {
                                viewModel.activeToolColor = c
                                viewModel.selectedTextColor = c
                                showColorPicker = false
                            }) {
                                Circle()
                                    .fill(c)
                                    .frame(width: 20, height: 20)
                            }
                            .buttonStyle(.plain)
                        }
                        CustomColorWheelButton(selection: $viewModel.activeToolColor)
                    }
                }
                .padding(10)
            }
            .padding(.bottom, 4)
        }
        .padding(4)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(NSColor.windowBackgroundColor))
                .shadow(color: Color.black.opacity(0.16), radius: 8, x: 0, y: 3)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.gray.opacity(0.2), lineWidth: 1)
        )
    }
}

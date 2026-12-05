import SwiftUI
import AppKit

public struct CanvasFloatingToolbarView: View {
    @ObservedObject var viewModel: DocumentViewModel
    @State private var toolbarOffset: CGSize = .zero
    @State private var dragPosition: CGSize = .zero

    private let availableColors: [Color] = [
        .black,
        Color(red: 0.1, green: 0.45, blue: 0.9),
        Color(red: 0.85, green: 0.15, blue: 0.2),
        Color(red: 0.15, green: 0.7, blue: 0.3),
        Color(red: 0.6, green: 0.2, blue: 0.8),
        Color(red: 0.95, green: 0.65, blue: 0.1)
    ]

    private var isColorToolActive: Bool {
        viewModel.activeCanvasTool != .pointer
    }

    public var body: some View {
        VStack(spacing: 8) {
            // Drag grip indicator
            Capsule()
                .fill(Color.secondary.opacity(0.35))
                .frame(width: 20, height: 4)
                .padding(.top, 6)

            // GROUP 1: POINTER / SELECTION
            toolbarButton(
                systemImage: "arrow.up.left",
                isSelected: viewModel.activeCanvasTool == .pointer,
                helpText: "Select / Pointer"
            ) {
                viewModel.activeCanvasTool = .pointer
                viewModel.isPenDrawingActive = false
            }

            Divider()
                .frame(width: 24)
                .padding(.vertical, 1)

            // GROUP 2: ANNOTATION & MARKUP
            // 2. Comment Tool with Menu (Image media_1788593864076.png)
            Menu {
                Button(action: {
                    viewModel.deactivateDrawingMode()
                    viewModel.activeCanvasTool = .comment
                    viewModel.activeCommentAction = .addComment
                    if let selId = viewModel.selectedBlockId,
                       let block = viewModel.textBlocks.first(where: { $0.id == selId }) {
                        viewModel.addComment(
                            at: CGPoint(x: block.bounds.midX, y: block.bounds.midY),
                            kind: .stickyText,
                            snippet: block.text
                        )
                    } else {
                        viewModel.saveStatusMessage = "Click anywhere on page or drag a box to place comment."
                    }
                }) {
                    HStack {
                        Label("Add a comment", systemImage: "bubble.left")
                        if viewModel.activeCanvasTool == .comment && viewModel.activeCommentAction == .addComment {
                            Image(systemName: "checkmark")
                        }
                    }
                }

                Button(action: {
                    viewModel.deactivateDrawingMode()
                    viewModel.activeCanvasTool = .comment
                    viewModel.activeCommentAction = .addTextComment
                    viewModel.saveStatusMessage = "Drag a box over text to select and add comment."
                }) {
                    HStack {
                        Label("Add text comment", systemImage: "text.bubble.fill")
                        if viewModel.activeCanvasTool == .comment && viewModel.activeCommentAction == .addTextComment {
                            Image(systemName: "checkmark")
                        }
                    }
                }

                Button(action: {
                    viewModel.deactivateDrawingMode()
                    viewModel.activeCanvasTool = .comment
                    viewModel.activeCommentAction = .insertText
                    if let selId = viewModel.selectedBlockId,
                       let block = viewModel.textBlocks.first(where: { $0.id == selId }) {
                        viewModel.addComment(
                            at: CGPoint(x: block.bounds.maxX + 4, y: block.bounds.midY),
                            kind: .stickyText,
                            snippet: block.text
                        )
                    } else {
                        viewModel.saveStatusMessage = "Click where you want to insert text."
                    }
                }) {
                    HStack {
                        Label("Insert text", systemImage: "character.cursor.ibeam")
                        if viewModel.activeCanvasTool == .comment && viewModel.activeCommentAction == .insertText {
                            Image(systemName: "checkmark")
                        }
                    }
                }

                Button(action: {
                    viewModel.deactivateDrawingMode()
                    viewModel.activeCanvasTool = .comment
                    viewModel.activeCommentAction = .replaceSelectedText
                    if let selId = viewModel.selectedBlockId,
                       let block = viewModel.textBlocks.first(where: { $0.id == selId }) {
                        viewModel.addComment(
                            at: CGPoint(x: block.bounds.midX, y: block.bounds.midY),
                            kind: .stickyText,
                            snippet: block.text
                        )
                    } else {
                        viewModel.saveStatusMessage = "Click or drag over text to replace."
                    }
                }) {
                    HStack {
                        Label("Replace selected text", systemImage: "text.badge.plus")
                        if viewModel.activeCanvasTool == .comment && viewModel.activeCommentAction == .replaceSelectedText {
                            Image(systemName: "checkmark")
                        }
                    }
                }

                Button(action: {
                    viewModel.deactivateDrawingMode()
                    viewModel.activeCanvasTool = .comment
                    viewModel.activeCommentAction = .attachFile
                    viewModel.attachFileToComment()
                }) {
                    Label("Attach file", systemImage: "paperclip")
                }
            } label: {
                toolIconView(
                    systemImage: "text.bubble.fill",
                    isSelected: viewModel.activeCanvasTool == .comment
                )
            }
            .menuStyle(.borderlessButton)
            .help(Text(verbatim: "Comment (Add comment, Replace, Insert, Callout)"))

            // 3. Draw Tool (Opens top drawing suite with Pen, Highlighter, Shapes, Colors, Strokes, Eraser)
            toolbarButton(
                systemImage: "pencil.and.outline",
                isSelected: isDrawToolActive,
                helpText: "Draw (Pen, Highlighter, Shapes, and Eraser)",
                action: toggleDrawTool
            )

            // 7. Add Menu Tool (Add Image, Text, Stamp, Shape)
            Menu {
                Button(action: {
                    viewModel.deactivateDrawingMode()
                    viewModel.presentImagePicker()
                }) {
                    Label("Add Image...", systemImage: "photo")
                }

                Button(action: {
                    viewModel.deactivateDrawingMode()
                    viewModel.activeCanvasTool = .textBox
                    let pageSize = (viewModel.currentPageIndex < viewModel.pageSizes.count)
                        ? viewModel.pageSizes[viewModel.currentPageIndex]
                        : CGSize(width: 612, height: 792)
                    viewModel.addTextBox(at: CGPoint(x: pageSize.width / 2.0, y: pageSize.height / 2.0))
                }) {
                    Label("Add Text Box", systemImage: "character.textbox")
                }

                Menu("Add Shape") {
                    ForEach(CanvasShapeType.allCases.filter { $0 != .stampsPalette }) { shape in
                        Button(action: {
                            viewModel.deactivateDrawingMode()
                            viewModel.activeShapeType = shape
                            viewModel.activeCanvasTool = .draw
                            let pageSize = (viewModel.currentPageIndex < viewModel.pageSizes.count)
                                ? viewModel.pageSizes[viewModel.currentPageIndex]
                                : CGSize(width: 612, height: 792)
                            viewModel.addGeometricShape(shape: shape, at: CGPoint(x: pageSize.width / 2.0, y: pageSize.height / 2.0))
                        }) {
                            Label(shape.rawValue, systemImage: shape.iconName)
                        }
                    }
                }

                Divider()

                Button(action: {
                    viewModel.deactivateDrawingMode()
                    viewModel.isMeasureModeActive = true
                }) {
                    Label("Measure Distance / Area", systemImage: "ruler")
                }

                Button(action: {
                    viewModel.copyCurrentPageAsMarkdown()
                }) {
                    Label("Copy Page as Markdown", systemImage: "doc.plaintext")
                }
            } label: {
                toolIconView(
                    systemImage: "plus.circle.fill",
                    isSelected: false
                )
            }
            .menuStyle(.borderlessButton)
            .help("Add Image, Text Box, Stamp, or Shape")

            Divider()
                .frame(width: 24)
                .padding(.vertical, 1)

            // GROUP 3: SIGNING
            // 8. Sign Tool
            Button(action: {
                viewModel.deactivateDrawingMode()
                viewModel.showSignatureModal = true
            }) {
                toolIconView(
                    systemImage: "signature",
                    isSelected: viewModel.activeCanvasTool == .sign || viewModel.showSignatureModal
                )
            }
            .buttonStyle(.plain)
            .help("Signature")
            .padding(.bottom, 6)
        }
        .frame(width: 44)
        .background(
            RoundedRectangle(cornerRadius: 22)
                .fill(Color(NSColor.windowBackgroundColor))
                .shadow(color: Color.black.opacity(0.18), radius: 10, x: 2, y: 4)
                .overlay(
                    RoundedRectangle(cornerRadius: 22)
                        .stroke(Color.secondary.opacity(0.18), lineWidth: 1)
                )
        )
        .offset(x: toolbarOffset.width + dragPosition.width, y: toolbarOffset.height + dragPosition.height)
        .gesture(
            DragGesture()
                .onChanged { val in
                    dragPosition = val.translation
                }
                .onEnded { val in
                    toolbarOffset.width += val.translation.width
                    toolbarOffset.height += val.translation.height
                    dragPosition = .zero
                }
        )
    }

    @ViewBuilder
    private func toolbarButton(systemImage: String, isSelected: Bool, helpText: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            toolIconView(systemImage: systemImage, isSelected: isSelected)
        }
        .buttonStyle(.plain)
        .help(Text(verbatim: helpText))
    }

    private var isDrawToolActive: Bool {
        viewModel.activeCanvasTool == .draw || viewModel.activeCanvasTool == .pen || viewModel.isPenDrawingActive
    }

    private func toggleDrawTool() {
        if viewModel.isPenDrawingActive || viewModel.activeCanvasTool == .draw {
            viewModel.isPenDrawingActive = false
            viewModel.activeCanvasTool = .pointer
        } else {
            viewModel.isPenDrawingActive = true
            viewModel.activeCanvasTool = .draw
        }
    }

    private func toolIconView(systemImage: String, isSelected: Bool) -> some View {
        RoundedRectangle(cornerRadius: 8)
            .fill(isSelected ? Color.blue : Color.clear)
            .frame(width: 32, height: 32)
            .overlay(
                Image(systemName: systemImage)
                    .font(.system(size: 14, weight: isSelected ? .semibold : .regular))
                    .foregroundColor(isSelected ? .white : .primary)
            )
    }
}

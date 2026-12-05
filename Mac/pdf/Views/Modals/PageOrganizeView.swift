import SwiftUI
import AppKit
import UniformTypeIdentifiers

public struct PageOrganizeView: View {
    @ObservedObject var viewModel: DocumentViewModel
    @State private var draggedIndex: Int? = nil
    @State private var targetedIndex: Int? = nil
    @State private var showRangePopover: Bool = false
    @State private var rangeInputText: String = ""

    private let columns = [
        GridItem(.adaptive(minimum: 160, maximum: 220), spacing: 20)
    ]

    public init(viewModel: DocumentViewModel) {
        self.viewModel = viewModel
    }

    @AppStorage("emdoc_canvas_theme") private var canvasTheme: String = "system"
    @AppStorage("emdoc_canvas_custom_hex") private var canvasCustomHex: String = "#30343C"

    private var canvasBackgroundColor: Color {
        (CanvasTheme(rawValue: canvasTheme) ?? .system).resolveColor(customHex: canvasCustomHex)
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Organize Action Bar
            organizeToolbar

            Divider()

            // Page Grid
            ScrollView {
                LazyVGrid(columns: columns, spacing: 24) {
                    ForEach(0..<viewModel.pageCount, id: \.self) { idx in
                        pageCard(for: idx)
                    }
                }
                .padding(28)
            }
            .scrollContentBackground(.hidden)
            .background(canvasBackgroundColor)
        }
    }

    private var organizeToolbar: some View {
        HStack(spacing: 10) {
            Text("Page Organizer")
                .font(.system(size: 13, weight: .bold))

            // Selection & Page Count Badge
            Text("\(viewModel.selectedPageIndices.count) of \(viewModel.pageCount) selected")
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(.secondary)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(Color.secondary.opacity(0.12))
                .cornerRadius(4)

            // Custom Range & Selection Menu (Directive 9)
            Menu {
                Button(action: { viewModel.selectAllPages() }) {
                    Label("Select All Pages", systemImage: "checkmark.circle")
                }
                .keyboardShortcut("a", modifiers: .command)

                Button(action: { viewModel.deselectAllPages() }) {
                    Label("Deselect All", systemImage: "circle")
                }

                Button(action: { viewModel.invertPageSelection() }) {
                    Label("Invert Selection", systemImage: "arrow.triangle.2.circlepath")
                }

                Divider()

                Button(action: { viewModel.selectEvenPages() }) {
                    Label("Select Even Pages", systemImage: "number.square")
                }

                Button(action: { viewModel.selectOddPages() }) {
                    Label("Select Odd Pages", systemImage: "number")
                }

                Divider()

                Button(action: { showRangePopover = true }) {
                    Label("Select by Range...", systemImage: "list.number")
                }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "checklist")
                    Text("Select Pages")
                }
            }
            .buttonStyle(.bordered)
            .popover(isPresented: $showRangePopover) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Select Page Range")
                        .font(.system(size: 12, weight: .bold))

                    Text("Enter comma-separated pages and ranges (e.g., 1-5, 8, 11-14):")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)

                    TextField("e.g. 1-3, 5, 8-10", text: $rangeInputText)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 12, design: .monospaced))

                    HStack(spacing: 6) {
                        Button("First 5") {
                            rangeInputText = "1-\(min(5, viewModel.pageCount))"
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)

                        if viewModel.pageCount > 5 {
                            Button("Last 5") {
                                rangeInputText = "\(max(1, viewModel.pageCount - 4))-\(viewModel.pageCount)"
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }

                        Spacer()

                        Button("Apply") {
                            viewModel.selectPageRange(expression: rangeInputText)
                            showRangePopover = false
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                        .disabled(rangeInputText.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }
                .padding(14)
                .frame(width: 280)
            }

            Divider().frame(height: 18)

            // Cut Pages (⌘X)
            Button(action: {
                viewModel.cutSelectedPages()
            }) {
                Label("Cut", systemImage: "scissors")
            }
            .buttonStyle(.bordered)
            .disabled(viewModel.pageCount <= viewModel.selectedPageIndices.count)
            .keyboardShortcut("x", modifiers: .command)
            .help(Text(verbatim: "Cut selected page(s) to clipboard (⌘X)"))

            // Copy Pages (⌘C)
            Button(action: {
                viewModel.copySelectedPages()
            }) {
                Label("Copy", systemImage: "doc.on.doc")
            }
            .buttonStyle(.bordered)
            .keyboardShortcut("c", modifiers: .command)
            .help(Text(verbatim: "Copy selected page(s) to clipboard (⌘C)"))

            // Paste Pages (⌘V)
            Button(action: {
                viewModel.pastePages()
            }) {
                HStack(spacing: 4) {
                    Image(systemName: "doc.on.clipboard")
                    Text("Paste")
                    if !viewModel.pageClipboard.isEmpty {
                        Text("(\(viewModel.pageClipboard.count))")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                }
            }
            .buttonStyle(.bordered)
            .disabled(viewModel.pageClipboard.isEmpty)
            .keyboardShortcut("v", modifiers: .command)
            .help(Text(verbatim: "Paste pages after current selection (⌘V)"))

            Divider().frame(height: 18)

            // Rotate Left
            Button(action: {
                viewModel.rotateSelectedPages(clockwise: false)
            }) {
                Image(systemName: "rotate.left")
            }
            .buttonStyle(.bordered)
            .help(Text(verbatim: "Rotate selected page(s) 90° counter-clockwise"))

            // Rotate Right
            Button(action: {
                viewModel.rotateSelectedPages(clockwise: true)
            }) {
                Image(systemName: "rotate.right")
            }
            .buttonStyle(.bordered)
            .help(Text(verbatim: "Rotate selected page(s) 90° clockwise"))

            Divider().frame(height: 18)

            // Duplicate Page(s)
            Button(action: {
                viewModel.duplicateSelectedPages()
            }) {
                Label("Duplicate", systemImage: "plus.square.on.square")
            }
            .buttonStyle(.bordered)
            .help(Text(verbatim: "Duplicate selected page(s)"))

            // Insert Blank Page
            Button(action: {
                let target = (viewModel.selectedPageIndices.max() ?? viewModel.currentPageIndex) + 1
                viewModel.insertBlankPage(at: target)
            }) {
                Label("Insert Blank", systemImage: "doc.badge.plus")
            }
            .buttonStyle(.bordered)
            .help(Text(verbatim: "Insert blank page after current selection"))

            // Delete Page(s)
            Button(role: .destructive, action: {
                viewModel.deleteSelectedPages()
            }) {
                Label("Delete", systemImage: "trash")
                    .foregroundColor(.red)
            }
            .buttonStyle(.bordered)
            .disabled(viewModel.pageCount <= viewModel.selectedPageIndices.count)
            .help(Text(verbatim: "Delete selected page(s)"))

            // Extract Page(s)
            Button(action: {
                extractSelectedPages()
            }) {
                Label("Extract...", systemImage: "arrow.up.forward.square")
            }
            .buttonStyle(.bordered)
            .help(Text(verbatim: "Extract selected page(s) to a new PDF document"))

            // More Organize Actions Menu (Insert PDF, Replace, Split, Reverse, Crop)
            Menu {
                Button(action: { viewModel.presentInsertPagesPanel() }) {
                    Label("Insert Pages from PDF…", systemImage: "doc.badge.plus")
                }
                Button(action: { viewModel.presentReplacePagesPanel() }) {
                    Label("Replace Selected Pages…", systemImage: "arrow.triangle.swap")
                }
                Divider()
                Button(action: { viewModel.showSplitDocumentSheet = true }) {
                    Label("Split Document…", systemImage: "scissors")
                }
                Button(action: { viewModel.showCropPageSheet = true }) {
                    Label("Crop Pages / Page Boxes…", systemImage: "crop")
                }
                Button(action: {
                    let customSet = viewModel.selectedPageIndices.count > 1 ? viewModel.selectedPageIndices : nil
                    viewModel.reversePages(indices: customSet)
                }) {
                    Label(viewModel.selectedPageIndices.count > 1 ? "Reverse Selected Pages" : "Reverse All Pages", systemImage: "arrow.up.arrow.down.circle")
                }
                .disabled(viewModel.pageCount <= 1)
            } label: {
                Label("Page Tools", systemImage: "wrench.and.screwdriver")
            }
            .buttonStyle(.bordered)
            .help(Text(verbatim: "Insert, Replace, Split, Reverse, or Crop Pages"))

            Spacer()

            Button(action: {
                viewModel.currentMode = .view
            }) {
                Label("Done Organizing", systemImage: "checkmark")
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(Color(NSColor.windowBackgroundColor))
    }

    private func extractSelectedPages() {
        let targets = viewModel.selectedPageIndices.sorted()
        guard !targets.isEmpty else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.pdf]
        panel.canCreateDirectories = true
        panel.nameFieldStringValue = "Extracted_\(targets.count)_pages.pdf"
        if panel.runModal() == .OK, let targetUrl = panel.url {
            viewModel.extractPages(indices: targets, to: targetUrl)
        }
    }

    private func pageCard(for index: Int) -> some View {
        let isSelected = viewModel.selectedPageIndices.contains(index)
        let isTargeted = (targetedIndex == index && draggedIndex != index)
        let isDragging = (draggedIndex == index)

        return VStack(spacing: 8) {
            ZStack {
                RoundedRectangle(cornerRadius: 6)
                    .fill(Color.white)
                    .shadow(color: Color.black.opacity(isSelected ? 0.3 : 0.08), radius: isSelected ? 8 : 4, x: 0, y: 2)

                if let thumb = viewModel.thumbnails[index] ?? viewModel.renderedPages[index] {
                    Image(nsImage: thumb)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .padding(6)
                } else {
                    VStack {
                        ProgressView()
                            .scaleEffect(0.7)
                        Text("Page \(index + 1)")
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                    }
                    .onAppear {
                        if let rendered = viewModel.renderThumbnail(for: index) {
                            viewModel.thumbnails[index] = rendered
                        } else {
                            viewModel.requestPageRender(index: index)
                        }
                    }
                }

                // Drop target insertion glow/border
                if isTargeted {
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(Color.accentColor.opacity(0.8), lineWidth: 2)
                        .background(Color.accentColor.opacity(0.08).cornerRadius(6))
                }
            }
            .frame(height: 200)
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(isSelected ? Color.accentColor : Color.clear, lineWidth: isTargeted ? 0 : 3)
            )
            // Highlighted Drop Indicator Line between pages (Directive 3)
            .overlay(
                Group {
                    if isTargeted {
                        let isLeading = (draggedIndex == nil || (draggedIndex ?? 0) >= index)
                        HStack {
                            if !isLeading { Spacer() }

                            // Vertical drop insertion line between pages
                            ZStack {
                                Capsule()
                                    .fill(Color.accentColor)
                                    .frame(width: 4, height: 216)

                                VStack {
                                    Circle()
                                        .fill(Color.accentColor)
                                        .frame(width: 10, height: 10)
                                    Spacer()
                                    Circle()
                                        .fill(Color.accentColor)
                                        .frame(width: 10, height: 10)
                                }
                                .frame(height: 220)
                            }
                            .shadow(color: Color.accentColor.opacity(0.85), radius: 6, x: 0, y: 0)
                            .offset(x: isLeading ? -12 : 12)

                            if isLeading { Spacer() }
                        }
                    }
                }
            )
            .opacity(isDragging ? 0.5 : 1.0)

            // Page Number Badge, Drag Handle & Quick Controls
            HStack(spacing: 4) {
                Text("\(index + 1)")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(isSelected ? .white : .primary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(isSelected ? Color.accentColor : Color.gray.opacity(0.18))
                    .cornerRadius(4)

                // Dedicated Drag Grip Handle
                HStack(spacing: 2) {
                    Image(systemName: "line.3.horizontal")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(.secondary)
                }
                .padding(.horizontal, 5)
                .padding(.vertical, 2)
                .background(Color.secondary.opacity(0.10))
                .cornerRadius(4)
                .help(Text(verbatim: "Drag to reorder page \(index + 1)"))
                .onDrag {
                    self.draggedIndex = index
                    return NSItemProvider(object: "\(index)" as NSString)
                }

                Spacer()

                // Rotate CCW
                Button(action: {
                    viewModel.rotatePage(at: index, clockwise: false)
                }) {
                    Image(systemName: "rotate.left")
                        .font(.system(size: 10))
                }
                .buttonStyle(.plain)
                .help("Rotate 90° counter-clockwise")

                // Rotate CW
                Button(action: {
                    viewModel.rotatePage(at: index, clockwise: true)
                }) {
                    Image(systemName: "rotate.right")
                        .font(.system(size: 10))
                }
                .buttonStyle(.plain)
                .help("Rotate 90° clockwise")

                // Duplicate
                Button(action: {
                    viewModel.duplicatePage(at: index)
                }) {
                    Image(systemName: "plus.square.on.square")
                        .font(.system(size: 10))
                }
                .buttonStyle(.plain)
                .help("Duplicate page")

                if viewModel.pageCount > 1 {
                    // Delete
                    Button(action: {
                        viewModel.deletePage(at: index)
                    }) {
                        Image(systemName: "trash")
                            .font(.system(size: 10))
                            .foregroundColor(.red)
                    }
                    .buttonStyle(.plain)
                    .help("Delete page")
                }
            }
            .padding(.horizontal, 4)
        }
        .contentShape(Rectangle())
        // Multi-selection via simultaneous tap gesture so drag isn't blocked
        .simultaneousGesture(
            TapGesture().onEnded {
                let flags = NSEvent.modifierFlags
                let isCmd = flags.contains(.command)
                let isShift = flags.contains(.shift)
                viewModel.togglePageSelection(index: index, isCommand: isCmd, isShift: isShift)
            }
        )
        // Drag and drop reordering
        .onDrag {
            self.draggedIndex = index
            return NSItemProvider(object: "\(index)" as NSString)
        }
        .onDrop(of: [.plainText, .text], delegate: PageOrganizeDropDelegate(
            destinationIndex: index,
            draggedIndex: $draggedIndex,
            targetedIndex: $targetedIndex,
            viewModel: viewModel
        ))
        // Context Menu with Cut, Copy, Paste, Duplicate, Delete
        .contextMenu {
            Button(action: { viewModel.cutSelectedPages(indices: [index]) }) {
                Label("Cut Page (⌘X)", systemImage: "scissors")
            }
            .disabled(viewModel.pageCount <= 1)

            Button(action: { viewModel.copySelectedPages(indices: [index]) }) {
                Label("Copy Page (⌘C)", systemImage: "doc.on.doc")
            }

            if !viewModel.pageClipboard.isEmpty {
                Button(action: { viewModel.pastePages(at: index) }) {
                    Label("Paste Pages After (⌘V)", systemImage: "doc.on.clipboard")
                }
            }

            Divider()

            Button(action: { viewModel.rotatePage(at: index, clockwise: true) }) {
                Label("Rotate Clockwise", systemImage: "rotate.right")
            }

            Button(action: { viewModel.rotatePage(at: index, clockwise: false) }) {
                Label("Rotate Counter-Clockwise", systemImage: "rotate.left")
            }

            Button(action: { viewModel.duplicatePage(at: index) }) {
                Label("Duplicate Page", systemImage: "plus.square.on.square")
            }

            Button(action: { viewModel.presentInsertPagesPanel() }) {
                Label("Insert Pages from PDF…", systemImage: "doc.badge.plus")
            }

            Button(action: {
                viewModel.selectedPageIndices = [index]
                viewModel.presentReplacePagesPanel()
            }) {
                Label("Replace Page with PDF…", systemImage: "arrow.triangle.swap")
            }

            Button(action: {
                viewModel.selectedPageIndices = [index]
                viewModel.showCropPageSheet = true
            }) {
                Label("Crop Page…", systemImage: "crop")
            }

            Divider()

            Button(role: .destructive, action: { viewModel.deletePage(at: index) }) {
                Label("Delete Page", systemImage: "trash")
            }
            .disabled(viewModel.pageCount <= 1)
        }
    }
}

public struct PageOrganizeDropDelegate: DropDelegate {
    public let destinationIndex: Int
    @Binding public var draggedIndex: Int?
    @Binding public var targetedIndex: Int?
    public let viewModel: DocumentViewModel

    public init(
        destinationIndex: Int,
        draggedIndex: Binding<Int?>,
        targetedIndex: Binding<Int?>,
        viewModel: DocumentViewModel
    ) {
        self.destinationIndex = destinationIndex
        self._draggedIndex = draggedIndex
        self._targetedIndex = targetedIndex
        self.viewModel = viewModel
    }

    public func dropEntered(info: DropInfo) {
        withAnimation(.easeInOut(duration: 0.15)) {
            targetedIndex = destinationIndex
        }
    }

    public func dropExited(info: DropInfo) {
        if targetedIndex == destinationIndex {
            withAnimation(.easeInOut(duration: 0.15)) {
                targetedIndex = nil
            }
        }
    }

    public func dropUpdated(info: DropInfo) -> DropProposal? {
        DropProposal(operation: .move)
    }

    public func performDrop(info: DropInfo) -> Bool {
        targetedIndex = nil
        if let from = draggedIndex, from != destinationIndex {
            withAnimation(.easeInOut(duration: 0.2)) {
                viewModel.movePage(from: from, to: destinationIndex)
            }
            draggedIndex = nil
            return true
        }
        guard let item = info.itemProviders(for: [.plainText, .text]).first else {
            draggedIndex = nil
            return false
        }
        item.loadItem(forTypeIdentifier: UTType.plainText.identifier, options: nil) { data, _ in
            var str: String? = nil
            if let d = data as? Data {
                str = String(data: d, encoding: .utf8)
            } else if let s = data as? String {
                str = s
            } else if let url = data as? URL, let d = try? Data(contentsOf: url) {
                str = String(data: d, encoding: .utf8)
            }
            if let s = str, let from = Int(s), from != destinationIndex {
                DispatchQueue.main.async {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        viewModel.movePage(from: from, to: destinationIndex)
                    }
                }
            }
        }
        draggedIndex = nil
        return true
    }
}

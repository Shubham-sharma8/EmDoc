#if os(macOS)
import SwiftUI
import AppKit

public struct WorkstationToolbarView: View {
    @ObservedObject var viewModel: DocumentViewModel
    var onOpenNewTab: (() -> Void)? = nil
    @State private var pageInput: String = "1"

    public var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let isLabelsHidden = w < 1250
            let isTabsCompact = w < 1100
            let isUltraCompact = w < 850

            HStack(spacing: isTabsCompact ? 6 : 10) {
                // Sidebar toggle
                Button(action: {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        viewModel.showSidebar.toggle()
                    }
                }) {
                    Image(systemName: "sidebar.left")
                        .foregroundColor(viewModel.showSidebar ? .accentColor : .primary)
                }
                .help(Text(verbatim: "Toggle Sidebar (Thumbnails)"))

                Divider().frame(height: 18)

                // Open & Save Controls
                HStack(spacing: 4) {
                    if let openAction = onOpenNewTab {
                        Button(action: openAction) {
                            HStack(spacing: 4) {
                                Image(systemName: "folder")
                                if !isLabelsHidden {
                                    Text("Open")
                                        .font(.system(size: 11, weight: .semibold))
                                }
                            }
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .help(Text(verbatim: "Open PDF in New Tab (⌘O)"))
                    }

                    if viewModel.isModified {
                        Button(action: {
                            viewModel.saveCurrentDocument()
                        }) {
                            HStack(spacing: 4) {
                                Image(systemName: "square.and.arrow.down")
                                if !isLabelsHidden {
                                    Text("Save")
                                        .font(.system(size: 11, weight: .semibold))
                                }
                                Circle()
                                    .fill(Color.orange)
                                    .frame(width: 6, height: 6)
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                        .keyboardShortcut("s", modifiers: .command)
                        .help(Text(verbatim: "Save Document (⌘S) - Unsaved Changes"))
                    } else {
                        Button(action: {
                            viewModel.saveCurrentDocument()
                        }) {
                            HStack(spacing: 4) {
                                Image(systemName: "square.and.arrow.down")
                                if !isLabelsHidden {
                                    Text("Save")
                                        .font(.system(size: 11, weight: .semibold))
                                }
                            }
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .keyboardShortcut("s", modifiers: .command)
                        .help(Text(verbatim: "Save Document (⌘S)"))
                    }

                    Button(action: {
                        viewModel.saveDocumentAs()
                    }) {
                        Image(systemName: "folder.badge.plus")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .keyboardShortcut("s", modifiers: [.command, .shift])
                    .help(Text(verbatim: "Save As... (⇧⌘S)"))

                    Divider().frame(height: 18)

                    // Undo / Redo controls
                    HStack(spacing: 4) {
                        Button(action: {
                            viewModel.performUndo()
                        }) {
                            Image(systemName: "arrow.uturn.backward")
                                .foregroundColor(viewModel.canUndo ? .primary : Color.secondary.opacity(0.35))
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .disabled(!viewModel.canUndo)
                        .opacity(viewModel.canUndo ? 1.0 : 0.4)
                        .keyboardShortcut("z", modifiers: .command)
                        .help(Text(verbatim: viewModel.canUndo ? "Undo (⌘Z)" : "Nothing to undo"))

                        Button(action: {
                            viewModel.performRedo()
                        }) {
                            Image(systemName: "arrow.uturn.forward")
                                .foregroundColor(viewModel.canRedo ? .primary : Color.secondary.opacity(0.35))
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .disabled(!viewModel.canRedo)
                        .opacity(viewModel.canRedo ? 1.0 : 0.4)
                        .keyboardShortcut("z", modifiers: [.command, .shift])
                        .help(Text(verbatim: viewModel.canRedo ? "Redo (⇧⌘Z)" : "Nothing to redo"))
                    }
                }

                Spacer()

                // Workstation Switcher: View | Edit | Organize | Convert | E-Sign | Changes | More
                HStack(spacing: 2) {
                    toolbarTabButton(
                        title: "View",
                        icon: "eye",
                        isActive: viewModel.currentMode == .view && (!viewModel.showLeftDrawer || (viewModel.activeDrawerTab != .convert && viewModel.activeDrawerTab != .eSign && viewModel.activeDrawerTab != .edit && viewModel.activeDrawerTab != .changes)),
                        isUltraCompact: isTabsCompact
                    ) {
                        viewModel.deactivateDrawingMode()
                        viewModel.currentMode = .view
                        viewModel.showLeftDrawer = false
                    }

                    toolbarTabButton(
                        title: "Edit",
                        icon: "pencil.and.scribble",
                        isActive: viewModel.currentMode == .editText || (viewModel.showLeftDrawer && viewModel.activeDrawerTab == .edit),
                        isUltraCompact: isTabsCompact
                    ) {
                        viewModel.deactivateDrawingMode()
                        viewModel.currentMode = .editText
                        viewModel.activeDrawerTab = .edit
                        viewModel.showLeftDrawer = true
                    }

                    toolbarTabButton(
                        title: "Organize",
                        icon: "rectangle.split.3x3",
                        isActive: viewModel.currentMode == .organize,
                        isUltraCompact: isTabsCompact
                    ) {
                        viewModel.deactivateDrawingMode()
                        viewModel.currentMode = .organize
                        viewModel.showLeftDrawer = false
                    }

                    toolbarTabButton(
                        title: "Convert",
                        icon: "arrow.up.doc.fill",
                        isActive: viewModel.showLeftDrawer && viewModel.activeDrawerTab == .convert,
                        isUltraCompact: isTabsCompact
                    ) {
                        viewModel.deactivateDrawingMode()
                        viewModel.currentMode = .view
                        viewModel.activeDrawerTab = .convert
                        viewModel.showLeftDrawer = true
                    }

                    toolbarTabButton(
                        title: "E-Sign",
                        icon: "signature",
                        isActive: viewModel.showLeftDrawer && viewModel.activeDrawerTab == .eSign,
                        isUltraCompact: isTabsCompact
                    ) {
                        viewModel.deactivateDrawingMode()
                        viewModel.currentMode = .view
                        viewModel.activeDrawerTab = .eSign
                        viewModel.showLeftDrawer = true
                    }

                    // Changes Tab
                    toolbarTabButton(
                        title: "Changes",
                        icon: "clock.arrow.circlepath",
                        badge: viewModel.changeHistory.count + viewModel.undoneHistory.count,
                        isEnabled: !viewModel.changeHistory.isEmpty || !viewModel.undoneHistory.isEmpty,
                        isActive: viewModel.showLeftDrawer && viewModel.activeDrawerTab == .changes,
                        isUltraCompact: isTabsCompact
                    ) {
                        viewModel.deactivateDrawingMode()
                        if viewModel.showLeftDrawer && viewModel.activeDrawerTab == .changes {
                            viewModel.showLeftDrawer = false
                        } else {
                            viewModel.activeDrawerTab = .changes
                            viewModel.showLeftDrawer = true
                        }
                    }

                    Divider().frame(height: 14)

                    toolbarTabButton(
                        title: "More",
                        icon: "ellipsis.circle",
                        isActive: viewModel.showLeftDrawer && viewModel.activeDrawerTab == .allTools,
                        isUltraCompact: isTabsCompact
                    ) {
                        viewModel.deactivateDrawingMode()
                        if viewModel.showLeftDrawer && viewModel.activeDrawerTab == .allTools {
                            viewModel.showLeftDrawer = false
                        } else {
                            viewModel.activeDrawerTab = .allTools
                            viewModel.showLeftDrawer = true
                        }
                    }
                }
                .padding(3)
                .background(Color(NSColor.controlBackgroundColor))
                .cornerRadius(7)
                .fixedSize(horizontal: true, vertical: false)

                Spacer()

                // Right Action Controls: Print, Find, Full Screen & Inspector Toggle
                HStack(spacing: isUltraCompact ? 4 : 8) {
                    // Persistent Print Button
                    Button(action: {
                        viewModel.deactivateDrawingMode()
                        viewModel.printDocument()
                    }) {
                        HStack(spacing: 4) {
                            Image(systemName: "printer")
                                .font(.system(size: 11, weight: .medium))
                            if !isLabelsHidden {
                                Text("Print")
                                    .font(.system(size: 11, weight: .medium))
                            }
                        }
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .help(Text(verbatim: "Print Document (⌘P)"))

                    if !isUltraCompact {
                        // Persistent Find Button
                        Button(action: {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                viewModel.isSearching = true
                            }
                        }) {
                            HStack(spacing: 4) {
                                Image(systemName: "magnifyingglass")
                                    .font(.system(size: 11, weight: .medium))
                                if !isLabelsHidden {
                                    Text("Find")
                                        .font(.system(size: 11, weight: .medium))
                                }
                            }
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .keyboardShortcut("f", modifiers: .command)
                        .help(Text(verbatim: "Find in Document (⌘F)"))

                        Divider().frame(height: 18)
                    }

                    // Full Screen button
                    if viewModel.isFullViewMode {
                        Button(action: {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                viewModel.toggleFullViewMode()
                                if let win = NSApp.keyWindow ?? NSApplication.shared.windows.first(where: { $0.styleMask.contains(.fullScreen) }),
                                   win.styleMask.contains(.fullScreen) {
                                    win.toggleFullScreen(nil)
                                }
                            }
                        }) {
                            HStack(spacing: 4) {
                                Image(systemName: "arrow.down.right.and.arrow.up.left")
                                    .font(.system(size: 11, weight: .medium))
                                if !isUltraCompact {
                                    Text("Exit")
                                        .font(.system(size: 11, weight: .medium))
                                }
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                        .help(Text(verbatim: "Exit Full Screen (Esc)"))
                    } else {
                        Button(action: {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                viewModel.toggleFullViewMode()
                            }
                        }) {
                            Image(systemName: "arrow.up.left.and.arrow.down.right")
                                .font(.system(size: 11, weight: .medium))
                        }
                        .buttonStyle(.borderless)
                        .controlSize(.small)
                        .help(Text(verbatim: "Full Screen Mode (⌘L)"))
                    }

                    Divider().frame(height: 18)

                    // Inspector Toggle
                    Button(action: {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            viewModel.showInspector.toggle()
                        }
                    }) {
                        Image(systemName: "sidebar.right")
                            .foregroundColor(viewModel.showInspector ? .accentColor : .primary)
                    }
                    .help("Toggle Inspector Panel")
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .frame(width: w, alignment: .leading)
        }
        .frame(height: 44)
        .background(Color(NSColor.windowBackgroundColor))
    }

    private func toolbarTabButton(title: String, icon: String, badge: Int = 0, isEnabled: Bool = true, isActive: Bool, isUltraCompact: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 11))
                if !isUltraCompact {
                    Text(title)
                        .font(.system(size: 11, weight: isActive ? .semibold : .regular))
                        .fixedSize()
                }
                if badge > 0 {
                    Text("\(badge)")
                        .font(.system(size: 9, weight: .bold))
                        .padding(.horizontal, 3)
                        .padding(.vertical, 1)
                        .background(isActive ? Color.white.opacity(0.3) : Color.accentColor)
                        .foregroundColor(.white)
                        .clipShape(Capsule())
                }
            }
            .padding(.horizontal, isUltraCompact ? 6 : 8)
            .padding(.vertical, 4)
            .background(isActive ? Color.accentColor : Color.clear)
            .foregroundColor(isEnabled ? (isActive ? .white : .primary) : .secondary.opacity(0.4))
            .cornerRadius(5)
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .help(Text(verbatim: title))
    }
}

/// Secondary Contextual Toolbar shown in View mode (Directive 1: matching the Page Organize pattern)
public struct ViewSubToolbarView: View {
    @ObservedObject var viewModel: DocumentViewModel
    @AppStorage("emdoc_canvas_theme") private var canvasTheme: String = "system"
    @AppStorage("emdoc_canvas_custom_hex") private var canvasCustomHex: String = "#30343C"

    public init(viewModel: DocumentViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
            // History Back / Forward + Page Navigation Controls
            HStack(spacing: 4) {
                Button(action: { viewModel.navigateBack() }) {
                    Image(systemName: "arrow.backward")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(!viewModel.canNavigateBack)
                .help(Text(verbatim: "Navigate Back in History (⌘[)"))

                Button(action: { viewModel.navigateForward() }) {
                    Image(systemName: "arrow.forward")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(!viewModel.canNavigateForward)
                .help(Text(verbatim: "Navigate Forward in History (⌘])"))

                Divider().frame(height: 14)

                Button(action: { viewModel.firstPage() }) {
                    Image(systemName: "backward.end.fill")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(viewModel.currentPageIndex == 0)
                .help(Text(verbatim: "First Page"))

                Button(action: { viewModel.previousPage() }) {
                    Image(systemName: "chevron.left")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(viewModel.currentPageIndex == 0)
                .help(Text(verbatim: "Previous Page (Left Arrow)"))

                ToolbarPageJumpView(viewModel: viewModel)

                Button(action: { viewModel.nextPage() }) {
                    Image(systemName: "chevron.right")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(viewModel.currentPageIndex >= viewModel.pageCount - 1)
                .help(Text(verbatim: "Next Page (Right Arrow)"))

                Button(action: { viewModel.lastPage() }) {
                    Image(systemName: "forward.end.fill")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(viewModel.currentPageIndex >= viewModel.pageCount - 1)
                .help(Text(verbatim: "Last Page"))

                Button(action: {
                    viewModel.toggleBookmarkForCurrentPage()
                }) {
                    Image(systemName: viewModel.isPageBookmarked(viewModel.currentPageIndex) ? "bookmark.fill" : "bookmark")
                        .foregroundColor(viewModel.isPageBookmarked(viewModel.currentPageIndex) ? .red : .secondary)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .help(Text(verbatim: viewModel.isPageBookmarked(viewModel.currentPageIndex) ? "Remove Bookmark for Page \(viewModel.currentPageIndex + 1)" : "Bookmark Page \(viewModel.currentPageIndex + 1)"))
            }

            Divider().frame(height: 18)

            // Page Layout Selector (1 Page, 2 Pages, 4 Pages, Continuous)
            Menu {
                Button(action: { viewModel.pageLayoutMode = .single }) {
                    HStack {
                        Text("1 Page (Single)")
                        if viewModel.pageLayoutMode == .single { Image(systemName: "checkmark") }
                    }
                }
                Button(action: { viewModel.pageLayoutMode = .facing }) {
                    HStack {
                        Text("2 Pages (Facing)")
                        if viewModel.pageLayoutMode == .facing { Image(systemName: "checkmark") }
                    }
                }
                Button(action: { viewModel.pageLayoutMode = .quad }) {
                    HStack {
                        Text("4 Pages (Quad Grid)")
                        if viewModel.pageLayoutMode == .quad { Image(systemName: "checkmark") }
                    }
                }
                Button(action: { viewModel.pageLayoutMode = .continuous }) {
                    HStack {
                        Text("Continuous Scroll")
                        if viewModel.pageLayoutMode == .continuous { Image(systemName: "checkmark") }
                    }
                }
                Divider()
                Button(action: { viewModel.toggleContinuousMultiPage() }) {
                    HStack {
                        Text(viewModel.isContinuousMultiPage ? "Continuous Scrolling: ON" : "Continuous Scrolling: OFF")
                        Image(systemName: viewModel.isContinuousMultiPage ? "checkmark.circle.fill" : "circle")
                    }
                }
                Button(action: {
                    viewModel.pageLayoutMode = .facing
                    viewModel.showCoverPageInTwoUp.toggle()
                }) {
                    HStack {
                        Text(viewModel.showCoverPageInTwoUp ? "Show Cover Page in 2-Page View: ON" : "Show Cover Page in 2-Page View: OFF")
                        Image(systemName: viewModel.showCoverPageInTwoUp ? "checkmark.circle.fill" : "circle")
                    }
                }
                Divider()
                Button(action: { viewModel.toggleReadMode() }) {
                    HStack {
                        Text(viewModel.isReadModeActive ? "Distraction-Free Read Mode: ON (⌃⌘H)" : "Distraction-Free Read Mode (⌃⌘H)")
                        Image(systemName: viewModel.isReadModeActive ? "book.fill" : "book")
                    }
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: viewModel.pageLayoutMode.iconName)
                    Text(viewModel.pageLayoutMode.displayName)
                        .font(.system(size: 11, weight: .medium))
                    Image(systemName: "chevron.down")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundColor(.secondary)
                }
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(Color(NSColor.controlBackgroundColor))
                .cornerRadius(5)
            }
            .menuStyle(.borderlessButton)
            .help(Text(verbatim: "Page display layout: 1 page, 2 pages, 4 pages, or continuous"))

            // Continuous Scrolling Toggle Button for 2 & 4 page views
            if viewModel.pageLayoutMode == .facing || viewModel.pageLayoutMode == .quad {
                Button(action: {
                    withAnimation {
                        viewModel.toggleContinuousMultiPage()
                    }
                }) {
                    HStack(spacing: 3) {
                        Image(systemName: viewModel.isContinuousMultiPage ? "scroll.fill" : "scroll")
                            .font(.system(size: 10))
                        Text(viewModel.isContinuousMultiPage ? "Continuous: ON" : "Continuous: OFF")
                            .font(.system(size: 10, weight: .medium))
                    }
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(viewModel.isContinuousMultiPage ? Color.accentColor.opacity(0.18) : Color.gray.opacity(0.12))
                    .foregroundColor(viewModel.isContinuousMultiPage ? .accentColor : .secondary)
                    .cornerRadius(4)
                }
                .buttonStyle(.plain)
                .help(Text(verbatim: viewModel.isContinuousMultiPage ? "Continuous scrolling is ON. Click to disable." : "Continuous scrolling is OFF. Click to enable."))
            }

            Divider().frame(height: 18)

            // Directive 6: Keep zoom button only that has drop down options for +, - and percentage. Also enable.
            Menu {
                Button(action: { viewModel.zoomIn() }) {
                    Label("Zoom In (+)", systemImage: "plus.magnifyingglass")
                }
                .keyboardShortcut("=", modifiers: .command)

                Button(action: { viewModel.zoomOut() }) {
                    Label("Zoom Out (-)", systemImage: "minus.magnifyingglass")
                }
                .keyboardShortcut("-", modifiers: .command)

                Divider()

                Button(action: { viewModel.actualSize() }) {
                    HStack {
                        Text("Actual Size (100%)")
                        if abs(viewModel.zoomScale - 1.0) < 0.01 { Image(systemName: "checkmark") }
                    }
                }
                .keyboardShortcut("0", modifiers: .command)

                Button(action: { viewModel.fitToPage() }) {
                    HStack {
                        Text("Fit Entire Page")
                        Image(systemName: "aspectratio")
                    }
                }

                Button(action: { viewModel.fitToWidth() }) {
                    HStack {
                        Text("Fit Page Width")
                        Image(systemName: "arrow.left.and.right")
                    }
                }

                Divider()

                ForEach([0.25, 0.50, 0.75, 1.0, 1.25, 1.50, 2.0, 3.0, 4.0], id: \.self) { scale in
                    Button(action: { viewModel.setZoom(scale: scale) }) {
                        HStack {
                            Text("\(Int(scale * 100))%")
                            if abs(viewModel.zoomScale - scale) < 0.01 {
                                Image(systemName: "checkmark")
                            }
                        }
                    }
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 11))
                    Text("\(Int(viewModel.zoomScale * 100))%")
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    Image(systemName: "chevron.down")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundColor(.secondary)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Color(NSColor.controlBackgroundColor))
                .cornerRadius(5)
            }
            .menuStyle(.borderlessButton)
            .help(Text(verbatim: "Zoom Options (+, -, presets, fit)"))

            Divider().frame(height: 16)

            // Canvas Background Theme Menu
            Menu {
                Text("Canvas Background")
                Divider()
                ForEach(CanvasTheme.allCases) { theme in
                    Button(action: {
                        canvasTheme = theme.rawValue
                    }) {
                        if canvasTheme == theme.rawValue {
                            Label(theme.displayName, systemImage: "checkmark")
                        } else {
                            Text(theme.displayName)
                        }
                    }
                }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "circle.lefthalf.filled")
                        .font(.system(size: 11))
                    Text("Theme")
                        .font(.system(size: 11, weight: .medium))
                    Image(systemName: "chevron.down")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundColor(.secondary)
                }
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(Color(NSColor.controlBackgroundColor))
                .cornerRadius(5)
            }
            .menuStyle(.borderlessButton)
            .help(Text(verbatim: "Canvas Background Color Theme"))

            if canvasTheme == "custom" {
                ColorPicker("", selection: Binding(
                    get: { Color(hex: canvasCustomHex) ?? .blue },
                    set: { newColor in
                        if let nsColor = NSColor(newColor).usingColorSpace(.sRGB) {
                            let r = Int(nsColor.redComponent * 255)
                            let g = Int(nsColor.greenComponent * 255)
                            let b = Int(nsColor.blueComponent * 255)
                            canvasCustomHex = String(format: "#%02X%02X%02X", r, g, b)
                        }
                    }
                ))
                .labelsHidden()
                .frame(width: 22, height: 22)
                .help("Pick Custom Canvas Background Color")
            }

            // Page Reading Appearance Filter (Day, Smart Dark Night, Sepia, E-Ink, Eye Comfort)
            Menu {
                Text("Page Reading Mode (⌃⌘D)")
                Divider()
                ForEach(PageReadingFilter.allCases) { filter in
                    Button(action: {
                        viewModel.pageReadingFilter = filter
                    }) {
                        if viewModel.pageReadingFilter == filter {
                            Label(filter.displayName, systemImage: "checkmark")
                        } else {
                            Label(filter.displayName, systemImage: filter.iconName)
                        }
                    }
                }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: viewModel.pageReadingFilter.iconName)
                        .font(.system(size: 11))
                        .foregroundColor(viewModel.pageReadingFilter == .original ? .primary : .accentColor)
                    Text(viewModel.pageReadingFilter.shortName)
                        .font(.system(size: 11, weight: .medium))
                    Image(systemName: "chevron.down")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundColor(.secondary)
                }
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(viewModel.pageReadingFilter == .original ? Color(NSColor.controlBackgroundColor) : Color.accentColor.opacity(0.15))
                .cornerRadius(5)
            }
            .menuStyle(.borderlessButton)
            .help(Text(verbatim: "Page Reading Mode: Original, Smart Dark Night, Sepia, E-Ink (⌃⌘D)"))

            // Split View Toggle (⌃⌘S)
            Button(action: {
                withAnimation(.easeInOut(duration: 0.2)) {
                    viewModel.isSplitViewActive.toggle()
                }
            }) {
                HStack(spacing: 4) {
                    Image(systemName: "rectangle.split.2x1")
                        .font(.system(size: 11))
                    Text("Split")
                        .font(.system(size: 11, weight: .medium))
                }
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(viewModel.isSplitViewActive ? Color.accentColor.opacity(0.18) : Color(NSColor.controlBackgroundColor))
                .foregroundColor(viewModel.isSplitViewActive ? .accentColor : .primary)
                .cornerRadius(5)
            }
            .buttonStyle(.plain)
            .help(Text(verbatim: "Toggle Dual-Pane Split View (⌃⌘S)"))

            // Measure Tool Quick Toggle
            Button(action: {
                viewModel.isMeasureModeActive.toggle()
            }) {
                Image(systemName: "ruler")
                    .font(.system(size: 11))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 4)
                    .background(viewModel.isMeasureModeActive ? Color.pink.opacity(0.20) : Color(NSColor.controlBackgroundColor))
                    .foregroundColor(viewModel.isMeasureModeActive ? .pink : .primary)
                    .cornerRadius(5)
            }
            .buttonStyle(.plain)
            .help(Text(verbatim: "Measure Distance, Perimeter & Area"))

            // Read Out Loud TTS Button
            Button(action: {
                if EmDocReadAloudService.shared.isSpeaking {
                    EmDocReadAloudService.shared.stop()
                } else {
                    EmDocReadAloudService.shared.startReading(viewModel: viewModel)
                }
            }) {
                Image(systemName: EmDocReadAloudService.shared.isSpeaking ? "speaker.slash.fill" : "speaker.wave.2")
                    .font(.system(size: 11))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 4)
                    .background(EmDocReadAloudService.shared.isSpeaking ? Color.accentColor.opacity(0.20) : Color(NSColor.controlBackgroundColor))
                    .foregroundColor(EmDocReadAloudService.shared.isSpeaking ? .accentColor : .primary)
                    .cornerRadius(5)
            }
            .buttonStyle(.plain)
            .help(Text(verbatim: "Read Out Loud (Offline Text-to-Speech)"))

            Spacer()

            // In-Document Search Toggle Button
            Button(action: {
                withAnimation(.easeInOut(duration: 0.2)) {
                    viewModel.isSearching.toggle()
                }
            }) {
                HStack(spacing: 4) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 11))
                    Text("Find")
                        .font(.system(size: 11, weight: .medium))
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(viewModel.isSearching ? Color.accentColor.opacity(0.18) : Color.clear)
                .foregroundColor(viewModel.isSearching ? .accentColor : .primary)
                .cornerRadius(5)
            }
            .buttonStyle(.plain)
            .keyboardShortcut("f", modifiers: .command)
            .help(Text(verbatim: "Find in Document (⌘F)"))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 5)
        }
        .background(Color(NSColor.windowBackgroundColor).opacity(0.85))
    }
}

public struct ToolbarPageJumpView: View {
    @ObservedObject var viewModel: DocumentViewModel
    @State private var inputPage: String = "1"

    public init(viewModel: DocumentViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        HStack(spacing: 3) {
            TextField("", text: $inputPage)
                .textFieldStyle(.roundedBorder)
                .font(.system(size: 11, weight: .medium, design: .monospaced))
                .multilineTextAlignment(.center)
                .frame(width: 36)
                .onSubmit {
                    if let p = Int(inputPage), p >= 1 && p <= viewModel.pageCount {
                        viewModel.jumpToPage(index: p - 1)
                    } else {
                        inputPage = "\(viewModel.currentPageIndex + 1)"
                    }
                }
            Text("/ \(max(1, viewModel.pageCount))")
                .font(.system(size: 11, weight: .medium, design: .monospaced))
                .foregroundColor(.secondary)
        }
        .onAppear {
            inputPage = "\(viewModel.currentPageIndex + 1)"
        }
        .onChange(of: viewModel.currentPageIndex) { _, newIdx in
            inputPage = "\(newIdx + 1)"
        }
    }
}
#endif

#if os(macOS)
import SwiftUI
import AppKit
import PDFKit
import UniformTypeIdentifiers

public struct PrintDocumentSheetView: View {
    @ObservedObject var viewModel: DocumentViewModel
    @Binding var isPresented: Bool

    @State private var options = PrintOptions()
    @State private var previewPageIndex: Int = 0
    @State private var previewSheetIndex: Int = 0
    @State private var previewImage: NSImage? = nil
    @State private var isGeneratingPreview: Bool = false
    @State private var customRangeInput: String = "1"
    @State private var printStatusNotice: String? = nil
    @State private var previewDebounceWorkItem: DispatchWorkItem? = nil

    // Sidebar state
    @State private var showThumbnailSidebar: Bool = true

    // Printer detection
    @State private var availablePrinters: [String] = []
    @State private var selectedPrinterName: String = ""
    @State private var showNoPrinterAlert: Bool = false

    // Presets
    @State private var selectedPreset: String = "Default Settings"

    // Multi-page thumbnail selection in preview (like Apple Preview)
    @State private var selectedPagesInPreview: Set<Int> = []
    @State private var pageThumbnails: [Int: NSImage] = [:]

    // Collapsible sections
    @State private var isLayoutExpanded: Bool = true
    @State private var isPaperHandlingExpanded: Bool = true
    @State private var isQualityExpanded: Bool = true

    public init(viewModel: DocumentViewModel, isPresented: Binding<Bool>) {
        self.viewModel = viewModel
        self._isPresented = isPresented
    }

    private var totalPages: Int {
        viewModel.pdfKitDoc?.pageCount ?? viewModel.pageCount
    }

    private var targetPagesList: [Int] {
        var opt = options
        opt.customRangeString = customRangeInput
        opt.selectedPagesInPreview = selectedPagesInPreview
        return EmDocPrintEngine.resolveTargetPages(options: opt, totalPages: totalPages, currentPage: viewModel.currentPageIndex)
    }

    private var totalSheets: Int {
        let count = targetPagesList.count
        guard count > 0 else { return 1 }
        let k = options.pagesPerSheet.rawValue
        return max(1, Int(ceil(Double(count) / Double(k))))
    }

    public var body: some View {
        VStack(spacing: 0) {
            headerBar
            Divider()
            contentBody
            Divider()
            footerActions
        }
        .frame(minWidth: 960, idealWidth: 1080, maxWidth: 1350, minHeight: 680, idealHeight: 740, maxHeight: 920)
        .onAppear {
            initializeSettings()
        }
        .alert("No Printer Installed", isPresented: $showNoPrinterAlert) {
            Button("Save as PDF...") {
                saveAsConfiguredPdf()
            }
            Button("Open System Settings") {
                PDFPrintService.shared.openPrinterSettings()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("macOS requires at least one configured printer to send print jobs or display the print dialog.\n\nWould you like to export this configured document directly as a PDF, or open System Settings to add a printer?")
        }
    }

    // MARK: - Header Bar

    private var headerBar: some View {
        HStack {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(Color.accentColor.opacity(0.12))
                        .frame(width: 34, height: 34)
                    Image(systemName: "printer.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.accentColor)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text("Print Document")
                        .font(.system(size: 15, weight: .bold))
                    Text("Configure paper layout, multi-page imposition, page ranges, and printer output.")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }
            }

            Spacer()

            Button(action: { isPresented = false }) {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 18))
                    .foregroundColor(.secondary)
            }
            .buttonStyle(.plain)
            .help(Text(verbatim: "Close (Esc)"))
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(Color(NSColor.windowBackgroundColor))
    }

    // MARK: - Main Body (Optimized Two-Pane Studio + Inspector)

    private var contentBody: some View {
        HStack(spacing: 0) {
            // Left Studio: Collapsible Thumbnails + Large Interactive WYSIWYG Sheet Preview
            previewStudioArea
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(NSColor.underPageBackgroundColor))

            Divider()

            // Right Inspector: Generous 440pt width ensuring ZERO control truncation
            controlsColumn
                .frame(width: 440)
                .background(Color(NSColor.controlBackgroundColor))
        }
    }

    // MARK: - Preview Studio Area

    private var previewStudioArea: some View {
        HStack(spacing: 0) {
            // Optional Collapsible Thumbnail Drawer
            if showThumbnailSidebar {
                thumbnailDrawer
                    .frame(width: 165)
                    .background(Color(NSColor.windowBackgroundColor).opacity(0.6))
                    .transition(.move(edge: .leading).combined(with: .opacity))

                Divider()
            }

            // Interactive Active Sheet Canvas
            activeSheetCanvas
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    // MARK: - Thumbnail Drawer (Apple Preview Style)

    private var thumbnailDrawer: some View {
        VStack(spacing: 0) {
            // Top Selection Bar
            HStack(spacing: 6) {
                Button(action: {
                    selectedPagesInPreview = Set(0..<totalPages)
                    options.pageRangeMode = .selectionInPreview
                    schedulePreviewUpdate()
                }) {
                    Text("All")
                        .font(.system(size: 11, weight: .medium))
                }
                .buttonStyle(.bordered)
                .controlSize(.mini)

                Button(action: {
                    selectedPagesInPreview.removeAll()
                    options.pageRangeMode = .selectionInPreview
                    schedulePreviewUpdate()
                }) {
                    Text("None")
                        .font(.system(size: 11, weight: .medium))
                }
                .buttonStyle(.bordered)
                .controlSize(.mini)

                Spacer()

                Text("\(selectedPagesInPreview.count)/\(totalPages)")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.secondary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(Color(NSColor.windowBackgroundColor))

            Divider()

            // Vertically scrollable page thumbnails
            ScrollView {
                LazyVStack(spacing: 12) {
                    ForEach(0..<totalPages, id: \.self) { pageIdx in
                        thumbnailCard(for: pageIdx)
                    }
                }
                .padding(.vertical, 10)
                .padding(.horizontal, 8)
            }
        }
    }

    @ViewBuilder
    private func thumbnailCard(for pageIdx: Int) -> some View {
        let isSelected = selectedPagesInPreview.contains(pageIdx)
        let isFocused = (previewPageIndex == pageIdx)

        VStack(spacing: 4) {
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 6)
                    .fill(Color.white)
                    .shadow(color: Color.black.opacity(isFocused ? 0.30 : 0.12), radius: isFocused ? 5 : 2, x: 0, y: 1)
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .stroke(isFocused ? Color.accentColor : Color.gray.opacity(0.3), lineWidth: isFocused ? 2.5 : 1)
                    )

                if let thumb = pageThumbnails[pageIdx] {
                    Image(nsImage: thumb)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .padding(4)
                } else {
                    ProgressView()
                        .scaleEffect(0.6)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }

                // Checkbox Overlay in Upper Left
                Button(action: {
                    togglePageSelection(pageIdx)
                }) {
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 15))
                        .foregroundColor(isSelected ? .accentColor : .gray)
                        .background(Circle().fill(Color.white).padding(2))
                }
                .buttonStyle(.plain)
                .padding(6)
            }
            .frame(width: 115, height: 145)
            .contentShape(Rectangle())
            .onTapGesture {
                selectPageForPreview(pageIdx)
            }

            // Compact Page Number Pill
            Text("\(pageIdx + 1)")
                .font(.system(size: 10, weight: isFocused ? .bold : .medium))
                .foregroundColor(isFocused ? .accentColor : .secondary)
                .padding(.horizontal, 8)
                .padding(.vertical, 2)
                .background(
                    Capsule()
                        .fill(isFocused ? Color.accentColor.opacity(0.12) : Color.clear)
                )
        }
        .padding(.vertical, 2)
    }

    private func togglePageSelection(_ pageIdx: Int) {
        if selectedPagesInPreview.contains(pageIdx) {
            selectedPagesInPreview.remove(pageIdx)
        } else {
            selectedPagesInPreview.insert(pageIdx)
        }
        options.pageRangeMode = .selectionInPreview
        previewPageIndex = pageIdx
        schedulePreviewUpdate()
    }

    private func selectPageForPreview(_ pageIdx: Int) {
        previewPageIndex = pageIdx
        let k = options.pagesPerSheet.rawValue
        if let targetIdx = targetPagesList.firstIndex(of: pageIdx) {
            previewSheetIndex = targetIdx / k
        } else {
            previewSheetIndex = pageIdx / k
        }
        schedulePreviewUpdate()
    }

    // MARK: - Active Sheet Canvas

    private var activeSheetCanvas: some View {
        VStack(spacing: 0) {
            // Interactive Preview Toolbar
            previewToolbar
            Divider()

            // Main Photo-Realistic Sheet Display
            ZStack {
                Color(NSColor.underPageBackgroundColor)
                    .ignoresSafeArea()

                if isGeneratingPreview {
                    VStack(spacing: 12) {
                        ProgressView()
                            .scaleEffect(1.0)
                        Text("Rendering live preview...")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                    }
                } else if let img = previewImage {
                    Image(nsImage: img)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .padding(24)
                } else {
                    VStack(spacing: 8) {
                        Image(systemName: "doc.text")
                            .font(.system(size: 36))
                            .foregroundColor(.secondary)
                        Text("No pages selected for print")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(.secondary)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            Divider()

            // Bottom Status & Sheet Dimension Bar
            previewFooterBar
        }
    }

    // MARK: - Preview Toolbar

    private var previewToolbar: some View {
        HStack(spacing: 14) {
            // Sidebar Toggle Button
            Button(action: {
                withAnimation(.easeInOut(duration: 0.2)) {
                    showThumbnailSidebar.toggle()
                }
            }) {
                Image(systemName: "sidebar.left")
                    .font(.system(size: 13))
                    .foregroundColor(showThumbnailSidebar ? .accentColor : .secondary)
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .help(Text(verbatim: showThumbnailSidebar ? "Hide Thumbnails" : "Show Thumbnails"))

            Spacer()

            // Page / Sheet Stepper
            HStack(spacing: 8) {
                Button(action: {
                    stepSheet(by: -1)
                }) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 10, weight: .bold))
                }
                .buttonStyle(.bordered)
                .controlSize(.mini)
                .disabled(previewSheetIndex <= 0)

                if options.pagesPerSheet == .one {
                    Text("Page \(previewPageIndex + 1) of \(totalPages)")
                        .font(.system(size: 12, weight: .semibold))
                        .frame(minWidth: 90)
                } else {
                    Text("Sheet \(previewSheetIndex + 1) of \(totalSheets)")
                        .font(.system(size: 12, weight: .semibold))
                        .frame(minWidth: 90)
                }

                Button(action: {
                    stepSheet(by: 1)
                }) {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10, weight: .bold))
                }
                .buttonStyle(.bordered)
                .controlSize(.mini)
                .disabled(previewSheetIndex >= totalSheets - 1)
            }

            Spacer()

            // Quick Zoom / Orientation Indicator
            HStack(spacing: 4) {
                Image(systemName: options.orientationMode == .landscape ? "rectangle" : "rectangle.portrait")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                Text(options.orientationMode == .auto ? "Auto" : (options.orientationMode == .landscape ? "Landscape" : "Portrait"))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.secondary)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(Color(NSColor.windowBackgroundColor))
    }

    private func stepSheet(by delta: Int) {
        if options.pagesPerSheet == .one {
            let next = max(0, min(previewPageIndex + delta, totalPages - 1))
            previewPageIndex = next
            previewSheetIndex = next
        } else {
            let next = max(0, min(previewSheetIndex + delta, totalSheets - 1))
            previewSheetIndex = next
            let k = options.pagesPerSheet.rawValue
            if next * k < targetPagesList.count {
                previewPageIndex = targetPagesList[next * k]
            }
        }
        schedulePreviewUpdate()
    }

    // MARK: - Preview Footer Bar

    private var previewFooterBar: some View {
        let pSize = options.paperSize.sizeInPoints
        let isLandscape = (options.orientationMode == .landscape)
        let w = String(format: "%.1f", (isLandscape ? max(pSize.width, pSize.height) : min(pSize.width, pSize.height)) / 72.0)
        let h = String(format: "%.1f", (isLandscape ? min(pSize.width, pSize.height) : max(pSize.width, pSize.height)) / 72.0)

        return HStack(spacing: 12) {
            HStack(spacing: 6) {
                Image(systemName: "doc")
                    .font(.system(size: 10))
                Text("\(options.paperSize.rawValue) (\(w) × \(h) in)")
                    .font(.system(size: 11, weight: .medium))
            }

            Text("•").foregroundColor(.secondary)

            HStack(spacing: 4) {
                Circle()
                    .fill(options.colorMode == .grayscale ? Color.gray : Color.blue)
                    .frame(width: 7, height: 7)
                Text(options.colorMode == .grayscale ? "Black & White" : "Color")
                    .font(.system(size: 11, weight: .medium))
            }

            Text("•").foregroundColor(.secondary)

            Text("\(options.qualityDPI.rawValue) DPI")
                .font(.system(size: 11, weight: .medium))

            if options.pagesPerSheet != .one {
                Text("•").foregroundColor(.secondary)
                Text(options.pagesPerSheet.title)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.accentColor)
            }

            Spacer()

            Text("WYSIWYG Sheet Preview")
                .font(.system(size: 10))
                .foregroundColor(.secondary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
        .background(Color(NSColor.windowBackgroundColor))
    }

    // MARK: - Right Controls Column (Spacious 440pt)

    private var controlsColumn: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                // Section 1: Printer & Presets
                printerAndPresetsCard

                // Section 2: Page Range
                pageRangeCard

                // Section 3: Paper & Orientation
                paperAndOrientationCard

                // Section 4: Scaling & Sizing
                scalingAndSizingCard

                // Section 5: Layout & N-Up Imposition
                layoutAndImpositionCard

                // Section 6: Two-Sided & Paper Handling
                paperHandlingCard

                // Section 7: Quality, Color & Annotations
                publicationQualityCard
            }
            .padding(14)
        }
    }

    // MARK: - Section 1: Printer & Presets

    private var printerAndPresetsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("PRINTER & COPIES")
                .font(.system(size: 10, weight: .bold))
                .foregroundColor(.secondary)

            if availablePrinters.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundColor(.orange)
                        Text("No Printer Configured in macOS")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    Text("Use 'Save as PDF...' below to export, or add a printer in System Settings.")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)

                    HStack(spacing: 8) {
                        Button("Add Printer in System Settings...") {
                            PDFPrintService.shared.openPrinterSettings()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)

                        Button("Refresh") {
                            refreshPrinters()
                        }
                        .buttonStyle(.borderless)
                        .controlSize(.small)
                    }
                }
                .padding(10)
                .background(
                    RoundedRectangle(cornerRadius: 6)
                        .fill(Color.orange.opacity(0.08))
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.orange.opacity(0.25), lineWidth: 1))
                )
            } else {
                HStack {
                    Text("Printer:")
                        .font(.system(size: 12))
                        .frame(width: 80, alignment: .leading)
                    Picker("", selection: $selectedPrinterName) {
                        ForEach(availablePrinters, id: \.self) { printer in
                            Text(printer).tag(printer)
                        }
                    }
                    .labelsHidden()
                }

                HStack {
                    Text("Presets:")
                        .font(.system(size: 12))
                        .frame(width: 80, alignment: .leading)
                    Picker("", selection: $selectedPreset) {
                        Text("Default Settings").tag("Default Settings")
                        Text("Publication Proof (300 DPI B&W)").tag("Publication Proof")
                        Text("High Resolution Color (600 DPI)").tag("High Quality Color")
                        Text("Draft Economy (150 DPI)").tag("Draft Economy")
                    }
                    .labelsHidden()
                    .onChange(of: selectedPreset) { _, newPreset in
                        applyPreset(newPreset)
                    }
                }
            }

            // Copies and Collate Row (Spacious & Clean)
            HStack(spacing: 12) {
                Text("Copies:")
                    .font(.system(size: 12))
                    .frame(width: 80, alignment: .leading)

                Stepper("\(options.copies)", value: $options.copies, in: 1...99)
                    .frame(width: 95)

                Spacer()

                Toggle("Collate Copies", isOn: $options.collate)
                    .font(.system(size: 12))
                    .disabled(options.copies <= 1)
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color(NSColor.windowBackgroundColor)))
    }

    private func applyPreset(_ preset: String) {
        switch preset {
        case "Publication Proof":
            options.colorMode = .grayscale
            options.qualityDPI = .standard
            options.scalingMode = .fitPrintable
        case "High Quality Color":
            options.colorMode = .color
            options.qualityDPI = .highRes
            options.scalingMode = .fitPrintable
        case "Draft Economy":
            options.colorMode = .grayscale
            options.qualityDPI = .draft
            options.scalingMode = .fitPrintable
        default:
            options.colorMode = .color
            options.qualityDPI = .standard
            options.scalingMode = .fitPrintable
        }
        schedulePreviewUpdate()
    }

    // MARK: - Section 2: Page Range

    private var pageRangeCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("PAGE RANGE")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.secondary)
                Spacer()
                Text("Target: \(targetPagesList.count) page\(targetPagesList.count == 1 ? "" : "s")")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.accentColor)
            }

            VStack(alignment: .leading, spacing: 8) {
                // All Pages
                Button(action: {
                    options.pageRangeMode = .all
                    schedulePreviewUpdate()
                }) {
                    HStack(spacing: 8) {
                        Image(systemName: options.pageRangeMode == .all ? "largecircle.fill.circle" : "circle")
                            .foregroundColor(options.pageRangeMode == .all ? .accentColor : .secondary)
                        Text("All \(totalPages) Pages")
                            .font(.system(size: 12))
                    }
                }
                .buttonStyle(.plain)

                // Selection in Thumbnails
                Button(action: {
                    options.pageRangeMode = .selectionInPreview
                    schedulePreviewUpdate()
                }) {
                    HStack(spacing: 8) {
                        Image(systemName: options.pageRangeMode == .selectionInPreview ? "largecircle.fill.circle" : "circle")
                            .foregroundColor(options.pageRangeMode == .selectionInPreview ? .accentColor : .secondary)
                        Text("Selection in Thumbnails (\(selectedPagesInPreview.count) pages)")
                            .font(.system(size: 12))
                    }
                }
                .buttonStyle(.plain)

                // Range From / To
                HStack(spacing: 8) {
                    Button(action: {
                        options.pageRangeMode = .rangeFromTo
                        schedulePreviewUpdate()
                    }) {
                        HStack(spacing: 8) {
                            Image(systemName: options.pageRangeMode == .rangeFromTo ? "largecircle.fill.circle" : "circle")
                                .foregroundColor(options.pageRangeMode == .rangeFromTo ? .accentColor : .secondary)
                            Text("Range from")
                                .font(.system(size: 12))
                        }
                    }
                    .buttonStyle(.plain)

                    TextField("1", value: $options.rangeStart, formatter: NumberFormatter())
                        .frame(width: 46)
                        .textFieldStyle(.roundedBorder)
                        .disabled(options.pageRangeMode != .rangeFromTo)
                        .onChange(of: options.rangeStart) { _, _ in schedulePreviewUpdate() }

                    Text("to")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)

                    TextField("\(totalPages)", value: $options.rangeEnd, formatter: NumberFormatter())
                        .frame(width: 46)
                        .textFieldStyle(.roundedBorder)
                        .disabled(options.pageRangeMode != .rangeFromTo)
                        .onChange(of: options.rangeEnd) { _, _ in schedulePreviewUpdate() }
                }

                // Custom Range syntax
                HStack(spacing: 8) {
                    Button(action: {
                        options.pageRangeMode = .custom
                        schedulePreviewUpdate()
                    }) {
                        HStack(spacing: 8) {
                            Image(systemName: options.pageRangeMode == .custom ? "largecircle.fill.circle" : "circle")
                                .foregroundColor(options.pageRangeMode == .custom ? .accentColor : .secondary)
                            Text("Custom:")
                                .font(.system(size: 12))
                        }
                    }
                    .buttonStyle(.plain)

                    TextField("e.g. 1, 3-5, 8", text: $customRangeInput)
                        .textFieldStyle(.roundedBorder)
                        .disabled(options.pageRangeMode != .custom)
                        .onChange(of: customRangeInput) { _, newVal in
                            options.customRangeString = newVal
                            schedulePreviewUpdate()
                        }
                }

                // Odd / Even Quick Filter Chips
                HStack(spacing: 10) {
                    Button(action: {
                        options.pageRangeMode = .oddPages
                        schedulePreviewUpdate()
                    }) {
                        HStack(spacing: 5) {
                            Image(systemName: options.pageRangeMode == .oddPages ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 11))
                            Text("Odd Pages Only")
                                .font(.system(size: 11))
                        }
                    }
                    .buttonStyle(.plain)

                    Button(action: {
                        options.pageRangeMode = .evenPages
                        schedulePreviewUpdate()
                    }) {
                        HStack(spacing: 5) {
                            Image(systemName: options.pageRangeMode == .evenPages ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 11))
                            Text("Even Pages Only")
                                .font(.system(size: 11))
                        }
                    }
                    .buttonStyle(.plain)
                }
                .padding(.top, 2)
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color(NSColor.windowBackgroundColor)))
    }

    // MARK: - Section 3: Paper & Orientation

    private var paperAndOrientationCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("PAPER & ORIENTATION")
                .font(.system(size: 10, weight: .bold))
                .foregroundColor(.secondary)

            HStack {
                Text("Paper Size:")
                    .font(.system(size: 12))
                    .frame(width: 85, alignment: .leading)
                Picker("", selection: $options.paperSize) {
                    ForEach(PrintPaperSize.allCases) { size in
                        Text(size.rawValue).tag(size)
                    }
                }
                .labelsHidden()
                .onChange(of: options.paperSize) { _, _ in schedulePreviewUpdate() }
            }

            // Orientation Segmented Picker (Spacious, Zero Truncation!)
            HStack {
                Text("Orientation:")
                    .font(.system(size: 12))
                    .frame(width: 85, alignment: .leading)

                Picker("", selection: $options.orientationMode) {
                    Text("Auto-Rotate").tag(PrintOrientationMode.auto)
                    Text("Portrait").tag(PrintOrientationMode.portrait)
                    Text("Landscape").tag(PrintOrientationMode.landscape)
                }
                .pickerStyle(.segmented)
                .onChange(of: options.orientationMode) { _, _ in schedulePreviewUpdate() }
            }

            HStack(spacing: 16) {
                Toggle("Reverse Orientation (180°)", isOn: $options.reverseOrientation)
                    .font(.system(size: 11))
                    .onChange(of: options.reverseOrientation) { _, _ in schedulePreviewUpdate() }

                Toggle("Flip Horizontally", isOn: $options.flipHorizontally)
                    .font(.system(size: 11))
                    .onChange(of: options.flipHorizontally) { _, _ in schedulePreviewUpdate() }
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color(NSColor.windowBackgroundColor)))
    }

    // MARK: - Section 4: Scaling & Sizing

    private var scalingAndSizingCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("SCALING & SIZING")
                .font(.system(size: 10, weight: .bold))
                .foregroundColor(.secondary)

            Toggle("Auto Rotate to Fit Paper", isOn: $options.autoRotate)
                .font(.system(size: 12))
                .onChange(of: options.autoRotate) { _, _ in schedulePreviewUpdate() }

            Picker("Scaling Mode:", selection: $options.scalingMode) {
                ForEach(PrintScalingMode.allCases) { mode in
                    Text(mode.rawValue).tag(mode)
                }
            }
            .pickerStyle(.radioGroup)
            .onChange(of: options.scalingMode) { _, _ in schedulePreviewUpdate() }

            if options.scalingMode == .customPercent {
                HStack {
                    Text("Scale:")
                        .font(.system(size: 11))
                    Slider(value: $options.customScalePercent, in: 25...400, step: 5)
                        .onChange(of: options.customScalePercent) { _, _ in schedulePreviewUpdate() }
                    Text("\(Int(options.customScalePercent))%")
                        .font(.system(size: 11, weight: .semibold))
                        .frame(width: 44)
                }
                .padding(.leading, 16)
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color(NSColor.windowBackgroundColor)))
    }

    // MARK: - Section 5: Layout & Imposition (N-Up)

    private var layoutAndImpositionCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("LAYOUT & IMPOSITION (N-UP)")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.secondary)
                Spacer()
                Button(action: { isLayoutExpanded.toggle() }) {
                    Image(systemName: isLayoutExpanded ? "chevron.up" : "chevron.down")
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
            }

            if isLayoutExpanded {
                HStack {
                    Text("Pages per Sheet:")
                        .font(.system(size: 12))
                        .frame(width: 115, alignment: .leading)
                    Picker("", selection: $options.pagesPerSheet) {
                        ForEach(PagesPerSheetMode.allCases) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }
                    .labelsHidden()
                    .onChange(of: options.pagesPerSheet) { _, _ in
                        previewSheetIndex = 0
                        schedulePreviewUpdate()
                    }
                }

                if options.pagesPerSheet != .one {
                    HStack {
                        Text("Direction:")
                            .font(.system(size: 12))
                            .frame(width: 115, alignment: .leading)
                        Picker("", selection: $options.layoutDirection) {
                            ForEach(PrintLayoutDirection.allCases) { dir in
                                Text(dir.rawValue).tag(dir)
                            }
                        }
                        .labelsHidden()
                        .onChange(of: options.layoutDirection) { _, _ in schedulePreviewUpdate() }
                    }

                    HStack {
                        Text("Border:")
                            .font(.system(size: 12))
                            .frame(width: 115, alignment: .leading)
                        Picker("", selection: $options.borderMode) {
                            ForEach(PrintBorderMode.allCases) { border in
                                Text(border.rawValue).tag(border)
                            }
                        }
                        .labelsHidden()
                        .onChange(of: options.borderMode) { _, _ in schedulePreviewUpdate() }
                    }
                }
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color(NSColor.windowBackgroundColor)))
    }

    // MARK: - Section 6: Two-Sided & Paper Handling

    private var paperHandlingCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("TWO-SIDED & PAPER HANDLING")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.secondary)
                Spacer()
                Button(action: { isPaperHandlingExpanded.toggle() }) {
                    Image(systemName: isPaperHandlingExpanded ? "chevron.up" : "chevron.down")
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
            }

            if isPaperHandlingExpanded {
                HStack {
                    Text("Two-Sided (Duplex):")
                        .font(.system(size: 12))
                        .frame(width: 130, alignment: .leading)
                    Picker("", selection: $options.duplexMode) {
                        ForEach(PrintDuplexMode.allCases) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }
                    .labelsHidden()
                }

                HStack {
                    Text("Sheet Order:")
                        .font(.system(size: 12))
                        .frame(width: 130, alignment: .leading)
                    Picker("", selection: $options.sheetOrder) {
                        ForEach(SheetOrderMode.allCases) { order in
                            Text(order.rawValue).tag(order)
                        }
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: options.sheetOrder) { _, _ in schedulePreviewUpdate() }
                }
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color(NSColor.windowBackgroundColor)))
    }

    // MARK: - Section 7: Quality, Color & Annotations

    private var publicationQualityCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("COLOR, QUALITY & MARKUPS")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.secondary)
                Spacer()
                Button(action: { isQualityExpanded.toggle() }) {
                    Image(systemName: isQualityExpanded ? "chevron.up" : "chevron.down")
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
            }

            if isQualityExpanded {
                HStack {
                    Text("Color Mode:")
                        .font(.system(size: 12))
                        .frame(width: 95, alignment: .leading)
                    Picker("", selection: $options.colorMode) {
                        ForEach(PrintColorMode.allCases) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: options.colorMode) { _, _ in schedulePreviewUpdate() }
                }

                HStack {
                    Text("Resolution:")
                        .font(.system(size: 12))
                        .frame(width: 95, alignment: .leading)
                    Picker("", selection: $options.qualityDPI) {
                        ForEach(PrintQualityDPI.allCases) { dpi in
                            Text(dpi.title).tag(dpi)
                        }
                    }
                    .labelsHidden()
                    .onChange(of: options.qualityDPI) { _, _ in schedulePreviewUpdate() }
                }

                Toggle("Print with Annotations & Markups", isOn: $options.includeAnnotations)
                    .font(.system(size: 12))
                    .onChange(of: options.includeAnnotations) { _, _ in schedulePreviewUpdate() }
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color(NSColor.windowBackgroundColor)))
    }

    // MARK: - Footer Actions

    private var footerActions: some View {
        HStack {
            Button(action: {
                saveAsConfiguredPdf()
            }) {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.down.doc.fill")
                        .foregroundColor(.accentColor)
                    Text("Save as PDF...")
                }
            }
            .buttonStyle(.bordered)
            .controlSize(.regular)

            Spacer()

            Button("Cancel") {
                isPresented = false
            }
            .keyboardShortcut(.cancelAction)

            Button(action: {
                executeQuickPrint()
            }) {
                HStack(spacing: 5) {
                    Image(systemName: "printer")
                    Text("Quick Print")
                }
            }
            .buttonStyle(.bordered)
            .controlSize(.regular)

            Button(action: {
                executePrintWithDialog()
            }) {
                HStack(spacing: 5) {
                    Image(systemName: "printer.fill")
                    Text("Print with Dialog...")
                }
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.regular)
            .keyboardShortcut(.defaultAction)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(Color(NSColor.windowBackgroundColor))
    }

    // MARK: - Operations & Preview Management

    private func initializeSettings() {
        refreshPrinters()

        // Initialize multi-page selection with all pages
        selectedPagesInPreview = Set(0..<totalPages)
        options.selectedPagesInPreview = selectedPagesInPreview
        previewPageIndex = min(viewModel.currentPageIndex, max(0, totalPages - 1))
        options.rangeEnd = totalPages

        let k = options.pagesPerSheet.rawValue
        previewSheetIndex = previewPageIndex / k

        // Asynchronously render all page thumbnails for sidebar
        loadThumbnailsInBackground()

        // Render initial active sheet preview
        schedulePreviewUpdate()
    }

    private func refreshPrinters() {
        availablePrinters = PDFPrintService.shared.installedPrinterNames
        if let defaultP = PDFPrintService.shared.defaultPrinterName, availablePrinters.contains(defaultP) {
            selectedPrinterName = defaultP
        } else if let firstP = availablePrinters.first {
            selectedPrinterName = firstP
        } else {
            selectedPrinterName = ""
        }
    }

    private func loadThumbnailsInBackground() {
        guard let doc = viewModel.pdfKitDoc else { return }
        let count = doc.pageCount

        DispatchQueue.global(qos: .userInitiated).async {
            for i in 0..<count {
                guard let page = doc.page(at: i) else { continue }
                let thumb = page.thumbnail(of: CGSize(width: 140, height: 180), for: .cropBox)
                DispatchQueue.main.async {
                    pageThumbnails[i] = thumb
                }
            }
        }
    }

    private func schedulePreviewUpdate() {
        previewDebounceWorkItem?.cancel()
        let workItem = DispatchWorkItem {
            updatePreview()
        }
        previewDebounceWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08, execute: workItem)
    }

    private func updatePreview() {
        guard let doc = viewModel.pdfKitDoc, doc.pageCount > 0 else {
            previewImage = nil
            return
        }

        let targetPages = targetPagesList
        guard !targetPages.isEmpty else {
            previewImage = nil
            return
        }

        isGeneratingPreview = true
        var currentOptions = options
        currentOptions.customRangeString = customRangeInput
        currentOptions.selectedPagesInPreview = selectedPagesInPreview

        let sheetIdx = previewSheetIndex

        DispatchQueue.global(qos: .userInteractive).async {
            let rendered = EmDocPrintEngine.renderSheetPreview(
                from: doc,
                sheetIndex: sheetIdx,
                targetPages: targetPages,
                options: currentOptions,
                targetWidth: 420
            )
            DispatchQueue.main.async {
                self.previewImage = rendered
                self.isGeneratingPreview = false
            }
        }
    }

    // MARK: - Save as PDF...

    private func saveAsConfiguredPdf() {
        guard let doc = viewModel.pdfKitDoc, doc.pageCount > 0 else { return }
        viewModel.bakeAllActiveOverlays()

        var currentOptions = options
        currentOptions.customRangeString = customRangeInput
        currentOptions.selectedPagesInPreview = selectedPagesInPreview

        guard let (printableDoc, _) = EmDocPrintEngine.generatePrintableDocument(
            from: doc,
            options: currentOptions,
            currentPageIndex: viewModel.currentPageIndex
        ) else { return }

        let panel = NSSavePanel()
        panel.title = "Save Configured Document as PDF"
        let baseName = viewModel.currentUrl?.deletingPathExtension().lastPathComponent ?? "Document"
        panel.nameFieldStringValue = "\(baseName)_PrintReady.pdf"
        panel.allowedContentTypes = [UTType.pdf]
        panel.canCreateDirectories = true

        panel.begin { response in
            if response == .OK, let targetUrl = panel.url {
                printableDoc.write(to: targetUrl)
                isPresented = false
            }
        }
    }

    // MARK: - Quick Print & Print with Dialog

    private func executeQuickPrint() {
        guard PDFPrintService.shared.hasInstalledPrinters else {
            showNoPrinterAlert = true
            return
        }
        startPrintOperation(showsDialog: false)
    }

    private func executePrintWithDialog() {
        guard PDFPrintService.shared.hasInstalledPrinters else {
            showNoPrinterAlert = true
            return
        }
        startPrintOperation(showsDialog: true)
    }

    private func startPrintOperation(showsDialog: Bool) {
        guard let doc = viewModel.pdfKitDoc, doc.pageCount > 0 else { return }
        viewModel.bakeAllActiveOverlays()

        var currentOptions = options
        currentOptions.customRangeString = customRangeInput
        currentOptions.selectedPagesInPreview = selectedPagesInPreview

        guard let (printableDoc, printInfo) = EmDocPrintEngine.generatePrintableDocument(
            from: doc,
            options: currentOptions,
            currentPageIndex: viewModel.currentPageIndex
        ) else { return }

        if !selectedPrinterName.isEmpty, let printer = NSPrinter(name: selectedPrinterName) {
            printInfo.printer = printer
        }

        isPresented = false

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            let autoRotate = (currentOptions.orientationMode == .auto || currentOptions.autoRotate)
            guard let printOp = printableDoc.printOperation(
                for: printInfo,
                scalingMode: currentOptions.scalingMode.pdfKitScale,
                autoRotate: autoRotate
            ) else { return }

            printOp.showsPrintPanel = showsDialog
            printOp.showsProgressPanel = true

            if let win = NSApp.keyWindow ?? NSApp.mainWindow, win.attachedSheet == nil {
                printOp.runModal(for: win, delegate: nil, didRun: nil, contextInfo: nil)
            } else {
                _ = printOp.run()
            }
        }
    }
}
#endif

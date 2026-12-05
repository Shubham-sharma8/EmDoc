import SwiftUI
import AppKit
import PDFKit
import UniformTypeIdentifiers

// MARK: - 1. Enhance Scanned PDF Sheet View (CoreImage Adaptive Cleanup)
public struct EnhanceScanSheetView: View {
    @ObservedObject public var viewModel: DocumentViewModel
    @Binding public var isPresented: Bool

    @State private var config = ScanEnhancementConfiguration()
    @State private var originalPreview: NSImage? = nil
    @State private var enhancedPreview: NSImage? = nil
    @State private var isRenderingPreview: Bool = false

    public init(viewModel: DocumentViewModel, isPresented: Binding<Bool>) {
        self.viewModel = viewModel
        self._isPresented = isPresented
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Image(systemName: "wand.and.stars")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(.accentColor)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Enhance Scanned Document")
                        .font(.headline)
                    Text("Whiten paper backgrounds, remove shadows/noise, and sharpen text completely offline.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                Spacer()
            }

            Divider()

            // Side-by-Side Before & After Preview
            HStack(spacing: 14) {
                VStack(spacing: 6) {
                    Text("ORIGINAL (PAGE \(viewModel.currentPageIndex + 1))")
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundColor(.secondary)
                    ZStack {
                        RoundedRectangle(cornerRadius: 8)
                            .fill(Color(NSColor.controlBackgroundColor))
                        if let orig = originalPreview {
                            Image(nsImage: orig)
                                .resizable()
                                .scaledToFit()
                                .padding(8)
                        } else {
                            ProgressView().controlSize(.small)
                        }
                    }
                    .frame(height: 190)
                }

                VStack(spacing: 6) {
                    HStack(spacing: 4) {
                        Text("ENHANCED PREVIEW")
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundColor(.accentColor)
                        if isRenderingPreview {
                            ProgressView().controlSize(.mini)
                        }
                    }
                    ZStack {
                        RoundedRectangle(cornerRadius: 8)
                            .fill(Color(NSColor.controlBackgroundColor))
                        if let enh = enhancedPreview {
                            Image(nsImage: enh)
                                .resizable()
                                .scaledToFit()
                                .padding(8)
                        } else {
                            ProgressView().controlSize(.small)
                        }
                    }
                    .frame(height: 190)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(Color.accentColor.opacity(0.45), lineWidth: 1.5)
                    )
                }
            }

            Picker("Output Mode:", selection: $config.mode) {
                ForEach(ScanColorFilterMode.allCases) { m in
                    Text(m.rawValue).tag(m)
                }
            }
            .pickerStyle(.segmented)
            .onChange(of: config.mode) { _, _ in refreshPreview() }

            Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 8) {
                GridRow {
                    Text("Whiten Background: \(Int(config.backgroundWhitenLevel * 100))%")
                        .font(.caption)
                        .frame(width: 165, alignment: .leading)
                    Slider(value: $config.backgroundWhitenLevel, in: 0.0...1.0)
                        .onChange(of: config.backgroundWhitenLevel) { _, _ in refreshPreview() }
                }
                GridRow {
                    Text("Contrast Boost: \(String(format: "%.2fx", config.contrastBoost))")
                        .font(.caption)
                        .frame(width: 165, alignment: .leading)
                    Slider(value: $config.contrastBoost, in: 0.85...2.1)
                        .onChange(of: config.contrastBoost) { _, _ in refreshPreview() }
                }
                GridRow {
                    Text("Text Sharpness: \(Int(config.sharpness * 100))%")
                        .font(.caption)
                        .frame(width: 165, alignment: .leading)
                    Slider(value: $config.sharpness, in: 0.0...1.4)
                        .onChange(of: config.sharpness) { _, _ in refreshPreview() }
                }
            }

            HStack {
                Toggle("Despeckle & Reduce Scanner Noise", isOn: $config.despeckleNoise)
                    .font(.caption)
                    .onChange(of: config.despeckleNoise) { _, _ in refreshPreview() }
                Spacer()
                Button("Reset Defaults") {
                    config = ScanEnhancementConfiguration()
                    refreshPreview()
                }
                .buttonStyle(.bordered)
                .controlSize(.mini)
            }

            Picker("Apply To:", selection: $config.applyScope) {
                Text("Current Page (Page \(viewModel.currentPageIndex + 1))").tag(0)
                Text("Selected Pages (\(viewModel.selectedPageIndices.count))").tag(1)
                Text("All Pages (\(viewModel.pageCount))").tag(2)
            }
            .pickerStyle(.segmented)

            Divider()

            HStack {
                Button("Cancel") {
                    isPresented = false
                }
                Spacer()
                Button("Enhance Document") {
                    viewModel.enhanceScannedPages(config: config)
                    isPresented = false
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(20)
        .frame(width: 560)
        .onAppear {
            loadOriginalAndRefresh()
        }
    }

    private func loadOriginalAndRefresh() {
        if let p = viewModel.pdfKitDoc?.page(at: viewModel.currentPageIndex) {
            originalPreview = p.thumbnail(of: NSSize(width: 300, height: 390), for: .cropBox)
        }
        refreshPreview()
    }

    private func refreshPreview() {
        guard let page = viewModel.pdfKitDoc?.page(at: viewModel.currentPageIndex) else { return }
        let snapConfig = config
        isRenderingPreview = true
        Task.detached(priority: .userInitiated) {
            let img = DocumentViewModel.renderEnhancedScanImage(page: page, config: snapConfig, dpi: 96.0)
            await MainActor.run {
                self.enhancedPreview = img
                self.isRenderingPreview = false
            }
        }
    }
}

// MARK: - 2. Precision Measurement & Scale Calibration Studio
public struct MeasureCalibrationSheetView: View {
    @ObservedObject public var viewModel: DocumentViewModel
    @Binding public var isPresented: Bool

    @State private var customRatioText: String = "1.0"

    public init(viewModel: DocumentViewModel, isPresented: Binding<Bool>) {
        self.viewModel = viewModel
        self._isPresented = isPresented
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Image(systemName: "ruler.fill")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(.pink)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Measure & Scale Calibration")
                        .font(.headline)
                    Text("Measure distance, perimeter, and area on technical drawings, floorplans, and layouts.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                Spacer()
            }

            Divider()

            HStack(spacing: 16) {
                Picker("Measurement Tool:", selection: $viewModel.activeMeasureKind) {
                    ForEach(MeasurementKind.allCases) { k in
                        Label(k.rawValue, systemImage: k.iconName).tag(k)
                    }
                }
                .pickerStyle(.segmented)
            }

            HStack(spacing: 14) {
                Picker("Display Unit:", selection: $viewModel.measurementScaleConfig.displayUnit) {
                    ForEach(MeasurementUnit.allCases) { u in
                        Text(u.displayName).tag(u)
                    }
                }
                .onChange(of: viewModel.measurementScaleConfig.displayUnit) { _, _ in
                    viewModel.recalculateAllMeasurementLabels()
                }

                HStack(spacing: 6) {
                    Text("Scale Ratio (1 : X):")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    TextField("1.0", text: $customRatioText)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 72)
                        .onSubmit { applyRatio() }
                    Button("Set") { applyRatio() }
                        .controlSize(.small)
                }
            }

            // Architectural & Engineering Quick Presets
            HStack(spacing: 6) {
                Text("Scale Presets:")
                    .font(.caption)
                    .foregroundColor(.secondary)
                scalePresetPill("1:1 Paper", unit: .inches, ratio: 1.0)
                scalePresetPill("Metric mm (1:1)", unit: .millimeters, ratio: 1.0)
                scalePresetPill("1:50 Plan", unit: .meters, ratio: 50.0)
                scalePresetPill("1:100 Plan", unit: .meters, ratio: 100.0)
                scalePresetPill("1/4\" = 1 ft (1:48)", unit: .feet, ratio: 48.0)
            }

            Divider()

            HStack {
                Text("RECORDED MEASUREMENTS (\(viewModel.activeMeasurements.count))")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.secondary)
                Spacer()
                if !viewModel.activeMeasurements.isEmpty {
                    Button("Copy CSV") {
                        var csv = "Page,Type,Value\n"
                        for m in viewModel.activeMeasurements {
                            csv += "\(m.pageIndex + 1),\(m.kind.rawValue),\"\(m.label)\"\n"
                        }
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(csv, forType: .string)
                        viewModel.saveStatusMessage = "Copied \(viewModel.activeMeasurements.count) measurement(s) as CSV."
                    }
                    .controlSize(.mini)

                    Button("Clear All") {
                        viewModel.clearAllMeasurements()
                    }
                    .controlSize(.mini)
                    .foregroundColor(.red)
                }
            }

            if viewModel.activeMeasurements.isEmpty {
                Text("No measurements yet. Click 'Start Measuring on Canvas' below, then drag across any two points on the PDF page.")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .padding(.vertical, 18)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .background(Color(NSColor.controlBackgroundColor))
                    .cornerRadius(8)
            } else {
                ScrollView {
                    LazyVStack(spacing: 5) {
                        ForEach(viewModel.activeMeasurements) { item in
                            HStack {
                                Image(systemName: item.kind.iconName)
                                    .foregroundColor(.pink)
                                    .frame(width: 18)
                                Text("Page \(item.pageIndex + 1)")
                                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                Text("• \(item.kind.rawValue)")
                                    .font(.system(size: 11))
                                    .foregroundColor(.secondary)
                                Spacer()
                                Text(item.label)
                                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                                Button(action: {
                                    viewModel.jumpToPage(index: item.pageIndex)
                                }) {
                                    Text("Jump")
                                        .font(.system(size: 10))
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.mini)
                                Button(action: {
                                    viewModel.removeMeasurement(id: item.id)
                                }) {
                                    Image(systemName: "trash")
                                        .font(.system(size: 10))
                                        .foregroundColor(.red)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Color(NSColor.controlBackgroundColor))
                            .cornerRadius(6)
                        }
                    }
                }
                .frame(height: 150)
            }

            Divider()

            HStack {
                Button("Close") {
                    isPresented = false
                }
                Spacer()
                Button(viewModel.isMeasureModeActive ? "Stop Measuring Mode" : "Start Measuring on Canvas") {
                    viewModel.isMeasureModeActive.toggle()
                    if viewModel.isMeasureModeActive {
                        viewModel.currentMode = .view
                        viewModel.activeCanvasTool = .pointer
                        viewModel.saveStatusMessage = "Measure Mode (\(viewModel.activeMeasureKind.rawValue)): Drag on page to measure."
                    }
                    isPresented = false
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(20)
        .frame(width: 560)
        .onAppear {
            customRatioText = String(format: "%.2f", viewModel.measurementScaleConfig.drawingScaleRatio)
        }
    }

    private func applyRatio() {
        if let val = Double(customRatioText.trimmingCharacters(in: .whitespaces)), val > 0 {
            viewModel.measurementScaleConfig.drawingScaleRatio = val
            viewModel.recalculateAllMeasurementLabels()
        }
    }

    private func scalePresetPill(_ title: String, unit: MeasurementUnit, ratio: Double) -> some View {
        Button(title) {
            viewModel.measurementScaleConfig.displayUnit = unit
            viewModel.measurementScaleConfig.drawingScaleRatio = ratio
            viewModel.measurementScaleConfig.presetLabel = title
            customRatioText = String(format: "%.1f", ratio)
            viewModel.recalculateAllMeasurementLabels()
        }
        .buttonStyle(.bordered)
        .controlSize(.mini)
    }
}

// MARK: - 3. Custom Page Labels Sheet View (Roman i, ii, iii / A-1, A-2)
public struct PageLabelsSheetView: View {
    @ObservedObject public var viewModel: DocumentViewModel
    @Binding public var isPresented: Bool

    @State private var style: PageLabelNumberingStyle = .romanLower
    @State private var prefix: String = ""
    @State private var startNumber: Int = 1
    @State private var fromPage: Int = 1
    @State private var toPage: Int = 1

    public init(viewModel: DocumentViewModel, isPresented: Binding<Bool>) {
        self.viewModel = viewModel
        self._isPresented = isPresented
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Image(systemName: "tag.fill")
                    .font(.system(size: 18))
                    .foregroundColor(.accentColor)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Custom Page Numbering & Labels")
                        .font(.headline)
                    Text("Assign front-matter Roman numerals (i, ii, iii) or custom section labels (A-1, A-2).")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                Spacer()
            }

            Divider()

            Picker("Numbering Style:", selection: $style) {
                ForEach(PageLabelNumberingStyle.allCases) { s in
                    Text(s.rawValue).tag(s)
                }
            }

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Section Prefix (Optional)").font(.caption).foregroundColor(.secondary)
                    TextField("e.g. App-", text: $prefix).textFieldStyle(.roundedBorder)
                }
                Stepper("Start At: \(startNumber)", value: $startNumber, in: 1...9999)
            }

            HStack(spacing: 16) {
                Stepper("From Page: \(fromPage)", value: $fromPage, in: 1...max(1, viewModel.pageCount))
                Stepper("To Page: \(toPage)", value: $toPage, in: max(1, fromPage)...max(1, viewModel.pageCount))
            }

            HStack {
                Text("Preview Sequence:")
                    .font(.caption)
                    .foregroundColor(.secondary)
                let p1 = "\(prefix)\(style.format(number: startNumber))"
                let p2 = "\(prefix)\(style.format(number: startNumber + 1))"
                let p3 = "\(prefix)\(style.format(number: startNumber + 2))"
                Text("\(p1), \(p2), \(p3)…")
                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                    .foregroundColor(.accentColor)
                Spacer()
            }
            .padding(10)
            .background(Color(NSColor.controlBackgroundColor))
            .cornerRadius(6)

            Divider()

            HStack {
                if !viewModel.customPageLabels.isEmpty {
                    Button("Reset Labels") {
                        viewModel.customPageLabels.removeAll()
                        isPresented = false
                    }
                    .foregroundColor(.red)
                }
                Spacer()
                Button("Cancel") { isPresented = false }
                Button("Apply Page Labels") {
                    viewModel.applyCustomPageLabels(
                        style: style,
                        prefix: prefix,
                        startNumber: startNumber,
                        fromPageOneBased: fromPage,
                        toPageOneBased: max(fromPage, toPage)
                    )
                    isPresented = false
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(20)
        .frame(width: 460)
        .onAppear {
            fromPage = 1
            toPage = max(1, min(4, viewModel.pageCount))
        }
    }
}

// MARK: - 4. Verifiable Redaction Integrity Audit & Burn-In Export Modal
public struct RedactionVerificationModalView: View {
    @ObservedObject public var viewModel: DocumentViewModel
    @Binding public var isPresented: Bool

    @State private var verifyPhrase: String = ""
    @State private var auditResult: RedactionAuditResult? = nil

    public init(viewModel: DocumentViewModel, isPresented: Binding<Bool>) {
        self.viewModel = viewModel
        self._isPresented = isPresented
    }

    public var body: some View {
        let report = auditResult ?? viewModel.runRedactionVerificationAudit(sensitivePhrase: verifyPhrase)

        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Image(systemName: "checkmark.shield.fill")
                    .font(.system(size: 20))
                    .foregroundColor(report.isCleanlyVerified ? .green : .orange)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Redaction & Privacy Verification Audit")
                        .font(.headline)
                    Text("Prove sensitive underlying text & metadata are permanently destroyed before sharing.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                Spacer()
            }

            Divider()

            HStack(spacing: 8) {
                TextField("Optional: Test-search a sensitive word/SSN to verify 0 matches remain…", text: $verifyPhrase)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit {
                        auditResult = viewModel.runRedactionVerificationAudit(sensitivePhrase: verifyPhrase)
                    }
                Button("Run Audit") {
                    auditResult = viewModel.runRedactionVerificationAudit(sensitivePhrase: verifyPhrase)
                }
                .buttonStyle(.bordered)
            }

            VStack(alignment: .leading, spacing: 8) {
                ForEach(report.summaryDetails, id: \.self) { line in
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: line.contains("⚠️") ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                            .foregroundColor(line.contains("⚠️") ? .orange : .green)
                            .font(.system(size: 12))
                        Text(line)
                            .font(.system(size: 11.5))
                    }
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(NSColor.controlBackgroundColor))
            .cornerRadius(8)

            Text("Burn-In Redacted Export rasterizes redacted pages at 220 DPI and scrubs all PDF metadata so zero hidden glyphs, selectable text, or author history can ever be recovered in any external app.")
                .font(.system(size: 10.5))
                .foregroundColor(.secondary)

            Divider()

            HStack {
                Button("Close") { isPresented = false }
                Spacer()
                Button("Save Verified Redacted Copy As…") {
                    let panel = NSSavePanel()
                    panel.allowedContentTypes = [.pdf]
                    let base = viewModel.currentUrl?.deletingPathExtension().lastPathComponent ?? "Document"
                    panel.nameFieldStringValue = "\(base)_Redacted_Verified.pdf"
                    panel.prompt = "Export Verified Redacted Copy"
                    if panel.runModal() == .OK, let dest = panel.url {
                        _ = viewModel.exportVerifiedRedactedCopy(to: dest)
                        isPresented = false
                    }
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(20)
        .frame(width: 540)
    }
}

// MARK: - 5. What's New in EmDoc 2.0 Showcase Modal
public struct WhatsNewInV2ModalView: View {
    @Binding public var isPresented: Bool

    public init(isPresented: Binding<Bool>) {
        self._isPresented = isPresented
    }

    private let highlights: [(String, String, String, Color)] = [
        ("moon.stars.fill", "Content-Aware Night, Sepia & E-Ink Reading Modes", "Read comfortably at night (⌃⌘D) — inverts white paper while preserving natural colors of photos & charts.", .indigo),
        ("rectangle.split.2x1.fill", "Dual-Pane Split View Workstation & Pixel Diff Compare", "Reference two pages of the same PDF side-by-side (⌃⌘S) or visually highlight exact pixel changes between two PDFs.", .purple),
        ("wand.and.stars", "Enhance Scanned PDFs & Auto-Crop White Margins", "Whiten gray camera scans, boost contrast, despeckle noise, and auto-trim wasted margins in 1 click.", .blue),
        ("ruler.fill", "Precision Distance, Perimeter & Area Measurement", "Calibrated architectural & metric ruler tools directly on the PDF canvas with CSV export.", .pink),
        ("arrow.triangle.2.circlepath.doc.on.clipboard", "Live External File Watcher & Per-File Memory", "Automatically remembers your exact page & zoom per PDF, and reloads LaTeX/Typst rebuilds without jumping to page 1.", .teal),
        ("menubar.dock.rectangle", "macOS Menu Bar Quick-Drop Extension & Markdown Export", "Drop PDFs into the Menu Bar icon to compress, merge, OCR, flatten, or export clean de-hyphenated Markdown (⇧⌘M).", .orange)
    ]

    public var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(LinearGradient(colors: [.blue, .purple], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: 46, height: 46)
                    Text("2.0")
                        .font(.system(size: 18, weight: .heavy, design: .rounded))
                        .foregroundColor(.white)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("Welcome to EmDoc 2.0")
                        .font(.system(size: 19, weight: .bold))
                    Text("Major macOS Workstation, Extension UI & Workflow Upgrade • 100% Offline")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                }
                Spacer()
            }
            .padding(20)
            .background(Color(NSColor.controlBackgroundColor))

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(0..<highlights.count, id: \.self) { idx in
                        let item = highlights[idx]
                        HStack(alignment: .top, spacing: 12) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(item.3.opacity(0.14))
                                    .frame(width: 34, height: 34)
                                Image(systemName: item.0)
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundColor(item.3)
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.1)
                                    .font(.system(size: 13, weight: .bold))
                                Text(item.2)
                                    .font(.system(size: 11.5))
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                        }
                        .padding(10)
                        .background(Color(NSColor.controlBackgroundColor).opacity(0.6))
                        .cornerRadius(8)
                    }
                }
                .padding(18)
            }

            Divider()

            HStack {
                Text("Zero subscriptions • Zero telemetry • Universal Apple Silicon & Intel")
                    .font(.caption)
                    .foregroundColor(.secondary)
                Spacer()
                Button("Explore EmDoc 2.0") {
                    isPresented = false
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
            }
            .padding(16)
            .background(Color(NSColor.controlBackgroundColor))
        }
        .frame(width: 580, height: 500)
    }
}

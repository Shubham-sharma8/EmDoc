import SwiftUI
import AppKit

public struct ExportSettingsSheetView: View {
    @ObservedObject var viewModel: DocumentViewModel
    @Binding var isPresented: Bool

    @State private var selectedRangeType: String = "All"
    @State private var customRangeText: String = "1"
    @State private var selectedDpi: CGFloat = 150.0
    @State private var selectedImageFormat: String = "JPEG"
    @State private var includeOcr: Bool = true
    @State private var recognizedLanguage: String = "English US"
    @State private var preserveFormatting: Bool = true

    let dpiOptions: [(String, CGFloat)] = [
        ("72 DPI (Draft/Web)", 72.0),
        ("150 DPI (Standard)", 150.0),
        ("300 DPI (High-Res)", 300.0)
    ]

    public init(viewModel: DocumentViewModel, isPresented: Binding<Bool>) {
        self.viewModel = viewModel
        self._isPresented = isPresented
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Header Bar
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        Image(systemName: "gearshape.fill")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(.accentColor)
                        Text("Conversion & Export Settings")
                            .font(.system(size: 16, weight: .bold))
                    }
                    Text("Configure resolution, page filtering, and OCR language for document exports.")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }

                Spacer()

                Button(action: { isPresented = false }) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 18))
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 24)
            .padding(.top, 20)
            .padding(.bottom, 14)

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    // Page Range Section
                    VStack(alignment: .leading, spacing: 8) {
                        Text("PAGE RANGE")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(.secondary)

                        Picker("", selection: $selectedRangeType) {
                            Text("All Pages (\(viewModel.pageCount))").tag("All")
                            Text("Current Page (\(viewModel.currentPageIndex + 1))").tag("Current")
                            Text("Custom Range").tag("Custom")
                        }
                        .pickerStyle(.segmented)

                        if selectedRangeType == "Custom" {
                            HStack {
                                Text("Pages:")
                                    .font(.system(size: 12))
                                TextField("e.g. 1-3, 5", text: $customRangeText)
                                    .textFieldStyle(.roundedBorder)
                                    .font(.system(size: 12))
                            }
                        }
                    }
                    .padding(14)
                    .background(Color.secondary.opacity(0.04))
                    .cornerRadius(8)

                    // Image Resolution & Quality
                    VStack(alignment: .leading, spacing: 10) {
                        Text("IMAGE RESOLUTION & RASTERIZATION")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(.secondary)

                        Picker("Target Resolution:", selection: $selectedDpi) {
                            ForEach(dpiOptions, id: \.1) { opt in
                                Text(opt.0).tag(opt.1)
                            }
                        }
                        .pickerStyle(.menu)

                        Picker("Default Image Format:", selection: $selectedImageFormat) {
                            Text("JPEG (Compact)").tag("JPEG")
                            Text("PNG (Lossless)").tag("PNG")
                            Text("TIFF (Print)").tag("TIFF")
                        }
                        .pickerStyle(.segmented)
                    }
                    .padding(14)
                    .background(Color.secondary.opacity(0.04))
                    .cornerRadius(8)

                    // OCR & Recognition Section
                    VStack(alignment: .leading, spacing: 10) {
                        Text("OCR & RECOGNITION LANGUAGE")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(.secondary)

                        Toggle("Extract and embed OCR recognized text for image-only pages", isOn: $includeOcr)
                            .font(.system(size: 12))

                        Picker("Recognized Language:", selection: $recognizedLanguage) {
                            ForEach(viewModel.supportedLanguages, id: \.self) { lang in
                                Text(lang).tag(lang)
                            }
                        }
                        .pickerStyle(.menu)

                        Toggle("Preserve rich formatting, styles, and fonts in DOCX/RTF", isOn: $preserveFormatting)
                            .font(.system(size: 12))
                    }
                    .padding(14)
                    .background(Color.secondary.opacity(0.04))
                    .cornerRadius(8)

                    // Air-Gapped Notice
                    HStack(spacing: 10) {
                        Image(systemName: "lock.shield.fill")
                            .font(.system(size: 16))
                            .foregroundColor(.green)

                        Text("All document conversions, OCR recognition, and file formatting run 100% offline on your device with zero cloud connectivity.")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                    }
                    .padding(12)
                    .background(Color.green.opacity(0.06))
                    .cornerRadius(8)
                }
                .padding(24)
            }

            Divider()

            // Bottom Actions
            HStack {
                Button("Reset Defaults") {
                    resetDefaults()
                }

                Spacer()

                Button("Cancel") {
                    isPresented = false
                }
                .keyboardShortcut(.cancelAction)

                Button("Apply Settings") {
                    applySettings()
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.regular)
                .keyboardShortcut(.defaultAction)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
        }
        .frame(width: 520, height: 530)
        .onAppear {
            loadInitialSettings()
        }
    }

    private func loadInitialSettings() {
        let current = viewModel.exportSettingsConfig
        switch current.pageRange {
        case .all:
            selectedRangeType = "All"
        case .currentPageOnly:
            selectedRangeType = "Current"
        case .custom(let r):
            selectedRangeType = "Custom"
            customRangeText = r
        }
        selectedDpi = current.imageDpi
        selectedImageFormat = current.imageFormat
        includeOcr = current.includeOcrText
        recognizedLanguage = current.recognizedLanguage
        preserveFormatting = current.preserveFormatting
    }

    private func resetDefaults() {
        selectedRangeType = "All"
        customRangeText = "1"
        selectedDpi = 150.0
        selectedImageFormat = "JPEG"
        includeOcr = true
        recognizedLanguage = "English US"
        preserveFormatting = true
    }

    private func applySettings() {
        let range: ExportPageRange
        switch selectedRangeType {
        case "Current":
            range = .currentPageOnly
        case "Custom":
            range = .custom(range: customRangeText)
        default:
            range = .all
        }

        viewModel.exportSettingsConfig = ExportSettingsConfiguration(
            pageRange: range,
            imageDpi: selectedDpi,
            imageFormat: selectedImageFormat,
            includeOcrText: includeOcr,
            recognizedLanguage: recognizedLanguage,
            preserveFormatting: preserveFormatting
        )

        viewModel.saveStatusMessage = "Export settings saved."
        isPresented = false
    }
}

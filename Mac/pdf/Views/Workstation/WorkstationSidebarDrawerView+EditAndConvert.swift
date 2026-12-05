import SwiftUI
import AppKit
import PDFKit
import UniformTypeIdentifiers

// MARK: - WorkstationSidebarDrawerView + Edit and Convert Drawers
extension WorkstationSidebarDrawerView {
    // MARK: - Screenshot 2: "Edit" Drawer

    var editDrawerContent: some View {
        VStack(alignment: .leading, spacing: 18) {
            // MODIFY PAGE
            VStack(alignment: .leading, spacing: 8) {
                Text("MODIFY PAGE")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.secondary)

                HStack(spacing: 8) {
                    Button(action: { viewModel.rotatePageCCW(index: viewModel.currentPageIndex) }) {
                        Image(systemName: "arrow.counterclockwise")
                            .font(.system(size: 13, weight: .semibold))
                            .frame(width: 28, height: 28)
                            .background(Color.secondary.opacity(0.08))
                            .cornerRadius(6)
                    }
                    .buttonStyle(.plain)
                    .help(Text(verbatim: "Rotate CCW (⟲)"))

                    Button(action: { viewModel.rotatePageCW(index: viewModel.currentPageIndex) }) {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 13, weight: .semibold))
                            .frame(width: 28, height: 28)
                            .background(Color.secondary.opacity(0.08))
                            .cornerRadius(6)
                    }
                    .buttonStyle(.plain)
                    .help(Text(verbatim: "Rotate CW (⟳)"))

                    Button(action: { viewModel.deletePage(at: viewModel.currentPageIndex) }) {
                        Image(systemName: "trash")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(.red.opacity(0.8))
                            .frame(width: 28, height: 28)
                            .background(Color.secondary.opacity(0.08))
                            .cornerRadius(6)
                    }
                    .buttonStyle(.plain)
                    .help("Delete Current Page")

                    Button(action: { viewModel.duplicatePage(at: viewModel.currentPageIndex) }) {
                        Image(systemName: "plus.square.on.square")
                            .font(.system(size: 13, weight: .semibold))
                            .frame(width: 28, height: 28)
                            .background(Color.secondary.opacity(0.08))
                            .cornerRadius(6)
                    }
                    .buttonStyle(.plain)
                    .help("Duplicate Page")

                    Button(action: { viewModel.extractCurrentPage() }) {
                        Image(systemName: "arrow.right.to.line")
                            .font(.system(size: 13, weight: .semibold))
                            .frame(width: 28, height: 28)
                            .background(Color.secondary.opacity(0.08))
                            .cornerRadius(6)
                    }
                    .buttonStyle(.plain)
                    .help("Extract Current Page")
                }

                Button(action: { viewModel.currentMode = .organize }) {
                    HStack(spacing: 8) {
                        Image(systemName: "rectangle.split.3x3")
                        Text("Organize pages")
                            .font(.system(size: 12, weight: .medium))
                    }
                    .padding(.vertical, 6)
                }
                .buttonStyle(.plain)
                .foregroundColor(.accentColor)
            }

            Divider()

            // ADD CONTENT
            VStack(alignment: .leading, spacing: 10) {
                Text("ADD CONTENT")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.secondary)

                editActionRow(title: "Text", icon: "character.textbox") {
                    viewModel.addTextBox()
                }

                editActionRow(title: "Image", icon: "photo") {
                    presentImagePicker()
                }

                editActionRow(title: "Header and footer", icon: "rectangle.split.1x2") {
                    viewModel.showHeaderFooterSheet = true
                }

                editActionRow(title: "Watermark", icon: "water.waves") {
                    viewModel.showWatermarkSheet = true
                }

                editActionRow(title: "Bates numbering", icon: "number.square") {
                    viewModel.showBatesNumberingSheet = true
                }

                editActionRow(title: "Page background", icon: "rectangle.fill") {
                    viewModel.showBackgroundSheet = true
                }

                editActionRow(title: "Add link", icon: "link") {
                    viewModel.showAddLinkSheet = true
                }

                editActionRow(title: "Crop pages", icon: "crop") {
                    viewModel.showCropPageSheet = true
                }

                editActionRow(title: "Auto-trim white margins", icon: "crop.rotate") {
                    viewModel.autoTrimWhiteMargins(padding: 14.0, scope: 0)
                }

                editActionRow(title: "Measure distance & area", icon: "ruler") {
                    viewModel.showMeasureCalibrationSheet = true
                }

                editActionRow(title: "Custom page labels (i, ii, iii)", icon: "tag") {
                    viewModel.showPageLabelsSheet = true
                }

                Button("More") {
                    viewModel.activeDrawerTab = .allTools
                }
                #if os(macOS)
                .buttonStyle(.link)
                #else
                .buttonStyle(.plain)
                #endif
            }

            Divider()

            // TEXT RECOGNITION (OCR)
            VStack(alignment: .leading, spacing: 8) {
                Text("TEXT RECOGNITION (OCR)")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.secondary)

                if viewModel.isOcrRunning {
                    HStack(spacing: 8) {
                        ProgressView()
                            .controlSize(.small)
                        Text(viewModel.ocrProgress.isEmpty ? "Recognizing text..." : viewModel.ocrProgress)
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                            .lineLimit(2)
                    }
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.accentColor.opacity(0.08))
                    .cornerRadius(6)
                } else {
                    Button(action: {
                        viewModel.runOcrOnCurrentPage()
                    }) {
                        HStack(spacing: 8) {
                            Image(systemName: "text.viewfinder")
                                .font(.system(size: 13, weight: .semibold))
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Recognize Text (OCR)")
                                    .font(.system(size: 12, weight: .medium))
                                Text(viewModel.textBlocks.isEmpty ? "Convert scanned page to editable text" : "\(viewModel.textBlocks.count) text blocks editable")
                                    .font(.system(size: 10))
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                        }
                        .padding(8)
                        .background(Color.accentColor.opacity(0.1))
                        .foregroundColor(.accentColor)
                        .cornerRadius(6)
                    }
                    .buttonStyle(.plain)
                    .help("Run Apple Neural Engine OCR to detect and edit text on this page")
                }
            }

            Divider()

            // HIGHLIGHT & MARKUP (EXCLUSIVELY IN EDIT TAB)
            highlightMarkupPanel

            if viewModel.currentMode == .editText {
                Divider()

                VStack(alignment: .leading, spacing: 10) {
                    Text("TYPOGRAPHY & STYLING")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.secondary)

                    Picker("", selection: $viewModel.selectedFontFamily) {
                        ForEach(viewModel.availableFontFamilies, id: \.self) { fam in
                            Text(fam).tag(fam)
                        }
                    }
                    .pickerStyle(.menu)

                    HStack(spacing: 8) {
                        Text("Size: \(Int(viewModel.selectedFontSize)) pt")
                            .font(.system(size: 11))
                            .frame(width: 65, alignment: .leading)
                        Slider(value: $viewModel.selectedFontSize, in: 8...72, step: 1)
                    }

                    HStack(spacing: 8) {
                        Button(action: { viewModel.toggleBold() }) {
                            Text("B")
                                .font(.system(size: 12, weight: .bold))
                                .frame(width: 28, height: 26)
                                .background(viewModel.selectedIsBold ? Color.accentColor.opacity(0.2) : Color.secondary.opacity(0.08))
                                .foregroundColor(viewModel.selectedIsBold ? .accentColor : .primary)
                                .cornerRadius(4)
                        }
                        .buttonStyle(.plain)

                        Button(action: { viewModel.toggleItalic() }) {
                            Text("I")
                                .font(.system(size: 12, weight: .medium).italic())
                                .frame(width: 28, height: 26)
                                .background(viewModel.selectedIsItalic ? Color.accentColor.opacity(0.2) : Color.secondary.opacity(0.08))
                                .foregroundColor(viewModel.selectedIsItalic ? .accentColor : .primary)
                                .cornerRadius(4)
                        }
                        .buttonStyle(.plain)

                        Spacer()

                        Button("Apply") {
                            viewModel.commitCurrentTextBlockEdit()
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                    }
                }
                .padding(10)
                .background(Color.secondary.opacity(0.04))
                .cornerRadius(8)
            }

            Divider()

            // OTHER OPTIONS
            VStack(alignment: .leading, spacing: 10) {
                Text("OTHER OPTIONS")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.secondary)

                editActionRow(title: "Combine files", icon: "doc.on.doc") {
                    onOpenCombineSheet()
                }

                editActionRow(title: "Redact a PDF", icon: "xmark.seal") {
                    viewModel.currentMode = .security
                    viewModel.activeDrawerTab = .security
                }

                editActionRow(title: "Prepare a form", icon: "doc.text.fill.viewfinder") {
                    viewModel.currentMode = .forms
                    viewModel.activeDrawerTab = .forms
                }
            }
        }
    }

    private func editActionRow(title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 13))
                    .foregroundColor(.primary)
                    .frame(width: 18)

                Text(title)
                    .font(.system(size: 12))
                    .foregroundColor(.primary)

                Spacer()
            }
            .padding(.vertical, 4)
        }
        .buttonStyle(.plain)
    }

    private func presentImagePicker() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.png, .jpeg, .tiff]
        panel.prompt = "Insert Image"

        if panel.runModal() == .OK, let url = panel.url, let image = NSImage(contentsOf: url) {
            viewModel.addImage(image: image)
        }
    }

    // MARK: - Screenshot 3: "Convert" Drawer

    var convertDrawerContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("EXPORT PDF TO")
                .font(.system(size: 10, weight: .bold))
                .foregroundColor(.secondary)

            VStack(spacing: 8) {
                exportOptionRow(name: "Microsoft Word", ext: "DOCX", isSelected: exportTarget == "Word") {
                    exportTarget = "Word"
                    selectedExportFormat = "DOCX"
                }
                exportOptionRow(name: "Microsoft PowerPoint", ext: "PPTX", isSelected: exportTarget == "PowerPoint") {
                    exportTarget = "PowerPoint"
                    selectedExportFormat = "PPTX"
                }
                exportOptionRow(name: "Microsoft Excel", ext: "XLSX", isSelected: exportTarget == "Excel") {
                    exportTarget = "Excel"
                    selectedExportFormat = "XLSX"
                }
                exportOptionRow(name: "Image format", ext: exportTarget == "Image" ? selectedExportFormat : "PNG / JPG", isSelected: exportTarget == "Image") {
                    exportTarget = "Image"
                    if !["JPEG", "PNG", "TIFF"].contains(selectedExportFormat) {
                        selectedExportFormat = "PNG"
                    }
                }
                if exportTarget == "Image" {
                    Picker("Image Format", selection: $selectedExportFormat) {
                        Text("PNG").tag("PNG")
                        Text("JPEG").tag("JPEG")
                        Text("TIFF").tag("TIFF")
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal, 4)
                }
                exportOptionRow(name: "Markdown Document", ext: "MD", isSelected: exportTarget == "Markdown") {
                    exportTarget = "Markdown"
                    selectedExportFormat = "MD"
                }
                exportOptionRow(name: "Other format", ext: exportTarget == "Other" ? selectedExportFormat : "RTF / HTML / TXT", isSelected: exportTarget == "Other") {
                    exportTarget = "Other"
                    if !["RTF", "HTML", "TXT"].contains(selectedExportFormat) {
                        selectedExportFormat = "RTF"
                    }
                }
                if exportTarget == "Other" {
                    Picker("Text Format", selection: $selectedExportFormat) {
                        Text("RTF").tag("RTF")
                        Text("HTML").tag("HTML")
                        Text("Plain Text").tag("TXT")
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal, 4)
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("Recognized text language")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.secondary)

                Picker("", selection: $recognizedLanguage) {
                    ForEach(viewModel.supportedLanguages, id: \.self) { lang in
                        Text(lang).tag(lang)
                    }
                }
                .pickerStyle(.menu)
                .onChange(of: recognizedLanguage) { _, newLang in
                    viewModel.exportSettingsConfig.recognizedLanguage = newLang
                }
            }

            Button(action: executeConversionExport) {
                HStack(spacing: 8) {
                    Spacer()
                    if viewModel.isExporting {
                        ProgressView()
                            .controlSize(.small)
                        Text("Exporting...")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(.white)
                    } else {
                        Text("Convert to \(selectedExportFormat)")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(.white)
                    }
                    Spacer()
                }
                .padding(.vertical, 8)
                .background(viewModel.isExporting ? Color.secondary : Color.accentColor)
                .cornerRadius(6)
            }
            .buttonStyle(.plain)
            .disabled(viewModel.isExporting)

            Divider()

            Text("OTHER OPTIONS")
                .font(.system(size: 10, weight: .bold))
                .foregroundColor(.secondary)

            editActionRow(title: "Convert to PDF", icon: "doc.badge.arrow.up") {
                viewModel.convertFileToPdf()
            }
            editActionRow(title: "Create PDF from Images", icon: "photo.on.rectangle.angled") {
                viewModel.presentCreatePdfFromImagesPanel()
            }
            editActionRow(title: "Create PDF from Clipboard", icon: "doc.on.clipboard") {
                _ = viewModel.createPdfFromClipboard()
            }
            editActionRow(title: "Export All Pages as Images", icon: "photo.stack") {
                viewModel.presentExportAllImagesPanel(format: "PNG")
            }
            editActionRow(title: "Compress a PDF", icon: "arrow.down.right.and.arrow.up.left") {
                viewModel.showCompressSheet = true
            }
            editActionRow(title: "Scan & OCR", icon: "viewfinder") {
                viewModel.runBatchOcr()
            }
            editActionRow(title: "Enhance Scanned PDF", icon: "wand.and.stars") {
                viewModel.showEnhanceScanSheet = true
            }
            editActionRow(title: "Copy Page as Markdown (⇧⌘M)", icon: "doc.plaintext") {
                viewModel.copyCurrentPageAsMarkdown()
            }
            editActionRow(title: "Save Flattened PDF Copy", icon: "square.2.layers.3d.bottom.filled") {
                viewModel.presentSaveFlattenedPanel()
            }
            editActionRow(title: "Save Grayscale PDF Copy", icon: "circle.lefthalf.filled") {
                viewModel.presentSaveGrayscalePanel()
            }
        }
    }

    private func exportOptionRow(name: String, ext: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        HStack(spacing: 8) {
            Button(action: action) {
                HStack {
                    Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
                        .font(.system(size: 13))
                        .foregroundColor(isSelected ? .accentColor : .secondary)

                    Text(name)
                        .font(.system(size: 12))
                        .foregroundColor(.primary)

                    Spacer()

                    Text(ext)
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundColor(.secondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.secondary.opacity(0.08))
                        .cornerRadius(4)
                }
                .padding(8)
                .background(isSelected ? Color.accentColor.opacity(0.08) : Color.clear)
                .cornerRadius(6)
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(isSelected ? Color.accentColor.opacity(0.4) : Color.gray.opacity(0.2), lineWidth: 1)
                )
            }
            .buttonStyle(.plain)

            Button(action: {
                action()
                viewModel.showExportSettingsSheet = true
            }) {
                Image(systemName: "gearshape")
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
                    .frame(width: 26, height: 26)
                    .background(Color.secondary.opacity(0.06))
                    .cornerRadius(5)
            }
            .buttonStyle(.plain)
            .help(Text(verbatim: "Export settings for \(name)"))
        }
    }

    private func executeConversionExport() {
        let panel = NSSavePanel()
        let fmt = selectedExportFormat.uppercased()
        let ext = selectedExportFormat.lowercased()

        if fmt == "DOCX" {
            panel.allowedContentTypes = [UTType(filenameExtension: "docx") ?? .data]
        } else if fmt == "PPTX" {
            panel.allowedContentTypes = [UTType(filenameExtension: "pptx") ?? .plainText]
        } else if fmt == "XLSX" {
            panel.allowedContentTypes = [UTType(filenameExtension: "xlsx") ?? .commaSeparatedText]
        } else if fmt == "JPEG" || fmt == "JPG" {
            panel.allowedContentTypes = [.jpeg]
        } else if fmt == "PNG" {
            panel.allowedContentTypes = [.png]
        } else if fmt == "TIFF" {
            panel.allowedContentTypes = [.tiff]
        } else if fmt == "RTF" {
            panel.allowedContentTypes = [.rtf]
        } else if fmt == "HTML" {
            panel.allowedContentTypes = [.html]
        } else if fmt == "MD" || fmt == "MARKDOWN" {
            panel.allowedContentTypes = [UTType(filenameExtension: "md") ?? .plainText]
        } else {
            panel.allowedContentTypes = [.plainText]
        }

        let defaultName = (viewModel.currentUrl?.deletingPathExtension().lastPathComponent ?? "ExportedDocument") + "." + ext
        panel.nameFieldStringValue = defaultName
        panel.prompt = "Export"

        if panel.runModal() == .OK, let target = panel.url {
            viewModel.exportDocument(to: target, format: selectedExportFormat)
        }
    }

}

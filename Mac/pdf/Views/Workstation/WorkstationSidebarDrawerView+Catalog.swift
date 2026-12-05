import SwiftUI
import AppKit

// MARK: - WorkstationSidebarDrawerView + All Tools Catalog
extension WorkstationSidebarDrawerView {
    // MARK: - Screenshot 4: "All Tools" Drawer Catalog (18 Tools)

    struct WorkstationToolDef: Identifiable {
        let id: String
        let title: String
        let subtitle: String
        let icon: String
        let color: Color
        let category: String
        let action: () -> Void
    }

    private var allToolsCatalog: [WorkstationToolDef] {
        [
            WorkstationToolDef(
                id: "highlight_markup",
                title: "Highlight & markup",
                subtitle: "Text & box highlights with color freeze",
                icon: "highlighter",
                color: .orange,
                category: "Edit"
            ) {
                viewModel.activeDrawerTab = .edit
                viewModel.showLeftDrawer = true
                viewModel.currentMode = .annotate
                viewModel.activeCanvasTool = .highlighter
                viewModel.isHighlightModeActive = true
                viewModel.saveStatusMessage = "Highlight tool active. Click text block or drag to highlight area."
            },
            WorkstationToolDef(
                id: "comments",
                title: "Add comments",
                subtitle: "Sticky notes, callouts, and drawing marks",
                icon: "text.bubble.fill",
                color: .yellow,
                category: "Edit"
            ) {
                viewModel.activeDrawerTab = .comments
                viewModel.showLeftDrawer = true
                viewModel.currentMode = .annotate
                viewModel.activeCanvasTool = .comment
                viewModel.saveStatusMessage = "Comment mode active. Click canvas or use sidebar to manage comments."
            },
            WorkstationToolDef(
                id: "organize",
                title: "Organize pages",
                subtitle: "Grid view: reorder, rotate, delete, or extract",
                icon: "rectangle.split.3x3",
                color: .green,
                category: "Organize"
            ) {
                viewModel.currentMode = .organize
                viewModel.showLeftDrawer = false
            },
            WorkstationToolDef(
                id: "print",
                title: "Print document",
                subtitle: "Direct printing with full macOS print dialog (⌘P)",
                icon: "printer.fill",
                color: .blue,
                category: "Organize"
            ) {
                viewModel.printDocument()
            },
            WorkstationToolDef(
                id: "combine",
                title: "Combine files",
                subtitle: "Merge multiple PDFs with page reordering",
                icon: "doc.on.doc.fill",
                color: .purple,
                category: "Edit"
            ) {
                onOpenCombineSheet()
            },
            WorkstationToolDef(
                id: "export",
                title: "Export a PDF",
                subtitle: "Convert to Word, Excel, PPTX, or image",
                icon: "arrow.up.doc.fill",
                color: .teal,
                category: "Convert"
            ) {
                viewModel.activeDrawerTab = .convert
            },
            WorkstationToolDef(
                id: "compress",
                title: "Compress a PDF",
                subtitle: "Reduce file size with 3 quality presets",
                icon: "arrow.down.right.and.arrow.up.left",
                color: .red,
                category: "Convert"
            ) {
                viewModel.showCompressSheet = true
            },
            WorkstationToolDef(
                id: "fill_sign",
                title: "Fill & Sign",
                subtitle: "Quick mark placement: text, checkmark, cross",
                icon: "signature",
                color: .purple,
                category: "Sign"
            ) {
                viewModel.activeDrawerTab = .eSign
            },
            WorkstationToolDef(
                id: "forms",
                title: "Prepare a form",
                subtitle: "Build text fields, checkboxes & signature blocks",
                icon: "doc.text.fill.viewfinder",
                color: .purple,
                category: "Security"
            ) {
                viewModel.currentMode = .forms
                viewModel.activeDrawerTab = .forms
            },
            WorkstationToolDef(
                id: "add_stamp",
                title: "Add a stamp",
                subtitle: "Approved, Confidential, Draft, Received & custom",
                icon: "seal.fill",
                color: .purple,
                category: "Sign"
            ) {
                viewModel.addCustomStampItem(type: .approved)
            },
            WorkstationToolDef(
                id: "watermark",
                title: "Watermark",
                subtitle: "Add customized watermark across pages or current page",
                icon: "water.waves",
                color: .indigo,
                category: "Edit"
            ) {
                viewModel.showWatermarkSheet = true
            },
            WorkstationToolDef(
                id: "header_footer",
                title: "Header and footer",
                subtitle: "Add running headers, dates, and page numbers",
                icon: "rectangle.split.1x2",
                color: .blue,
                category: "Edit"
            ) {
                viewModel.showHeaderFooterSheet = true
            },
            WorkstationToolDef(
                id: "protect",
                title: viewModel.hasExistingPassword ? "Change / Protect PDF" : "Protect a PDF",
                subtitle: viewModel.hasExistingPassword ? "Change password, remove encryption, or update permissions" : "FIPS AES-256 encryption & permission flags",
                icon: viewModel.hasExistingPassword ? "key.fill" : "lock.shield.fill",
                color: viewModel.hasExistingPassword ? .orange : .blue,
                category: "Security"
            ) {
                viewModel.showProtectSheet = true
            },
            WorkstationToolDef(
                id: "redact",
                title: "Redact a PDF",
                subtitle: "Permanent blackout & sensitive phrase redaction",
                icon: "xmark.seal.fill",
                color: .pink,
                category: "Security"
            ) {
                viewModel.currentMode = .security
                viewModel.activeDrawerTab = .security
            },
            WorkstationToolDef(
                id: "bookmarks",
                title: "Bookmarks",
                subtitle: "Organize, jump to, and export document bookmarks",
                icon: "bookmark.fill",
                color: .red,
                category: "Edit"
            ) {
                viewModel.activeDrawerTab = .bookmarks
                viewModel.showLeftDrawer = true
            },
            WorkstationToolDef(
                id: "certificate",
                title: "Use a certificate",
                subtitle: "Export certified tamper-evident audit copy",
                icon: "checkmark.seal.fill",
                color: .teal,
                category: "Security"
            ) {
                viewModel.saveCertifiedCopy()
            },
            WorkstationToolDef(
                id: "split_pdf",
                title: "Split a PDF",
                subtitle: "Split every N pages, into M files, or by bookmarks",
                icon: "scissors",
                color: .orange,
                category: "Organize"
            ) {
                viewModel.showSplitDocumentSheet = true
            },
            WorkstationToolDef(
                id: "bates_numbering",
                title: "Bates numbering",
                subtitle: "Sequential legal/medical indexing across pages",
                icon: "number.square.fill",
                color: .indigo,
                category: "Edit"
            ) {
                viewModel.showBatesNumberingSheet = true
            },
            WorkstationToolDef(
                id: "crop_pages",
                title: "Crop pages",
                subtitle: "Adjust page margins and CropBox dimensions",
                icon: "crop",
                color: .green,
                category: "Organize"
            ) {
                viewModel.showCropPageSheet = true
            },
            WorkstationToolDef(
                id: "page_background",
                title: "Page background",
                subtitle: "Apply or remove background color tint across pages",
                icon: "rectangle.fill",
                color: .cyan,
                category: "Edit"
            ) {
                viewModel.showBackgroundSheet = true
            },
            WorkstationToolDef(
                id: "compare_files",
                title: "Compare files",
                subtitle: "Side-by-side page & text difference analysis",
                icon: "square.split.2x1",
                color: .purple,
                category: "Edit"
            ) {
                viewModel.showComparePdfSheet = true
            },
            WorkstationToolDef(
                id: "word_count",
                title: "Word count & stats",
                subtitle: "Words, characters, lines, and reading time",
                icon: "textformat.123",
                color: .blue,
                category: "Edit"
            ) {
                viewModel.showWordCountSheet = true
            },
            WorkstationToolDef(
                id: "export_all_images",
                title: "Export all images",
                subtitle: "Export every page to a folder of PNG/JPEG images",
                icon: "photo.stack.fill",
                color: .teal,
                category: "Convert"
            ) {
                viewModel.presentExportAllImagesPanel(format: "PNG")
            },
            WorkstationToolDef(
                id: "create_from_images",
                title: "Create from images",
                subtitle: "Combine multiple images into a new PDF document",
                icon: "photo.on.rectangle.angled",
                color: .pink,
                category: "Convert"
            ) {
                viewModel.presentCreatePdfFromImagesPanel()
            },
            WorkstationToolDef(
                id: "enhance_scan",
                title: "Enhance scanned PDF",
                subtitle: "Whiten gray scans, boost contrast & despeckle noise",
                icon: "wand.and.stars",
                color: .cyan,
                category: "Convert"
            ) {
                viewModel.showEnhanceScanSheet = true
            },
            WorkstationToolDef(
                id: "auto_crop",
                title: "Auto-crop margins",
                subtitle: "Automatically detect content & trim outer whitespace",
                icon: "crop.rotate",
                color: .green,
                category: "Organize"
            ) {
                viewModel.autoTrimWhiteMargins(padding: 14.0, scope: 2)
            },
            WorkstationToolDef(
                id: "measure_scale",
                title: "Measure & scale",
                subtitle: "Calibrated distance, perimeter & area measurement",
                icon: "ruler.fill",
                color: .pink,
                category: "Edit"
            ) {
                viewModel.showMeasureCalibrationSheet = true
            },
            WorkstationToolDef(
                id: "page_labels",
                title: "Page numbering / labels",
                subtitle: "Roman numerals (i, ii, iii) & section prefixes",
                icon: "tag.fill",
                color: .orange,
                category: "Organize"
            ) {
                viewModel.showPageLabelsSheet = true
            },
            WorkstationToolDef(
                id: "split_view",
                title: "Dual-pane split view",
                subtitle: "Reference two pages or two tabs side-by-side (⌃⌘S)",
                icon: "rectangle.split.2x1.fill",
                color: .purple,
                category: "Organize"
            ) {
                viewModel.isSplitViewActive.toggle()
            },
            WorkstationToolDef(
                id: "redaction_audit",
                title: "Verify redaction audit",
                subtitle: "Prove zero hidden text & export burned-in copy",
                icon: "checkmark.shield.fill",
                color: .green,
                category: "Security"
            ) {
                viewModel.showRedactionAuditSheet = true
            },
            WorkstationToolDef(
                id: "save_flattened",
                title: "Save flattened PDF",
                subtitle: "Bake all forms & annotations permanently into pages",
                icon: "square.2.layers.3d.bottom.filled",
                color: .teal,
                category: "Convert"
            ) {
                viewModel.presentSaveFlattenedPanel()
            },
            WorkstationToolDef(
                id: "smart_pii_redact",
                title: "Smart PII pattern redact",
                subtitle: "Auto-find SSN, cards, emails & apply FOIA/GDPR codes",
                icon: "eye.trianglebadge.exclamationmark.fill",
                color: .pink,
                category: "Security"
            ) {
                viewModel.showSmartPiiRedactionSheet = true
            },
            WorkstationToolDef(
                id: "digital_cert_sign",
                title: "Digital ID / PKCS#12 sign",
                subtitle: "Cryptographic X.509 / ECDSA signature & verification",
                icon: "checkmark.seal.text.page.fill",
                color: .blue,
                category: "Sign"
            ) {
                viewModel.showDigitalSignatureSheet = true
            },
            WorkstationToolDef(
                id: "embedded_attachments",
                title: "Attachments & portfolio",
                subtitle: "Embed or extract XML e-invoices, spreadsheets & files",
                icon: "paperclip.circle.fill",
                color: .indigo,
                category: "Organize"
            ) {
                viewModel.showAttachmentsSheet = true
            },
            WorkstationToolDef(
                id: "preflight_a11y",
                title: "PDF/UA preflight & repair",
                subtitle: "12-point accessibility check, space audit & XRef repair",
                icon: "checklist.checked",
                color: .teal,
                category: "Security"
            ) {
                viewModel.showPreflightAuditSheet = true
            }
        ]
    }

    private var filteredToolsCatalog: [WorkstationToolDef] {
        _ = hiddenToolsCsv
        _ = toolsOrderCsv
        _ = hiddenToolsUpdateTrigger
        let hiddenToolIds: Set<String>
        if !hiddenToolsCsv.isEmpty {
            hiddenToolIds = Set(hiddenToolsCsv.components(separatedBy: ","))
        } else {
            hiddenToolIds = Set(UserDefaults.standard.stringArray(forKey: "emdoc_hidden_tools") ?? [])
        }

        let orderIndices: [String: Int] = {
            if !toolsOrderCsv.isEmpty {
                let parts = toolsOrderCsv.components(separatedBy: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                var dict: [String: Int] = [:]
                for (idx, id) in parts.enumerated() {
                    dict[id] = idx
                }
                return dict
            }
            return [:]
        }()

        let filtered = allToolsCatalog.filter { tool in
            guard !hiddenToolIds.contains(tool.id) else { return false }
            let matchesCategory = (selectedToolCategory == "All") || (tool.category == selectedToolCategory)
            if toolSearchText.trimmingCharacters(in: .whitespaces).isEmpty {
                return matchesCategory
            }
            let query = toolSearchText.lowercased()
            let matchesText = tool.title.lowercased().contains(query) ||
                              tool.subtitle.lowercased().contains(query) ||
                              tool.category.lowercased().contains(query)
            return matchesCategory && matchesText
        }

        if orderIndices.isEmpty {
            return filtered
        }

        return filtered.sorted { (t1, t2) -> Bool in
            let idx1 = orderIndices[t1.id] ?? 999
            let idx2 = orderIndices[t2.id] ?? 999
            return idx1 < idx2
        }
    }

    var allToolsContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Live Search Bar
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)

                TextField("Search all tools...", text: $toolSearchText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 11))

                if !toolSearchText.isEmpty {
                    Button(action: { toolSearchText = "" }) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(Color(NSColor.controlBackgroundColor))
            .cornerRadius(6)

            // Category Filter Pills
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 4) {
                    ForEach(["All", "Edit", "Organize", "Convert", "Sign", "Security"], id: \.self) { cat in
                        Button(action: { selectedToolCategory = cat }) {
                            Text(cat)
                                .font(.system(size: 10, weight: selectedToolCategory == cat ? .bold : .regular))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(selectedToolCategory == cat ? Color.accentColor : Color.gray.opacity(0.12))
                                .foregroundColor(selectedToolCategory == cat ? .white : .primary)
                                .cornerRadius(10)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Divider()

            // Filtered Tool List
            VStack(alignment: .leading, spacing: 4) {
                if filteredToolsCatalog.isEmpty {
                    Text("No tools match '\(toolSearchText)'")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .padding(.vertical, 12)
                } else {
                    ForEach(filteredToolsCatalog) { tool in
                        toolRow(title: tool.title, subtitle: tool.subtitle, icon: tool.icon, color: tool.color, action: tool.action)
                    }
                }
            }
        }
    }

    var highlightMarkupPanel: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: "highlighter")
                    .foregroundColor(.orange)
                Text("HIGHLIGHT & MARKUP")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.secondary)
                Spacer()
                // Keep Active / Single Use Highlighter Toggle
                Button(action: {
                    viewModel.isHighlightColorFrozen.toggle()
                    if viewModel.isHighlightColorFrozen {
                        viewModel.freezeHighlightColor(color: viewModel.savedHighlightColor, opacity: viewModel.savedHighlightOpacity)
                    }
                }) {
                    HStack(spacing: 3) {
                        Image(systemName: viewModel.isHighlightColorFrozen ? "pin.fill" : "pin")
                            .font(.system(size: 9))
                        Text(viewModel.isHighlightColorFrozen ? "Keep Active" : "Single Use")
                            .font(.system(size: 9, weight: .medium))
                    }
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(viewModel.isHighlightColorFrozen ? Color.accentColor.opacity(0.18) : Color.gray.opacity(0.12))
                    .foregroundColor(viewModel.isHighlightColorFrozen ? .accentColor : .secondary)
                    .cornerRadius(4)
                }
                .buttonStyle(.plain)
                .help(viewModel.isHighlightColorFrozen ? "Highlighter stays active across multiple selections" : "Highlighter turns off after one highlight")
            }

            // Highlight Type: Text vs Box
            Picker("", selection: $viewModel.highlightMode) {
                Text("Text Highlight").tag(HighlightKind.text)
                Text("Box Area").tag(HighlightKind.box)
            }
            .pickerStyle(.segmented)

            // Color Palette
            HStack(spacing: 8) {
                let colors: [(Color, String)] = [
                    (.yellow, "Yellow"),
                    (.green, "Green"),
                    (.cyan, "Cyan"),
                    (.pink, "Pink"),
                    (.orange, "Orange"),
                    (.purple, "Purple")
                ]
                ForEach(0..<colors.count, id: \.self) { i in
                    let c = colors[i].0
                    Circle()
                        .fill(c)
                        .frame(width: 18, height: 18)
                        .overlay(
                            Circle()
                                .stroke(viewModel.savedHighlightColor == c ? Color.primary : Color.clear, lineWidth: 2)
                        )
                        .onTapGesture {
                            viewModel.savedHighlightColor = c
                            if viewModel.isHighlightColorFrozen {
                                viewModel.freezeHighlightColor(color: c, opacity: viewModel.savedHighlightOpacity)
                            }
                        }
                }
                // Directive 3: Custom Color Wheel Button
                CustomColorWheelButton(selection: $viewModel.savedHighlightColor)
            }
            .padding(.vertical, 2)

            // Transparency Slider
            HStack(spacing: 6) {
                Text("Opacity")
                    .font(.system(size: 10))
                    .foregroundColor(.secondary)
                Slider(value: $viewModel.savedHighlightOpacity, in: 0.1...1.0)
                Text("\(Int(viewModel.savedHighlightOpacity * 100))%")
                    .font(.system(size: 10, design: .monospaced))
                    .frame(width: 32)
            }

            // Apply Highlight Button
            HStack(spacing: 6) {
                if viewModel.highlightMode == .text {
                    if viewModel.isHighlightModeActive {
                        Button(action: {
                            viewModel.applyHighlightToSelectedText()
                        }) {
                            Label("Highlight Mode: Active", systemImage: "highlighter")
                                .font(.system(size: 11, weight: .medium))
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .help("Click to toggle highlight mode. When active, click any text block or drag to highlight.")
                    } else {
                        Button(action: {
                            viewModel.applyHighlightToSelectedText()
                        }) {
                            Label("Highlight Text", systemImage: "highlighter")
                                .font(.system(size: 11, weight: .medium))
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .help("Click to toggle highlight mode. When active, click any text block or drag to highlight.")
                    }
                } else {
                    if viewModel.isHighlightModeActive {
                        Button(action: {
                            viewModel.toggleHighlightMode()
                        }) {
                            Label("Drawing Box Area...", systemImage: "rectangle.dashed")
                                .font(.system(size: 11, weight: .medium))
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .help("Click to drag and highlight an area on the page.")
                    } else {
                        Button(action: {
                            viewModel.toggleHighlightMode()
                        }) {
                            Label("Add Box Highlight", systemImage: "rectangle.dashed")
                                .font(.system(size: 11, weight: .medium))
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .help("Click to drag and highlight an area on the page.")
                    }
                }
            }
        }
        .padding(10)
        .background(Color(NSColor.controlBackgroundColor))
        .cornerRadius(8)
    }

    private func toolRow(title: String, subtitle: String? = nil, icon: String, color: Color, action: @escaping () -> Void) -> some View {
        let isCompact = viewModel.drawerWidth <= 230
        return Button(action: action) {
            HStack(spacing: isCompact ? 7 : 10) {
                Image(systemName: icon)
                    .font(.system(size: isCompact ? 12 : 14))
                    .foregroundColor(color)
                    .frame(width: isCompact ? 16 : 20)

                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.system(size: isCompact ? 11 : 12, weight: .medium))
                        .foregroundColor(.primary)
                        .fixedSize(horizontal: false, vertical: true)

                    if !isCompact, let sub = subtitle, !sub.isEmpty {
                        Text(sub)
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                Spacer()
            }
            .padding(.vertical, isCompact ? 4 : 5)
            .padding(.horizontal, isCompact ? 6 : 8)
            .background(Color.secondary.opacity(0.04))
            .cornerRadius(6)
        }
        .buttonStyle(.plain)
    }

}

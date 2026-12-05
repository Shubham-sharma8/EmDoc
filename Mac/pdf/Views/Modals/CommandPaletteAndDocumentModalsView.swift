import SwiftUI
import AppKit
import PDFKit
import UniformTypeIdentifiers

// MARK: - 1. Command Palette Modal (⌘K — Enterprise Quick Command Launcher)
public struct CommandPaletteItem: Identifiable {
    public let id: String
    public let title: String
    public let subtitle: String
    public let category: String
    public let icon: String
    public let shortcut: String
    public let action: () -> Void
}

public struct CommandPaletteModalView: View {
    @ObservedObject public var workspaceManager: WorkspaceManager
    @Binding public var isPresented: Bool
    @State private var searchText: String = ""
    @State private var selectedIndex: Int = 0

    public init(workspaceManager: WorkspaceManager, isPresented: Binding<Bool>) {
        self.workspaceManager = workspaceManager
        self._isPresented = isPresented
    }

    private var commands: [CommandPaletteItem] {
        let vm = workspaceManager.activeViewModel
        return [
            // File & Workspace
            CommandPaletteItem(id: "file.new", title: "New Blank Document", subtitle: "Create a fresh Letter-sized PDF in a new tab", category: "File", icon: "doc.badge.plus", shortcut: "⌘N") {
                workspaceManager.openNewBlankDocument()
            },
            CommandPaletteItem(id: "file.open", title: "Open PDF…", subtitle: "Open one or more PDF files in tabs", category: "File", icon: "folder", shortcut: "⌘O") {
                workspaceManager.presentOpenPanel()
            },
            CommandPaletteItem(id: "file.reopen_closed", title: "Reopen Closed Tab", subtitle: "Reopen the most recently closed PDF tab", category: "File", icon: "arrow.uturn.backward.square", shortcut: "⇧⌘T") {
                workspaceManager.reopenLastClosedTab()
            },
            CommandPaletteItem(id: "file.create_images", title: "Create PDF from Images…", subtitle: "Combine PNG/JPEG/TIFF images into a multi-page PDF", category: "File", icon: "photo.on.rectangle.angled", shortcut: "") {
                if vm == nil { workspaceManager.openNewBlankDocument() }
                workspaceManager.activeViewModel?.presentCreatePdfFromImagesPanel()
            },
            CommandPaletteItem(id: "file.create_clipboard", title: "Create PDF from Clipboard", subtitle: "Create a new PDF from copied image or text", category: "File", icon: "doc.on.clipboard", shortcut: "") {
                if vm == nil { workspaceManager.openNewBlankDocument() }
                _ = workspaceManager.activeViewModel?.createPdfFromClipboard()
            },
            CommandPaletteItem(id: "file.save", title: "Save Document", subtitle: "Save active PDF document to disk", category: "File", icon: "square.and.arrow.down", shortcut: "⌘S") {
                vm?.saveCurrentDocument()
            },
            CommandPaletteItem(id: "file.save_as", title: "Save As…", subtitle: "Save a copy of the active PDF to a new location", category: "File", icon: "square.and.arrow.down.on.square", shortcut: "⇧⌘S") {
                vm?.saveDocumentAs()
            },
            CommandPaletteItem(id: "file.print", title: "Print Document…", subtitle: "Open print dialog for the active PDF", category: "File", icon: "printer", shortcut: "⌘P") {
                vm?.printDocument()
            },
            CommandPaletteItem(id: "file.word_count", title: "Word Count & Statistics…", subtitle: "Count words, characters, lines, and reading time", category: "File", icon: "textformat.123", shortcut: "") {
                vm?.showWordCountSheet = true
            },
            CommandPaletteItem(id: "file.properties", title: "Document Properties & Metadata…", subtitle: "Edit title, author, subject, and keywords", category: "File", icon: "info.circle", shortcut: "⌘I") {
                vm?.showMetadataEditorSheet = true
            },
            CommandPaletteItem(id: "doc.compare", title: "Compare PDF Files…", subtitle: "Side-by-side page & text diff against another PDF", category: "File", icon: "square.split.2x1", shortcut: "") {
                vm?.showComparePdfSheet = true
            },

            // Edit & Content
            CommandPaletteItem(id: "edit.undo", title: "Undo", subtitle: vm?.changeHistory.last.map { "Undo \($0.title)" } ?? "Undo last action", category: "Edit", icon: "arrow.uturn.backward", shortcut: "⌘Z") {
                vm?.performUndo()
            },
            CommandPaletteItem(id: "edit.redo", title: "Redo", subtitle: vm?.undoneHistory.last.map { "Redo \($0.title)" } ?? "Redo last undone action", category: "Edit", icon: "arrow.uturn.forward", shortcut: "⇧⌘Z") {
                vm?.performRedo()
            },
            CommandPaletteItem(id: "edit.text_mode", title: "Edit PDF Text & OCR", subtitle: "Switch to direct in-place text editing mode", category: "Edit", icon: "character.cursor.ibeam", shortcut: "") {
                vm?.currentMode = .editText
                vm?.activeDrawerTab = .edit
                vm?.showLeftDrawer = true
            },
            CommandPaletteItem(id: "edit.highlight", title: "Highlight & Markup", subtitle: "Highlight text or box areas on the page", category: "Edit", icon: "highlighter", shortcut: "⇧⌘H") {
                vm?.activeDrawerTab = .edit
                vm?.showLeftDrawer = true
                vm?.currentMode = .annotate
                vm?.activeCanvasTool = .highlighter
                vm?.isHighlightModeActive = true
            },
            CommandPaletteItem(id: "edit.comment", title: "Add Sticky Note / Comment", subtitle: "Place an interactive comment note on the page", category: "Edit", icon: "text.bubble", shortcut: "⇧⌘C") {
                vm?.activeDrawerTab = .comments
                vm?.showLeftDrawer = true
                vm?.currentMode = .annotate
                vm?.activeCanvasTool = .comment
            },
            CommandPaletteItem(id: "edit.header_footer", title: "Add Header & Footer…", subtitle: "Configure running headers, footers, and page numbers", category: "Edit", icon: "rectangle.split.1x2", shortcut: "⌥⌘F") {
                vm?.showHeaderFooterSheet = true
            },
            CommandPaletteItem(id: "edit.header_footer.remove", title: "Remove All Headers & Footers", subtitle: "Strip header and footer annotations across all pages", category: "Edit", icon: "trash", shortcut: "") {
                vm?.removeAllHeadersAndFooters()
            },
            CommandPaletteItem(id: "edit.watermark", title: "Add Watermark…", subtitle: "Stamp custom text watermark across pages", category: "Edit", icon: "water.waves", shortcut: "⌥⌘W") {
                vm?.showWatermarkSheet = true
            },
            CommandPaletteItem(id: "edit.watermark.remove", title: "Remove All Watermarks", subtitle: "Delete all watermarks from the document", category: "Edit", icon: "drop.triangle", shortcut: "") {
                vm?.removeAllWatermarks()
            },
            CommandPaletteItem(id: "edit.bates", title: "Bates Numbering…", subtitle: "Apply sequential legal/medical Bates numbers across pages", category: "Edit", icon: "number.square", shortcut: "") {
                vm?.showBatesNumberingSheet = true
            },
            CommandPaletteItem(id: "edit.bates.remove", title: "Remove Bates Numbering", subtitle: "Remove all Bates numbering annotations", category: "Edit", icon: "trash", shortcut: "") {
                vm?.removeBatesNumbering()
            },
            CommandPaletteItem(id: "edit.background", title: "Page Background Color…", subtitle: "Apply or remove background color tint across pages", category: "Edit", icon: "rectangle.fill", shortcut: "") {
                vm?.showBackgroundSheet = true
            },
            CommandPaletteItem(id: "edit.link", title: "Add Web or Page Link…", subtitle: "Insert a clickable URL or internal page jump", category: "Edit", icon: "link", shortcut: "") {
                vm?.showAddLinkSheet = true
            },

            // Page Organization
            CommandPaletteItem(id: "page.organize", title: "Organize Pages Grid", subtitle: "Visual grid to reorder, rotate, extract, and split pages", category: "Page", icon: "rectangle.split.3x3", shortcut: "⇧⌘O") {
                vm?.currentMode = .organize
                vm?.showLeftDrawer = false
            },
            CommandPaletteItem(id: "page.split", title: "Split Document…", subtitle: "Split PDF every N pages, into M files, or by ranges", category: "Page", icon: "scissors", shortcut: "") {
                vm?.showSplitDocumentSheet = true
            },
            CommandPaletteItem(id: "page.insert_file", title: "Insert Pages from PDF…", subtitle: "Insert pages from another PDF file after current page", category: "Page", icon: "doc.badge.plus", shortcut: "") {
                vm?.presentInsertPagesPanel()
            },
            CommandPaletteItem(id: "page.insert_blank", title: "Insert Blank Page", subtitle: "Insert a blank Letter page after current page", category: "Page", icon: "plus.rectangle", shortcut: "") {
                if let v = vm {
                    v.insertBlankPage(at: v.currentPageIndex + 1)
                }
            },
            CommandPaletteItem(id: "page.replace", title: "Replace Pages from PDF…", subtitle: "Replace selected page(s) with pages from another PDF", category: "Page", icon: "arrow.triangle.swap", shortcut: "") {
                vm?.presentReplacePagesPanel()
            },
            CommandPaletteItem(id: "page.extract", title: "Extract Current Page…", subtitle: "Save current page as a standalone PDF", category: "Page", icon: "arrow.up.forward.square", shortcut: "") {
                vm?.extractCurrentPage()
            },
            CommandPaletteItem(id: "page.reverse", title: "Reverse Page Order", subtitle: "Reverse the order of all pages (or selected pages)", category: "Page", icon: "arrow.up.arrow.down.circle", shortcut: "") {
                vm?.reversePages()
            },
            CommandPaletteItem(id: "page.crop", title: "Crop Pages / Set Page Boxes…", subtitle: "Adjust top, bottom, left, and right crop margins", category: "Page", icon: "crop", shortcut: "") {
                vm?.showCropPageSheet = true
            },
            CommandPaletteItem(id: "page.rotate_cw", title: "Rotate Page Clockwise", subtitle: "Rotate current page 90° clockwise", category: "Page", icon: "rotate.right", shortcut: "⌘R") {
                vm?.rotateCurrentPageCW()
            },
            CommandPaletteItem(id: "page.rotate_ccw", title: "Rotate Page Counter-Clockwise", subtitle: "Rotate current page 90° counter-clockwise", category: "Page", icon: "rotate.left", shortcut: "⇧⌘R") {
                vm?.rotateCurrentPageCCW()
            },

            // View & Zoom
            CommandPaletteItem(id: "view.fit_page", title: "Zoom to Fit Page", subtitle: "Scale page to fit completely inside viewport", category: "View", icon: "aspectratio", shortcut: "⌘9") {
                vm?.fitToPage()
            },
            CommandPaletteItem(id: "view.fit_width", title: "Zoom to Fit Width", subtitle: "Scale page to fill available viewport width", category: "View", icon: "arrow.left.and.right", shortcut: "") {
                vm?.fitToWidth()
            },
            CommandPaletteItem(id: "view.actual_size", title: "Actual Size (100%)", subtitle: "Reset zoom scale to 100%", category: "View", icon: "1.magnifyingglass", shortcut: "⌘0") {
                vm?.actualSize()
            },
            CommandPaletteItem(id: "view.two_up_cover", title: "Toggle Cover Page in Two-Page View", subtitle: "Display Page 1 standalone as a book cover in 2-Up mode", category: "View", icon: "book", shortcut: "") {
                if let v = vm {
                    v.pageLayoutMode = .facing
                    v.showCoverPageInTwoUp.toggle()
                }
            },
            CommandPaletteItem(id: "view.read_mode", title: "Toggle Distraction-Free Read Mode", subtitle: "Hide sidebars and drawers for focused reading", category: "View", icon: "book.fill", shortcut: "⌃⌘H") {
                vm?.toggleReadMode()
            },
            CommandPaletteItem(id: "view.fullscreen", title: "Toggle Full View Mode", subtitle: "Expand canvas to full window view", category: "View", icon: "arrow.up.left.and.arrow.down.right", shortcut: "⌘L") {
                vm?.toggleFullViewMode()
            },

            // Convert, OCR, Sign & Security
            CommandPaletteItem(id: "ocr.batch", title: "Run OCR Across Entire Document", subtitle: "Recognize searchable/editable text on all pages", category: "Convert", icon: "text.viewfinder", shortcut: "") {
                vm?.runBatchOcr()
            },
            CommandPaletteItem(id: "export.all_images", title: "Export All Pages as Images…", subtitle: "Render and export every page to a folder of PNG images", category: "Convert", icon: "photo.stack", shortcut: "") {
                vm?.presentExportAllImagesPanel(format: "PNG")
            },
            CommandPaletteItem(id: "export.compress", title: "Compress PDF…", subtitle: "Reduce PDF file size using DPI & image compression", category: "Convert", icon: "arrow.down.right.and.arrow.up.left", shortcut: "⌥⌘C") {
                vm?.showCompressSheet = true
            },
            CommandPaletteItem(id: "security.protect", title: "Protect / Encrypt PDF…", subtitle: "Apply or update password encryption", category: "Security", icon: "lock.shield", shortcut: "⌥⌘K") {
                vm?.showProtectSheet = true
            },
            CommandPaletteItem(id: "security.redact", title: "Redact Sensitive Content", subtitle: "Open permanent blackout & phrase redaction tool", category: "Security", icon: "xmark.seal", shortcut: "⇧⌘X") {
                vm?.currentMode = .security
                vm?.activeDrawerTab = .security
                vm?.showLeftDrawer = true
            },
            CommandPaletteItem(id: "ai.summary", title: "Executive Document Summary…", subtitle: "Generate on-device key points & readability metrics", category: "Tools", icon: "sparkles", shortcut: "") {
                vm?.showAiSummarySheet = true
            },
            // EmDoc 2.0 Commands
            CommandPaletteItem(id: "v2.night_mode", title: "Toggle Smart Dark / Night Reading Mode", subtitle: "Content-aware dark paper preserving photo & chart colors", category: "View", icon: "moon.stars.fill", shortcut: "⌃⌘D") {
                if let v = vm {
                    v.pageReadingFilter = (v.pageReadingFilter == .darkNight) ? .original : .darkNight
                }
            },
            CommandPaletteItem(id: "v2.sepia_mode", title: "Warm Sepia Book Reading Mode", subtitle: "Soft parchment page appearance for comfortable reading", category: "View", icon: "book.pages.fill", shortcut: "") {
                vm?.pageReadingFilter = .warmSepia
            },
            CommandPaletteItem(id: "v2.eink_mode", title: "E-Ink High Contrast Reading Mode", subtitle: "Crisp monochrome e-reader page appearance", category: "View", icon: "circle.lefthalf.filled.inverse", shortcut: "") {
                vm?.pageReadingFilter = .eInkGrayscale
            },
            CommandPaletteItem(id: "v2.split_view", title: "Toggle Dual-Pane Split View", subtitle: "View two pages of this PDF or two tabs side-by-side", category: "View", icon: "rectangle.split.2x1.fill", shortcut: "⌃⌘S") {
                vm?.isSplitViewActive.toggle()
            },
            CommandPaletteItem(id: "v2.nav_back", title: "Navigate Back in History", subtitle: "Return to previous page before jump", category: "View", icon: "chevron.backward.square", shortcut: "⌘[") {
                vm?.navigateBack()
            },
            CommandPaletteItem(id: "v2.nav_forward", title: "Navigate Forward in History", subtitle: "Go forward in page jump history", category: "View", icon: "chevron.forward.square", shortcut: "⌘]") {
                vm?.navigateForward()
            },
            CommandPaletteItem(id: "v2.auto_crop", title: "Auto-Crop White Margins (All Pages)", subtitle: "Automatically detect content bounds and trim outer whitespace", category: "Page", icon: "crop.rotate", shortcut: "") {
                vm?.autoTrimWhiteMargins(padding: 14.0, scope: 2)
            },
            CommandPaletteItem(id: "v2.reset_crop", title: "Reset All Crop Boxes to Original Size", subtitle: "Restore full MediaBox dimensions across all pages", category: "Page", icon: "arrow.up.left.and.arrow.down.right", shortcut: "") {
                vm?.resetAllCropBoxes()
            },
            CommandPaletteItem(id: "v2.enhance_scan", title: "Enhance Scanned Document…", subtitle: "Whiten gray scans, boost contrast, sharpen & despeckle", category: "Convert", icon: "wand.and.stars", shortcut: "") {
                vm?.showEnhanceScanSheet = true
            },
            CommandPaletteItem(id: "v2.measure", title: "Measure Distance, Perimeter & Area…", subtitle: "Open calibrated ruler & scale studio", category: "Tools", icon: "ruler.fill", shortcut: "") {
                vm?.showMeasureCalibrationSheet = true
            },
            CommandPaletteItem(id: "v2.page_labels", title: "Custom Page Numbering / Labels…", subtitle: "Assign Roman numerals (i, ii, iii) or section prefixes", category: "Page", icon: "tag.fill", shortcut: "") {
                vm?.showPageLabelsSheet = true
            },
            CommandPaletteItem(id: "v2.copy_md", title: "Copy Current Page as Clean Markdown", subtitle: "Copy de-hyphenated Markdown text to clipboard", category: "Convert", icon: "doc.plaintext", shortcut: "⇧⌘M") {
                vm?.copyCurrentPageAsMarkdown()
            },
            CommandPaletteItem(id: "v2.copy_doc_md", title: "Copy Entire Document as Markdown", subtitle: "Copy all pages as structured Markdown", category: "Convert", icon: "doc.on.clipboard", shortcut: "⌥⇧⌘M") {
                vm?.copyEntireDocumentAsMarkdown()
            },
            CommandPaletteItem(id: "v2.save_flattened", title: "Save Flattened PDF Copy…", subtitle: "Bake annotations & form fields permanently into static pages", category: "File", icon: "square.2.layers.3d.bottom.filled", shortcut: "") {
                vm?.presentSaveFlattenedPanel()
            },
            CommandPaletteItem(id: "v2.save_grayscale", title: "Save Grayscale PDF Copy…", subtitle: "Export clean monochrome grayscale copy", category: "Convert", icon: "circle.lefthalf.filled", shortcut: "") {
                vm?.presentSaveGrayscalePanel()
            },
            CommandPaletteItem(id: "v2.read_aloud", title: "Read Document Out Loud (Offline TTS)", subtitle: "Speak pages aloud using macOS voice synthesis", category: "Tools", icon: "speaker.wave.2.fill", shortcut: "") {
                if let v = vm {
                    if EmDocReadAloudService.shared.isSpeaking {
                        EmDocReadAloudService.shared.stop()
                    } else {
                        EmDocReadAloudService.shared.startReading(viewModel: v)
                    }
                }
            },
            CommandPaletteItem(id: "v2.redaction_audit", title: "Verify Redaction & Privacy Audit…", subtitle: "Prove zero hidden text or metadata remains & export burned copy", category: "Security", icon: "checkmark.shield.fill", shortcut: "") {
                vm?.showRedactionAuditSheet = true
            },
            CommandPaletteItem(id: "v2.export_annots", title: "Export Annotations & Bookmarks (JSON)…", subtitle: "Save portable annotations bundle to disk", category: "File", icon: "square.and.arrow.up", shortcut: "") {
                vm?.presentExportAnnotationsPanel()
            },
            CommandPaletteItem(id: "v2.import_annots", title: "Import Annotations & Bookmarks (JSON)…", subtitle: "Restore portable annotations bundle into document", category: "File", icon: "square.and.arrow.down", shortcut: "") {
                vm?.presentImportAnnotationsPanel()
            },
            CommandPaletteItem(id: "v2.whats_new", title: "What's New in EmDoc 2.0", subtitle: "View all new v2.0 features, shortcuts, and extensions", category: "Help", icon: "sparkles.rectangle.stack.fill", shortcut: "") {
                vm?.showWhatsNewV2Sheet = true
            },
            CommandPaletteItem(id: "v2.named_sessions", title: "Saved Multi-Tab Workspace Sessions…", subtitle: "Save or reload named sets of PDF tabs, pages & zoom", category: "File", icon: "square.stack.3d.up.fill", shortcut: "") {
                workspaceManager.showNamedSessionsModal = true
            },
            CommandPaletteItem(id: "v2.remove_blanks", title: "Detect & Remove Blank Pages", subtitle: "Automatically strip blank separator or scanner pages", category: "Page", icon: "doc.badge.minus", shortcut: "") {
                _ = vm?.removeBlankPages()
            },
            CommandPaletteItem(id: "v2.halve_spreads", title: "Split Double-Page Spreads Down Middle", subtitle: "Cut wide scanned book spreads into single pages", category: "Page", icon: "book.closed", shortcut: "") {
                vm?.splitDoublePageSpreads(rightToLeftOrder: false)
            },
            CommandPaletteItem(id: "v2.nup_booklet", title: "N-Up, Booklet Imposition & Page Sizing…", subtitle: "Create 2/4/6/9-Up sheets, saddle-stitch booklets, or uniform A4/Letter", category: "Page", icon: "rectangle.grid.2x2.fill", shortcut: "") {
                vm?.showLayoutImpositionSheet = true
            },
            CommandPaletteItem(id: "v2.qr_stamp", title: "Stamp Offline QR Code on Page…", subtitle: "Generate vector/high-DPI QR code for URLs or verification IDs", category: "Tools", icon: "qrcode", shortcut: "") {
                vm?.showQrStampSheet = true
            },
            CommandPaletteItem(id: "v2.strip_annots", title: "Strip All Annotations & Markup", subtitle: "Remove all highlights, sticky notes, stamps & drawings", category: "Edit", icon: "eraser", shortcut: "") {
                vm?.stripAllAnnotationsFromDocument()
            },
            CommandPaletteItem(id: "v2.unlock_forms", title: "Unlock Read-Only Form Fields", subtitle: "Make locked/read-only AcroForm widgets editable", category: "Tools", icon: "lock.open.fill", shortcut: "") {
                _ = vm?.unlockReadOnlyFormFields()
            },
            CommandPaletteItem(id: "ent.pii_redact", title: "Smart PII Pattern Redaction (SSN / Cards / Emails)…", subtitle: "Auto-detect sensitive PII & stamp FOIA/GDPR/HIPAA exemption codes", category: "Security", icon: "eye.trianglebadge.exclamationmark.fill", shortcut: "") {
                vm?.showSmartPiiRedactionSheet = true
            },
            CommandPaletteItem(id: "ent.digital_sign", title: "Cryptographic Digital Signature (X.509 / PKCS#12)…", subtitle: "Sign PDF with ECDSA-P256 / PKCS#12 identity or verify signatures", category: "Security", icon: "checkmark.seal.text.page.fill", shortcut: "") {
                vm?.showDigitalSignatureSheet = true
            },
            CommandPaletteItem(id: "ent.attachments", title: "Embedded File Attachments & Portfolio…", subtitle: "Attach or extract XML e-invoices (Factur-X), spreadsheets & files", category: "File", icon: "paperclip.circle.fill", shortcut: "") {
                vm?.showAttachmentsSheet = true
            },
            CommandPaletteItem(id: "ent.preflight", title: "PDF/UA Accessibility, Preflight & XRef Repair…", subtitle: "Run 12-point compliance audit, byte breakdown & rebuild XRef", category: "Tools", icon: "checklist.checked", shortcut: "") {
                vm?.showPreflightAuditSheet = true
            },
            CommandPaletteItem(id: "ent.batch_pipeline", title: "Enterprise Batch Pipeline Processor…", subtitle: "Run automated multi-file Bates, Watermark, Archive or Markdown workflows", category: "Tools", icon: "gearshape.2.fill", shortcut: "") {
                workspaceManager.showBatchPipelineModal = true
            },
            CommandPaletteItem(id: "ent.pdfa_export", title: "Export ISO 19005 PDF/A-2b Archive…", subtitle: "Save standards-tagged long-term archival PDF copy", category: "Convert", icon: "archivebox.fill", shortcut: "") {
                guard let v = vm else { return }
                let sp = NSSavePanel()
                sp.allowedContentTypes = [.pdf]
                sp.nameFieldStringValue = (v.currentUrl?.deletingPathExtension().lastPathComponent ?? "Document") + "_PDFA2b.pdf"
                if sp.runModal() == .OK, let dest = sp.url {
                    _ = v.exportPdfAArchiveCopy(to: dest)
                }
            },
            CommandPaletteItem(id: "ent.poster_tile", title: "Poster / Blueprint 2×2 Tile Split…", subtitle: "Tile oversized pages across 2×2 standard sheets with overlap & cut marks", category: "Page", icon: "square.grid.3x3.topleft.filled", shortcut: "") {
                guard let v = vm, let tiled = v.generatePosterTiledDocument(gridDimension: 2) else { return }
                let sp = NSSavePanel()
                sp.allowedContentTypes = [.pdf]
                sp.nameFieldStringValue = (v.currentUrl?.deletingPathExtension().lastPathComponent ?? "Blueprint") + "_Tiled2x2.pdf"
                if sp.runModal() == .OK, let dest = sp.url {
                    _ = tiled.write(to: dest)
                }
            },
            CommandPaletteItem(id: "ent.xfdf_export", title: "Export ISO 19444 XFDF Annotations (.xfdf)…", subtitle: "Export standard XML annotations for SharePoint / iManage / DMS", category: "File", icon: "chevron.left.forwardslash.chevron.right", shortcut: "") {
                guard let v = vm else { return }
                let sp = NSSavePanel()
                sp.nameFieldStringValue = (v.currentUrl?.deletingPathExtension().lastPathComponent ?? "Document") + ".xfdf"
                if sp.runModal() == .OK, let dest = sp.url {
                    try? Data(v.exportAnnotationsToXfdfString().utf8).write(to: dest)
                }
            }
        ]
    }

    private var filteredCommands: [CommandPaletteItem] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty { return commands }
        return commands.filter {
            $0.title.lowercased().contains(q) ||
            $0.subtitle.lowercased().contains(q) ||
            $0.category.lowercased().contains(q)
        }
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Search Input Header
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.accentColor)

                TextField("Type a command or search tools (e.g. Split, Bates, Crop, Compare, OCR)…", text: $searchText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 14))
                    .onSubmit {
                        executeSelected()
                    }

                if !searchText.isEmpty {
                    Button(action: { searchText = "" }) {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                }

                Text("ESC")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.secondary.opacity(0.12))
                    .cornerRadius(4)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(Color(NSColor.controlBackgroundColor))

            Divider()

            // Results List
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 2) {
                        if filteredCommands.isEmpty {
                            VStack(spacing: 8) {
                                Image(systemName: "sparkle.magnifyingglass")
                                    .font(.system(size: 28))
                                    .foregroundColor(.secondary)
                                Text("No matching commands for \"\(searchText)\"")
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundColor(.secondary)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 40)
                        } else {
                            ForEach(Array(filteredCommands.enumerated()), id: \.element.id) { idx, item in
                                let isSelected = (idx == selectedIndex)
                                Button(action: {
                                    selectedIndex = idx
                                    executeSelected()
                                }) {
                                    HStack(spacing: 12) {
                                        Image(systemName: item.icon)
                                            .font(.system(size: 14, weight: .semibold))
                                            .foregroundColor(isSelected ? .white : .accentColor)
                                            .frame(width: 24)

                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(item.title)
                                                .font(.system(size: 13, weight: .semibold))
                                                .foregroundColor(isSelected ? .white : .primary)
                                            Text(item.subtitle)
                                                .font(.system(size: 11))
                                                .foregroundColor(isSelected ? .white.opacity(0.85) : .secondary)
                                                .lineLimit(1)
                                        }

                                        Spacer()

                                        Text(item.category.uppercased())
                                            .font(.system(size: 9, weight: .bold))
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(isSelected ? Color.white.opacity(0.2) : Color.secondary.opacity(0.12))
                                            .foregroundColor(isSelected ? .white : .secondary)
                                            .cornerRadius(4)

                                        if !item.shortcut.isEmpty {
                                            Text(item.shortcut)
                                                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 2)
                                                .background(isSelected ? Color.white.opacity(0.22) : Color.secondary.opacity(0.1))
                                                .foregroundColor(isSelected ? .white : .primary)
                                                .cornerRadius(4)
                                        }
                                    }
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(isSelected ? Color.accentColor : Color.clear)
                                    .cornerRadius(6)
                                }
                                .buttonStyle(.plain)
                                .id(idx)
                            }
                        }
                    }
                    .padding(10)
                }
                .onChange(of: searchText) { _, _ in
                    selectedIndex = 0
                }
            }

            Divider()

            // Footer
            HStack {
                Text("\(filteredCommands.count) commands available")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                Spacer()
                Text("Press ↵ to run • Esc to close")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(Color(NSColor.controlBackgroundColor))
        }
        .frame(width: 620, height: 440)
        .background(Color(NSColor.windowBackgroundColor))
    }

    private func executeSelected() {
        let list = filteredCommands
        guard selectedIndex >= 0 && selectedIndex < list.count else { return }
        let cmd = list[selectedIndex]
        isPresented = false
        DispatchQueue.main.async {
            cmd.action()
        }
    }
}

// MARK: - 2. Split Document Sheet View
public struct SplitDocumentSheetView: View {
    @ObservedObject public var viewModel: DocumentViewModel
    @Binding public var isPresented: Bool

    @State private var splitStrategy: Int = 0 // 0 = Every N pages, 1 = Into N files, 2 = Custom ranges, 3 = By bookmarks
    @State private var pagesPerFile: Int = 1
    @State private var numberOfFiles: Int = 2
    @State private var customRangeString: String = "1-2, 3-4"

    public init(viewModel: DocumentViewModel, isPresented: Binding<Bool>) {
        self.viewModel = viewModel
        self._isPresented = isPresented
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Image(systemName: "scissors")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(.accentColor)
                Text("Split PDF Document")
                    .font(.headline)
                Spacer()
                Text("\(viewModel.pageCount) page(s) total")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Divider()

            Picker("Split Method:", selection: $splitStrategy) {
                Text("Split every N pages").tag(0)
                Text("Divide into N equal files").tag(1)
                Text("Custom page ranges").tag(2)
                Text("Split by top-level bookmarks (\(viewModel.bookmarks.count))").tag(3)
            }
            .pickerStyle(.radioGroup)

            Group {
                if splitStrategy == 0 {
                    Stepper("Pages per output file: \(pagesPerFile)", value: $pagesPerFile, in: 1...max(1, viewModel.pageCount))
                } else if splitStrategy == 1 {
                    Stepper("Number of output files: \(numberOfFiles)", value: $numberOfFiles, in: 2...max(2, viewModel.pageCount))
                } else if splitStrategy == 2 {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Enter comma-separated page ranges (each becomes a separate PDF):")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        TextField("e.g. 1-3, 4-6, 7-10", text: $customRangeString)
                            .textFieldStyle(.roundedBorder)
                    }
                } else {
                    Text(viewModel.bookmarks.isEmpty ? "No bookmarks found — will export as 1 file unless bookmarks are added first." : "Will split at \(viewModel.bookmarks.count) bookmark boundary(s).")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .padding(.leading, 8)

            Divider()

            HStack {
                Button("Cancel") {
                    isPresented = false
                }
                Spacer()
                Button("Choose Output Folder & Split…") {
                    let panel = NSOpenPanel()
                    panel.canChooseFiles = false
                    panel.canChooseDirectories = true
                    panel.canCreateDirectories = true
                    panel.prompt = "Split Here"
                    if panel.runModal() == .OK, let folder = panel.url {
                        let mode: SplitDocumentMode
                        switch splitStrategy {
                        case 0: mode = .everyNPages(pagesPerFile)
                        case 1: mode = .intoNFiles(numberOfFiles)
                        case 2: mode = .customRanges(customRangeString)
                        default: mode = .byBookmarks
                        }
                        _ = viewModel.splitDocument(mode: mode, outputDirectory: folder)
                        isPresented = false
                    }
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(20)
        .frame(width: 440)
    }
}

// MARK: - 3. Bates Numbering Sheet View
public struct BatesNumberingSheetView: View {
    @ObservedObject public var viewModel: DocumentViewModel
    @Binding public var isPresented: Bool

    @State private var prefix: String = "DOC-"
    @State private var suffix: String = ""
    @State private var startNumber: Int = 1
    @State private var digits: Int = 6
    @State private var position: BatesPosition = .bottomRight
    @State private var fontSize: Double = 10
    @State private var fontColor: Color = .black

    public init(viewModel: DocumentViewModel, isPresented: Binding<Bool>) {
        self.viewModel = viewModel
        self._isPresented = isPresented
    }

    private var previewConfig: BatesNumberingConfiguration {
        BatesNumberingConfiguration(
            prefix: prefix,
            suffix: suffix,
            startNumber: startNumber,
            digits: digits,
            position: position,
            fontSize: CGFloat(fontSize),
            fontColor: fontColor
        )
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Image(systemName: "number.square.fill")
                    .font(.system(size: 18))
                    .foregroundColor(.accentColor)
                Text("Bates Numbering")
                    .font(.headline)
                Spacer()
                Text("Preview: \(previewConfig.formattedLabel(forOffset: 0))")
                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color.accentColor.opacity(0.12))
                    .cornerRadius(5)
            }

            Divider()

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Prefix").font(.caption).foregroundColor(.secondary)
                    TextField("DOC-", text: $prefix).textFieldStyle(.roundedBorder)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("Suffix").font(.caption).foregroundColor(.secondary)
                    TextField("Optional", text: $suffix).textFieldStyle(.roundedBorder)
                }
            }

            HStack(spacing: 16) {
                Stepper("Start #: \(startNumber)", value: $startNumber, in: 1...999999)
                Stepper("Digits: \(digits)", value: $digits, in: 3...10)
            }

            Picker("Position on Page:", selection: $position) {
                ForEach(BatesPosition.allCases) { pos in
                    Text(pos.rawValue).tag(pos)
                }
            }

            HStack(spacing: 12) {
                Text("Font Size: \(Int(fontSize)) pt").font(.caption)
                Slider(value: $fontSize, in: 8...20, step: 1)
                ColorPicker("Color", selection: $fontColor)
            }

            Divider()

            HStack {
                Button("Remove Existing Bates") {
                    viewModel.removeBatesNumbering()
                    isPresented = false
                }
                .foregroundColor(.red)

                Spacer()

                Button("Cancel") {
                    isPresented = false
                }

                Button("Apply Bates Numbering") {
                    viewModel.applyBatesNumbering(config: previewConfig)
                    isPresented = false
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(20)
        .frame(width: 460)
    }
}

// MARK: - 4. Crop Page / Set Page Boxes Sheet View
public struct CropPageSheetView: View {
    @ObservedObject public var viewModel: DocumentViewModel
    @Binding public var isPresented: Bool

    @State private var topMargin: Double = 18
    @State private var bottomMargin: Double = 18
    @State private var leftMargin: Double = 18
    @State private var rightMargin: Double = 18
    @State private var applyScope: Int = 0 // 0 = Current Page, 1 = Selected Pages, 2 = All Pages

    public init(viewModel: DocumentViewModel, isPresented: Binding<Bool>) {
        self.viewModel = viewModel
        self._isPresented = isPresented
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Image(systemName: "crop")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(.accentColor)
                Text("Crop Pages / Set Page Boxes")
                    .font(.headline)
                Spacer()
            }

            Divider()

            HStack(spacing: 8) {
                Text("Quick Presets:")
                    .font(.caption)
                    .foregroundColor(.secondary)
                Button("0.25 in (18 pt)") {
                    topMargin = 18; bottomMargin = 18; leftMargin = 18; rightMargin = 18
                }
                .controlSize(.small)
                Button("0.5 in (36 pt)") {
                    topMargin = 36; bottomMargin = 36; leftMargin = 36; rightMargin = 36
                }
                .controlSize(.small)
                Button("1.0 in (72 pt)") {
                    topMargin = 72; bottomMargin = 72; leftMargin = 72; rightMargin = 72
                }
                .controlSize(.small)
            }

            Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 10) {
                GridRow {
                    Text("Top Margin: \(Int(topMargin)) pt").frame(width: 130, alignment: .leading)
                    Slider(value: $topMargin, in: 0...180, step: 2)
                }
                GridRow {
                    Text("Bottom Margin: \(Int(bottomMargin)) pt").frame(width: 130, alignment: .leading)
                    Slider(value: $bottomMargin, in: 0...180, step: 2)
                }
                GridRow {
                    Text("Left Margin: \(Int(leftMargin)) pt").frame(width: 130, alignment: .leading)
                    Slider(value: $leftMargin, in: 0...180, step: 2)
                }
                GridRow {
                    Text("Right Margin: \(Int(rightMargin)) pt").frame(width: 130, alignment: .leading)
                    Slider(value: $rightMargin, in: 0...180, step: 2)
                }
            }

            Picker("Apply To:", selection: $applyScope) {
                Text("Current Page (Page \(viewModel.currentPageIndex + 1))").tag(0)
                Text("Selected Pages (\(viewModel.selectedPageIndices.count))").tag(1)
                Text("All Pages (\(viewModel.pageCount))").tag(2)
            }
            .pickerStyle(.segmented)

            Divider()

            HStack {
                Button("Auto-Trim White Margins") {
                    viewModel.autoTrimWhiteMargins(padding: 14.0, scope: applyScope)
                    isPresented = false
                }
                .buttonStyle(.bordered)
                .help("Automatically detect content bounds and trim excess outer whitespace")

                Button("Reset Crop") {
                    viewModel.resetAllCropBoxes()
                    isPresented = false
                }
                .buttonStyle(.bordered)

                Spacer()

                Button("Cancel") {
                    isPresented = false
                }
                Button("Apply Crop") {
                    let config = CropMarginsConfiguration(
                        top: CGFloat(topMargin),
                        bottom: CGFloat(bottomMargin),
                        left: CGFloat(leftMargin),
                        right: CGFloat(rightMargin),
                        applyToAllPages: applyScope == 2,
                        applyToSelectedPages: applyScope == 1
                    )
                    viewModel.cropPages(config: config)
                    isPresented = false
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(20)
        .frame(width: 440)
    }
}

// MARK: - 5. Word Count & Document Statistics Sheet View
public struct WordCountSheetView: View {
    @ObservedObject public var viewModel: DocumentViewModel
    @Binding public var isPresented: Bool

    public init(viewModel: DocumentViewModel, isPresented: Binding<Bool>) {
        self.viewModel = viewModel
        self._isPresented = isPresented
    }

    public var body: some View {
        let stats = viewModel.computeWordCountStats()
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Image(systemName: "textformat.123")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(.accentColor)
                Text("Word Count & Document Statistics")
                    .font(.headline)
                Spacer()
                Text(viewModel.documentTitle)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }

            Divider()

            HStack(alignment: .top, spacing: 20) {
                // Current Page Column
                VStack(alignment: .leading, spacing: 8) {
                    Text("CURRENT PAGE (PAGE \(viewModel.currentPageIndex + 1))")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.secondary)
                    statRow(label: "Words", value: "\(stats.currentPageWords)")
                    statRow(label: "Characters (with spaces)", value: "\(stats.currentPageCharactersWithSpaces)")
                    statRow(label: "Characters (no spaces)", value: "\(stats.currentPageCharactersWithoutSpaces)")
                    statRow(label: "Lines", value: "\(stats.currentPageLines)")
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(NSColor.controlBackgroundColor))
                .cornerRadius(8)

                // Entire Document Column
                VStack(alignment: .leading, spacing: 8) {
                    Text("ENTIRE DOCUMENT (\(stats.totalPages) PAGES)")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.secondary)
                    statRow(label: "Words", value: "\(stats.documentWords)")
                    statRow(label: "Characters (with spaces)", value: "\(stats.documentCharactersWithSpaces)")
                    statRow(label: "Characters (no spaces)", value: "\(stats.documentCharactersWithoutSpaces)")
                    statRow(label: "Lines", value: "\(stats.documentLines)")
                    statRow(label: "Paragraphs", value: "\(stats.documentParagraphs)")
                    statRow(label: "Reading Time", value: "~\(stats.estimatedReadingMinutes) min")
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(NSColor.controlBackgroundColor))
                .cornerRadius(8)
            }

            HStack(spacing: 16) {
                Label("Annotations: \(stats.totalAnnotations)", systemImage: "highlighter")
                    .font(.caption)
                Label("Form Fields: \(stats.totalFormFields)", systemImage: "doc.text.fill.viewfinder")
                    .font(.caption)
                Label("Bookmarks: \(stats.totalBookmarks)", systemImage: "bookmark.fill")
                    .font(.caption)
                Spacer()
            }
            .foregroundColor(.secondary)

            Divider()

            HStack {
                Spacer()
                Button("Done") {
                    isPresented = false
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(20)
        .frame(width: 520)
    }

    private func statRow(label: String, value: String) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 12))
                .foregroundColor(.secondary)
            Spacer()
            Text(value)
                .font(.system(size: 12, weight: .semibold, design: .monospaced))
        }
    }
}

// MARK: - 6. Compare PDF Documents Sheet View (v2.0: Visual Side-by-Side + Pixel Diff + Text Diff)
public struct ComparePdfSheetView: View {
    @ObservedObject public var viewModel: DocumentViewModel
    @Binding public var isPresented: Bool
    @State private var comparisonReport: PdfComparisonReport? = nil
    @State private var comparedUrl: URL? = nil
    @State private var comparedDoc: PDFDocument? = nil
    @State private var compareTab: Int = 0 // 0 = Visual Side-by-Side, 1 = Pixel Diff Overlay, 2 = Text Diff List
    @State private var inspectPageIndex: Int = 0
    @State private var leftImg: NSImage? = nil
    @State private var rightImg: NSImage? = nil
    @State private var diffImg: NSImage? = nil
    @State private var pixelDiffRatio: Double = 0.0

    public init(viewModel: DocumentViewModel, isPresented: Binding<Bool>) {
        self.viewModel = viewModel
        self._isPresented = isPresented
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Image(systemName: "square.split.2x1")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(.accentColor)
                Text("Compare PDF Documents")
                    .font(.headline)
                Spacer()
                if comparisonReport != nil {
                    Picker("", selection: $compareTab) {
                        Text("Side-by-Side").tag(0)
                        Text("Pixel Diff").tag(1)
                        Text("Text Changes").tag(2)
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 280)
                    .controlSize(.small)
                }
                Button("Select Comparison PDF…") {
                    let panel = NSOpenPanel()
                    panel.allowedContentTypes = [.pdf]
                    panel.allowsMultipleSelection = false
                    panel.canChooseDirectories = false
                    panel.prompt = "Compare"
                    if panel.runModal() == .OK, let url = panel.url {
                        comparedUrl = url
                        comparedDoc = PDFDocument(url: url)
                        inspectPageIndex = 0
                        comparisonReport = viewModel.compareWithDocument(at: url)
                        refreshVisualDiff()
                    }
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
            }

            Divider()

            if let report = comparisonReport {
                HStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Base Document").font(.caption2).foregroundColor(.secondary)
                        Text("\(report.leftTitle) (\(report.leftPageCount)p)").font(.system(size: 12, weight: .semibold)).lineLimit(1)
                    }
                    Image(systemName: "arrow.left.and.right")
                        .foregroundColor(.secondary)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Compared Document").font(.caption2).foregroundColor(.secondary)
                        Text("\(report.rightTitle) (\(report.rightPageCount)p)").font(.system(size: 12, weight: .semibold)).lineLimit(1)
                    }
                    Spacer()
                    Text(String(format: "%.0f%% Text Match", report.similarityPercentage))
                        .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(report.similarityPercentage >= 99.9 ? Color.green.opacity(0.18) : Color.orange.opacity(0.18))
                        .foregroundColor(report.similarityPercentage >= 99.9 ? .green : .orange)
                        .cornerRadius(6)
                }

                HStack(spacing: 12) {
                    Label("\(report.identicalPages) Identical", systemImage: "checkmark.circle.fill")
                        .foregroundColor(.green)
                        .font(.caption)
                    Label("\(report.modifiedPages) Modified", systemImage: "pencil.circle.fill")
                        .foregroundColor(.orange)
                        .font(.caption)
                    Label("\(report.addedOrRemovedPages) Added/Removed", systemImage: "plusminus.circle.fill")
                        .foregroundColor(.red)
                        .font(.caption)

                    Spacer()

                    if compareTab != 2 {
                        let maxP = max(report.leftPageCount, report.rightPageCount)
                        HStack(spacing: 6) {
                            Button(action: {
                                if inspectPageIndex > 0 {
                                    inspectPageIndex -= 1
                                    refreshVisualDiff()
                                }
                            }) {
                                Image(systemName: "chevron.left")
                            }
                            .disabled(inspectPageIndex <= 0)
                            .controlSize(.mini)

                            Text("Page \(inspectPageIndex + 1) / \(max(1, maxP))")
                                .font(.system(size: 11, weight: .semibold, design: .monospaced))

                            Button(action: {
                                if inspectPageIndex + 1 < maxP {
                                    inspectPageIndex += 1
                                    refreshVisualDiff()
                                }
                            }) {
                                Image(systemName: "chevron.right")
                            }
                            .disabled(inspectPageIndex + 1 >= maxP)
                            .controlSize(.mini)
                        }
                    }
                }

                if compareTab == 0 {
                    // Side-by-Side Visual Preview
                    HStack(spacing: 12) {
                        VStack(spacing: 4) {
                            Text("BASE • PAGE \(inspectPageIndex + 1)").font(.system(size: 9.5, weight: .bold)).foregroundColor(.secondary)
                            ZStack {
                                RoundedRectangle(cornerRadius: 8).fill(Color(NSColor.controlBackgroundColor))
                                if let li = leftImg {
                                    Image(nsImage: li).resizable().scaledToFit().padding(8)
                                } else {
                                    Text("No page").font(.caption).foregroundColor(.secondary)
                                }
                            }
                            .frame(height: 260)
                        }
                        VStack(spacing: 4) {
                            Text("COMPARED • PAGE \(inspectPageIndex + 1)").font(.system(size: 9.5, weight: .bold)).foregroundColor(.secondary)
                            ZStack {
                                RoundedRectangle(cornerRadius: 8).fill(Color(NSColor.controlBackgroundColor))
                                if let ri = rightImg {
                                    Image(nsImage: ri).resizable().scaledToFit().padding(8)
                                } else {
                                    Text("No page").font(.caption).foregroundColor(.secondary)
                                }
                            }
                            .frame(height: 260)
                        }
                    }
                } else if compareTab == 1 {
                    // Pixel-Difference Highlight View
                    VStack(spacing: 6) {
                        HStack {
                            Circle().fill(Color.pink).frame(width: 8, height: 8)
                            Text(String(format: "Changed Pixels Highlighted in Magenta: %.2f%% of page area", pixelDiffRatio * 100.0))
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(.secondary)
                            Spacer()
                        }
                        ZStack {
                            RoundedRectangle(cornerRadius: 8).fill(Color(NSColor.controlBackgroundColor))
                            if let di = diffImg {
                                Image(nsImage: di).resizable().scaledToFit().padding(8)
                            } else {
                                ProgressView()
                            }
                        }
                        .frame(height: 255)
                    }
                } else {
                    // Text Diff Breakdown List
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 6) {
                            ForEach(report.pageDiffs) { diff in
                                HStack(alignment: .top, spacing: 10) {
                                    Text("Page \(diff.pageNumber)")
                                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                                        .frame(width: 62, alignment: .leading)

                                    Text(diff.status)
                                        .font(.system(size: 10, weight: .bold))
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(diff.status == "Identical" ? Color.green.opacity(0.15) : Color.orange.opacity(0.18))
                                        .foregroundColor(diff.status == "Identical" ? .green : .orange)
                                        .cornerRadius(4)

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("Words: \(diff.leftWordCount) → \(diff.rightWordCount)")
                                            .font(.system(size: 10, weight: .medium))
                                            .foregroundColor(.secondary)
                                        Text(diff.snippetDiff)
                                            .font(.system(size: 11))
                                            .foregroundColor(.primary)
                                            .lineLimit(2)
                                    }
                                    Spacer()
                                    Button("View") {
                                        inspectPageIndex = max(0, diff.pageNumber - 1)
                                        compareTab = 1
                                        refreshVisualDiff()
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.mini)
                                }
                                .padding(8)
                                .background(Color(NSColor.controlBackgroundColor))
                                .cornerRadius(6)
                            }
                        }
                    }
                    .frame(height: 260)
                }
            } else {
                VStack(spacing: 10) {
                    Image(systemName: "doc.on.doc")
                        .font(.system(size: 32))
                        .foregroundColor(.secondary)
                    Text("Click \"Select Comparison PDF…\" to visually compare side-by-side pages, highlight pixel-level changes, and inspect text diffs against \"\(viewModel.documentTitle)\".")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 440)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 54)
            }

            Divider()

            HStack {
                if let report = comparisonReport {
                    Button("Copy Diff Report (.md)") {
                        var lines = ["# PDF Comparison Report", "- Base: \(report.leftTitle) (\(report.leftPageCount)p)", "- Compared: \(report.rightTitle) (\(report.rightPageCount)p)", "- Similarity: \(String(format: "%.1f%%", report.similarityPercentage))", ""]
                        for d in report.pageDiffs {
                            lines.append("- **Page \(d.pageNumber)** [\(d.status)]: \(d.snippetDiff)")
                        }
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(lines.joined(separator: "\n"), forType: .string)
                        viewModel.saveStatusMessage = "Copied comparison report to clipboard."
                    }
                    .buttonStyle(.bordered)
                }
                Spacer()
                Button("Close") {
                    isPresented = false
                }
            }
        }
        .padding(20)
        .frame(width: 680)
    }

    private func refreshVisualDiff() {
        guard let lDoc = viewModel.pdfKitDoc, let rDoc = comparedDoc else { return }
        let pIdx = inspectPageIndex
        Task.detached(priority: .userInitiated) {
            let res = DocumentViewModel.renderVisualDiffPreview(leftDoc: lDoc, rightDoc: rDoc, pageIndex: pIdx)
            await MainActor.run {
                self.leftImg = res.leftImage
                self.rightImg = res.rightImage
                self.diffImg = res.diffOverlay
                self.pixelDiffRatio = res.changedPixelRatio
            }
        }
    }
}

// MARK: - 7. Page Background Color Sheet View
public struct PageBackgroundSheetView: View {
    @ObservedObject public var viewModel: DocumentViewModel
    @Binding public var isPresented: Bool

    @State private var bgColor: Color = Color(red: 0.98, green: 0.96, blue: 0.88)
    @State private var opacity: Double = 0.22
    @State private var applyToAll: Bool = true

    public init(viewModel: DocumentViewModel, isPresented: Binding<Bool>) {
        self.viewModel = viewModel
        self._isPresented = isPresented
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Image(systemName: "rectangle.fill")
                    .font(.system(size: 18))
                    .foregroundColor(.accentColor)
                Text("Page Background Color")
                    .font(.headline)
                Spacer()
            }

            Divider()

            HStack(spacing: 16) {
                ColorPicker("Background Color:", selection: $bgColor)
                HStack(spacing: 6) {
                    Text("Presets:").font(.caption).foregroundColor(.secondary)
                    Button("Sepia") { bgColor = Color(red: 0.96, green: 0.91, blue: 0.78) }.controlSize(.small)
                    Button("Mint") { bgColor = Color(red: 0.88, green: 0.97, blue: 0.90) }.controlSize(.small)
                    Button("Sky") { bgColor = Color(red: 0.88, green: 0.94, blue: 0.99) }.controlSize(.small)
                }
            }

            HStack {
                Text("Tint Intensity: \(Int(opacity * 100))%")
                    .font(.caption)
                Slider(value: $opacity, in: 0.05...0.65)
            }

            Toggle("Apply to all pages in document", isOn: $applyToAll)

            Divider()

            HStack {
                Button("Remove Backgrounds") {
                    viewModel.removePageBackgrounds()
                    isPresented = false
                }
                .foregroundColor(.red)

                Spacer()

                Button("Cancel") {
                    isPresented = false
                }

                Button("Apply Background") {
                    viewModel.applyPageBackground(color: bgColor, opacity: opacity, applyToAllPages: applyToAll)
                    isPresented = false
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(20)
        .frame(width: 440)
    }
}

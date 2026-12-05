import SwiftUI
import AppKit
import UniformTypeIdentifiers

public struct SettingsView: View {
    // General & System
    @AppStorage("emdoc_autosave_enabled") private var autoSaveEnabled: Bool = false
    @AppStorage("emdoc_autosave_interval") private var autoSaveInterval: Double = 30.0
    @AppStorage("emdoc_sync_page_selection") private var syncPageSelection: Bool = true
    @AppStorage("emdoc_default_continuous") private var defaultContinuous: Bool = true
    @AppStorage("emdoc_quit_on_window_close") private var quitOnWindowClose: Bool = false
    @AppStorage("emdoc_restore_tabs_on_launch") private var restoreTabsOnLaunch: Bool = true
    @AppStorage("emdoc_default_app_banner_dismissed") private var bannerDismissed: Bool = false
    @AppStorage("emdoc_default_initial_zoom") private var defaultInitialZoomRaw: String = DefaultInitialZoomMode.rememberPerFile.rawValue
    @AppStorage("emdoc_remember_position_per_file") private var rememberPositionPerFile: Bool = true
    @AppStorage("emdoc_watch_external_changes") private var watchExternalChanges: Bool = true
    @AppStorage("emdoc_autoreload_external_changes") private var autoReloadExternalChanges: Bool = false
    @AppStorage("emdoc_max_recent_files") private var maxRecentFiles: Int = 30
    @AppStorage("emdoc_menubar_extension_enabled") private var menuBarExtensionEnabled: Bool = true

    // Appearance & Canvas
    @AppStorage("emdoc_canvas_theme") private var canvasTheme: String = "system"
    @AppStorage("emdoc_canvas_custom_hex") private var canvasCustomHex: String = "#30343C"
    @AppStorage("emdoc_show_page_badges") private var showPageBadges: Bool = true

    // Drawing & Annotations
    @AppStorage("emdoc_default_drawing_color") private var defaultDrawingColorHex: String = "#000000"
    @AppStorage("emdoc_default_stroke_width") private var defaultStrokeWidth: Double = 3.0
    @AppStorage("emdoc_default_highlight_color") private var defaultHighlightColorHex: String = "#FFE066"

    // Security & Privacy
    @AppStorage("emdoc_auto_sanitize_export") private var autoSanitizeExport: Bool = false
    @AppStorage("emdoc_hidden_tools_csv") private var hiddenToolsCsv: String = ""
    @AppStorage("emdoc_tools_order_csv") private var toolsOrderCsv: String = ""

    @State private var hiddenTools: Set<String> = Set(UserDefaults.standard.stringArray(forKey: "emdoc_hidden_tools") ?? [])
    @State private var selectedTab: Int = 0
    @State private var defaultStatusText: String = ""
    @State private var resetNoticeText: String? = nil
    @ObservedObject private var updateService: AppUpdateService = .shared

    // Author Identity
    @State private var nameInput: String = CommentUserProfile.defaultName
    @State private var emailInput: String = CommentUserProfile.defaultEmail
    @State private var roleInput: String = CommentUserProfile.defaultRole
    @State private var savedNotice: Bool = false

    // Full catalog of customizable workstation tools
    struct ToolItem: Identifiable, Equatable {
        let id: String
        let title: String
        let subtitle: String
        let icon: String
        let category: String
    }

    private static let defaultCustomizableTools: [ToolItem] = [
        ToolItem(id: "highlight_markup", title: "Highlight & markup", subtitle: "Text & box highlights with color freeze", icon: "highlighter", category: "Edit"),
        ToolItem(id: "comments", title: "Add comments", subtitle: "Sticky notes, callouts, and drawing marks", icon: "text.bubble.fill", category: "Edit"),
        ToolItem(id: "organize", title: "Organize pages", subtitle: "Grid view: reorder, rotate, delete, or extract", icon: "rectangle.split.3x3", category: "Organize"),
        ToolItem(id: "print", title: "Print document", subtitle: "Direct printing with full macOS print dialog (⌘P)", icon: "printer.fill", category: "Organize"),
        ToolItem(id: "combine", title: "Combine files", subtitle: "Merge multiple PDFs with page reordering", icon: "doc.on.doc.fill", category: "Organize"),
        ToolItem(id: "export", title: "Export a PDF", subtitle: "Convert to Word, Excel, PPTX, or image", icon: "arrow.up.doc.fill", category: "Convert"),
        ToolItem(id: "compress", title: "Compress a PDF", subtitle: "Reduce file size with 3 quality presets", icon: "arrow.down.right.and.arrow.up.left", category: "Convert"),
        ToolItem(id: "fill_sign", title: "Fill & Sign", subtitle: "Quick mark placement: text, checkmark, cross", icon: "signature", category: "Sign"),
        ToolItem(id: "forms", title: "Prepare a form", subtitle: "Build text fields, checkboxes & signature blocks", icon: "doc.text.fill.viewfinder", category: "Sign"),
        ToolItem(id: "add_stamp", title: "Add a stamp", subtitle: "Approved, Confidential, Draft, Received & custom", icon: "seal.fill", category: "Sign"),
        ToolItem(id: "watermark", title: "Watermark", subtitle: "Add customized watermark across pages or current page", icon: "water.waves", category: "Edit"),
        ToolItem(id: "header_footer", title: "Header and footer", subtitle: "Add running headers, dates, and page numbers", icon: "rectangle.split.1x2", category: "Edit"),
        ToolItem(id: "protect", title: "Protect a PDF", subtitle: "FIPS AES-256 encryption & permission flags", icon: "lock.shield.fill", category: "Security"),
        ToolItem(id: "redact", title: "Redact a PDF", subtitle: "Permanent blackout & sensitive phrase redaction", icon: "xmark.seal.fill", category: "Security"),
        ToolItem(id: "bookmarks", title: "Bookmarks", subtitle: "Organize, jump to, and export document bookmarks", icon: "bookmark.fill", category: "Edit"),
        ToolItem(id: "certificate", title: "Use a certificate", subtitle: "Export certified tamper-evident audit copy", icon: "checkmark.seal.fill", category: "Security")
    ]

    @State private var orderedTools: [ToolItem] = []

    public init() {}

    private var isEmDocDefaultViewer: Bool {
        #if os(macOS)
        guard let defaultHandler = LSCopyDefaultRoleHandlerForContentType(UTType.pdf.identifier as CFString, .all)?.takeRetainedValue() as String? else {
            return false
        }
        let myId = Bundle.main.bundleIdentifier ?? "com.cogify.me"
        return defaultHandler.caseInsensitiveCompare(myId) == .orderedSame
        #else
        return true
        #endif
    }

    public var body: some View {
        VStack(spacing: 0) {
            Picker("", selection: $selectedTab) {
                Text("General").tag(0)
                Text("Appearance").tag(1)
                Text("Tools Drawer").tag(2)
                Text("Extensions").tag(3)
                Text("Security").tag(4)
                Text("About").tag(5)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 20)
            .padding(.top, 16)
            .padding(.bottom, 12)

            Divider()

            Group {
                switch selectedTab {
                case 0:
                    generalTab
                case 1:
                    appearanceTab
                case 2:
                    toolsCustomizationTab
                case 3:
                    extensionsAndAutomationTab
                case 4:
                    securityTab
                case 5:
                    publisherTab
                default:
                    generalTab
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(width: 660, height: 560)
        .onAppear {
            checkDefaultStatus()
        }
    }

    private func checkDefaultStatus() {
        if isEmDocDefaultViewer {
            defaultStatusText = "✓ EmDoc is currently your default application for PDFs."
        } else {
            defaultStatusText = "EmDoc is not currently your default application."
        }
    }

    // MARK: - Tab 0: General Tab
    private var generalTab: some View {
        Form {
            Section(header: Text("DEFAULT APPLICATION").font(.caption).fontWeight(.bold).foregroundColor(.secondary)) {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("System Default PDF Handler")
                            .font(.system(size: 12, weight: .semibold))
                        Text(defaultStatusText)
                            .font(.system(size: 11))
                            .foregroundColor(isEmDocDefaultViewer ? .green : .secondary)
                    }
                    Spacer()
                    if !isEmDocDefaultViewer {
                        Button("Set as Default") {
                            let bundleId = (Bundle.main.bundleIdentifier ?? "com.cogify.me") as CFString
                            let pdfId = UTType.pdf.identifier as CFString
                            let _ = LSSetDefaultRoleHandlerForContentType(pdfId, .all, bundleId)
                            checkDefaultStatus()
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                    }
                }
            }

            Section(header: Text("DEFAULT VIEW, PER-FILE MEMORY & LIVE FILE WATCHER").font(.caption).fontWeight(.bold).foregroundColor(.secondary)) {
                Picker("Default Zoom on Open:", selection: $defaultInitialZoomRaw) {
                    ForEach(DefaultInitialZoomMode.allCases) { mode in
                        Text(mode.displayName).tag(mode.rawValue)
                    }
                }

                Toggle("Remember last read page, zoom & reading mode per PDF file", isOn: $rememberPositionPerFile)
                Toggle("Watch open PDFs for external disk changes (LaTeX / Typst / Scanners)", isOn: $watchExternalChanges)
                if watchExternalChanges {
                    Toggle("Auto-reload external updates silently when unmodified (preserves page & zoom)", isOn: $autoReloadExternalChanges)
                        .padding(.leading, 14)
                }

                Stepper("Recent files to keep on Home: \(maxRecentFiles)", value: $maxRecentFiles, in: 0...50)
            }

            Section(header: Text("AUTO-SAVE & CRASH RESILIENCE").font(.caption).fontWeight(.bold).foregroundColor(.secondary)) {
                Toggle("Automatically save changes to disk", isOn: $autoSaveEnabled)
                    .onChange(of: autoSaveEnabled) { _, _ in
                        NotificationCenter.default.post(name: Notification.Name("EmDocAutoSavePreferenceChanged"), object: nil)
                    }

                if autoSaveEnabled {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Save interval:")
                            Spacer()
                            Text("\(Int(autoSaveInterval)) seconds")
                                .fontWeight(.semibold)
                                .foregroundColor(.accentColor)
                        }

                        Slider(value: $autoSaveInterval, in: 5...180, step: 5)
                            .onChange(of: autoSaveInterval) { _, _ in
                                NotificationCenter.default.post(name: Notification.Name("EmDocAutoSavePreferenceChanged"), object: nil)
                            }

                        HStack(spacing: 8) {
                            ForEach([10, 15, 30, 60, 120], id: \.self) { sec in
                                Button("\(sec)s") {
                                    autoSaveInterval = Double(sec)
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                            }
                        }
                    }
                    .padding(.leading, 12)
                }

                Toggle("Restore opened tabs and workspaces on launch", isOn: $restoreTabsOnLaunch)
            }

            Section(header: Text("DOCUMENT NAVIGATION").font(.caption).fontWeight(.bold).foregroundColor(.secondary)) {
                Toggle("Keep opened page selected automatically", isOn: $syncPageSelection)
                Toggle("Default to continuous scroll mode", isOn: $defaultContinuous)
            }

            Section(header: Text("WINDOW CLOSE BEHAVIOR (RED ⨂ BUTTON)").font(.caption).fontWeight(.bold).foregroundColor(.secondary)) {
                Picker("When clicking close button:", selection: $quitOnWindowClose) {
                    Text("Minimize to Dock for fast reopening (Recommended)").tag(false)
                    Text("Quit application permanently").tag(true)
                }
                .pickerStyle(.radioGroup)

                Text(quitOnWindowClose
                    ? "Clicking the red close button will completely terminate EmDoc."
                    : "Clicking the red close button will minimize the window to the Dock so clicking it or opening a PDF reopens instantly without cold starting.")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
            }
        }
        .padding(8)
    }

    // MARK: - Tab 1: Appearance Tab
    private var appearanceTab: some View {
        Form {
            Section(header: Text("WORKSPACE THEME & CANVAS").font(.caption).fontWeight(.bold).foregroundColor(.secondary)) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Canvas Background Color:")
                        .font(.system(size: 11, weight: .semibold))

                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 125), spacing: 8)], spacing: 8) {
                        ForEach(CanvasTheme.allCases) { theme in
                            Button(action: {
                                canvasTheme = theme.rawValue
                            }) {
                                HStack(spacing: 7) {
                                    Circle()
                                        .fill(theme == .custom ? (Color(hex: canvasCustomHex) ?? .blue) : theme.previewColor)
                                        .frame(width: 15, height: 15)
                                        .overlay(
                                            Circle().stroke(Color.primary.opacity(0.25), lineWidth: 1)
                                        )

                                    Text(theme.displayName)
                                        .font(.system(size: 11, weight: canvasTheme == theme.rawValue ? .bold : .regular))
                                        .lineLimit(1)
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 6)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(canvasTheme == theme.rawValue ? Color.accentColor.opacity(0.18) : Color.secondary.opacity(0.06))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 6)
                                        .stroke(canvasTheme == theme.rawValue ? Color.accentColor : Color.clear, lineWidth: 1.5)
                                )
                                .cornerRadius(6)
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    if canvasTheme == "custom" {
                        HStack(spacing: 8) {
                            Text("Pick Custom Color:")
                                .font(.system(size: 11, weight: .medium))
                            ColorPicker("", selection: Binding(
                                get: { Color(hex: canvasCustomHex) ?? .gray },
                                set: { if let hex = $0.toHex() { canvasCustomHex = hex } }
                            ))
                            .labelsHidden()

                            Text(canvasCustomHex.uppercased())
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundColor(.secondary)
                        }
                        .padding(.top, 2)
                    }
                }
                .padding(.vertical, 4)

                Toggle("Display active page indicator badge", isOn: $showPageBadges)
            }

            Section(header: Text("DRAWING & HIGHLIGHT DEFAULTS").font(.caption).fontWeight(.bold).foregroundColor(.secondary)) {
                HStack {
                    Text("Default Pen Stroke:")
                    Spacer()
                    ForEach([1.5, 3.0, 5.0, 8.0, 12.0], id: \.self) { w in
                        Button("\(Int(w))pt") {
                            defaultStrokeWidth = w
                        }
                        .buttonStyle(.bordered)
                        .tint(defaultStrokeWidth == w ? Color.blue : Color.secondary)
                        .controlSize(.small)
                    }
                }

                HStack(spacing: 12) {
                    Text("Default Highlighter Color:")
                    Spacer()
                    ForEach([Color.yellow, Color.green, Color.pink, Color.blue, Color.purple], id: \.self) { clr in
                        Circle()
                            .fill(clr)
                            .frame(width: 22, height: 22)
                            .overlay(
                                Circle().stroke(clr == .yellow ? Color.accentColor : Color.clear, lineWidth: 2)
                            )
                    }
                }
            }

            Section(header: Text("COLLABORATOR AUDIT IDENTITY").font(.caption).fontWeight(.bold).foregroundColor(.secondary)) {
                TextField("Author Name:", text: $nameInput)
                TextField("Email Address:", text: $emailInput)
                TextField("Role / Department:", text: $roleInput)

                Button("Save Author Profile") {
                    CommentUserProfile.defaultName = nameInput.trimmingCharacters(in: .whitespaces)
                    CommentUserProfile.defaultEmail = emailInput.trimmingCharacters(in: .whitespaces)
                    CommentUserProfile.defaultRole = roleInput.trimmingCharacters(in: .whitespaces)
                    savedNotice = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                        savedNotice = false
                    }
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)

                if savedNotice {
                    Text("✓ Author profile saved")
                        .font(.caption)
                        .foregroundColor(.green)
                }
            }
        }
        .padding(8)
    }

    // MARK: - Tab 2: Tools Customization Tab
    private var toolsCustomizationTab: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Customize Workstation Tools")
                        .font(.headline)
                    Text("Reorder and toggle tools that appear in the workstation 'All Tools' drawer.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                Spacer()
                Button("Show All") {
                    hiddenTools.removeAll()
                    saveHiddenTools()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button("Reset Defaults") {
                    hiddenTools.removeAll()
                    saveHiddenTools()
                    orderedTools = Self.defaultCustomizableTools
                    toolsOrderCsv = ""
                    NotificationCenter.default.post(name: Notification.Name("EmDocHiddenToolsDidChange"), object: nil)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }

            Divider()

            ScrollView {
                VStack(spacing: 6) {
                    ForEach(Array(orderedTools.enumerated()), id: \.element.id) { index, tool in
                        let isVisible = !hiddenTools.contains(tool.id)
                        HStack(spacing: 8) {
                            // Reorder Controls: Move Up and Move Down buttons
                            VStack(spacing: 2) {
                                Button(action: {
                                    moveTool(from: index, to: index - 1)
                                }) {
                                    Image(systemName: "chevron.up")
                                        .font(.system(size: 9, weight: .bold))
                                        .frame(width: 18, height: 12)
                                        .foregroundColor(index > 0 ? .primary : .secondary.opacity(0.25))
                                }
                                .buttonStyle(.plain)
                                .disabled(index == 0)
                                .help("Move Up in drawer order")

                                Button(action: {
                                    moveTool(from: index, to: index + 1)
                                }) {
                                    Image(systemName: "chevron.down")
                                        .font(.system(size: 9, weight: .bold))
                                        .frame(width: 18, height: 12)
                                        .foregroundColor(index < orderedTools.count - 1 ? .primary : .secondary.opacity(0.25))
                                }
                                .buttonStyle(.plain)
                                .disabled(index >= orderedTools.count - 1)
                                .help("Move Down in drawer order")
                            }
                            .padding(.trailing, 2)

                            Image(systemName: tool.icon)
                                .font(.system(size: 14))
                                .frame(width: 20)
                                .foregroundColor(.accentColor)

                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(tool.title)
                                        .font(.system(size: 12, weight: .medium))
                                    Text(tool.category)
                                        .font(.system(size: 9, weight: .semibold))
                                        .padding(.horizontal, 5)
                                        .padding(.vertical, 1)
                                        .background(Color.secondary.opacity(0.12))
                                        .cornerRadius(4)
                                        .foregroundColor(.secondary)
                                }
                                Text(tool.subtitle)
                                    .font(.system(size: 10))
                                    .foregroundColor(.secondary)
                            }

                            Spacer()

                            Toggle("", isOn: Binding(
                                get: { isVisible },
                                set: { newValue in
                                    if newValue {
                                        hiddenTools.remove(tool.id)
                                    } else {
                                        hiddenTools.insert(tool.id)
                                    }
                                    saveHiddenTools()
                                }
                            ))
                            .toggleStyle(.switch)
                            .controlSize(.small)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color.secondary.opacity(0.04))
                        .cornerRadius(6)
                    }
                }
            }
        }
        .padding(8)
        .onAppear {
            loadOrderedTools()
        }
    }

    private func loadOrderedTools() {
        if toolsOrderCsv.trimmingCharacters(in: .whitespaces).isEmpty {
            orderedTools = Self.defaultCustomizableTools
            return
        }
        let savedIds = toolsOrderCsv.components(separatedBy: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        var result: [ToolItem] = []
        for id in savedIds {
            if let found = Self.defaultCustomizableTools.first(where: { $0.id == id }) {
                result.append(found)
            }
        }
        for item in Self.defaultCustomizableTools {
            if !result.contains(where: { $0.id == item.id }) {
                result.append(item)
            }
        }
        orderedTools = result
    }

    private func moveTool(from index: Int, to newIndex: Int) {
        guard index >= 0 && index < orderedTools.count,
              newIndex >= 0 && newIndex < orderedTools.count,
              index != newIndex else { return }
        withAnimation(.easeInOut(duration: 0.18)) {
            let item = orderedTools.remove(at: index)
            orderedTools.insert(item, at: newIndex)
            saveToolOrder()
        }
    }

    private func saveToolOrder() {
        toolsOrderCsv = orderedTools.map { $0.id }.joined(separator: ",")
        NotificationCenter.default.post(name: Notification.Name("EmDocHiddenToolsDidChange"), object: nil)
    }

    private func saveHiddenTools() {
        hiddenToolsCsv = hiddenTools.sorted().joined(separator: ",")
        UserDefaults.standard.set(Array(hiddenTools), forKey: "emdoc_hidden_tools")
        NotificationCenter.default.post(name: Notification.Name("EmDocHiddenToolsDidChange"), object: nil)
    }

    private func resetAllPreferences() {
        hiddenTools.removeAll()
        hiddenToolsCsv = ""
        toolsOrderCsv = ""
        orderedTools = Self.defaultCustomizableTools
        UserDefaults.standard.removePersistentDomain(forName: Bundle.main.bundleIdentifier ?? "com.cogify.me")
        UserDefaults.standard.synchronize()

        autoSaveEnabled = false
        autoSaveInterval = 30.0
        syncPageSelection = true
        defaultContinuous = true
        restoreTabsOnLaunch = true
        bannerDismissed = false
        defaultInitialZoomRaw = DefaultInitialZoomMode.rememberPerFile.rawValue
        rememberPositionPerFile = true
        watchExternalChanges = true
        autoReloadExternalChanges = false
        maxRecentFiles = 30
        menuBarExtensionEnabled = true
        canvasTheme = "system"
        showPageBadges = true
        defaultDrawingColorHex = "#000000"
        defaultStrokeWidth = 3.0
        defaultHighlightColorHex = "#FFE066"
        autoSanitizeExport = false
        quitOnWindowClose = false

        NotificationCenter.default.post(name: Notification.Name("EmDocHiddenToolsDidChange"), object: nil)
        resetNoticeText = "✓ All preferences and tools have been reset to default."
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
            self.resetNoticeText = nil
        }
    }

    // MARK: - Tab 3: Extensions, Menu Bar & Automation Studio
    private var extensionsAndAutomationTab: some View {
        Form {
            Section(header: Text("MACOS MENU BAR QUICK-DROP EXTENSION").font(.caption).fontWeight(.bold).foregroundColor(.secondary)) {
                Toggle("Show EmDoc Quick Hub icon in macOS Menu Bar", isOn: $menuBarExtensionEnabled)
                Text("Drag and drop PDFs or images right onto the Menu Bar icon to Quick Compress, Flatten, Convert to Markdown, Merge, or control active Night/Read-Aloud modes without leaving your current app.")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
            }

            Section(header: Text("FINDER SERVICES & BROWSER EXTENSION").font(.caption).fontWeight(.bold).foregroundColor(.secondary)) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Finder Quick Action Services")
                            .font(.system(size: 12, weight: .semibold))
                        Text("Right-click any PDF or Image in Finder → Services → Open in EmDoc.")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    Text("Active")
                        .font(.system(size: 10, weight: .bold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.green.opacity(0.16))
                        .foregroundColor(.green)
                        .cornerRadius(99)
                }

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("EmDoc 2.0 Web & PDF Browser Extension (MV3)")
                            .font(.system(size: 12, weight: .semibold))
                        Text("Open browser PDFs directly in EmDoc or run Clean Reader Print-to-PDF.")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    Button("Copy Scheme URI") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString("emdoc://open", forType: .string)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }

            Section(header: Text("LOCAL AUTOMATION & APPLE SHORTCUTS URL SCHEME").font(.caption).fontWeight(.bold).foregroundColor(.secondary)) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Automate EmDoc 2.0 from Terminal, Raycast, Alfred, or Apple Shortcuts:")
                        .font(.system(size: 11, weight: .medium))
                    Text("• open \"emdoc://open?path=/path/to/file.pdf\"\n• open \"emdoc://new\"  |  \"emdoc://clipboard\"  |  \"emdoc://ocr\"  |  \"emdoc://compress\"")
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundColor(.secondary)
                }
            }
        }
        .padding(8)
    }

    // MARK: - Tab 4: Security & Privacy Tab
    private var securityTab: some View {
        Form {
            Section(header: Text("AIR-GAPPED ARCHITECTURE AUDIT").font(.caption).fontWeight(.bold).foregroundColor(.secondary)) {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "checkmark.shield.fill")
                        .foregroundColor(.green)
                        .font(.system(size: 20))
                    VStack(alignment: .leading, spacing: 3) {
                        Text("100% On-Device Processing")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(.green)
                        Text("EmDoc contains zero cloud analytics, zero tracking beacons, and zero telemetry. All PDF decoding, vector rendering, and optical character recognition operate strictly in local memory.")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                    }
                }
                .padding(.vertical, 4)
            }

            Section(header: Text("PASSWORD & ENCRYPTION STANDARD").font(.caption).fontWeight(.bold).foregroundColor(.secondary)) {
                HStack {
                    Text("Encryption Standard:")
                    Spacer()
                    Text("FIPS AES-256 Bit")
                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                        .foregroundColor(.primary)
                }

                Toggle("Automatically sanitize document metadata when exporting", isOn: $autoSanitizeExport)
            }
        }
        .padding(8)
    }

    // MARK: - Tab 4: Publisher & About Tab
    private var publisherTab: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(LinearGradient(colors: [Color.blue, Color.purple], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 56, height: 56)
                Image(systemName: "doc.text.fill")
                    .font(.system(size: 26))
                    .foregroundColor(.white)
            }

            VStack(spacing: 3) {
                Text("EmDoc Workstation")
                    .font(.system(size: 16, weight: .bold))
                Text("Document. Simplified.")
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
                Text("Version \(updateService.currentVersion) • Build \(updateService.currentBuild)")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundColor(.secondary)
            }

            Divider()

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Parent Company:")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.secondary)
                        .frame(width: 110, alignment: .leading)
                    Link("Cogify (cogify.me)", destination: URL(string: "https://cogify.me")!)
                        .font(.system(size: 11, weight: .semibold))
                }

                HStack {
                    Text("About EmDoc:")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.secondary)
                        .frame(width: 110, alignment: .leading)
                    Link("cogify.me/emdoc", destination: URL(string: "https://cogify.me/emdoc")!)
                        .font(.system(size: 11))
                }

                HStack {
                    Text("Creator:")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.secondary)
                        .frame(width: 110, alignment: .leading)
                    Text("Shubham Sharma (Delhi)")
                        .font(.system(size: 11, weight: .medium))
                }

                HStack(spacing: 8) {
                    Text("Legal:")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.secondary)
                        .frame(width: 110, alignment: .leading)
                    Link("Privacy Policy", destination: URL(string: "https://cogify.me/emdoc/privacy")!)
                        .font(.system(size: 11))
                    Text("•")
                        .foregroundColor(.secondary)
                    Link("Terms of Service", destination: URL(string: "https://cogify.me/terms")!)
                        .font(.system(size: 11))
                }
            }
            .padding(.horizontal, 16)

            Spacer()

            if let notice = resetNoticeText {
                Text(notice)
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(.green)
                    .padding(.horizontal, 16)
            }

            HStack {
                Button("Reset All Preferences") {
                    resetAllPreferences()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Spacer()

                Button("Open User Guide (PDF)") {
                    let guideUrl = EmDocUserGuideGenerator.shared.getOrGenerateGuidePdf()
                    NSWorkspace.shared.open(guideUrl)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
            }
        }
        .padding(16)
    }
}

import SwiftUI
import AppKit
import Combine
import UniformTypeIdentifiers

/// Represents an individual open document tab in the workspace
@MainActor
public final class DocumentTab: Identifiable, ObservableObject {
    public let id = UUID()
    @Published public var url: URL?
    public let viewModel: DocumentViewModel
    @Published public var title: String
    private var cancellables = Set<AnyCancellable>()

    public init(url: URL?, viewModel: DocumentViewModel? = nil) {
        self.url = url
        let vm = viewModel ?? DocumentViewModel()
        self.viewModel = vm
        self.title = url?.lastPathComponent ?? "Untitled Document"

        if let validUrl = url {
            vm.loadDocument(url: validUrl)
            self.title = vm.documentTitle
        }

        // Listen to title changes or save status
        vm.$saveStatusMessage
            .sink { [weak self] _ in
                guard let self = self else { return }
                if let u = self.viewModel.currentUrl {
                    self.url = u
                    self.title = self.viewModel.documentTitle
                }
            }
            .store(in: &cancellables)

        vm.$isModified
            .sink { [weak self] _ in
                self?.objectWillChange.send()
            }
            .store(in: &cancellables)
    }
}

/// Global workspace manager coordinating multiple document tabs
@MainActor
public final class WorkspaceManager: ObservableObject {
    @Published public var tabs: [DocumentTab] = []
    @Published public var activeTabId: UUID? = nil
    @Published public var isHomeActive: Bool = true
    @Published public var showAboutModal: Bool = false
    @Published public var showCommandPalette: Bool = false
    @Published public var showNamedSessionsModal: Bool = false
    @Published public var showBatchPipelineModal: Bool = false
    @Published public var recentlyClosedUrls: [URL] = []

    public var hasAnyUnsavedChanges: Bool {
        tabs.contains { tab in
            tab.viewModel.isModified
        }
    }

    public func updateWindowDirtyState() {
        #if canImport(AppKit)
        let isDirty = activeTab?.viewModel.isModified ?? hasAnyUnsavedChanges
        DispatchQueue.main.async {
            NSApplication.shared.keyWindow?.isDocumentEdited = isDirty
            NSApplication.shared.mainWindow?.isDocumentEdited = isDirty
            for window in NSApplication.shared.windows {
                window.isDocumentEdited = isDirty
            }
        }
        #endif
    }

    /// Closes all tabs sequentially, prompting the user for each modified document.
    /// Returns true if all tabs were handled and closed, or false if the user cancelled.
    @discardableResult
    public func closeAllTabsWithPrompt() -> Bool {
        if !hasAnyUnsavedChanges {
            for tab in tabs {
                tab.viewModel.cleanup()
            }
            tabs.removeAll()
            activeTabId = nil
            isHomeActive = true
            updateWindowDirtyState()
            return true
        }

        while !tabs.isEmpty {
            let tabToClose: DocumentTab
            if let active = activeTab, active.viewModel.isModified {
                tabToClose = active
            } else if let modifiedTab = tabs.first(where: { $0.viewModel.isModified }) {
                tabToClose = modifiedTab
                activeTabId = modifiedTab.id
            } else {
                tabToClose = tabs[0]
            }
            let tabId = tabToClose.id
            let initialCount = tabs.count
            closeTab(id: tabId)
            if tabs.count == initialCount {
                // Cancel was clicked! Abort closing remaining tabs
                return false
            }
        }
        updateWindowDirtyState()
        return true
    }

    public init() {
        self.isHomeActive = true
        NotificationCenter.default.addObserver(forName: NSNotification.Name("OpenDocumentInNewTab"), object: nil, queue: .main) { [weak self] notif in
            if let url = notif.object as? URL {
                Task { @MainActor [weak self] in
                    self?.openDocument(url: url)
                }
            }
        }
    }

    public var activeTab: DocumentTab? {
        guard let id = activeTabId else { return tabs.first }
        return tabs.first(where: { $0.id == id })
    }

    public var activeViewModel: DocumentViewModel? {
        activeTab?.viewModel
    }

    public func openHome() {
        isHomeActive = true
    }

    /// Ensures the EmDoc application and primary window are un-minimized, brought to front, and focused
    public func bringWindowToFront() {
        #if canImport(AppKit)
        DispatchQueue.main.async {
            NSApp.activate(ignoringOtherApps: true)
            if let window = NSApp.mainWindow ?? NSApp.keyWindow ?? NSApp.windows.first(where: { !($0 is NSPanel) && $0.canBecomeKey }) {
                if window.isMiniaturized {
                    window.deminiaturize(nil)
                }
                window.makeKeyAndOrderFront(nil)
            }
        }
        #endif
    }

    /// Un-minimizes, brings to front, and maximizes the EmDoc primary window to fill the available screen desktop
    public func maximizeMainWindow() {
        #if canImport(AppKit)
        DispatchQueue.main.async {
            NSApp.activate(ignoringOtherApps: true)
            if let window = NSApp.mainWindow ?? NSApp.keyWindow ?? NSApp.windows.first(where: { !($0 is NSPanel) && $0.canBecomeKey }) {
                if window.isMiniaturized {
                    window.deminiaturize(nil)
                }
                if !window.styleMask.contains(.fullScreen) {
                    if let screen = window.screen ?? NSScreen.main ?? NSScreen.screens.first {
                        window.setFrame(screen.visibleFrame, display: true, animate: false)
                    } else if !window.isZoomed {
                        window.zoom(nil)
                    }
                }
                window.makeKeyAndOrderFront(nil)
            }
        }
        #endif
    }

    /// Opens a PDF document. If already open in a tab, switches to it; otherwise opens in a NEW tab.
    public func openDocument(url: URL) {
        let standardUrl = url.standardizedFileURL
        RecentFilesManager.shared.recordOpenedDocument(url: standardUrl)
        isHomeActive = false

        if let existing = tabs.first(where: { $0.url?.standardizedFileURL == standardUrl }) {
            activeTabId = existing.id
            maximizeMainWindow()
            return
        }

        let tab = DocumentTab(url: standardUrl)
        tabs.append(tab)
        activeTabId = tab.id
        maximizeMainWindow()
    }

    /// Creates an empty untitled tab with a fresh blank page ready for editing
    public func openNewBlankDocument() {
        let vm = DocumentViewModel()
        vm.createNewBlankDocument()
        let tab = DocumentTab(url: nil, viewModel: vm)
        tabs.append(tab)
        activeTabId = tab.id
        isHomeActive = false
        updateWindowDirtyState()
    }

    /// Closes a tab by ID. If active, selects the nearest sibling tab. Prompts to save if modified.
    public func closeTab(id: UUID) {
        guard let idx = tabs.firstIndex(where: { $0.id == id }) else { return }
        let tab = tabs[idx]

        // If modified, prompt user to save changes
        let hasPendingEdits = tab.viewModel.isModified

        #if canImport(AppKit)
        if hasPendingEdits {
            let alert = NSAlert()
            alert.messageText = "Do you want to save the changes made to \"\(tab.title)\"?"
            alert.informativeText = "Your changes will be lost if you don't save them."
            alert.addButton(withTitle: "Save")
            alert.addButton(withTitle: "Don't Save")
            alert.addButton(withTitle: "Cancel")
            alert.alertStyle = .warning

            let response = alert.runModal()
            if response == .alertFirstButtonReturn {
                // User chose Save -> bake all active overlays into PDF first
                tab.viewModel.bakeAllActiveOverlays()
                if tab.viewModel.currentUrl != nil {
                    tab.viewModel.saveCurrentDocument()
                } else {
                    tab.viewModel.saveDocumentAs()
                }
            } else if response == .alertThirdButtonReturn {
                // User chose Cancel -> abort closing
                return
            }
        }
        #endif

        if let closedUrl = tab.url ?? tab.viewModel.currentUrl,
           FileManager.default.fileExists(atPath: closedUrl.path) {
            recentlyClosedUrls.removeAll { $0.standardizedFileURL == closedUrl.standardizedFileURL }
            recentlyClosedUrls.insert(closedUrl.standardizedFileURL, at: 0)
            if recentlyClosedUrls.count > 20 {
                recentlyClosedUrls.removeLast()
            }
        }

        tab.viewModel.cleanup()
        tabs.remove(at: idx)

        if activeTabId == id {
            if tabs.indices.contains(idx) {
                activeTabId = tabs[idx].id
            } else if !tabs.isEmpty {
                activeTabId = tabs.last?.id
            } else {
                activeTabId = nil
                isHomeActive = true
            }
        }
        if tabs.isEmpty {
            isHomeActive = true
        }
        updateWindowDirtyState()
    }

    /// Closes the currently active tab
    public func closeActiveTab() {
        if let id = activeTabId {
            closeTab(id: id)
        }
    }

    /// Closes all tabs except the specified tab ID
    public func closeOtherTabs(keepingId: UUID) {
        let otherIds = tabs.filter { $0.id != keepingId }.map { $0.id }
        for id in otherIds {
            closeTab(id: id)
        }
        if tabs.contains(where: { $0.id == keepingId }) {
            activeTabId = keepingId
            isHomeActive = false
        }
        updateWindowDirtyState()
    }

    /// Reopens the most recently closed document tab
    public func reopenLastClosedTab() {
        while !recentlyClosedUrls.isEmpty {
            let url = recentlyClosedUrls.removeFirst()
            if FileManager.default.fileExists(atPath: url.path) {
                openDocument(url: url)
                return
            }
        }
    }

    /// Switch to the next open tab (Control + Tab or Cmd + Shift + ])
    public func selectNextTab() {
        guard tabs.count > 1, let currentId = activeTabId,
              let idx = tabs.firstIndex(where: { $0.id == currentId }) else { return }
        let nextIdx = (idx + 1) % tabs.count
        activeTabId = tabs[nextIdx].id
    }

    /// Switch to the previous open tab (Control + Shift + Tab or Cmd + Shift + [)
    public func selectPreviousTab() {
        guard tabs.count > 1, let currentId = activeTabId,
              let idx = tabs.firstIndex(where: { $0.id == currentId }) else { return }
        let prevIdx = (idx - 1 + tabs.count) % tabs.count
        activeTabId = tabs[prevIdx].id
    }

    /// Launches an NSOpenPanel to let the user pick one or more PDF files to open in new tabs
    public func presentOpenPanel() {
        #if canImport(AppKit)
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.allowedContentTypes = [.pdf]
        panel.title = "Open PDF in New Tab"

        if panel.runModal() == .OK {
            for u in panel.urls {
                openDocument(url: u)
            }
        }
        #endif
    }

    /// Generates and opens the comprehensive EmDoc User Guide & About Us PDF in a new tab
    public func openUserGuide() {
        let guideUrl = EmDocUserGuideGenerator.shared.getOrGenerateGuidePdf()
        openDocument(url: guideUrl)
    }
}

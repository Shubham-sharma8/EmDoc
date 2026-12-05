#if os(macOS)
import SwiftUI
import UniformTypeIdentifiers
import AppKit

@MainActor
final class EmDocAppDelegate: NSObject, NSApplicationDelegate {
    static var pendingUrls: [URL] = []
    static weak var currentWorkspaceManager: WorkspaceManager? {
        didSet {
            if let wm = currentWorkspaceManager, !pendingUrls.isEmpty {
                let toOpen = pendingUrls
                pendingUrls.removeAll()
                for url in toOpen {
                    wm.openDocument(url: url)
                }
                wm.maximizeMainWindow()
            }
        }
    }
    static var reopenMainWindowHandler: (() -> Void)? = nil
    private var eventMonitor: Any?
    private static let openFilesNotificationName = NSNotification.Name("com.cogify.pdf.openFilesRemote")
    private var isSecondaryInstance = false
    private var distObserver: NSObjectProtocol?

    func applicationWillFinishLaunching(_ notification: Notification) {
        let currentPID = ProcessInfo.processInfo.processIdentifier
        let bundleID = Bundle.main.bundleIdentifier ?? "com.cogify.me"
        let otherInstances = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
            .filter { $0.processIdentifier != currentPID && !$0.isTerminated }

        if !otherInstances.isEmpty {
            isSecondaryInstance = true
        } else {
            distObserver = DistributedNotificationCenter.default().addObserver(
                forName: EmDocAppDelegate.openFilesNotificationName,
                object: nil,
                queue: .main
            ) { notif in
                guard let paths = notif.userInfo?["paths"] as? [String] else { return }
                Task { @MainActor in
                    for path in paths {
                        let url = URL(fileURLWithPath: path)
                        if url.pathExtension.lowercased() == "pdf" {
                            EmDocAppDelegate.processOpenURL(url)
                        }
                    }
                }
            }
        }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        if CommandLine.arguments.contains("--run-tests") {
            Task {
                await EmDocAutomatedAuditSuite.runAllSuites()
            }
            return
        }

        if isSecondaryInstance {
            let args = CommandLine.arguments.dropFirst()
            let pdfPaths = args.filter { $0.lowercased().hasSuffix(".pdf") }
            if !pdfPaths.isEmpty {
                DistributedNotificationCenter.default().postNotificationName(
                    EmDocAppDelegate.openFilesNotificationName,
                    object: nil,
                    userInfo: ["paths": Array(pdfPaths)],
                    deliverImmediately: true
                )
            }
            let currentPID = ProcessInfo.processInfo.processIdentifier
            let bundleID = Bundle.main.bundleIdentifier ?? "cogify.pdf"
            if let primary = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
                .first(where: { $0.processIdentifier != currentPID && !$0.isTerminated }) {
                primary.activate()
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                exit(0)
            }
            return
        }

        eventMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if self?.handleKeyDown(event) == true {
                return nil
            }
            return event
        }
        NSApp.servicesProvider = self
    }

    @objc public func openInEmDocService(_ pboard: NSPasteboard, userData: String?, error: AutoreleasingUnsafeMutablePointer<NSString?>) {
        if let urls = pboard.readObjects(forClasses: [NSURL.self], options: nil) as? [URL] {
            for url in urls where url.pathExtension.lowercased() == "pdf" {
                EmDocAppDelegate.processOpenURL(url)
            }
        }
    }

    public static func handleEmDocCustomScheme(_ url: URL) {
        guard url.scheme?.lowercased() == "emdoc" else { return }
        reopenMainWindowHandler?()
        guard let wm = currentWorkspaceManager else { return }
        wm.maximizeMainWindow()

        let host = (url.host ?? "").lowercased()
        let comps = URLComponents(url: url, resolvingAgainstBaseURL: false)
        let pathParam = comps?.queryItems?.first(where: { $0.name == "path" })?.value
        let urlParam = comps?.queryItems?.first(where: { $0.name == "url" })?.value

        if let localPath = pathParam, !localPath.isEmpty {
            let fileUrl = URL(fileURLWithPath: localPath)
            if FileManager.default.fileExists(atPath: fileUrl.path) {
                wm.openDocument(url: fileUrl)
            }
        } else if let remoteStr = urlParam, let remoteUrl = URL(string: remoteStr), remoteUrl.isFileURL {
            wm.openDocument(url: remoteUrl)
        }

        switch host {
        case "new":
            wm.openNewBlankDocument()
        case "clipboard":
            if wm.activeViewModel == nil { wm.openNewBlankDocument() }
            _ = wm.activeViewModel?.createPdfFromClipboard()
        case "ocr":
            wm.activeViewModel?.runBatchOcr()
        case "compress":
            wm.activeViewModel?.showCompressSheet = true
        case "workstation":
            wm.showCommandPalette = true
        case "open":
            if pathParam == nil && urlParam == nil {
                wm.presentOpenPanel()
            }
        default:
            break
        }
    }

    deinit {
        if let obs = distObserver {
            DistributedNotificationCenter.default().removeObserver(obs)
        }
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if let wm = EmDocAppDelegate.currentWorkspaceManager, wm.hasAnyUnsavedChanges {
            let canClose = wm.closeAllTabsWithPrompt()
            return canClose ? .terminateNow : .terminateCancel
        }
        return .terminateNow
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return UserDefaults.standard.bool(forKey: "emdoc_quit_on_window_close")
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            EmDocAppDelegate.reopenMainWindowHandler?()
        }
        if let wm = EmDocAppDelegate.currentWorkspaceManager {
            wm.maximizeMainWindow()
        }
        for window in sender.windows where !(window is NSPanel) && window.canBecomeKey {
            if window.isMiniaturized {
                window.deminiaturize(nil)
            }
            window.makeKeyAndOrderFront(nil)
        }
        NSApp.activate(ignoringOtherApps: true)
        return true
    }

    private static var recentlyOpenedURLs: [URL: Date] = [:]

    static func processOpenURL(_ url: URL) {
        let now = Date()
        let standard = url.standardizedFileURL
        if let last = recentlyOpenedURLs[standard], now.timeIntervalSince(last) < 0.8 {
            return
        }
        recentlyOpenedURLs[standard] = now

        if let wm = currentWorkspaceManager {
            wm.openDocument(url: standard)
            wm.maximizeMainWindow()
        } else {
            pendingUrls.append(standard)
        }
    }

    func application(_ sender: NSApplication, openFiles filenames: [String]) {
        let pdfFilenames = filenames.filter { $0.lowercased().hasSuffix(".pdf") }
        guard !pdfFilenames.isEmpty else {
            sender.reply(toOpenOrPrint: .success)
            return
        }

        if isSecondaryInstance {
            DistributedNotificationCenter.default().postNotificationName(
                EmDocAppDelegate.openFilesNotificationName,
                object: nil,
                userInfo: ["paths": pdfFilenames],
                deliverImmediately: true
            )
            let currentPID = ProcessInfo.processInfo.processIdentifier
            let bundleID = Bundle.main.bundleIdentifier ?? "cogify.pdf"
            if let primary = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
                .first(where: { $0.processIdentifier != currentPID && !$0.isTerminated }) {
                primary.activate()
            }
            sender.reply(toOpenOrPrint: .success)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                exit(0)
            }
            return
        }

        for filename in pdfFilenames {
            let url = URL(fileURLWithPath: filename)
            EmDocAppDelegate.processOpenURL(url)
        }
        sender.reply(toOpenOrPrint: .success)
    }

    func application(_ sender: NSApplication, openFile filename: String) -> Bool {
        if filename.lowercased().hasSuffix(".pdf") {
            application(sender, openFiles: [filename])
            return true
        }
        return false
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        for schemeUrl in urls where schemeUrl.scheme?.lowercased() == "emdoc" {
            EmDocAppDelegate.handleEmDocCustomScheme(schemeUrl)
        }
        let pdfUrls = urls.filter { $0.pathExtension.lowercased() == "pdf" }
        guard !pdfUrls.isEmpty else { return }

        if isSecondaryInstance {
            let paths = pdfUrls.map { $0.path }
            DistributedNotificationCenter.default().postNotificationName(
                EmDocAppDelegate.openFilesNotificationName,
                object: nil,
                userInfo: ["paths": paths],
                deliverImmediately: true
            )
            let currentPID = ProcessInfo.processInfo.processIdentifier
            let bundleID = Bundle.main.bundleIdentifier ?? "cogify.pdf"
            if let primary = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
                .first(where: { $0.processIdentifier != currentPID && !$0.isTerminated }) {
                primary.activate()
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                exit(0)
            }
            return
        }

        for url in pdfUrls {
            EmDocAppDelegate.processOpenURL(url)
        }
    }

    @objc func print(_ sender: Any?) {
        guard let vm = EmDocAppDelegate.currentWorkspaceManager?.activeViewModel, vm.hasLoadedDocument else {
            NSSound.beep()
            return
        }
        vm.printDocument(from: NSApp.keyWindow)
    }

    @objc func printDocument(_ sender: Any?) {
        guard let vm = EmDocAppDelegate.currentWorkspaceManager?.activeViewModel, vm.hasLoadedDocument else {
            NSSound.beep()
            return
        }
        vm.printDocument(from: NSApp.keyWindow)
    }
}

// MARK: - Keyboard Shortcuts & Menu Commands
// Extracted to EmDocKeyboardShortcutHandler.swift and EmDocMenuCommands.swift

// MARK: - App Main Scene

@main
struct pdfApp: App {
    @NSApplicationDelegateAdaptor(EmDocAppDelegate.self) var appDelegate
    @StateObject private var workspaceManager = WorkspaceManager()
    @AppStorage("emdoc_menubar_extension_enabled") private var menuBarExtensionEnabled: Bool = true
    @Environment(\.openWindow) private var openWindow

    init() {
        ProcessInfo.processInfo.processName = "EmDoc"
    }

    var body: some Scene {
        Window("EmDoc: Document. Simplified.", id: "main-workstation") {
            WorkstationView(workspaceManager: workspaceManager)
                .onAppear {
                    EmDocAppDelegate.currentWorkspaceManager = workspaceManager
                    EmDocAppDelegate.reopenMainWindowHandler = { [workspaceManager] in
                        openWindow(id: "main-workstation")
                        workspaceManager.maximizeMainWindow()
                    }
                    workspaceManager.maximizeMainWindow()
                }
                .onOpenURL { url in
                    if url.scheme?.lowercased() == "emdoc" {
                        EmDocAppDelegate.handleEmDocCustomScheme(url)
                    } else if url.isFileURL && url.pathExtension.lowercased() == "pdf" {
                        EmDocAppDelegate.processOpenURL(url)
                    }
                }
        }
        .handlesExternalEvents(matching: Set(["*"]))
        .windowStyle(.titleBar)
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button("About EmDoc") {
                    workspaceManager.showAboutModal = true
                }
            }
            SidebarCommands()
            FileCommands(workspaceManager: workspaceManager)
            EditMenuCommands(workspaceManager: workspaceManager)
            PageMenuCommands(workspaceManager: workspaceManager)
            ViewMenuCommands(workspaceManager: workspaceManager)
            ToolsMenuCommands(workspaceManager: workspaceManager)
            InsertMenuCommands(workspaceManager: workspaceManager)
            CommandMenu("Window") {
                Button("EmDoc Workstation") {
                    openWindow(id: "main-workstation")
                    workspaceManager.maximizeMainWindow()
                }
                .keyboardShortcut("0", modifiers: [.command, .shift])

                Divider()

                Button("Minimize") {
                    NSApp.keyWindow?.miniaturize(nil)
                }
                .keyboardShortcut("m", modifiers: .command)

                Button("Zoom") {
                    NSApp.keyWindow?.zoom(nil)
                }

                Divider()

                Button("Bring All to Front") {
                    NSApp.arrangeInFront(nil)
                }
            }
            FindAndHelpCommands(workspaceManager: workspaceManager)
        }

        Settings {
            SettingsView()
        }

        MenuBarExtra("EmDoc", systemImage: "doc.viewfinder.fill", isInserted: $menuBarExtensionEnabled) {
            EmDocMenuBarExtraView(workspaceManager: workspaceManager)
        }
        .menuBarExtraStyle(.window)
    }
}
#endif

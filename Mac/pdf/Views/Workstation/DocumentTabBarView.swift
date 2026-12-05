import SwiftUI
import AppKit
import UniformTypeIdentifiers

public struct DocumentTabBarView: View {
    @ObservedObject public var workspaceManager: WorkspaceManager
    @State private var isHomeHovered: Bool = false

    public init(workspaceManager: WorkspaceManager) {
        self.workspaceManager = workspaceManager
    }

    public var body: some View {
        HStack(spacing: 8) {
            // App Red Logo
            RoundedRectangle(cornerRadius: 5)
                .fill(Color.red)
                .frame(width: 22, height: 22)
                .overlay(
                    Image(systemName: "doc.fill")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(.white)
                )
                .padding(.leading, 12)

            // Home Button (house.fill)
            Button(action: {
                workspaceManager.openHome()
            }) {
                Image(systemName: "house.fill")
                    .font(.system(size: 13))
                    .foregroundColor(workspaceManager.isHomeActive ? .accentColor : .secondary)
                    .frame(width: 26, height: 26)
                    .background(
                        workspaceManager.isHomeActive ? Color.accentColor.opacity(0.15) :
                        (isHomeHovered ? Color.secondary.opacity(0.1) : Color.clear)
                    )
                    .cornerRadius(5)
            }
            .buttonStyle(.plain)
            .onHover { h in isHomeHovered = h }
            .help(Text(verbatim: "Home Dashboard"))

            Divider()
                .frame(height: 18)

            // Scrollable Document Tabs
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 3) {
                    ForEach(workspaceManager.tabs) { tab in
                        DocumentTabItemView(
                            tab: tab,
                            isActive: !workspaceManager.isHomeActive && workspaceManager.activeTabId == tab.id,
                            canCloseOthers: workspaceManager.tabs.count > 1,
                            canReopenClosed: !workspaceManager.recentlyClosedUrls.isEmpty,
                            onSelect: {
                                workspaceManager.activeTabId = tab.id
                                workspaceManager.isHomeActive = false
                            },
                            onClose: {
                                workspaceManager.closeTab(id: tab.id)
                            },
                            onCloseOthers: {
                                workspaceManager.closeOtherTabs(keepingId: tab.id)
                            },
                            onCloseAll: {
                                _ = workspaceManager.closeAllTabsWithPrompt()
                            },
                            onReopenClosed: {
                                workspaceManager.reopenLastClosedTab()
                            }
                        )
                    }
                }
                .padding(.vertical, 4)
            }

            // New Tab (+) Button
            Button(action: {
                workspaceManager.presentOpenPanel()
            }) {
                Image(systemName: "plus")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.secondary)
                    .frame(width: 24, height: 24)
                    .background(Color.secondary.opacity(0.08))
                    .cornerRadius(5)
            }
            .buttonStyle(.plain)
            .help(Text(verbatim: "Open PDF in New Tab (⌘T)"))

            Spacer(minLength: 8)

            // Command Palette Quick Trigger (⌘K)
            Button(action: {
                workspaceManager.showCommandPalette = true
            }) {
                HStack(spacing: 5) {
                    Image(systemName: "command")
                        .font(.system(size: 10, weight: .semibold))
                    Text("Commands")
                        .font(.system(size: 10, weight: .medium))
                    Text("⌘K")
                        .font(.system(size: 9, weight: .semibold, design: .monospaced))
                        .foregroundColor(.secondary)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 1)
                        .background(Color.secondary.opacity(0.12))
                        .cornerRadius(3)
                }
                .foregroundColor(.secondary)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.secondary.opacity(0.08))
                .cornerRadius(5)
            }
            .buttonStyle(.plain)
            .padding(.trailing, 10)
            .help(Text(verbatim: "Open Command Palette (⌘K)"))
        }
        .frame(height: 38)
        .background(Color(NSColor.windowBackgroundColor))
        .overlay(
            Rectangle()
                .frame(height: 1)
                .foregroundColor(Color.gray.opacity(0.18)),
            alignment: .bottom
        )
        .onDrop(of: [.pdf, .fileURL], isTargeted: nil) { providers in
            for provider in providers {
                if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                    provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                        var targetUrl: URL? = nil
                        if let url = item as? URL {
                            targetUrl = url
                        } else if let data = item as? Data, let url = URL(dataRepresentation: data, relativeTo: nil) {
                            targetUrl = url
                        }
                        if let url = targetUrl, url.pathExtension.lowercased() == "pdf" {
                            DispatchQueue.main.async {
                                workspaceManager.openDocument(url: url)
                            }
                        }
                    }
                } else if provider.hasItemConformingToTypeIdentifier(UTType.pdf.identifier) {
                    provider.loadItem(forTypeIdentifier: UTType.pdf.identifier, options: nil) { item, _ in
                        if let url = item as? URL {
                            DispatchQueue.main.async {
                                workspaceManager.openDocument(url: url)
                            }
                        }
                    }
                }
            }
            return true
        }
    }
}

struct DocumentTabItemView: View {
    @ObservedObject var tab: DocumentTab
    let isActive: Bool
    var canCloseOthers: Bool = false
    var canReopenClosed: Bool = false
    let onSelect: () -> Void
    let onClose: () -> Void
    var onCloseOthers: () -> Void = {}
    var onCloseAll: () -> Void = {}
    var onReopenClosed: () -> Void = {}

    @State private var isHovered: Bool = false
    @State private var isCloseHovered: Bool = false

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "doc.text.fill")
                .font(.system(size: 11))
                .foregroundColor(isActive ? .accentColor : .secondary)

            Text(tab.title)
                .font(.system(size: 11, weight: isActive ? .semibold : .regular))
                .foregroundColor(isActive ? .primary : .secondary)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(maxWidth: 160)

            // Dirty / Unsaved Indicator Dot
            if tab.viewModel.isModified {
                Circle()
                    .fill(Color.orange)
                    .frame(width: 6, height: 6)
                    .help(Text(verbatim: "Unsaved changes"))
            }

            // Close Tab Button (X)
            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundColor(isCloseHovered ? .primary : .secondary)
                    .frame(width: 14, height: 14)
                    .background(isCloseHovered ? Color.secondary.opacity(0.2) : Color.clear)
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
            .onHover { h in isCloseHovered = h }
            .help(Text(verbatim: "Close Tab (⌘W)"))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(
            isActive ? Color(NSColor.controlBackgroundColor) :
            (isHovered ? Color.secondary.opacity(0.08) : Color.clear)
        )
        .cornerRadius(6)
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(isActive ? Color.gray.opacity(0.2) : Color.clear, lineWidth: 1)
        )
        .contentShape(Rectangle())
        .onTapGesture {
            onSelect()
        }
        .onHover { h in isHovered = h }
        .contextMenu {
            Button("Close Tab", action: onClose)
            Button("Close Other Tabs", action: onCloseOthers)
                .disabled(!canCloseOthers)
            Button("Close All Tabs", action: onCloseAll)
            Divider()
            Button("Reopen Closed Tab", action: onReopenClosed)
                .disabled(!canReopenClosed)
            if let fileUrl = tab.url ?? tab.viewModel.currentUrl,
               FileManager.default.fileExists(atPath: fileUrl.path) {
                Divider()
                Button("Reveal in Finder") {
                    NSWorkspace.shared.activateFileViewerSelecting([fileUrl])
                }
            }
        }
    }
}

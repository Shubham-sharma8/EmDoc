import SwiftUI
import AppKit
import PDFKit

/// Secondary reference & comparison pane for EmDoc 2.0 Dual-Pane Split View (⌃⌘S).
/// Lets users read two sections of the same PDF simultaneously (e.g., body text + appendix/equations)
/// or compare side-by-side with any other open tab in the workspace!
public struct SplitDocumentSecondaryPaneView: View {
    @ObservedObject public var workspaceManager: WorkspaceManager
    @ObservedObject public var primaryViewModel: DocumentViewModel

    @State private var selectedTabIdForRightPane: UUID? = nil
    @State private var renderedSecondaryImage: NSImage? = nil

    @AppStorage("emdoc_canvas_theme") private var canvasTheme: String = "system"
    @AppStorage("emdoc_canvas_custom_hex") private var canvasCustomHex: String = "#30343C"

    private var targetViewModel: DocumentViewModel {
        if let id = selectedTabIdForRightPane,
           let tab = workspaceManager.tabs.first(where: { $0.id == id }) {
            return tab.viewModel
        }
        return primaryViewModel
    }

    private var canvasBackgroundColor: Color {
        (CanvasTheme(rawValue: canvasTheme) ?? .system).resolveColor(customHex: canvasCustomHex)
    }

    public init(workspaceManager: WorkspaceManager, primaryViewModel: DocumentViewModel) {
        self.workspaceManager = workspaceManager
        self.primaryViewModel = primaryViewModel
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Split Pane Header Bar
            HStack(spacing: 8) {
                Image(systemName: "rectangle.split.2x1.fill")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.accentColor)

                Menu {
                    Button(action: {
                        selectedTabIdForRightPane = nil
                        renderCurrentSecondaryPage()
                    }) {
                        HStack {
                            Text("Same Document (\(primaryViewModel.documentTitle))")
                            if selectedTabIdForRightPane == nil { Image(systemName: "checkmark") }
                        }
                    }
                    if workspaceManager.tabs.count > 1 {
                        Divider()
                        ForEach(workspaceManager.tabs) { tab in
                            Button(action: {
                                selectedTabIdForRightPane = tab.id
                                primaryViewModel.splitSecondaryPageIndex = min(primaryViewModel.splitSecondaryPageIndex, max(0, tab.viewModel.pageCount - 1))
                                renderCurrentSecondaryPage()
                            }) {
                                HStack {
                                    Text(tab.title)
                                    if selectedTabIdForRightPane == tab.id { Image(systemName: "checkmark") }
                                }
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(selectedTabIdForRightPane == nil ? "Reference Pane" : targetViewModel.documentTitle)
                            .font(.system(size: 11, weight: .semibold))
                            .lineLimit(1)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 8, weight: .bold))
                    }
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Color.secondary.opacity(0.12))
                    .cornerRadius(5)
                }
                .menuStyle(.borderlessButton)

                Spacer()

                // Page Stepper for Secondary Pane
                HStack(spacing: 4) {
                    Button(action: {
                        if primaryViewModel.splitSecondaryPageIndex > 0 {
                            primaryViewModel.splitSecondaryPageIndex -= 1
                            renderCurrentSecondaryPage()
                        }
                    }) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 10, weight: .bold))
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                    .disabled(primaryViewModel.splitSecondaryPageIndex <= 0)

                    Text("p. \(primaryViewModel.splitSecondaryPageIndex + 1)/\(max(1, targetViewModel.pageCount))")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))

                    Button(action: {
                        if primaryViewModel.splitSecondaryPageIndex + 1 < targetViewModel.pageCount {
                            primaryViewModel.splitSecondaryPageIndex += 1
                            renderCurrentSecondaryPage()
                        }
                    }) {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .bold))
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                    .disabled(primaryViewModel.splitSecondaryPageIndex + 1 >= targetViewModel.pageCount)
                }

                // Sync Toggle
                Button(action: {
                    primaryViewModel.isSplitSyncScrolling.toggle()
                }) {
                    HStack(spacing: 3) {
                        Image(systemName: primaryViewModel.isSplitSyncScrolling ? "link.circle.fill" : "link")
                            .font(.system(size: 10))
                        Text("Sync")
                            .font(.system(size: 9.5, weight: .semibold))
                    }
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(primaryViewModel.isSplitSyncScrolling ? Color.accentColor.opacity(0.18) : Color.secondary.opacity(0.10))
                    .foregroundColor(primaryViewModel.isSplitSyncScrolling ? .accentColor : .secondary)
                    .cornerRadius(4)
                }
                .buttonStyle(.plain)
                .help("Synchronize page & zoom with primary pane")

                // Zoom Controls
                HStack(spacing: 3) {
                    Button(action: {
                        primaryViewModel.splitSecondaryZoomScale = max(0.35, primaryViewModel.splitSecondaryZoomScale - 0.2)
                    }) {
                        Image(systemName: "minus")
                            .font(.system(size: 9, weight: .bold))
                    }
                    .buttonStyle(.plain)

                    Text("\(Int(round(primaryViewModel.splitSecondaryZoomScale * 100)))%")
                        .font(.system(size: 9.5, design: .monospaced))
                        .foregroundColor(.secondary)
                        .onTapGesture {
                            primaryViewModel.splitSecondaryZoomScale = 1.0
                        }

                    Button(action: {
                        primaryViewModel.splitSecondaryZoomScale = min(3.5, primaryViewModel.splitSecondaryZoomScale + 0.2)
                    }) {
                        Image(systemName: "plus")
                            .font(.system(size: 9, weight: .bold))
                    }
                    .buttonStyle(.plain)
                }

                // Close Split View
                Button(action: {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        primaryViewModel.isSplitViewActive = false
                    }
                }) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
                .help("Close Split View (⌃⌘S)")
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Color(NSColor.controlBackgroundColor))

            Divider()

            // Secondary Scrollable Viewport
            ScrollView([.horizontal, .vertical]) {
                VStack {
                    if let img = renderedSecondaryImage {
                        let pageIdx = min(max(0, targetViewModel.pageCount - 1), primaryViewModel.splitSecondaryPageIndex)
                        let baseSize = (pageIdx < targetViewModel.pageSizes.count)
                            ? targetViewModel.pageSizes[pageIdx]
                            : CGSize(width: 612, height: 792)
                        Image(nsImage: img)
                            .resizable()
                            .interpolation(.high)
                            .applyPageReadingFilter(primaryViewModel.pageReadingFilter)
                            .frame(
                                width: baseSize.width * primaryViewModel.splitSecondaryZoomScale,
                                height: baseSize.height * primaryViewModel.splitSecondaryZoomScale
                            )
                            .background(Color.white)
                            .shadow(color: Color.black.opacity(0.20), radius: 6, x: 0, y: 3)
                            .padding(24)
                    } else {
                        ProgressView("Rendering reference page…")
                            .padding(40)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .background(canvasBackgroundColor)
        }
        .onAppear {
            primaryViewModel.splitSecondaryZoomScale = primaryViewModel.zoomScale
            renderCurrentSecondaryPage()
        }
        .onChange(of: primaryViewModel.splitSecondaryPageIndex) { _, _ in
            renderCurrentSecondaryPage()
        }
    }

    private func renderCurrentSecondaryPage() {
        let vm = targetViewModel
        let idx = max(0, min(max(0, vm.pageCount - 1), primaryViewModel.splitSecondaryPageIndex))
        if let cached = vm.renderedPages[idx] {
            renderedSecondaryImage = cached
            return
        }
        guard let page = vm.pdfKitDoc?.page(at: idx) else { return }
        Task.detached(priority: .userInitiated) {
            let b = page.bounds(for: .cropBox)
            let rot = (page.rotation % 180 != 0)
            let w = (rot ? b.height : b.width) * 2.0
            let h = (rot ? b.width : b.height) * 2.0
            let thumb = page.thumbnail(of: NSSize(width: max(100, w), height: max(100, h)), for: .cropBox)
            await MainActor.run {
                self.renderedSecondaryImage = thumb
            }
        }
    }
}

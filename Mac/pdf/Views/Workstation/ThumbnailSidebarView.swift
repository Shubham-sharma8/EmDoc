import SwiftUI
import AppKit

public struct ThumbnailSidebarView: View {
    @ObservedObject var viewModel: DocumentViewModel
    @State private var showBookmarkedOnly: Bool = false

    public var body: some View {
        VStack(spacing: 0) {
            // Header with Filter & Thumbnail Zoom (50%–150%)
            HStack(spacing: 6) {
                Text("Pages (\(viewModel.pageCount))")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.secondary)
                Spacer()

                Button(action: {
                    withAnimation(.easeInOut(duration: 0.15)) {
                        showBookmarkedOnly.toggle()
                    }
                }) {
                    Image(systemName: showBookmarkedOnly ? "bookmark.fill" : "bookmark")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(showBookmarkedOnly ? .red : .secondary)
                        .frame(width: 20, height: 20)
                        .background(showBookmarkedOnly ? Color.red.opacity(0.12) : Color.clear)
                        .cornerRadius(4)
                }
                .buttonStyle(.plain)
                .help(showBookmarkedOnly ? "Showing Bookmarked Pages Only (Click to show all)" : "Filter Bookmarked Pages")

                Button(action: {
                    viewModel.insertBlankPage(at: viewModel.currentPageIndex + 1)
                }) {
                    Image(systemName: "plus.rectangle.portrait")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(.secondary)
                        .frame(width: 20, height: 20)
                }
                .buttonStyle(.plain)
                .help("Insert Blank Page After Current Page")

                Divider().frame(height: 12)

                Button(action: {
                    viewModel.thumbnailScale = max(0.5, viewModel.thumbnailScale - 0.15)
                }) {
                    Image(systemName: "minus.magnifyingglass")
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
                .help("Decrease Thumbnail Size")

                Text("\(Int(round(viewModel.thumbnailScale * 100)))%")
                    .font(.system(size: 9, weight: .medium, design: .monospaced))
                    .foregroundColor(.secondary)
                    .frame(width: 28)

                Button(action: {
                    viewModel.thumbnailScale = min(1.5, viewModel.thumbnailScale + 0.15)
                }) {
                    Image(systemName: "plus.magnifyingglass")
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
                .help("Increase Thumbnail Size")
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(Color(NSColor.windowBackgroundColor))

            Divider()

            let displayedIndices = (0..<viewModel.pageCount).filter { idx in
                !showBookmarkedOnly || viewModel.isPageBookmarked(idx)
            }

            if displayedIndices.isEmpty {
                VStack(spacing: 8) {
                    Spacer()
                    Image(systemName: "bookmark.slash")
                        .font(.system(size: 22))
                        .foregroundColor(.secondary.opacity(0.5))
                    Text("No bookmarked pages.")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                    Button("Show All Pages") {
                        showBookmarkedOnly = false
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                    Spacer()
                }
                .frame(maxWidth: .infinity)
                .padding(12)
            } else {
                ScrollViewReader { thumbProxy in
                    ScrollView {
                        LazyVStack(spacing: 16) {
                            ForEach(displayedIndices, id: \.self) { index in
                                ThumbnailCard(
                                    pageIndex: index,
                                    isSelected: index == viewModel.currentPageIndex || viewModel.selectedPageIndices.contains(index),
                                    thumbnail: viewModel.thumbnails[index],
                                    viewModel: viewModel,
                                    onSelect: {
                                        viewModel.jumpToPage(index: index)
                                    }
                                )
                                .id(index)
                            }
                        }
                        .padding(12)
                    }
                    .onChange(of: viewModel.currentPageIndex) { _, newIndex in
                        withAnimation(.easeInOut(duration: 0.22)) {
                            thumbProxy.scrollTo(newIndex, anchor: .center)
                        }
                    }
                }
            }
        }
        .background(Color(NSColor.controlBackgroundColor))
    }
}

struct ThumbnailCard: View {
    let pageIndex: Int
    let isSelected: Bool
    let thumbnail: NSImage?
    let viewModel: DocumentViewModel
    let onSelect: () -> Void
    @State private var isHovered: Bool = false

    var body: some View {
        VStack(spacing: 6) {
            ZStack(alignment: .topTrailing) {
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.white)
                    .shadow(color: Color.black.opacity(isSelected ? 0.25 : (isHovered ? 0.18 : 0.1)), radius: isSelected ? 4 : 2, x: 0, y: 1)

                if let img = thumbnail {
                    Image(nsImage: img)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .padding(4)
                } else {
                    VStack(spacing: 6) {
                        Image(systemName: "doc.text")
                            .font(.system(size: 24))
                            .foregroundColor(.secondary.opacity(0.35))
                        Text("Page \(pageIndex + 1)")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(.secondary.opacity(0.6))
                    }
                    .onAppear {
                        viewModel.ensureThumbnail(for: pageIndex)
                    }
                }

                if viewModel.isPageBookmarked(pageIndex) {
                    Image(systemName: "bookmark.fill")
                        .font(.system(size: 12))
                        .foregroundColor(.red)
                        .padding(6)
                        .shadow(color: .black.opacity(0.2), radius: 1, x: 0, y: 1)
                }
            }
            .frame(
                width: max(60, min(260, (viewModel.sidebarWidth - 40) * CGFloat(viewModel.thumbnailScale))),
                height: max(78, min(338, (viewModel.sidebarWidth - 40) * 1.3 * CGFloat(viewModel.thumbnailScale)))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 4)
                    .stroke(isSelected ? Color.accentColor : (isHovered ? Color.accentColor.opacity(0.45) : Color.clear), lineWidth: isSelected ? 2.5 : 1.5)
            )
            .scaleEffect(isHovered && !isSelected ? 1.015 : 1.0)

            if let customLbl = viewModel.customPageLabels[pageIndex] {
                Text("\(customLbl) (\(pageIndex + 1))")
                    .font(.system(size: 10.5, weight: isSelected ? .bold : .regular, design: .monospaced))
                    .foregroundColor(isSelected ? .accentColor : .secondary)
            } else {
                Text("\(pageIndex + 1)")
                    .font(.system(size: 11, weight: isSelected ? .bold : .regular, design: .monospaced))
                    .foregroundColor(isSelected ? .accentColor : .secondary)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            onSelect()
        }
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.14)) {
                isHovered = hovering
            }
        }
        .contextMenu {
            Button(action: {
                viewModel.jumpToPage(index: pageIndex)
                viewModel.toggleBookmarkForCurrentPage()
            }) {
                Label(
                    viewModel.isPageBookmarked(pageIndex) ? "Remove Bookmark" : "Bookmark Page \(pageIndex + 1)",
                    systemImage: viewModel.isPageBookmarked(pageIndex) ? "bookmark.slash" : "bookmark.fill"
                )
            }
            Divider()
            Button(action: { viewModel.rotatePage(at: pageIndex, clockwise: true) }) {
                Label("Rotate Clockwise", systemImage: "rotate.right")
            }
            Button(action: { viewModel.rotatePage(at: pageIndex, clockwise: false) }) {
                Label("Rotate Counter-Clockwise", systemImage: "rotate.left")
            }
            Button(action: {
                viewModel.jumpToPage(index: pageIndex)
                viewModel.showCropPageSheet = true
            }) {
                Label("Crop Page...", systemImage: "crop")
            }
            Button(action: {
                viewModel.jumpToPage(index: pageIndex)
                viewModel.autoTrimWhiteMargins(padding: 14.0, scope: 0)
            }) {
                Label("Auto-Crop White Margins", systemImage: "crop.rotate")
            }
            Button(action: {
                viewModel.jumpToPage(index: pageIndex)
                viewModel.showEnhanceScanSheet = true
            }) {
                Label("Enhance Scanned Page…", systemImage: "wand.and.stars")
            }
            Button(action: {
                viewModel.jumpToPage(index: pageIndex)
                viewModel.copyCurrentPageAsMarkdown()
            }) {
                Label("Copy Page as Markdown", systemImage: "doc.plaintext")
            }
            Divider()
            Button(action: { viewModel.duplicatePage(at: pageIndex) }) {
                Label("Duplicate Page", systemImage: "plus.square.on.square")
            }
            Button(action: { viewModel.insertBlankPage(at: pageIndex + 1) }) {
                Label("Insert Blank Page After", systemImage: "doc.badge.plus")
            }
            Divider()
            Button(role: .destructive, action: { viewModel.deletePage(at: pageIndex) }) {
                Label("Delete Page", systemImage: "trash")
            }
            .disabled(viewModel.pageCount <= 1)
        }
    }
}

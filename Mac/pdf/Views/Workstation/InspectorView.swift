import SwiftUI
import AppKit

public struct InspectorView: View {
    @ObservedObject var viewModel: DocumentViewModel

    public var body: some View {
        GeometryReader { geo in
            let availableWidth = geo.size.width
            let isCompact = availableWidth < 235

            VStack(spacing: 0) {
                // Responsive Inspector Tab Bar
                HStack(spacing: 4) {
                    inspectorTabButton(title: "Comments", icon: "bubble.left.and.bubble.right", tag: 0, isCompact: isCompact)
                    inspectorTabButton(title: "Bookmarks", icon: "bookmark", tag: 1, isCompact: isCompact)
                    inspectorTabButton(title: "Layers", icon: "square.3.layers.3d", tag: 2, isCompact: isCompact)

                    Spacer(minLength: 2)

                    Button(action: {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            viewModel.showInspector = false
                        }
                    }) {
                        Image(systemName: "xmark")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(.secondary)
                            .frame(width: 20, height: 20)
                            .background(Color.secondary.opacity(0.12))
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .help("Close Inspector")
                }
                .padding(.horizontal, isCompact ? 6 : 10)
                .padding(.vertical, 8)
                .background(Color(NSColor.controlBackgroundColor))

                Divider()

                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        if viewModel.inspectorTab == 0 {
                            commentsSection(isCompact: isCompact)
                        } else if viewModel.inspectorTab == 1 {
                            bookmarksSection(isCompact: isCompact)
                        } else {
                            layersSection(isCompact: isCompact)
                        }
                    }
                    .padding(isCompact ? 8 : 12)
                }
            }
        }
        .background(Color(NSColor.controlBackgroundColor))
        .onAppear {
            profileNameInput = CommentUserProfile.defaultName
            profileEmailInput = CommentUserProfile.defaultEmail
            profileRoleInput = CommentUserProfile.defaultRole
        }
    }

    private func inspectorTabButton(title: String, icon: String, tag: Int, isCompact: Bool) -> some View {
        let isSelected = viewModel.inspectorTab == tag
        return Button(action: {
            withAnimation(.easeInOut(duration: 0.15)) {
                viewModel.inspectorTab = tag
            }
        }) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: isCompact ? 12 : 11, weight: isSelected ? .bold : .medium))
                if !isCompact {
                    Text(title)
                        .font(.system(size: 11, weight: isSelected ? .bold : .medium))
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 5)
            .padding(.horizontal, 4)
            .background(isSelected ? Color.accentColor : Color.secondary.opacity(0.08))
            .foregroundColor(isSelected ? .white : .primary)
            .cornerRadius(6)
        }
        .buttonStyle(.plain)
        .help(Text(verbatim: title))
    }

    // MARK: - 1. Comments & Notes Section
    @State private var commentFilterStatus: String = "All"
    @State private var commentSearchText: String = ""
    @State private var profileNameInput: String = CommentUserProfile.defaultName
    @State private var profileEmailInput: String = CommentUserProfile.defaultEmail
    @State private var profileRoleInput: String = CommentUserProfile.defaultRole
    @State private var profileSavedNotice: Bool = false

    private func commentsSection(isCompact: Bool) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            // Responsive Header & Status Filters (Never wraps letters vertically!)
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(isCompact ? "COMMENTS (\(viewModel.activeComments.count))" : "DOCUMENT COMMENTS (\(viewModel.activeComments.count))")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                    Spacer()
                    if !viewModel.activeComments.isEmpty {
                        Button(action: {
                            viewModel.copyCommentsSummaryToClipboard()
                        }) {
                            HStack(spacing: 3) {
                                Image(systemName: "doc.on.clipboard")
                                    .font(.system(size: 9))
                                if !isCompact {
                                    Text("Copy Summary")
                                        .font(.system(size: 9.5, weight: .semibold))
                                }
                            }
                            .foregroundColor(.accentColor)
                        }
                        .buttonStyle(.plain)
                        .help("Copy all comments & markups as Markdown to clipboard")
                    }
                }

                // Portable Annotations Export / Import
                HStack(spacing: 6) {
                    Button(action: { viewModel.presentExportAnnotationsPanel() }) {
                        Label("Export JSON", systemImage: "square.and.arrow.up")
                            .font(.system(size: 9.5, weight: .medium))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                    .help("Export comments, bookmarks & measurements as portable JSON")

                    Button(action: { viewModel.presentImportAnnotationsPanel() }) {
                        Label("Import JSON", systemImage: "square.and.arrow.down")
                            .font(.system(size: 9.5, weight: .medium))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                    .help("Import portable JSON annotations bundle")
                }

                // Filter comments by text
                if !viewModel.activeComments.isEmpty {
                    HStack(spacing: 5) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                        TextField("Filter comments...", text: $commentSearchText)
                            .textFieldStyle(.plain)
                            .font(.system(size: 10.5))
                        if !commentSearchText.isEmpty {
                            Button(action: { commentSearchText = "" }) {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 10))
                                    .foregroundColor(.secondary)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 7)
                    .padding(.vertical, 4)
                    .background(Color.secondary.opacity(0.08))
                    .cornerRadius(5)
                }

                HStack(spacing: 4) {
                    ForEach(["All", "Open", "Resolved"], id: \.self) { status in
                        Button(action: {
                            commentFilterStatus = status
                        }) {
                            Text(status)
                                .font(.system(size: 10, weight: commentFilterStatus == status ? .bold : .medium))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 4)
                                .background(commentFilterStatus == status ? Color.accentColor : Color.secondary.opacity(0.08))
                                .foregroundColor(commentFilterStatus == status ? .white : .primary)
                                .cornerRadius(5)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            let filteredComments = viewModel.activeComments.filter { comment in
                if commentFilterStatus == "Open" && comment.status != .open { return false }
                if commentFilterStatus == "Resolved" && comment.status != .resolved { return false }
                let q = commentSearchText.trimmingCharacters(in: .whitespacesAndNewlines)
                if !q.isEmpty {
                    let matchText = comment.commentText.localizedCaseInsensitiveContains(q) ||
                                    comment.author.localizedCaseInsensitiveContains(q) ||
                                    comment.selectedTextSnippet.localizedCaseInsensitiveContains(q)
                    if !matchText { return false }
                }
                return true
            }

            if filteredComments.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "bubble.left")
                        .font(.system(size: 24))
                        .foregroundColor(.secondary.opacity(0.5))
                    Text("No comments on this document.")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
            } else {
                ForEach(filteredComments) { comment in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(comment.author)
                                .font(.system(size: 11, weight: .bold))
                                .lineLimit(1)
                                .truncationMode(.tail)

                            Text(comment.status == .open ? "OPEN" : "RESOLVED")
                                .font(.system(size: 8, weight: .bold))
                                .padding(.horizontal, 4)
                                .padding(.vertical, 1.5)
                                .background(comment.status == .open ? Color.orange.opacity(0.18) : Color.green.opacity(0.18))
                                .foregroundColor(comment.status == .open ? .orange : .green)
                                .cornerRadius(3)

                            Spacer(minLength: 4)

                            Button(action: {
                                viewModel.jumpToPage(index: comment.pageIndex)
                            }) {
                                Text("p. \(comment.pageIndex + 1)")
                                    .font(.system(size: 9, weight: .semibold))
                                    .foregroundColor(.blue)
                            }
                            .buttonStyle(.plain)

                            Button(action: {
                                viewModel.deleteCommentOrDrawing(id: comment.id)
                            }) {
                                Image(systemName: "trash")
                                    .font(.system(size: 9))
                                    .foregroundColor(.secondary)
                            }
                            .buttonStyle(.plain)
                            .help("Delete comment")
                        }

                        if !comment.commentText.isEmpty {
                            Text(comment.commentText)
                                .font(.system(size: 11))
                                .lineLimit(4)
                        }

                        if !comment.replies.isEmpty {
                            Text("\(comment.replies.count) repl\(comment.replies.count == 1 ? "y" : "ies")")
                                .font(.system(size: 9))
                                .foregroundColor(.secondary)
                        }
                    }
                    .padding(8)
                    .background(Color.secondary.opacity(0.05))
                    .cornerRadius(6)
                }
            }

            Divider()

            // Identity settings
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Image(systemName: "person.crop.circle")
                        .foregroundColor(.blue)
                    Text("AUTHOR IDENTITY")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.secondary)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("Name").font(.system(size: 10, weight: .medium)).foregroundColor(.secondary)
                    TextField("Your Name", text: $profileNameInput)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 11))
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("Email").font(.system(size: 10, weight: .medium)).foregroundColor(.secondary)
                    TextField("you@company.com", text: $profileEmailInput)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 11))
                }

                HStack {
                    Button("Save Identity") {
                        CommentUserProfile.defaultName = profileNameInput.trimmingCharacters(in: .whitespaces)
                        CommentUserProfile.defaultEmail = profileEmailInput.trimmingCharacters(in: .whitespaces)
                        CommentUserProfile.defaultRole = profileRoleInput.trimmingCharacters(in: .whitespaces)
                        profileSavedNotice = true
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                            profileSavedNotice = false
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)

                    if profileSavedNotice {
                        Text("Saved!")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(.green)
                    }
                }
            }
            .padding(10)
            .background(Color.secondary.opacity(0.04))
            .cornerRadius(8)
        }
    }

    // MARK: - 2. Bookmarks Section
    @State private var newBookmarkTitle: String = ""
    @State private var selectedBookmarkColorHex: String = "#F97316"
    @State private var bookmarkColorFilterHex: String = "ALL"

    private let bookmarkPalette: [(String, Color)] = [
        ("#F97316", .orange),
        ("#EF4444", .red),
        ("#3B82F6", .blue),
        ("#10B981", .green),
        ("#A855F7", .purple)
    ]

    private func bookmarksSection(isCompact: Bool) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            // Bookmark Current Page Banner
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("CURRENT PAGE")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(.secondary)
                    Text("Page \(viewModel.currentPageIndex + 1) of \(viewModel.pageCount)")
                        .font(.system(size: isCompact ? 11 : 12, weight: .semibold))
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                let isBookmarked = viewModel.isPageBookmarked(viewModel.currentPageIndex)
                Button(action: {
                    viewModel.toggleBookmark(for: viewModel.currentPageIndex)
                }) {
                    HStack(spacing: 4) {
                        Image(systemName: isBookmarked ? "bookmark.fill" : "bookmark")
                        if !isCompact {
                            Text(isBookmarked ? "Saved" : "Bookmark")
                                .lineLimit(1)
                        }
                    }
                    .font(.system(size: 11, weight: .medium))
                }
                .buttonStyle(.borderedProminent)
                .tint(isBookmarked ? Color.orange : Color.blue)
                .controlSize(.small)
            }
            .padding(isCompact ? 8 : 10)
            .background(Color.secondary.opacity(0.06))
            .cornerRadius(8)

            // Custom Bookmark Title Field + Color Tag Swatches
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    TextField("Add named bookmark...", text: $newBookmarkTitle)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 11))
                        .onSubmit {
                            let title = newBookmarkTitle.trimmingCharacters(in: .whitespacesAndNewlines)
                            if !title.isEmpty {
                                viewModel.addBookmark(pageIndex: viewModel.currentPageIndex, title: title, colorHex: selectedBookmarkColorHex)
                                newBookmarkTitle = ""
                            }
                        }

                    Button("Add") {
                        let title = newBookmarkTitle.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !title.isEmpty {
                            viewModel.addBookmark(pageIndex: viewModel.currentPageIndex, title: title, colorHex: selectedBookmarkColorHex)
                            newBookmarkTitle = ""
                        }
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(newBookmarkTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }

                HStack(spacing: 6) {
                    Text("Tag Color:")
                        .font(.system(size: 9.5))
                        .foregroundColor(.secondary)
                    ForEach(bookmarkPalette, id: \.0) { hex, clr in
                        Circle()
                            .fill(clr)
                            .frame(width: 14, height: 14)
                            .overlay(
                                Circle().stroke(selectedBookmarkColorHex == hex ? Color.primary : Color.clear, lineWidth: 1.8)
                            )
                            .onTapGesture {
                                selectedBookmarkColorHex = hex
                            }
                    }
                    Spacer()
                    if !viewModel.bookmarks.isEmpty {
                        Button("All") { bookmarkColorFilterHex = "ALL" }
                            .buttonStyle(.plain)
                            .font(.system(size: 9.5, weight: bookmarkColorFilterHex == "ALL" ? .bold : .regular))
                            .foregroundColor(bookmarkColorFilterHex == "ALL" ? .accentColor : .secondary)
                    }
                }
            }

            Divider()

            // Bookmarks List + Color Filter
            HStack {
                Text("BOOKMARKS (\(viewModel.bookmarks.count))")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.secondary)
                Spacer()
                ForEach(bookmarkPalette, id: \.0) { hex, clr in
                    Circle()
                        .fill(clr.opacity(bookmarkColorFilterHex == hex ? 1.0 : 0.45))
                        .frame(width: 10, height: 10)
                        .overlay(Circle().stroke(bookmarkColorFilterHex == hex ? Color.primary : Color.clear, lineWidth: 1.5))
                        .onTapGesture {
                            bookmarkColorFilterHex = (bookmarkColorFilterHex == hex) ? "ALL" : hex
                        }
                        .help("Filter bookmarks by color")
                }
            }

            let visibleBookmarks = viewModel.bookmarks.filter {
                bookmarkColorFilterHex == "ALL" || $0.colorHex.caseInsensitiveCompare(bookmarkColorFilterHex) == .orderedSame
            }

            if visibleBookmarks.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "bookmark")
                        .font(.system(size: 24))
                        .foregroundColor(.secondary.opacity(0.5))
                    Text(viewModel.bookmarks.isEmpty ? "No bookmarks yet." : "No bookmarks match this color filter.")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                    Text("Click 'Bookmark' above to save pages for quick reference.")
                        .font(.system(size: 10))
                        .foregroundColor(.secondary.opacity(0.8))
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 20)
            } else {
                ForEach(visibleBookmarks) { bm in
                    HStack(spacing: 8) {
                        Image(systemName: "bookmark.fill")
                            .font(.system(size: 12))
                            .foregroundColor(Color(hex: bm.colorHex) ?? .orange)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(bm.title)
                                .font(.system(size: 11, weight: .medium))
                                .lineLimit(1)
                            Text("Page \(bm.pageIndex + 1)")
                                .font(.system(size: 9))
                                .foregroundColor(.secondary)
                        }

                        Spacer()

                        Button(action: {
                            viewModel.jumpToBookmark(bm)
                        }) {
                            Text("Jump")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundColor(.blue)
                        }
                        .buttonStyle(.plain)

                        Button(action: {
                            viewModel.removeBookmark(id: bm.id)
                        }) {
                            Image(systemName: "trash")
                                .font(.system(size: 10))
                                .foregroundColor(.secondary)
                                .frame(width: 20, height: 20)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .help("Delete bookmark")
                    }
                    .padding(8)
                    .background(bm.pageIndex == viewModel.currentPageIndex ? Color.accentColor.opacity(0.1) : Color.secondary.opacity(0.04))
                    .cornerRadius(6)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        viewModel.jumpToBookmark(bm)
                    }
                }
            }
        }
    }

    // MARK: - 3. Layers & Drawing Stack Section
    private func layersSection(isCompact: Bool) -> some View {
        let pageLayers = viewModel.layersForPage(pageIndex: viewModel.currentPageIndex)
        let selectedId = viewModel.selectedCommentId

        return VStack(alignment: .leading, spacing: 14) {
            // Selected Layer Property Inspector (Dynamic Color & Stroke modification)
            if let selId = selectedId, let activeLayer = pageLayers.first(where: { $0.id == selId }) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Image(systemName: "slider.horizontal.3")
                            .foregroundColor(.accentColor)
                        Text("SELECTED LAYER")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                        Spacer()
                        Button(action: {
                            viewModel.selectedCommentId = nil
                        }) {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(.secondary)
                                .font(.system(size: 12))
                        }
                        .buttonStyle(.plain)
                    }

                    // Responsive Color Palette
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Color:")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(.secondary)
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach([Color.black, Color.blue, Color.red, Color.green, Color.orange, Color.purple, Color.yellow], id: \.self) { clr in
                                    Circle()
                                        .fill(clr)
                                        .frame(width: 18, height: 18)
                                        .overlay(
                                            Circle().stroke(activeLayer.strokeColor == clr ? Color.accentColor : Color.secondary.opacity(0.3), lineWidth: activeLayer.strokeColor == clr ? 2.5 : 1)
                                        )
                                        .onTapGesture {
                                            viewModel.updateSelectedCommentColor(clr)
                                        }
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    }

                    // Responsive Stroke Widths
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Width:")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(.secondary)
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 5) {
                                ForEach([CGFloat(1.5), 3.0, 5.0, 8.0, 12.0], id: \.self) { w in
                                    Button(action: {
                                        viewModel.updateSelectedCommentStrokeWidth(w)
                                    }) {
                                        Text("\(Int(w))pt")
                                            .font(.system(size: 9, weight: .medium))
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(abs(activeLayer.strokeWidth - w) < 0.5 ? Color.accentColor.opacity(0.2) : Color.secondary.opacity(0.1))
                                            .foregroundColor(abs(activeLayer.strokeWidth - w) < 0.5 ? .accentColor : .primary)
                                            .cornerRadius(4)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    }

                    // Layer Opacity / Transparency (Full-width slider + equal preset buttons below)
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("Opacity:")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundColor(.secondary)
                            Spacer()
                            Text("\(Int(round(activeLayer.opacity * 100)))%")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundColor(.accentColor)
                        }

                        Slider(
                            value: Binding(
                                get: { activeLayer.opacity },
                                set: { viewModel.updateSelectedCommentOpacity($0) }
                            ),
                            in: 0.1...1.0,
                            step: 0.05
                        )

                        HStack(spacing: 4) {
                            ForEach([0.25, 0.5, 0.75, 1.0], id: \.self) { preset in
                                Button(action: {
                                    viewModel.updateSelectedCommentOpacity(preset)
                                }) {
                                    Text("\(Int(preset * 100))%")
                                        .font(.system(size: 8, weight: .medium))
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 2)
                                        .background(abs(activeLayer.opacity - preset) < 0.05 ? Color.accentColor.opacity(0.2) : Color.secondary.opacity(0.1))
                                        .foregroundColor(abs(activeLayer.opacity - preset) < 0.05 ? .accentColor : .primary)
                                        .cornerRadius(4)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    // Bring to Front / Send to Back / Delete
                    HStack(spacing: 4) {
                        Button("Front") {
                            viewModel.bringToFront(id: selId)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.mini)
                        .frame(maxWidth: .infinity)

                        Button("Back") {
                            viewModel.sendToBack(id: selId)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.mini)
                        .frame(maxWidth: .infinity)

                        Button(action: {
                            viewModel.deleteCommentOrDrawing(id: selId)
                        }) {
                            Image(systemName: "trash.fill")
                                .foregroundColor(.red)
                                .font(.system(size: 10))
                                .padding(4)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.mini)
                        .help("Delete layer")
                    }
                    .padding(.top, 4)
                }
                .padding(isCompact ? 8 : 10)
                .background(Color.accentColor.opacity(0.08))
                .cornerRadius(8)

                Divider()
            }

            // Layer Stack for Current Page
            HStack {
                Text(isCompact ? "LAYERS (\(pageLayers.count))" : "PAGE \(viewModel.currentPageIndex + 1) LAYERS (\(pageLayers.count))")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                Spacer()

                if !pageLayers.isEmpty && !isCompact {
                    Text("Top to Bottom")
                        .font(.system(size: 9))
                        .foregroundColor(.secondary.opacity(0.7))
                }
            }

            if pageLayers.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "square.3.layers.3d")
                        .font(.system(size: 24))
                        .foregroundColor(.secondary.opacity(0.5))
                    Text("No drawing or annotation layers on this page.")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                    Text("Use the Draw or Annotate tool to add drawings, strokes, or shapes.")
                        .font(.system(size: 10))
                        .foregroundColor(.secondary.opacity(0.8))
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 24)
            } else {
                // Render from topmost layer (highest index) down to bottommost (index 0)
                ForEach(pageLayers.reversed()) { layer in
                    let isSel = (viewModel.selectedCommentId == layer.id)
                    HStack(spacing: 4) {
                        Image(systemName: layerIcon(for: layer))
                            .font(.system(size: 11))
                            .foregroundColor(layer.strokeColor)
                            .frame(width: 16)

                        VStack(alignment: .leading, spacing: 1) {
                            Text(layerName(for: layer))
                                .font(.system(size: 10, weight: isSel ? .bold : .medium))
                                .lineLimit(1)
                                .truncationMode(.tail)
                            Text("\(Int(layer.strokeWidth))pt • \(Int(round(layer.opacity * 100)))% • p.\(layer.pageIndex + 1)")
                                .font(.system(size: 8))
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                        }

                        Spacer(minLength: 2)

                        // Layer Reorder: Bring Forward (▲)
                        Button(action: {
                            viewModel.bringForward(id: layer.id)
                        }) {
                            Image(systemName: "chevron.up")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundColor(.secondary)
                                .frame(width: 18, height: 18)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .help("Bring layer forward")

                        // Layer Reorder: Send Backward (▼)
                        Button(action: {
                            viewModel.sendBackward(id: layer.id)
                        }) {
                            Image(systemName: "chevron.down")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundColor(.secondary)
                                .frame(width: 18, height: 18)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .help("Send layer backward")

                        // Delete Layer
                        Button(action: {
                            viewModel.deleteCommentOrDrawing(id: layer.id)
                        }) {
                            Image(systemName: "trash")
                                .font(.system(size: 9))
                                .foregroundColor(.secondary)
                                .frame(width: 18, height: 18)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .help("Delete layer")
                    }
                    .padding(.horizontal, isCompact ? 5 : 8)
                    .padding(.vertical, 5)
                    .background(isSel ? Color.accentColor.opacity(0.15) : Color.secondary.opacity(0.04))
                    .cornerRadius(6)
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .stroke(isSel ? Color.accentColor : Color.clear, lineWidth: 1.5)
                    )
                    .contentShape(Rectangle())
                    .onTapGesture {
                        if viewModel.selectedCommentId == layer.id {
                            viewModel.selectedCommentId = nil
                        } else {
                            viewModel.selectedCommentId = layer.id
                            viewModel.drawingColor = layer.strokeColor
                            viewModel.drawingStrokeWidth = layer.strokeWidth
                        }
                    }
                }
            }
        }
    }

    private func layerIcon(for item: CanvasCommentItem) -> String {
        switch item.shape {
        case .polygonPath: return "pencil.tip"
        case .line: return "line.diagonal"
        case .arrow: return "arrow.right"
        case .rectangle: return "square"
        case .circle: return "circle"
        case .highlightArea: return "highlighter"
        case .stickyNote: return "note.text"
        default: return "scribble"
        }
    }

    private func layerName(for item: CanvasCommentItem) -> String {
        switch item.shape {
        case .polygonPath: return "Freehand Drawing"
        case .line: return "Line"
        case .arrow: return "Arrow"
        case .rectangle: return "Rectangle"
        case .circle: return "Circle"
        case .highlightArea: return "Highlight"
        case .stickyNote: return item.commentText.isEmpty ? "Sticky Note" : String(item.commentText.prefix(20))
        default: return "Drawing Layer"
        }
    }
}

// Retained for backwards compatibility across existing dialogs
public struct PropertyRow: View {
    let label: String
    let value: String

    public init(label: String, value: String) {
        self.label = label
        self.value = value
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(.secondary)
            Text(value)
                .font(.system(size: 12))
                .foregroundColor(.primary)
                .lineLimit(2)
        }
    }
}

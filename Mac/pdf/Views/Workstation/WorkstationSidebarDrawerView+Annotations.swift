import SwiftUI
import AppKit

// MARK: - WorkstationSidebarDrawerView + Changes, Comments & Bookmarks Drawers
extension WorkstationSidebarDrawerView {
    // MARK: - Track Changes Drawer Content (Requirement 7)

    var changesDrawerContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Header stats & quick actions
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("TRACK CHANGES")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.secondary)
                    Spacer()
                    Text("\(viewModel.changeHistory.count) edit\(viewModel.changeHistory.count == 1 ? "" : "s")")
                        .font(.system(size: 10, weight: .semibold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.accentColor.opacity(0.15))
                        .foregroundColor(.accentColor)
                        .cornerRadius(4)
                }

                HStack(spacing: 8) {
                    Button(action: {
                        viewModel.performUndo()
                    }) {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.uturn.backward")
                            Text("Undo (⌘Z)")
                                .font(.system(size: 11, weight: .medium))
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(!viewModel.canUndo)

                    Button(action: {
                        viewModel.performRedo()
                    }) {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.uturn.forward")
                            Text("Redo (⇧⌘Z)")
                                .font(.system(size: 11, weight: .medium))
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(!viewModel.canRedo)
                }

                if !viewModel.changeHistory.isEmpty {
                    Button(action: {
                        viewModel.revertAllChanges()
                    }) {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.counterclockwise")
                            Text("Revert All Changes")
                                .font(.system(size: 11, weight: .medium))
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .foregroundColor(.red)
                }
            }
            .padding(10)
            .background(Color(NSColor.controlBackgroundColor))
            .cornerRadius(8)

            // Timeline of changes
            VStack(alignment: .leading, spacing: 8) {
                Text("EDIT TIMELINE")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.secondary)

                if viewModel.changeHistory.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "clock.arrow.circlepath")
                            .font(.system(size: 28))
                            .foregroundColor(.secondary.opacity(0.6))
                        Text("No changes made yet")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(.secondary)
                        Text("When you add comments, signatures, watermarks, highlights, or edit pages, they will appear here.")
                            .font(.system(size: 10))
                            .foregroundColor(.secondary.opacity(0.8))
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
                    .padding(.horizontal, 8)
                } else {
                    VStack(spacing: 6) {
                        ForEach(Array(viewModel.changeHistory.enumerated().reversed()), id: \.element.id) { index, change in
                            HStack(spacing: 8) {
                                Image(systemName: change.icon)
                                    .font(.system(size: 12))
                                    .foregroundColor(.accentColor)
                                    .frame(width: 22, height: 22)
                                    .background(Color.accentColor.opacity(0.12))
                                    .cornerRadius(5)

                                VStack(alignment: .leading, spacing: 2) {
                                    HStack {
                                        Text(change.title)
                                            .font(.system(size: 11, weight: .semibold))
                                            .lineLimit(1)
                                        Spacer()
                                        Text(change.timestamp, style: .time)
                                            .font(.system(size: 9))
                                            .foregroundColor(.secondary)
                                    }
                                    if !change.detail.isEmpty {
                                        Text(change.detail)
                                            .font(.system(size: 10))
                                            .foregroundColor(.secondary)
                                            .lineLimit(1)
                                    }
                                }

                                Spacer()

                                // Directive 5: Individual Delete/Revert Button for each change row
                                Button(action: {
                                    viewModel.deleteSpecificChange(id: change.id)
                                }) {
                                    Image(systemName: "trash")
                                        .font(.system(size: 11))
                                        .foregroundColor(.red.opacity(0.85))
                                }
                                .buttonStyle(.plain)
                                .help("Delete/revert this specific change")
                            }
                            .padding(8)
                            .background(Color(NSColor.controlBackgroundColor))
                            .cornerRadius(6)
                        }
                    }
                }

                // Directive 5: Redo Available Section after all changes
                if !viewModel.undoneHistory.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("UNDONE / REDO AVAILABLE (\(viewModel.undoneHistory.count))")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(.secondary)
                            Spacer()
                            Button("Redo All") {
                                while viewModel.canRedo {
                                    viewModel.performRedo()
                                }
                            }
                            .buttonStyle(.plain)
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(.accentColor)
                        }

                        VStack(spacing: 6) {
                            ForEach(Array(viewModel.undoneHistory.enumerated().reversed()), id: \.element.id) { index, change in
                                HStack(spacing: 8) {
                                    Image(systemName: change.icon)
                                        .font(.system(size: 11))
                                        .foregroundColor(.secondary)
                                        .frame(width: 22, height: 22)
                                        .background(Color.secondary.opacity(0.12))
                                        .cornerRadius(5)

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(change.title)
                                            .font(.system(size: 11, weight: .medium))
                                            .foregroundColor(.secondary)
                                            .strikethrough()
                                            .lineLimit(1)
                                        if !change.detail.isEmpty {
                                            Text(change.detail)
                                                .font(.system(size: 9))
                                                .foregroundColor(.secondary.opacity(0.8))
                                                .lineLimit(1)
                                        }
                                    }

                                    Spacer()

                                    Button(action: {
                                        viewModel.redoSpecificChange(id: change.id)
                                    }) {
                                        HStack(spacing: 3) {
                                            Image(systemName: "arrow.uturn.forward")
                                            Text("Redo")
                                        }
                                        .font(.system(size: 10, weight: .medium))
                                        .foregroundColor(.accentColor)
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.mini)
                                    .help("Redo this change")
                                }
                                .padding(7)
                                .background(Color(NSColor.controlBackgroundColor).opacity(0.6))
                                .cornerRadius(6)
                            }
                        }
                    }
                    .padding(.top, 8)
                }
            }
        }
    }

    // MARK: - Enterprise Comments Drawer Content (Directive 6)

    var commentsDrawerContent: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Header stats & Add Comment Button
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("COMMENTS & REVIEWS")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.secondary)
                    Spacer()
                    let actualComments = viewModel.activeComments.filter { $0.isActualComment }
                    let openCount = actualComments.filter { $0.status == .open }.count
                    Text("\(openCount) Open / \(actualComments.count) Total")
                        .font(.system(size: 10, weight: .semibold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(openCount > 0 ? Color.orange.opacity(0.15) : Color.green.opacity(0.15))
                        .foregroundColor(openCount > 0 ? .orange : .green)
                        .cornerRadius(4)
                }

                Button(action: {
                    viewModel.currentMode = .annotate
                    viewModel.activeCanvasTool = .comment
                    let pageSize = (viewModel.currentPageIndex < viewModel.pageSizes.count)
                        ? viewModel.pageSizes[viewModel.currentPageIndex]
                        : CGSize(width: 612, height: 792)
                    let center = CGPoint(x: pageSize.width / 2.0, y: pageSize.height / 2.0)
                    viewModel.addComment(at: center, kind: .stickyText)
                }) {
                    HStack(spacing: 6) {
                        Image(systemName: "plus.bubble.fill")
                        Text("Add Comment to Page \(viewModel.currentPageIndex + 1)")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.regular)
            }
            .padding(10)
            .background(Color(NSColor.controlBackgroundColor))
            .cornerRadius(8)

            // Search & Filter
            VStack(spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                    TextField("Search comments...", text: $commentSearchText)
                        .textFieldStyle(.plain)
                        .font(.system(size: 11))
                    if !commentSearchText.isEmpty {
                        Button(action: { commentSearchText = "" }) {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 10))
                                .foregroundColor(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(6)
                .background(Color(NSColor.textBackgroundColor))
                .cornerRadius(6)

                // Status Filter Chips
                HStack(spacing: 6) {
                    ForEach(["All", "Open", "Resolved"], id: \.self) { status in
                        Button(action: {
                            commentStatusFilter = status
                        }) {
                            Text(status)
                                .font(.system(size: 10, weight: commentStatusFilter == status ? .bold : .regular))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(commentStatusFilter == status ? Color.accentColor : Color.secondary.opacity(0.12))
                                .foregroundColor(commentStatusFilter == status ? .white : .primary)
                                .cornerRadius(10)
                        }
                        .buttonStyle(.plain)
                    }
                    Spacer()
                    Button(action: {
                        showCommenterProfileModal = true
                    }) {
                        Image(systemName: "person.crop.circle")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                    .help("Edit Commenter Profile")
                }
            }

            // Grouped Comments by Page
            let actualComments = viewModel.activeComments.filter { $0.isActualComment }
            let filteredComments = actualComments.filter { comment in
                let matchesSearch = commentSearchText.isEmpty ||
                    comment.commentText.localizedCaseInsensitiveContains(commentSearchText) ||
                    comment.author.localizedCaseInsensitiveContains(commentSearchText) ||
                    comment.selectedTextSnippet.localizedCaseInsensitiveContains(commentSearchText) ||
                    comment.replies.contains { $0.text.localizedCaseInsensitiveContains(commentSearchText) }

                let matchesStatus: Bool
                switch commentStatusFilter {
                case "Open": matchesStatus = (comment.status == .open)
                case "Resolved": matchesStatus = (comment.status == .resolved)
                default: matchesStatus = true
                }

                return matchesSearch && matchesStatus
            }

            if filteredComments.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "bubble.left.and.bubble.right")
                        .font(.system(size: 28))
                        .foregroundColor(.secondary.opacity(0.5))
                    Text(actualComments.isEmpty ? "No comments yet" : "No matching comments")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.secondary)
                    Text(actualComments.isEmpty ? "Click anywhere on the document or use + Add Comment above." : "Try clearing your search or status filter.")
                        .font(.system(size: 10))
                        .foregroundColor(.secondary.opacity(0.8))
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 24)
            } else {
                let pagesWithComments = Array(Set(filteredComments.map { $0.pageIndex })).sorted()
                VStack(spacing: 12) {
                    ForEach(pagesWithComments, id: \.self) { pageIdx in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text("PAGE \(pageIdx + 1)")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundColor(.secondary)
                                Spacer()
                                Button(action: {
                                    viewModel.currentPageIndex = pageIdx
                                }) {
                                    HStack(spacing: 2) {
                                        Text("Jump to page")
                                        Image(systemName: "arrow.right.circle")
                                    }
                                    .font(.system(size: 9))
                                    .foregroundColor(.accentColor)
                                }
                                .buttonStyle(.plain)
                            }

                            ForEach(filteredComments.filter { $0.pageIndex == pageIdx }) { comment in
                                commentRowView(for: comment)
                            }
                        }
                    }
                }
            }
        }
        .popover(isPresented: $showCommenterProfileModal) {
            commenterProfilePopover
        }
        .alert("Delete Comment?", isPresented: $showDeleteCommentAlert) {
            Button("Delete", role: .destructive) {
                if let c = commentToDelete {
                    viewModel.removeComment(id: c.id)
                    commentToDelete = nil
                }
            }
            Button("Cancel", role: .cancel) {
                commentToDelete = nil
            }
        } message: {
            Text("Are you sure you want to delete this comment and all its replies?")
        }
    }

    private func commentRowView(for comment: CanvasCommentItem) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Circle()
                    .fill(Color.purple)
                    .frame(width: 8, height: 8)
                Text(comment.author)
                    .font(.system(size: 11, weight: .bold))
                    .lineLimit(1)
                Spacer()
                Text(comment.date, style: .time)
                    .font(.system(size: 9))
                    .foregroundColor(.secondary)

                // Status Toggle
                Button(action: {
                    if let idx = viewModel.activeComments.firstIndex(where: { $0.id == comment.id }) {
                        viewModel.activeComments[idx].status = (comment.status == .open) ? .resolved : .open
                        viewModel.bakeComment(item: viewModel.activeComments[idx])
                    }
                }) {
                    Text(comment.status.rawValue.uppercased())
                        .font(.system(size: 8, weight: .bold))
                        .padding(.horizontal, 4)
                        .padding(.vertical, 2)
                        .background(comment.status == .open ? Color.orange.opacity(0.18) : Color.green.opacity(0.18))
                        .foregroundColor(comment.status == .open ? .orange : .green)
                        .cornerRadius(3)
                }
                .buttonStyle(.plain)

                // Cut Button
                Button(action: {
                    let pasteboard = NSPasteboard.general
                    pasteboard.clearContents()
                    let txt = comment.commentText.isEmpty ? comment.selectedTextSnippet : comment.commentText
                    pasteboard.setString(txt.isEmpty ? "Comment" : txt, forType: .string)
                    commentToDelete = comment
                    showDeleteCommentAlert = true
                }) {
                    Image(systemName: "scissors")
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
                .help(Text(verbatim: "Cut comment (⌘X)"))

                // Delete Button
                Button(action: {
                    commentToDelete = comment
                    showDeleteCommentAlert = true
                }) {
                    Image(systemName: "trash")
                        .font(.system(size: 10))
                        .foregroundColor(.red.opacity(0.85))
                }
                .buttonStyle(.plain)
                .help("Delete comment")
            }

            if !comment.selectedTextSnippet.isEmpty {
                Text("\"\(comment.selectedTextSnippet)\"")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(.secondary)
                    .lineLimit(2)
                    .padding(.leading, 6)
                    .overlay(
                        Rectangle().fill(Color.purple).frame(width: 2),
                        alignment: .leading
                    )
            }

            Text(comment.commentText.isEmpty ? "(No text entered)" : comment.commentText)
                .font(.system(size: 11))
                .foregroundColor(comment.commentText.isEmpty ? .secondary : .primary)
                .lineLimit(3)

            if !comment.replies.isEmpty {
                HStack(spacing: 4) {
                    Image(systemName: "bubble.left.and.text.bubble.right")
                        .font(.system(size: 9))
                    Text("\(comment.replies.count) repl\(comment.replies.count == 1 ? "y" : "ies")")
                        .font(.system(size: 9, weight: .medium))
                }
                .foregroundColor(.secondary)
            }
        }
        .padding(8)
        .background(Color(NSColor.controlBackgroundColor))
        .cornerRadius(6)
        .onTapGesture {
            viewModel.currentPageIndex = comment.pageIndex
            if let idx = viewModel.activeComments.firstIndex(where: { $0.id == comment.id }) {
                viewModel.activeComments[idx].isExpanded = true
            }
        }
    }

    private var commenterProfilePopover: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Default Commenter Profile")
                .font(.system(size: 13, weight: .bold))

            Text("Set default user details applied to your annotations and review threads.")
                .font(.system(size: 11))
                .foregroundColor(.secondary)

            VStack(alignment: .leading, spacing: 4) {
                Text("Full Name").font(.system(size: 10, weight: .bold)).foregroundColor(.secondary)
                TextField("Your Name", text: $profileNameInput)
                    .textFieldStyle(.roundedBorder)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("Email Address").font(.system(size: 10, weight: .bold)).foregroundColor(.secondary)
                TextField("email@example.com", text: $profileEmailInput)
                    .textFieldStyle(.roundedBorder)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("Role / Title").font(.system(size: 10, weight: .bold)).foregroundColor(.secondary)
                TextField("Reviewer, Legal, Editor...", text: $profileRoleInput)
                    .textFieldStyle(.roundedBorder)
            }

            HStack {
                Spacer()
                Button("Save Defaults") {
                    CommentUserProfile.defaultName = profileNameInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "User" : profileNameInput
                    CommentUserProfile.defaultEmail = profileEmailInput
                    CommentUserProfile.defaultRole = profileRoleInput
                    showCommenterProfileModal = false
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
            }
        }
        .padding(14)
        .frame(width: 250)
    }

    // MARK: - Bookmarks Drawer Content
    private var filteredBookmarks: [DocumentBookmark] {
        if bookmarkSearchText.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines).isEmpty {
            return viewModel.bookmarks
        }
        return viewModel.bookmarks.filter {
            $0.title.localizedCaseInsensitiveContains(bookmarkSearchText) ||
            "Page \($0.pageIndex + 1)".localizedCaseInsensitiveContains(bookmarkSearchText)
        }
    }

    var bookmarksDrawerContent: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Header Action
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Document Bookmarks")
                        .font(.system(size: 13, weight: .bold))
                    Text("\(viewModel.bookmarks.count) page(s) marked")
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                }

                Spacer()

                Button(action: {
                    viewModel.toggleBookmarkForCurrentPage()
                }) {
                    HStack(spacing: 4) {
                        Image(systemName: viewModel.isPageBookmarked(viewModel.currentPageIndex) ? "bookmark.fill" : "bookmark")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(viewModel.isPageBookmarked(viewModel.currentPageIndex) ? .red : .accentColor)
                        Text(viewModel.isPageBookmarked(viewModel.currentPageIndex) ? "Bookmarked" : "Bookmark Page")
                            .font(.system(size: 10, weight: .semibold))
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(viewModel.isPageBookmarked(viewModel.currentPageIndex) ? Color.red.opacity(0.12) : Color.accentColor.opacity(0.12))
                    .cornerRadius(5)
                }
                .buttonStyle(.plain)
            }

            // Search Bar
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                TextField("Search bookmarks...", text: $bookmarkSearchText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 11))
                if !bookmarkSearchText.isEmpty {
                    Button(action: { bookmarkSearchText = "" }) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(Color.secondary.opacity(0.08))
            .cornerRadius(6)

            Divider()

            if filteredBookmarks.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "bookmark")
                        .font(.system(size: 30))
                        .foregroundColor(.secondary.opacity(0.4))
                        .padding(.top, 20)
                    Text("No Bookmarks Yet")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.secondary)
                    Text("Bookmark important pages for rapid 1-click navigation across your document.")
                        .font(.system(size: 10))
                        .foregroundColor(.secondary.opacity(0.7))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 10)

                    Button(action: {
                        viewModel.toggleBookmarkForCurrentPage()
                    }) {
                        Text("Bookmark Current Page (\(viewModel.currentPageIndex + 1))")
                            .font(.system(size: 11, weight: .medium))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Color.accentColor.opacity(0.15))
                            .foregroundColor(.accentColor)
                            .cornerRadius(5)
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 6)
                }
                .frame(maxWidth: .infinity)
            } else {
                VStack(spacing: 8) {
                    ForEach(filteredBookmarks) { bm in
                        HStack(spacing: 8) {
                            Button(action: {
                                viewModel.jumpToBookmark(bm)
                            }) {
                                HStack(spacing: 8) {
                                    Image(systemName: "bookmark.fill")
                                        .font(.system(size: 11))
                                        .foregroundColor(bm.pageIndex == viewModel.currentPageIndex ? .red : .accentColor)

                                    VStack(alignment: .leading, spacing: 2) {
                                        if editingBookmarkId == bm.id {
                                            TextField("Bookmark Title", text: $editingBookmarkTitle, onCommit: {
                                                if !editingBookmarkTitle.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines).isEmpty {
                                                    viewModel.renameBookmark(id: bm.id, newTitle: editingBookmarkTitle)
                                                }
                                                editingBookmarkId = nil
                                            })
                                            .textFieldStyle(.roundedBorder)
                                            .font(.system(size: 11, weight: .bold))
                                        } else {
                                            Text(bm.title)
                                                .font(.system(size: 11, weight: bm.pageIndex == viewModel.currentPageIndex ? .bold : .medium))
                                                .foregroundColor(bm.pageIndex == viewModel.currentPageIndex ? .accentColor : .primary)
                                                .lineLimit(1)
                                        }

                                        Text("Page \(bm.pageIndex + 1)")
                                            .font(.system(size: 9))
                                            .foregroundColor(.secondary)
                                    }
                                }
                            }
                            .buttonStyle(.plain)

                            Spacer()

                            // Edit Title Button
                            Button(action: {
                                if editingBookmarkId == bm.id {
                                    if !editingBookmarkTitle.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines).isEmpty {
                                        viewModel.renameBookmark(id: bm.id, newTitle: editingBookmarkTitle)
                                    }
                                    editingBookmarkId = nil
                                } else {
                                    editingBookmarkId = bm.id
                                    editingBookmarkTitle = bm.title
                                }
                            }) {
                                Image(systemName: editingBookmarkId == bm.id ? "checkmark.circle.fill" : "pencil")
                                    .font(.system(size: 10))
                                    .foregroundColor(editingBookmarkId == bm.id ? .green : .secondary)
                            }
                            .buttonStyle(.plain)
                            .help(editingBookmarkId == bm.id ? "Done" : "Rename Bookmark")

                            // Delete Button
                            Button(action: {
                                viewModel.removeBookmark(id: bm.id)
                            }) {
                                Image(systemName: "trash")
                                    .font(.system(size: 10))
                                    .foregroundColor(.secondary)
                            }
                            .buttonStyle(.plain)
                            .help("Delete Bookmark")
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(bm.pageIndex == viewModel.currentPageIndex ? Color.accentColor.opacity(0.1) : Color.secondary.opacity(0.04))
                        .cornerRadius(6)
                    }
                }
            }
        }
    }
}

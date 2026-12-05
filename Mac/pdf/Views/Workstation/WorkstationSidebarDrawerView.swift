import SwiftUI
import AppKit
import PDFKit
import UniformTypeIdentifiers

public struct WorkstationSidebarDrawerView: View {
    @ObservedObject var viewModel: DocumentViewModel
    var onOpenCombineSheet: () -> Void

    @State var selectedExportFormat: String = "DOCX"
    @State var exportTarget: String = "Word"
    @State var recognizedLanguage: String = "English US"
    @State var selectedEsignMark: String = "text"
    @State var showSignaturePad: Bool = false
    @State var redactSearchPhrase: String = ""
    @State var newPasswordInput: String = ""
    @State var oldPasswordInput: String = ""
    @State var changeNewPasswordInput: String = ""
    @State var changeConfirmPasswordInput: String = ""
    @State var changePasswordMessage: String? = nil
    @State var changePasswordIsError: Bool = false

    @AppStorage("emdoc_hidden_tools_csv") var hiddenToolsCsv: String = ""
    @AppStorage("emdoc_tools_order_csv") var toolsOrderCsv: String = ""
    @State var hiddenToolsUpdateTrigger: Int = 0

    public var body: some View {
        VStack(spacing: 0) {
            // Drawer Header
            HStack(spacing: 8) {
                // Directive 9: Back button to return to All Tools
                if viewModel.activeDrawerTab != .allTools {
                    Button(action: {
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                            viewModel.activeDrawerTab = .allTools
                        }
                    }) {
                        HStack(spacing: 4) {
                            Image(systemName: "chevron.backward")
                                .font(.system(size: 11, weight: .semibold))
                            Text("All Tools")
                                .font(.system(size: 11, weight: .medium))
                        }
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3.5)
                        .background(Color.secondary.opacity(0.12))
                        .foregroundColor(.primary)
                        .cornerRadius(6)
                    }
                    .buttonStyle(.plain)
                    .help("Back to All Tools")
                }

                Text(viewModel.activeDrawerTab.rawValue)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.primary)

                Spacer()

                if viewModel.activeDrawerTab == .edit {
                    Button(action: {
                        viewModel.showMetadataEditorSheet = true
                    }) {
                        Image(systemName: "gearshape")
                            .font(.system(size: 13))
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                    .padding(.trailing, 6)
                    .help("Document Properties & Metadata (⌘I)")
                }

                Button(action: {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        viewModel.showLeftDrawer = false
                    }
                }) {
                    Image(systemName: "xmark")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(.secondary)
                        .frame(width: 24, height: 24)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, viewModel.drawerWidth <= 230 ? 10 : 16)
            .padding(.vertical, viewModel.drawerWidth <= 230 ? 10 : 14)

            Divider()

            // Drawer Content based on active tab
            ScrollView(.vertical, showsIndicators: true) {
                VStack(alignment: .leading, spacing: 20) {
                    switch viewModel.activeDrawerTab {
                    case .allTools:
                        allToolsContent
                    case .comments:
                        commentsDrawerContent
                    case .bookmarks:
                        bookmarksDrawerContent
                    case .edit:
                        editDrawerContent
                    case .convert:
                        convertDrawerContent
                    case .eSign:
                        eSignDrawerContent
                    case .security:
                        securityDrawerContent
                    case .forms:
                        formsDrawerContent
                    case .changes:
                        changesDrawerContent
                    }
                }
                .padding(16)
            }

            Spacer(minLength: 0)

            Divider()

            // Drawer Bottom Footer Caption & Support
            HStack(spacing: 8) {
                Text(bottomFooterCaption())
                    .font(.system(size: 10))
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer()

                Button(action: {
                    if let url = URL(string: "https://cogify.me/emdoc") {
                        NSWorkspace.shared.open(url)
                    }
                }) {
                    HStack(spacing: 4) {
                        Image(systemName: "globe")
                            .font(.system(size: 10))
                        Text("cogify.me")
                            .font(.system(size: 10, weight: .semibold))
                    }
                    .foregroundColor(.accentColor)
                }
                .buttonStyle(.plain)
                .help(Text(verbatim: "Visit cogify.me/emdoc"))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(Color(NSColor.controlBackgroundColor))
        }
        .background(Color(NSColor.windowBackgroundColor))
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("EmDocHiddenToolsDidChange"))) { _ in
            hiddenToolsUpdateTrigger += 1
        }
    }

    private func bottomFooterCaption() -> String {
        switch viewModel.activeDrawerTab {
        case .allTools: return "Explore all PDF tools, editing, conversions, and security."
        case .comments: return "Enterprise comment management, reviews, and threaded discussions."
        case .bookmarks: return "Quickly navigate, create, and organize document bookmarks."
        case .edit: return "Add and edit text, shapes, watermarks, and headers."
        case .convert: return "Convert files to and from PDF without limits."
        case .eSign: return "Send documents & forms for fast e-signing offline."
        case .security: return "Redact sensitive data and protect with AES-256."
        case .forms: return "Create, fill, and flatten interactive form fields."
        case .changes: return "Review document revision timeline and undo or redo edits."
        }
    }

    @State var toolSearchText: String = ""
    @State var selectedToolCategory: String = "All"

    @State var commentSearchText: String = ""
    @State var commentStatusFilter: String = "All"
    @State var commentToDelete: CanvasCommentItem? = nil
    @State var showDeleteCommentAlert: Bool = false
    @State var showCommenterProfileModal: Bool = false
    @State var profileNameInput: String = CommentUserProfile.defaultName
    @State var profileEmailInput: String = CommentUserProfile.defaultEmail
    @State var profileRoleInput: String = CommentUserProfile.defaultRole

    @State var bookmarkSearchText: String = ""
    @State var editingBookmarkId: UUID? = nil
    @State var editingBookmarkTitle: String = ""

    // MARK: - "All Tools" Drawer Catalog
    // Extracted to WorkstationSidebarDrawerView+Catalog.swift

    // MARK: - Edit & Convert Drawers
    // Extracted to WorkstationSidebarDrawerView+EditAndConvert.swift

    // MARK: - E-Sign, Security & Forms Drawers
    // Extracted to WorkstationSidebarDrawerView+ESignAndSecurity.swift

    // MARK: - Changes, Comments & Bookmarks Drawers
    // Extracted to WorkstationSidebarDrawerView+Annotations.swift
}

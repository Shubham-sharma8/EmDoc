//
//  DocumentMetadataEditorModalView.swift
//  pdf
//
//  Created for EmDoc Stage 36 — PDF Metadata Editor & Inspector
//

import SwiftUI
import AppKit
import PDFKit

public struct DocumentMetadataEditorModalView: View {
    @ObservedObject var viewModel: DocumentViewModel
    @Environment(\.presentationMode) private var presentationMode

    @State private var title: String = ""
    @State private var author: String = ""
    @State private var subject: String = ""
    @State private var keywords: String = ""
    @State private var creator: String = ""
    @State private var creationDate: Date = Date()
    @State private var modificationDate: Date = Date()
    @State private var hasCreationDate: Bool = true
    @State private var hasModificationDate: Bool = true
    @State private var showSavedAlert: Bool = false

    public init(viewModel: DocumentViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack(spacing: 12) {
                Image(systemName: "info.circle.fill")
                    .font(.system(size: 24))
                    .foregroundColor(.accentColor)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Document Properties & Metadata")
                        .font(.system(size: 16, weight: .bold))
                    Text("View and modify PDF metadata, author information, and timestamps.")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }

                Spacer()

                Button(action: {
                    presentationMode.wrappedValue.dismiss()
                }) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 18))
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
            }
            .padding(18)
            .background(Color(NSColor.controlBackgroundColor))

            Divider()

            // Form Content
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    // File Information Box
                    GroupBox(label: Label("File Details", systemImage: "doc.text.fill").font(.system(size: 12, weight: .semibold))) {
                        VStack(spacing: 6) {
                            fileDetailRow(label: "Filename", value: viewModel.currentUrl?.lastPathComponent ?? "Untitled.pdf")
                            fileDetailRow(label: "Location", value: viewModel.currentUrl?.deletingLastPathComponent().path ?? "Memory")
                            fileDetailRow(label: "Pages", value: "\(viewModel.pageCount)")
                            if let url = viewModel.currentUrl,
                               let attrs = try? FileManager.default.attributesOfItem(atPath: url.path),
                               let size = attrs[.size] as? Int64 {
                                fileDetailRow(label: "File Size", value: ByteCountFormatter.string(fromByteCount: size, countStyle: .file))
                            }
                            if let doc = viewModel.pdfKitDoc {
                                fileDetailRow(label: "PDF Version", value: "\(doc.majorVersion).\(doc.minorVersion)")
                            }
                        }
                        .padding(.vertical, 4)
                    }

                    // Editable Metadata Form
                    GroupBox(label: Label("Document Description", systemImage: "tag.fill").font(.system(size: 12, weight: .semibold))) {
                        VStack(alignment: .leading, spacing: 12) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Title")
                                    .font(.system(size: 11, weight: .semibold))
                                TextField("e.g. Annual Financial Report", text: $title)
                                    .textFieldStyle(.roundedBorder)
                            }

                            VStack(alignment: .leading, spacing: 4) {
                                Text("Author")
                                    .font(.system(size: 11, weight: .semibold))
                                TextField("e.g. Jane Doe", text: $author)
                                    .textFieldStyle(.roundedBorder)
                            }

                            VStack(alignment: .leading, spacing: 4) {
                                Text("Subject / Abstract")
                                    .font(.system(size: 11, weight: .semibold))
                                TextField("e.g. Fiscal Year 2026 Summary", text: $subject)
                                    .textFieldStyle(.roundedBorder)
                            }

                            VStack(alignment: .leading, spacing: 4) {
                                Text("Keywords (comma separated)")
                                    .font(.system(size: 11, weight: .semibold))
                                TextField("e.g. finance, revenue, report, 2026", text: $keywords)
                                    .textFieldStyle(.roundedBorder)
                            }

                            VStack(alignment: .leading, spacing: 4) {
                                Text("Creator / Application")
                                    .font(.system(size: 11, weight: .semibold))
                                TextField("e.g. EmDoc Workstation", text: $creator)
                                    .textFieldStyle(.roundedBorder)
                            }
                        }
                        .padding(.vertical, 4)
                    }

                    // Timestamps
                    GroupBox(label: Label("Timestamps", systemImage: "calendar.badge.clock").font(.system(size: 12, weight: .semibold))) {
                        VStack(spacing: 10) {
                            HStack {
                                Toggle("Created Date:", isOn: $hasCreationDate)
                                    .font(.system(size: 12))
                                Spacer()
                                if hasCreationDate {
                                    DatePicker("", selection: $creationDate, displayedComponents: [.date, .hourAndMinute])
                                        .labelsHidden()
                                }
                            }

                            HStack {
                                Toggle("Modified Date:", isOn: $hasModificationDate)
                                    .font(.system(size: 12))
                                Spacer()
                                if hasModificationDate {
                                    DatePicker("", selection: $modificationDate, displayedComponents: [.date, .hourAndMinute])
                                        .labelsHidden()
                                }
                            }
                        }
                        .padding(.vertical, 4)
                    }

                    // Privacy & Sanitization Action
                    HStack {
                        Button(action: {
                            sanitizeFields()
                        }) {
                            HStack(spacing: 4) {
                                Image(systemName: "shield.slash.fill")
                                Text("Strip / Sanitize Metadata")
                            }
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .help("Clears Title, Author, Subject, Keywords, and Creator to protect privacy")

                        Spacer()
                    }
                }
                .padding(18)
            }

            Divider()

            // Footer / Action Buttons
            HStack(spacing: 12) {
                Spacer()

                Button("Cancel") {
                    presentationMode.wrappedValue.dismiss()
                }
                .buttonStyle(.bordered)
                .keyboardShortcut(.cancelAction)

                Button("Save Metadata") {
                    saveMetadata()
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
            }
            .padding(14)
            .background(Color(NSColor.controlBackgroundColor))
        }
        .frame(width: 520, height: 600)
        .onAppear {
            loadCurrentMetadata()
        }
    }

    private func fileDetailRow(label: String, value: String) -> some View {
        HStack(alignment: .top) {
            Text(label)
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(.secondary)
                .frame(width: 80, alignment: .leading)
            Text(value)
                .font(.system(size: 11))
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer()
        }
    }

    private func loadCurrentMetadata() {
        guard let doc = viewModel.pdfKitDoc,
              let attrs = doc.documentAttributes else { return }

        if let t = attrs[PDFDocumentAttribute.titleAttribute.rawValue] as? String { title = t }
        if let a = attrs[PDFDocumentAttribute.authorAttribute.rawValue] as? String { author = a }
        if let s = attrs[PDFDocumentAttribute.subjectAttribute.rawValue] as? String { subject = s }
        if let kw = attrs[PDFDocumentAttribute.keywordsAttribute.rawValue] as? [String] {
            keywords = kw.joined(separator: ", ")
        } else if let kwStr = attrs[PDFDocumentAttribute.keywordsAttribute.rawValue] as? String {
            keywords = kwStr
        }
        if let c = attrs[PDFDocumentAttribute.creatorAttribute.rawValue] as? String { creator = c }

        if let cd = attrs[PDFDocumentAttribute.creationDateAttribute.rawValue] as? Date {
            creationDate = cd
            hasCreationDate = true
        } else {
            hasCreationDate = false
        }

        if let md = attrs[PDFDocumentAttribute.modificationDateAttribute.rawValue] as? Date {
            modificationDate = md
            hasModificationDate = true
        } else {
            hasModificationDate = false
        }
    }

    private func sanitizeFields() {
        title = ""
        author = ""
        subject = ""
        keywords = ""
        creator = "EmDoc Workstation (Air-Gapped)"
    }

    private func saveMetadata() {
        let kwList = keywords
            .components(separatedBy: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        viewModel.updateMetadata(
            title: title.trimmingCharacters(in: .whitespacesAndNewlines),
            author: author.trimmingCharacters(in: .whitespacesAndNewlines),
            subject: subject.trimmingCharacters(in: .whitespacesAndNewlines),
            keywords: kwList,
            creator: creator.trimmingCharacters(in: .whitespacesAndNewlines),
            creationDate: hasCreationDate ? creationDate : nil,
            modificationDate: hasModificationDate ? modificationDate : Date()
        )

        presentationMode.wrappedValue.dismiss()
    }
}

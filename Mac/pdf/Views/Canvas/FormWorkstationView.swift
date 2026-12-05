import SwiftUI
import AppKit
import UniformTypeIdentifiers

public struct FormFieldItem: Identifiable, Equatable {
    public let id: String
    public let pageIndex: Int
    public let fieldName: String
    public let fieldType: String
    public var value: String
    public var isChecked: Bool
    public var bounds: CGRect

    public init(
        id: String,
        pageIndex: Int,
        fieldName: String,
        fieldType: String,
        value: String,
        isChecked: Bool = false,
        bounds: CGRect
    ) {
        self.id = id
        self.pageIndex = pageIndex
        self.fieldName = fieldName
        self.fieldType = fieldType
        self.value = value
        self.isChecked = isChecked
        self.bounds = bounds
    }
}

public struct FormWorkstationView: View {
    @ObservedObject var viewModel: DocumentViewModel
    @State private var newFieldName: String = "Field_1"

    public init(viewModel: DocumentViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        HStack(spacing: 0) {
            // Left Form Fields Inspector / Form Filler List
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Image(systemName: "list.bullet.clipboard")
                        .foregroundColor(.accentColor)
                    Text("Interactive Form Engine")
                        .font(.system(size: 13, weight: .bold))
                    Spacer()
                    Button(action: {
                        viewModel.detectFormFields()
                    }) {
                        Image(systemName: "arrow.clockwise")
                    }
                    .buttonStyle(.plain)
                    .help("Refresh Form Fields")
                }

                Text("AcroForm inspection, filling, and dynamic field creation. 100% offline.")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)

                Divider()

                // Form Field Creation Tools
                VStack(alignment: .leading, spacing: 8) {
                    Text("ADD FORM CONTROLS")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.secondary)

                    HStack(spacing: 8) {
                        Button(action: {
                            viewModel.addFormFieldToCurrentPage(type: .text)
                        }) {
                            Label("Text Field", systemImage: "character.cursor.ibeam")
                                .font(.system(size: 11))
                        }
                        .buttonStyle(.bordered)

                        Button(action: {
                            viewModel.addFormFieldToCurrentPage(type: .checkbox)
                        }) {
                            Label("Checkbox", systemImage: "checkmark.square")
                                .font(.system(size: 11))
                        }
                        .buttonStyle(.bordered)

                        Button(action: {
                            viewModel.addFormFieldToCurrentPage(type: .signature)
                        }) {
                            Label("Signature", systemImage: "signature")
                                .font(.system(size: 11))
                        }
                        .buttonStyle(.bordered)
                    }
                }

                Divider()

                // Detected Fields List
                VStack(alignment: .leading, spacing: 8) {
                    Text("FORM FIELDS (\(viewModel.formFields.count))")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.secondary)

                    if viewModel.formFields.isEmpty {
                        VStack(spacing: 8) {
                            Text("No interactive form fields found on this document.")
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                                .italic()

                            Button("Add Text Field to Current Page") {
                                viewModel.addFormFieldToCurrentPage(type: .text)
                            }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.small)
                        }
                        .padding(.vertical, 8)
                    } else {
                        ScrollView {
                            VStack(spacing: 10) {
                                ForEach(viewModel.formFields.indices, id: \.self) { idx in
                                    fieldRow(index: idx)
                                }
                            }
                        }
                    }
                }

                Spacer()

                if !viewModel.formFields.isEmpty {
                    VStack(spacing: 8) {
                        HStack(spacing: 8) {
                            Button(action: exportFormJson) {
                                Label("Export JSON", systemImage: "square.and.arrow.up")
                                    .font(.system(size: 11))
                            }
                            .buttonStyle(.bordered)

                            Button(action: importFormJson) {
                                Label("Import JSON", systemImage: "square.and.arrow.down")
                                    .font(.system(size: 11))
                            }
                            .buttonStyle(.bordered)
                        }

                        Button(action: {
                            viewModel.flattenFormFields()
                        }) {
                            HStack {
                                Image(systemName: "doc.zipper")
                                Text("Flatten Form Fields")
                            }
                            .font(.system(size: 11))
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .help("Permanently converts form fields to uneditable PDF content")

                        Button(action: {
                            viewModel.applyFormValues()
                        }) {
                            HStack {
                                Image(systemName: "checkmark.circle.fill")
                                Text("Apply & Save Form Data")
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                    }
                }
            }
            .padding(16)
            .frame(width: 320)
            .background(Color(NSColor.controlBackgroundColor))

            Divider()

            // Main Canvas with Form Field Overlays
            PdfCanvasView(viewModel: viewModel)
        }
    }

    private func exportFormJson() {
        #if os(macOS)
        guard let jsonStr = viewModel.exportFormDataToJson() else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "FormData.json"
        if panel.runModal() == .OK, let targetUrl = panel.url {
            try? jsonStr.write(to: targetUrl, atomically: true, encoding: .utf8)
            viewModel.saveStatusMessage = "Exported form data to \(targetUrl.lastPathComponent)"
        }
        #endif
    }

    private func importFormJson() {
        #if os(macOS)
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let fileUrl = panel.url {
            if let str = try? String(contentsOf: fileUrl, encoding: .utf8) {
                viewModel.importFormData(json: str)
            }
        }
        #endif
    }

    private func fieldRow(index: Int) -> some View {
        let field = viewModel.formFields[index]

        return VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(field.fieldName)
                    .font(.system(size: 11, weight: .bold))
                Spacer()
                Text("Page \(field.pageIndex + 1)")
                    .font(.system(size: 9))
                    .foregroundColor(.secondary)
            }

            if field.fieldType == "Checkbox" {
                Toggle(isOn: Binding(
                    get: { viewModel.formFields[index].isChecked },
                    set: { viewModel.formFields[index].isChecked = $0 }
                )) {
                    Text(field.isChecked ? "Checked" : "Unchecked")
                        .font(.system(size: 11))
                }
            } else {
                TextField("Field Value", text: Binding(
                    get: { viewModel.formFields[index].value },
                    set: { viewModel.formFields[index].value = $0 }
                ))
                .textFieldStyle(.roundedBorder)
                .font(.system(size: 11))
            }
        }
        .padding(8)
        .background(Color(NSColor.windowBackgroundColor))
        .cornerRadius(6)
        .contentShape(Rectangle())
        .onTapGesture {
            if viewModel.currentPageIndex != field.pageIndex {
                viewModel.jumpToPage(index: field.pageIndex)
            }
        }
    }
}

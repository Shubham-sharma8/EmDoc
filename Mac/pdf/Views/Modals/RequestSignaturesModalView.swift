import SwiftUI
import AppKit
import UniformTypeIdentifiers
import PDFKit

public struct ESignRecipient: Identifiable, Equatable {
    public let id = UUID()
    public var name: String
    public var email: String
    public var role: String // "Signer", "Approver", "Viewer"

    public init(name: String = "", email: String = "", role: String = "Signer") {
        self.name = name
        self.email = email
        self.role = role
    }
}

public struct RequestSignaturesModalView: View {
    @ObservedObject var viewModel: DocumentViewModel
    @Environment(\.presentationMode) var presentationMode

    @State private var currentStep: Int = 1
    @State private var recipients: [ESignRecipient] = [
        ESignRecipient(name: "Jane Doe", email: "jane.doe@example.com", role: "Signer")
    ]
    @State private var newName: String = ""
    @State private var newEmail: String = ""
    @State private var newRole: String = "Signer"

    @State private var requireSignatureField: Bool = true
    @State private var requireInitialsField: Bool = true
    @State private var requireDateField: Bool = true
    @State private var requireNameField: Bool = true

    @State private var subjectLine: String = "Please sign this document"
    @State private var messageBody: String = "Kindly review and sign the attached document at your earliest convenience."
    @State private var packageExported: Bool = false

    public init(viewModel: DocumentViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                HStack(spacing: 8) {
                    Image(systemName: "signature")
                        .font(.system(size: 18))
                        .foregroundColor(.blue)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Request E-Signatures")
                            .font(.system(size: 15, weight: .bold))
                        Text("Prepare and bundle this document for signature recipients.")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                    }
                }

                Spacer()

                Button(action: {
                    presentationMode.wrappedValue.dismiss()
                }) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 16))
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
            }
            .padding(16)
            .background(Color(NSColor.windowBackgroundColor))

            Divider()

            // 3-Step Wizard Indicator
            HStack(spacing: 12) {
                stepBadge(num: 1, title: "1. Recipients", isActive: currentStep == 1, isDone: currentStep > 1)
                Image(systemName: "chevron.right")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                stepBadge(num: 2, title: "2. Sign Fields", isActive: currentStep == 2, isDone: currentStep > 2)
                Image(systemName: "chevron.right")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                stepBadge(num: 3, title: "3. Review & Send", isActive: currentStep == 3, isDone: false)
            }
            .padding(.vertical, 12)
            .padding(.horizontal, 16)
            .background(Color.secondary.opacity(0.04))

            Divider()

            // Wizard Step Content
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if currentStep == 1 {
                        stepOneRecipientsView
                    } else if currentStep == 2 {
                        stepTwoFieldsView
                    } else {
                        stepThreeReviewView
                    }
                }
                .padding(18)
            }

            Divider()

            // Footer Navigation
            HStack {
                if currentStep > 1 {
                    Button("Back") {
                        currentStep -= 1
                    }
                } else {
                    Button("Cancel") {
                        presentationMode.wrappedValue.dismiss()
                    }
                }

                Spacer()

                if currentStep < 3 {
                    Button("Next Step") {
                        currentStep += 1
                    }
                    .buttonStyle(.borderedProminent)
                } else {
                    Button(packageExported ? "Done" : "Export E-Sign Package") {
                        if !packageExported {
                            presentationMode.wrappedValue.dismiss()
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                                exportSignPackage()
                            }
                        } else {
                            presentationMode.wrappedValue.dismiss()
                        }
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
            .padding(14)
            .background(Color(NSColor.windowBackgroundColor))
        }
        .frame(width: 540, height: 520)
    }

    private func stepBadge(num: Int, title: String, isActive: Bool, isDone: Bool) -> some View {
        HStack(spacing: 6) {
            Circle()
                .fill(isDone ? Color.green : (isActive ? Color.blue : Color.secondary.opacity(0.3)))
                .frame(width: 18, height: 18)
                .overlay(
                    Group {
                        if isDone {
                            Image(systemName: "checkmark")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundColor(.white)
                        } else {
                            Text("\(num)")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(isActive ? .white : .secondary)
                        }
                    }
                )

            Text(title)
                .font(.system(size: 11, weight: isActive ? .bold : .regular))
                .foregroundColor(isActive ? .primary : .secondary)
        }
    }

    // MARK: - Step 1: Recipients
    private var stepOneRecipientsView: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("SPECIFY WHO NEEDS TO SIGN")
                .font(.system(size: 10, weight: .bold))
                .foregroundColor(.secondary)

            // Existing recipients list
            ForEach(recipients.indices, id: \.self) { idx in
                HStack(spacing: 8) {
                    Image(systemName: "person.circle.fill")
                        .font(.system(size: 20))
                        .foregroundColor(.blue)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(recipients[idx].name.isEmpty ? "Unnamed Signer" : recipients[idx].name)
                            .font(.system(size: 12, weight: .semibold))
                        Text(recipients[idx].email.isEmpty ? "No email specified" : recipients[idx].email)
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                    }

                    Spacer()

                    Text(recipients[idx].role)
                        .font(.system(size: 10, weight: .medium))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.secondary.opacity(0.1))
                        .cornerRadius(4)

                    if recipients.count > 1 {
                        Button(action: {
                            recipients.remove(at: idx)
                        }) {
                            Image(systemName: "trash")
                                .font(.caption)
                                .foregroundColor(.red.opacity(0.8))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(10)
                .background(Color.secondary.opacity(0.06))
                .cornerRadius(6)
            }

            // Add recipient input row
            VStack(alignment: .leading, spacing: 8) {
                Text("Add New Recipient")
                    .font(.system(size: 11, weight: .medium))

                HStack(spacing: 8) {
                    TextField("Full Name", text: $newName)
                        .textFieldStyle(.roundedBorder)

                    TextField("Email Address", text: $newEmail)
                        .textFieldStyle(.roundedBorder)

                    Picker("", selection: $newRole) {
                        Text("Signer").tag("Signer")
                        Text("Approver").tag("Approver")
                        Text("Viewer").tag("Viewer")
                    }
                    .frame(width: 90)
                    .labelsHidden()

                    Button(action: {
                        guard !newName.isEmpty || !newEmail.isEmpty else { return }
                        recipients.append(ESignRecipient(name: newName, email: newEmail, role: newRole))
                        newName = ""
                        newEmail = ""
                    }) {
                        Image(systemName: "plus.circle.fill")
                            .font(.system(size: 16))
                            .foregroundColor(.blue)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(10)
            .background(Color.secondary.opacity(0.03))
            .cornerRadius(6)
        }
    }

    // MARK: - Step 2: Signing Fields
    private var stepTwoFieldsView: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("AUTOMATIC SIGNING FIELDS")
                .font(.system(size: 10, weight: .bold))
                .foregroundColor(.secondary)

            Text("Select the required fields to prepare on the document:")
                .font(.system(size: 11))
                .foregroundColor(.secondary)

            VStack(alignment: .leading, spacing: 10) {
                Toggle(isOn: $requireSignatureField) {
                    Label("Signature Block & Stamp Area", systemImage: "signature")
                        .font(.system(size: 12))
                }
                .toggleStyle(.checkbox)

                Toggle(isOn: $requireInitialsField) {
                    Label("Initials Placeholder on Page Bottom", systemImage: "pencil.line")
                        .font(.system(size: 12))
                }
                .toggleStyle(.checkbox)

                Toggle(isOn: $requireDateField) {
                    Label("Execution Date Field (Auto-Populate)", systemImage: "calendar")
                        .font(.system(size: 12))
                }
                .toggleStyle(.checkbox)

                Toggle(isOn: $requireNameField) {
                    Label("Printed Signer Name & Company", systemImage: "text.alignleft")
                        .font(.system(size: 12))
                }
                .toggleStyle(.checkbox)
            }
            .padding(12)
            .background(Color.secondary.opacity(0.05))
            .cornerRadius(8)
        }
    }

    // MARK: - Step 3: Review & Send
    private var stepThreeReviewView: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("REVIEW & CREATE SIGNING BUNDLE")
                .font(.system(size: 10, weight: .bold))
                .foregroundColor(.secondary)

            VStack(alignment: .leading, spacing: 6) {
                Text("Subject")
                    .font(.system(size: 11, weight: .medium))
                TextField("Subject line", text: $subjectLine)
                    .textFieldStyle(.roundedBorder)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Message to Signers")
                    .font(.system(size: 11, weight: .medium))
                TextEditor(text: $messageBody)
                    .font(.system(size: 11))
                    .frame(height: 70)
                    .border(Color.secondary.opacity(0.3), width: 1)
                    .cornerRadius(4)
            }

            HStack {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundColor(.green)
                Text("Ready to package for \(recipients.count) recipient(s).")
                    .font(.system(size: 11, weight: .medium))
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.green.opacity(0.08))
            .cornerRadius(6)

            if packageExported {
                HStack {
                    Image(systemName: "doc.zipper")
                        .font(.system(size: 20))
                        .foregroundColor(.blue)
                    Text("Self-contained E-Sign bundle successfully exported to your chosen location.")
                        .font(.system(size: 11))
                        .foregroundColor(.primary)
                }
                .padding(10)
                .background(Color.blue.opacity(0.08))
                .cornerRadius(6)
            }
        }
    }

    private func exportSignPackage() {
        guard let pdfDoc = viewModel.pdfKitDoc else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.pdf]
        let base = viewModel.currentUrl?.deletingPathExtension().lastPathComponent ?? "Document"
        panel.nameFieldStringValue = "\(base)_ForSignature.pdf"

        if panel.runModal() == .OK, let target = panel.url {
            _ = pdfDoc.write(to: target)
            packageExported = true
            viewModel.saveStatusMessage = "Exported E-Sign package for \(recipients.count) recipient(s)."
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                viewModel.saveStatusMessage = nil
            }
        }
    }
}

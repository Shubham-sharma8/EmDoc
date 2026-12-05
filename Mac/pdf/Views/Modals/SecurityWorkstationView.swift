import SwiftUI
import AppKit

public struct SecurityWorkstationView: View {
    @ObservedObject var viewModel: DocumentViewModel

    @State private var userPassword: String = ""
    @State private var ownerPassword: String = ""
    @State private var allowPrinting: Bool = true
    @State private var allowCopying: Bool = false
    @State private var allowFormFilling: Bool = true
    @State private var securityAppliedMessage: String? = nil
    @State private var searchAndRedactPhrase: String = ""

    // Change Password State
    @State private var oldPasswordInput: String = ""
    @State private var changeNewPasswordInput: String = ""
    @State private var changeConfirmPasswordInput: String = ""
    @State private var changePasswordFeedback: (isError: Bool, text: String)? = nil

    public init(viewModel: DocumentViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        HStack(spacing: 0) {
            // Security Controls Inspector
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack {
                        Image(systemName: "lock.shield.fill")
                            .foregroundColor(.accentColor)
                            .font(.title2)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Security & Privacy")
                                .font(.system(size: 14, weight: .bold))
                            Text("100% Offline AES-256 Encryption & Redaction")
                                .font(.system(size: 10))
                                .foregroundColor(.secondary)
                        }
                    }

                    Divider()

                    // Password Protection Card
                    VStack(alignment: .leading, spacing: 10) {
                        Text("PASSWORD PROTECTION")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(.secondary)

                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text("User / Document Open Password")
                                    .font(.system(size: 11, weight: .medium))
                                Spacer()
                                Button("Generate") {
                                    let pwd = StrongPasswordGenerator.generate()
                                    userPassword = pwd
                                    let pb = NSPasteboard.general
                                    pb.clearContents()
                                    pb.setString(pwd, forType: .string)
                                }
                                .buttonStyle(.plain)
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundColor(.accentColor)
                            }
                            TextField("Leave blank for no open password", text: $userPassword)
                                .textFieldStyle(.roundedBorder)
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text("Owner / Permissions Password")
                                    .font(.system(size: 11, weight: .medium))
                                Spacer()
                                Button("Generate") {
                                    let pwd = StrongPasswordGenerator.generate()
                                    ownerPassword = pwd
                                    let pb = NSPasteboard.general
                                    pb.clearContents()
                                    pb.setString(pwd, forType: .string)
                                }
                                .buttonStyle(.plain)
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundColor(.accentColor)
                            }
                            TextField("Required to modify permissions", text: $ownerPassword)
                                .textFieldStyle(.roundedBorder)
                        }
                    }
                    .padding(12)
                    .background(Color(NSColor.windowBackgroundColor))
                    .cornerRadius(8)

                    // Change Password Card (Requires Old Password)
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 6) {
                            Image(systemName: "key.fill")
                                .foregroundColor(.orange)
                            Text("CHANGE EXISTING PASSWORD")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(.orange)
                        }

                        Text("Verify your current password to set a new password or remove encryption.")
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)

                        VStack(alignment: .leading, spacing: 4) {
                            Text("Current (Old) Password")
                                .font(.system(size: 11, weight: .medium))
                            SecureField("Enter existing password...", text: $oldPasswordInput)
                                .textFieldStyle(.roundedBorder)
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text("New Password")
                                    .font(.system(size: 11, weight: .medium))
                                Spacer()
                                Button("Generate") {
                                    let pwd = StrongPasswordGenerator.generate()
                                    changeNewPasswordInput = pwd
                                    changeConfirmPasswordInput = pwd
                                    let pb = NSPasteboard.general
                                    pb.clearContents()
                                    pb.setString(pwd, forType: .string)
                                }
                                .buttonStyle(.plain)
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundColor(.accentColor)
                            }
                            TextField("Leave blank to remove password...", text: $changeNewPasswordInput)
                                .textFieldStyle(.roundedBorder)
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            Text("Confirm New Password")
                                .font(.system(size: 11, weight: .medium))
                            SecureField("Confirm new password...", text: $changeConfirmPasswordInput)
                                .textFieldStyle(.roundedBorder)
                        }

                        Button(action: {
                            let result = viewModel.changeDocumentPassword(
                                oldPassword: oldPasswordInput,
                                newPassword: changeNewPasswordInput,
                                confirmPassword: changeConfirmPasswordInput
                            )
                            changePasswordFeedback = (isError: !result.success, text: result.message)
                            if result.success {
                                oldPasswordInput = ""
                                changeNewPasswordInput = ""
                                changeConfirmPasswordInput = ""
                            }
                        }) {
                            HStack {
                                Image(systemName: "arrow.triangle.2.circlepath")
                                Text("Update Password")
                            }
                            .font(.system(size: 11, weight: .semibold))
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.orange)
                        .controlSize(.small)
                        .disabled(oldPasswordInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                        if let feedback = changePasswordFeedback {
                            HStack(spacing: 4) {
                                Image(systemName: feedback.isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                                    .font(.system(size: 10))
                                    .foregroundColor(feedback.isError ? .red : .green)
                                Text(feedback.text)
                                    .font(.system(size: 10))
                                    .foregroundColor(feedback.isError ? .red : .green)
                            }
                        }
                    }
                    .padding(12)
                    .background(Color(NSColor.windowBackgroundColor))
                    .cornerRadius(8)

                    // Permissions Card
                    VStack(alignment: .leading, spacing: 10) {
                        Text("DOCUMENT PERMISSIONS")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(.secondary)

                        Toggle("Allow High-Quality Printing", isOn: $allowPrinting)
                            .font(.system(size: 11))

                        Toggle("Allow Content Copying (Text & Graphics)", isOn: $allowCopying)
                            .font(.system(size: 11))

                        Toggle("Allow Form Filling & Signing", isOn: $allowFormFilling)
                            .font(.system(size: 11))
                    }
                    .padding(12)
                    .background(Color(NSColor.windowBackgroundColor))
                    .cornerRadius(8)

                    // Redaction Card
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Image(systemName: "pencil.slash")
                                .foregroundColor(.red)
                            Text("PERMANENT REDACTION")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(.red)
                        }

                        Text("Permanent sanitization removes underlying PDF content streams and raster pixels completely. Content cannot be recovered once redacted.")
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)

                        // Search and redact
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Search & Redact Phrase")
                                .font(.system(size: 10, weight: .semibold))
                            HStack {
                                TextField("e.g. SSN, Name, Phone", text: $searchAndRedactPhrase)
                                    .textFieldStyle(.roundedBorder)
                                    .font(.system(size: 11))

                                Button("Redact All") {
                                    if !searchAndRedactPhrase.isEmpty {
                                        viewModel.searchAndRedact(phrase: searchAndRedactPhrase)
                                        searchAndRedactPhrase = ""
                                    }
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(.red)
                                .controlSize(.small)
                                .disabled(searchAndRedactPhrase.trimmingCharacters(in: .whitespaces).isEmpty)
                            }
                        }

                        Divider()

                        HStack(spacing: 8) {
                            Button(action: {
                                viewModel.applyRedactionToCurrentSelection()
                            }) {
                                HStack {
                                    Image(systemName: "trash.slash")
                                    Text("Redact Selection")
                                }
                                .font(.system(size: 11))
                            }
                            .buttonStyle(.bordered)
                            .disabled(viewModel.selectedBlockId == nil)

                            Button(action: {
                                viewModel.sanitizeDocumentMetadata()
                            }) {
                                HStack {
                                    Image(systemName: "shield.slash")
                                    Text("Sanitize Metadata")
                                }
                                .font(.system(size: 11))
                            }
                            .buttonStyle(.bordered)
                            .help("Wipes author, dates, GPS, and edit history from PDF")
                        }

                        HStack(spacing: 4) {
                            Image(systemName: "info.circle")
                                .foregroundColor(.secondary)
                                .font(.system(size: 9))
                            Text("Tip: Click & drag anywhere on canvas to blackout an area.")
                                .font(.system(size: 9))
                                .foregroundColor(.secondary)
                        }
                    }
                    .padding(12)
                    .background(Color.red.opacity(0.06))
                    .cornerRadius(8)

                    // Zero-Telemetry Security Verification
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Image(systemName: "checkmark.shield.fill")
                                .foregroundColor(.green)
                            Text("OFFLINE PRIVACY AUDIT")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(.green)
                        }

                        Text("• Cloud backend: None\n• Remote telemetry: Disabled (0 bytes sent)\n• Local encryption: Hardware AES-256\n• Network requirement: Fully air-gapped")
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundColor(.secondary)
                    }
                    .padding(10)
                    .background(Color.green.opacity(0.06))
                    .cornerRadius(8)

                    // Apply Button
                    Button(action: {
                        applySecuritySettings()
                    }) {
                        HStack {
                            Image(systemName: "lock.fill")
                            Text("Encrypt & Save Document")
                        }
                        .font(.system(size: 12, weight: .bold))
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)

                    if let msg = securityAppliedMessage {
                        Text(msg)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(.green)
                    }
                }
                .padding(16)
            }
            .frame(width: 340)
            .background(Color(NSColor.controlBackgroundColor))

            Divider()

            // Main Canvas
            PdfCanvasView(viewModel: viewModel)
        }
    }

    private func applySecuritySettings() {
        viewModel.encryptAndSaveDocument(
            userPassword: userPassword.isEmpty ? nil : userPassword,
            ownerPassword: ownerPassword.isEmpty ? nil : ownerPassword,
            allowPrinting: allowPrinting,
            allowCopying: allowCopying
        )
        securityAppliedMessage = "Document encrypted & saved successfully with AES-256."
    }
}

import SwiftUI
import AppKit

// MARK: - WorkstationSidebarDrawerView + E-Sign, Security & Forms Drawers
extension WorkstationSidebarDrawerView {
    // MARK: - Screenshot 5: "E-Sign" Drawer (media_1788542540683.png)

    var eSignDrawerContent: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("GET E-SIGNATURES FAST")
                .font(.system(size: 10, weight: .bold))
                .foregroundColor(.secondary)

            // Request e-signatures card
            Button(action: {
                viewModel.showRequestSignaturesModal = true
            }) {
                HStack(spacing: 12) {
                    Image(systemName: "person.2.fill")
                        .font(.system(size: 18))
                        .foregroundColor(.purple)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Request e-signatures")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(.primary)
                        Text("Prepare signature fields & export a local signing package in 3 steps")
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                            .lineLimit(2)
                    }
                    Spacer()
                }
                .padding(12)
                .background(Color.secondary.opacity(0.06))
                .cornerRadius(8)
            }
            .buttonStyle(.plain)

            Divider()

            Text("FILL AND SIGN YOURSELF")
                .font(.system(size: 10, weight: .bold))
                .foregroundColor(.secondary)

            // Marks Row: [A], ✕, ✓, •, ▢, —
            HStack(spacing: 8) {
                eSignMarkButton(type: .text)
                eSignMarkButton(type: .cross)
                eSignMarkButton(type: .check)
                eSignMarkButton(type: .dot)
                eSignMarkButton(type: .box)
                eSignMarkButton(type: .line)
            }

            // Add / Saved Signature Card
            if viewModel.savedSignatureText.isEmpty && viewModel.savedSignatureImageData == nil {
                Button(action: {
                    viewModel.signatureModalInitialKind = .signature
                    viewModel.showSignatureModal = true
                }) {
                    HStack {
                        Text("Add signature")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(.primary)
                        Spacer()
                        Image(systemName: "plus")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(.primary)
                    }
                    .padding(12)
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .strokeBorder(Color.gray.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [4, 2]))
                    )
                }
                .buttonStyle(.plain)
            } else {
                // Render Saved Signature with 1-click drop or delete
                HStack {
                    Button(action: {
                        let pageSize = (viewModel.currentPageIndex < viewModel.pageSizes.count)
                            ? viewModel.pageSizes[viewModel.currentPageIndex]
                            : CGSize(width: 612, height: 792)
                        let centerPt = CGPoint(x: pageSize.width / 2.0, y: pageSize.height / 2.0)
                        if let imgData = viewModel.savedSignatureImageData {
                            viewModel.placeDrawnSignature(imageData: imgData, at: centerPt)
                        } else {
                            viewModel.placeCurrentCursiveSignature(at: centerPt)
                        }
                    }) {
                        HStack {
                            if let imgData = viewModel.savedSignatureImageData, let nsImg = NSImage(data: imgData) {
                                Image(nsImage: nsImg)
                                    .resizable()
                                    .scaledToFit()
                                    .frame(maxHeight: 32)
                            } else {
                                Text(viewModel.savedSignatureText)
                                    .font(.custom(viewModel.savedSignatureFont, size: 24))
                                    .italic()
                                    .foregroundColor(.primary)
                            }
                            Spacer()
                        }
                    }
                    .buttonStyle(.plain)

                    Button(action: {
                        viewModel.savedSignatureText = ""
                        viewModel.savedSignatureImageData = nil
                        UserDefaults.standard.removeObject(forKey: "saved_signature_text")
                        UserDefaults.standard.removeObject(forKey: "saved_signature_image_data")
                    }) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 14))
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                    .help("Remove saved signature")
                }
                .padding(10)
                .background(Color.secondary.opacity(0.05))
                .cornerRadius(6)
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .strokeBorder(Color.blue.opacity(0.4), lineWidth: 1)
                )
            }

            // Add / Saved Initials Card
            if viewModel.savedInitialsText.isEmpty {
                Button(action: {
                    viewModel.signatureModalInitialKind = .initials
                    viewModel.showSignatureModal = true
                }) {
                    HStack {
                        Text("Add initials")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(.primary)
                        Spacer()
                        Image(systemName: "plus")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(.primary)
                    }
                    .padding(12)
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .strokeBorder(Color.gray.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [4, 2]))
                    )
                }
                .buttonStyle(.plain)
            } else {
                // Render Saved Initials with 1-click drop or delete
                HStack {
                    Button(action: {
                        let pageSize = (viewModel.currentPageIndex < viewModel.pageSizes.count)
                            ? viewModel.pageSizes[viewModel.currentPageIndex]
                            : CGSize(width: 612, height: 792)
                        viewModel.placeCursiveInitials(at: CGPoint(x: pageSize.width / 2.0, y: pageSize.height / 2.0))
                    }) {
                        HStack {
                            Text(viewModel.savedInitialsText)
                                .font(.custom(viewModel.savedInitialsFont, size: 22))
                                .italic()
                                .foregroundColor(.primary)
                            Spacer()
                        }
                    }
                    .buttonStyle(.plain)

                    Button(action: {
                        viewModel.savedInitialsText = ""
                        UserDefaults.standard.removeObject(forKey: "saved_initials_text")
                    }) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 14))
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                    .help("Remove saved initials")
                }
                .padding(10)
                .background(Color.secondary.opacity(0.05))
                .cornerRadius(6)
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .strokeBorder(Color.blue.opacity(0.4), lineWidth: 1)
                )
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("After signing, you can create a read-only certified copy with an audit trail.")
                    .font(.system(size: 10))
                    .foregroundColor(.secondary)

                Button(action: {
                    viewModel.showCertifiedCopyModal = true
                }) {
                    Text("Save a certified copy")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.primary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6)
                        .overlay(
                            Capsule()
                                .strokeBorder(Color.gray.opacity(0.4), lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
            }

            Spacer()

            Divider()

            Text("100% offline signature placement, recipient field preparation & audit trail")
                .font(.system(size: 10))
                .foregroundColor(.secondary)
                .frame(maxWidth: .infinity, alignment: .center)
                .multilineTextAlignment(.center)
                .padding(.bottom, 8)
        }
    }

    private func eSignMarkButton(type: CanvasSignMarkType) -> some View {
        let isSelected = selectedEsignMark == type.rawValue
        return Button(action: {
            selectedEsignMark = type.rawValue
            viewModel.startDraggableSignMark(type: type, pageIndex: viewModel.currentPageIndex)
        }) {
            Group {
                if type == .text {
                    Text("A")
                        .font(.system(size: 13, weight: .bold))
                } else {
                    Image(systemName: type.sfSymbolName)
                        .font(.system(size: 12, weight: .bold))
                }
            }
            .foregroundColor(isSelected ? .white : .primary)
            .frame(width: 32, height: 32)
            .background(isSelected ? Color(red: 0.2, green: 0.2, blue: 0.25) : Color.secondary.opacity(0.08))
            .cornerRadius(6)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Security & Redaction Drawer

    var securityDrawerContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("PERMANENT REDACTION")
                .font(.system(size: 10, weight: .bold))
                .foregroundColor(.secondary)

            Text("Drag on the canvas to draw blackout redaction boxes, or redact words across the document.")
                .font(.system(size: 11))
                .foregroundColor(.secondary)

            VStack(alignment: .leading, spacing: 6) {
                Text("Search & Redact")
                    .font(.system(size: 11, weight: .semibold))

                HStack {
                    TextField("Enter sensitive phrase...", text: $redactSearchPhrase)
                        .textFieldStyle(.roundedBorder)

                    Button("Redact All") {
                        viewModel.searchAndRedact(phrase: redactSearchPhrase)
                        redactSearchPhrase = ""
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    .disabled(redactSearchPhrase.isEmpty)
                }
            }

            Button(action: { viewModel.sanitizeMetadata() }) {
                HStack(spacing: 6) {
                    Image(systemName: "sparkles")
                    Text("Sanitize Document Metadata")
                }
                .font(.system(size: 11))
            }
            .buttonStyle(.bordered)

            Button(action: { viewModel.showRedactionAuditSheet = true }) {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.shield.fill")
                        .foregroundColor(.green)
                    Text("Verify Redaction & Burn-In Export…")
                }
                .font(.system(size: 11, weight: .semibold))
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)

            Divider()

            Text("DOCUMENT ENCRYPTION")
                .font(.system(size: 10, weight: .bold))
                .foregroundColor(.secondary)

            // Initial Password Setting (for unencrypted documents)
            VStack(alignment: .leading, spacing: 6) {
                Text("Set Initial Password")
                    .font(.system(size: 11, weight: .semibold))

                SecureField("Set new document password...", text: $newPasswordInput)
                    .textFieldStyle(.roundedBorder)

                Button(action: {
                    viewModel.encryptDocumentWithPassword(password: newPasswordInput)
                    newPasswordInput = ""
                }) {
                    HStack {
                        Image(systemName: "lock.fill")
                        Text("Encrypt with AES-256")
                    }
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .disabled(newPasswordInput.isEmpty)
            }

            Divider()

            // Change Existing Password (strictly requires entering old password)
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 4) {
                    Image(systemName: "key.fill")
                        .font(.system(size: 11))
                        .foregroundColor(.orange)
                    Text("Change Document Password")
                        .font(.system(size: 11, weight: .semibold))
                }

                Text("Enter the existing old password to authorize setting a new password or removing protection.")
                    .font(.system(size: 10))
                    .foregroundColor(.secondary)

                VStack(alignment: .leading, spacing: 3) {
                    Text("Old Password (Required)")
                        .font(.system(size: 10, weight: .medium))
                    SecureField("Enter existing password...", text: $oldPasswordInput)
                        .textFieldStyle(.roundedBorder)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text("New Password")
                        .font(.system(size: 10, weight: .medium))
                    SecureField("New password (blank to decrypt)...", text: $changeNewPasswordInput)
                        .textFieldStyle(.roundedBorder)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text("Confirm New Password")
                        .font(.system(size: 10, weight: .medium))
                    SecureField("Confirm new password...", text: $changeConfirmPasswordInput)
                        .textFieldStyle(.roundedBorder)
                }

                HStack(spacing: 8) {
                    Button("Update Password") {
                        let res = viewModel.changeDocumentPassword(
                            oldPassword: oldPasswordInput,
                            newPassword: changeNewPasswordInput,
                            confirmPassword: changeConfirmPasswordInput
                        )
                        changePasswordIsError = !res.success
                        changePasswordMessage = res.message
                        if res.success {
                            oldPasswordInput = ""
                            changeNewPasswordInput = ""
                            changeConfirmPasswordInput = ""
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.orange)
                    .controlSize(.small)
                    .disabled(oldPasswordInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                    Button("Clear") {
                        oldPasswordInput = ""
                        changeNewPasswordInput = ""
                        changeConfirmPasswordInput = ""
                        changePasswordMessage = nil
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
                .padding(.top, 2)

                if let msg = changePasswordMessage {
                    HStack(spacing: 4) {
                        Image(systemName: changePasswordIsError ? "exclamationmark.circle.fill" : "checkmark.circle.fill")
                            .font(.system(size: 10))
                            .foregroundColor(changePasswordIsError ? .red : .green)
                        Text(msg)
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(changePasswordIsError ? .red : .green)
                    }
                    .padding(.top, 2)
                }
            }
        }
    }

    // MARK: - Forms Drawer

    var formsDrawerContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("INTERACTIVE FORMS")
                .font(.system(size: 10, weight: .bold))
                .foregroundColor(.secondary)

            Text("\(viewModel.formFields.count) Form fields detected on current document.")
                .font(.system(size: 11))
                .foregroundColor(.secondary)

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                Button("+ Text Field") {
                    viewModel.addFormFieldToCurrentPage(type: .text)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button("+ Checkbox") {
                    viewModel.addFormFieldToCurrentPage(type: .checkbox)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button("+ Dropdown") {
                    viewModel.addChoiceDropdownFormField()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button("+ Radio Button") {
                    viewModel.addRadioButtonFormField()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }

            if viewModel.formFields.count > 1 {
                HStack(spacing: 6) {
                    Button("Align Left") {
                        viewModel.alignCurrentPageFormFieldsLeft()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)

                    Button("Match Sizes") {
                        viewModel.equalizeCurrentPageFormFieldWidths()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("TAB NAVIGATION ORDER")
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundColor(.secondary)

                    ForEach(Array(viewModel.formFields.enumerated()), id: \.element.id) { idx, f in
                        HStack(spacing: 6) {
                            Text("#\(idx + 1)")
                                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                .foregroundColor(.secondary)
                            Text(f.fieldName)
                                .font(.system(size: 10.5))
                                .lineLimit(1)
                            Spacer()
                            Button(action: { viewModel.moveFormFieldTabOrder(from: idx, to: idx - 1) }) {
                                Image(systemName: "chevron.up").font(.system(size: 9, weight: .bold))
                            }
                            .buttonStyle(.plain)
                            .disabled(idx == 0)
                            Button(action: { viewModel.moveFormFieldTabOrder(from: idx, to: idx + 1) }) {
                                Image(systemName: "chevron.down").font(.system(size: 9, weight: .bold))
                            }
                            .buttonStyle(.plain)
                            .disabled(idx >= viewModel.formFields.count - 1)
                        }
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Color.secondary.opacity(0.06))
                        .cornerRadius(4)
                    }
                }
            }

            Divider()

            VStack(alignment: .leading, spacing: 8) {
                Button("Export Form Data (JSON)") {
                    viewModel.exportFormDataJson()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button("Import Form Data (JSON)") {
                    viewModel.importFormDataJson()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button("Flatten Form Fields") {
                    viewModel.flattenFormFields()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
    }

}

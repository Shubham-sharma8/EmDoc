import SwiftUI
import AppKit
import UniformTypeIdentifiers

public struct ProtectPdfSheetView: View {
    @ObservedObject var viewModel: DocumentViewModel
    @Binding var isPresented: Bool
    private enum ProtectionTab: String, CaseIterable {
        case changePassword = "Change Password"
        case protectSettings = "Re-Protect & Permissions"
    }

    @State private var selectedTab: ProtectionTab = .changePassword

    // Change Password Form State
    @State private var oldPassword: String = ""
    @State private var showOldPassword: Bool = false
    @State private var newPassword: String = ""
    @State private var confirmNewPassword: String = ""
    @State private var showNewPassword: Bool = false

    // Protect / Re-Protect Form State
    @State private var userPassword: String = ""
    @State private var confirmUserPassword: String = ""
    @State private var showUserPassword: Bool = false
    @State private var ownerPassword: String = ""
    @State private var showOwnerPassword: Bool = false
    @State private var allowPrinting: Bool = true
    @State private var allowCopying: Bool = true

    // UI Feedback & Processing State
    @State private var errorMessage: String? = nil
    @State private var successMessage: String? = nil
    @State private var isProcessing: Bool = false
    @State private var passwordCopiedNotice: String? = nil

    public init(viewModel: DocumentViewModel, isPresented: Binding<Bool>) {
        self.viewModel = viewModel
        self._isPresented = isPresented
    }

    private var isAlreadyProtected: Bool {
        viewModel.hasExistingPassword
    }

    private func copyToClipboard(_ str: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(str, forType: .string)
    }

    private func generateNewPassword() {
        let pwd = StrongPasswordGenerator.generate()
        self.newPassword = pwd
        self.confirmNewPassword = pwd
        self.showNewPassword = true
        copyToClipboard(pwd)
        withAnimation {
            passwordCopiedNotice = "Generated & copied new password to clipboard!"
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
            withAnimation {
                self.passwordCopiedNotice = nil
            }
        }
    }

    private func generateUserPassword() {
        let pwd = StrongPasswordGenerator.generate()
        self.userPassword = pwd
        self.confirmUserPassword = pwd
        self.showUserPassword = true
        copyToClipboard(pwd)
        withAnimation {
            passwordCopiedNotice = "Generated & copied password to clipboard!"
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
            withAnimation {
                self.passwordCopiedNotice = nil
            }
        }
    }

    private func generateOwnerPassword() {
        let pwd = StrongPasswordGenerator.generate()
        self.ownerPassword = pwd
        self.showOwnerPassword = true
        copyToClipboard(pwd)
        withAnimation {
            passwordCopiedNotice = "Generated & copied restriction password to clipboard!"
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
            withAnimation {
                self.passwordCopiedNotice = nil
            }
        }
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack(spacing: 12) {
                Image(systemName: isAlreadyProtected ? "key.fill" : "lock.shield.fill")
                    .font(.system(size: 24))
                    .foregroundColor(isAlreadyProtected ? .orange : .accentColor)

                VStack(alignment: .leading, spacing: 2) {
                    Text(headerTitle)
                        .font(.title3)
                        .fontWeight(.bold)
                    Text(headerSubtitle)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Spacer()

                Button(action: { isPresented = false }) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title3)
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 20)
            .padding(.top, 18)
            .padding(.bottom, isAlreadyProtected ? 10 : 14)

            // Segmented Mode Selector: ONLY presented if a password already exists!
            if isAlreadyProtected {
                Picker("", selection: $selectedTab) {
                    Label("Change Password", systemImage: "key.fill")
                        .tag(ProtectionTab.changePassword)
                    Label("Re-Protect & Permissions", systemImage: "lock.shield")
                        .tag(ProtectionTab.protectSettings)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 20)
                .padding(.bottom, 12)
            }

            Divider()

            // Main Body Content
            if let notice = passwordCopiedNotice {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(.green)
                    Text(notice)
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundColor(.green)
                }
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.green.opacity(0.12))
                .cornerRadius(6)
                .padding(.horizontal, 20)
                .padding(.top, 10)
                .transition(.opacity)
            }

            if isAlreadyProtected && selectedTab == .changePassword {
                changePasswordView
            } else {
                protectNewView
            }

            Divider()

            // Footer Action Bar
            footerActionsView
        }
        .frame(width: 500)
        .onAppear {
            if isAlreadyProtected {
                selectedTab = .changePassword
                if let known = viewModel.currentDocumentPassword, !known.isEmpty {
                    oldPassword = known
                }
            } else {
                selectedTab = .protectSettings
            }
        }
    }

    // MARK: - Header Titles
    private var headerTitle: String {
        if isAlreadyProtected {
            return (selectedTab == .changePassword) ? "Change Document Password" : "Re-Protect Document"
        } else {
            return "Protect with Password"
        }
    }

    private var headerSubtitle: String {
        if isAlreadyProtected {
            return "This PDF currently has password protection. You can update or remove security."
        } else {
            return "Secure your document with offline AES-256 bit encryption."
        }
    }

    // MARK: - Change Password View (Only when already protected)
    private var changePasswordView: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Existing password status notice
            HStack(spacing: 8) {
                Image(systemName: "shield.lefthalf.filled")
                    .foregroundColor(.orange)
                    .font(.system(size: 14))

                VStack(alignment: .leading, spacing: 2) {
                    Text("Existing Password Detected")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(.primary)
                    Text("Enter your current password to set a new password or remove protection.")
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                }

                Spacer()

                if let known = viewModel.currentDocumentPassword, !known.isEmpty, oldPassword == known {
                    HStack(spacing: 4) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 10))
                        Text("Session Verified")
                            .font(.system(size: 10, weight: .medium))
                    }
                    .foregroundColor(.green)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.green.opacity(0.12))
                    .cornerRadius(4)
                }
            }
            .padding(10)
            .background(Color.orange.opacity(0.10))
            .cornerRadius(8)

            // Section 1: Current Password
            VStack(alignment: .leading, spacing: 6) {
                Text("CURRENT (OLD) PASSWORD")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.secondary)

                HStack {
                    if showOldPassword {
                        TextField("Enter existing document password", text: $oldPassword)
                    } else {
                        SecureField("Enter existing document password", text: $oldPassword)
                    }

                    Button(action: { showOldPassword.toggle() }) {
                        Image(systemName: showOldPassword ? "eye.slash" : "eye")
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                }
                .textFieldStyle(.roundedBorder)
            }

            // Section 2: New Password
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("NEW PASSWORD")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(.secondary)

                    Spacer()

                    Button(action: generateNewPassword) {
                        HStack(spacing: 4) {
                            Image(systemName: "key.fill")
                            Text("Generate Password")
                        }
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(.accentColor)
                    }
                    .buttonStyle(.plain)
                    .help("Generate a secure 16-character password and copy to clipboard")
                }

                HStack {
                    if showNewPassword {
                        TextField("Enter new password (or leave blank to remove protection)", text: $newPassword)
                    } else {
                        SecureField("Enter new password (or leave blank to remove protection)", text: $newPassword)
                    }

                    Button(action: { showNewPassword.toggle() }) {
                        Image(systemName: showNewPassword ? "eye.slash" : "eye")
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                }
                .textFieldStyle(.roundedBorder)

                if !newPassword.isEmpty {
                    SecureField("Confirm new password", text: $confirmNewPassword)
                        .textFieldStyle(.roundedBorder)
                }
            }

            // Quick Action: Remove Protection
            HStack {
                Button(action: applyRemoveProtection) {
                    HStack(spacing: 5) {
                        Image(systemName: "lock.open.fill")
                        Text("Remove Password Protection")
                    }
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.red)
                }
                .buttonStyle(.plain)
                .disabled(oldPassword.isEmpty || isProcessing)

                Spacer()
            }
            .padding(.top, -4)

            if let err = errorMessage {
                Text(err)
                    .font(.caption)
                    .foregroundColor(.red)
            }
            if let succ = successMessage {
                Text(succ)
                    .font(.caption)
                    .foregroundColor(.green)
            }
        }
        .padding(20)
    }

    // MARK: - Protect New / Settings View
    private var protectNewView: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Section 1: Open Password
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("DOCUMENT OPEN PASSWORD")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(.secondary)
                    Spacer()
                    Button(action: generateUserPassword) {
                        HStack(spacing: 4) {
                            Image(systemName: "key.fill")
                            Text("Generate Password")
                        }
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(.accentColor)
                    }
                    .buttonStyle(.plain)
                    .help("Generate a secure 16-character password and copy to clipboard")
                }

                HStack {
                    if showUserPassword {
                        TextField("Enter password to open file", text: $userPassword)
                    } else {
                        SecureField("Enter password to open file", text: $userPassword)
                    }

                    Button(action: { showUserPassword.toggle() }) {
                        Image(systemName: showUserPassword ? "eye.slash" : "eye")
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                }
                .textFieldStyle(.roundedBorder)

                if !userPassword.isEmpty {
                    SecureField("Confirm password", text: $confirmUserPassword)
                        .textFieldStyle(.roundedBorder)
                }
            }

            // Section 2: Permissions / Master Password
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("RESTRICTION / OWNER PASSWORD (OPTIONAL)")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(.secondary)
                    Spacer()
                    Button(action: generateOwnerPassword) {
                        HStack(spacing: 4) {
                            Image(systemName: "key.fill")
                            Text("Generate")
                        }
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(.accentColor)
                    }
                    .buttonStyle(.plain)
                }

                HStack {
                    if showOwnerPassword {
                        TextField("Enter master password for restrictions", text: $ownerPassword)
                    } else {
                        SecureField("Enter master password for restrictions", text: $ownerPassword)
                    }

                    Button(action: { showOwnerPassword.toggle() }) {
                        Image(systemName: showOwnerPassword ? "eye.slash" : "eye")
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                }
                .textFieldStyle(.roundedBorder)
            }

            // Section 3: Permissions Toggles
            VStack(alignment: .leading, spacing: 8) {
                Text("DOCUMENT PERMISSIONS")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.secondary)

                Toggle(isOn: $allowPrinting) {
                    Text("Allow document printing")
                        .font(.system(size: 12))
                }

                Toggle(isOn: $allowCopying) {
                    Text("Allow copying text and graphic content")
                        .font(.system(size: 12))
                }
            }
            .padding(10)
            .background(Color(NSColor.controlBackgroundColor))
            .cornerRadius(8)

            if let err = errorMessage {
                Text(err)
                    .font(.caption)
                    .foregroundColor(.red)
            }

            // Security Callout
            HStack(spacing: 8) {
                Image(systemName: "checkmark.shield.fill")
                    .foregroundColor(.green)
                Text("AES-256 bit encryption standard. Cryptographically secure.")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
        }
        .padding(20)
    }

    // MARK: - Footer Actions View
    private var footerActionsView: some View {
        HStack(spacing: 10) {
            Button("Cancel") {
                isPresented = false
            }
            .keyboardShortcut(.cancelAction)

            Spacer()

            if isAlreadyProtected && selectedTab == .changePassword {
                // Change Password Actions
                if viewModel.currentUrl != nil {
                    Button(action: { applyChangePassword(saveAs: false) }) {
                        HStack(spacing: 6) {
                            if isProcessing {
                                ProgressView()
                                    .controlSize(.small)
                            }
                            Text("Update Password")
                        }
                    }
                    .buttonStyle(.bordered)
                    .disabled(oldPassword.isEmpty || (newPassword.isEmpty && confirmNewPassword.isEmpty) || isProcessing)
                }

                Button(action: { applyChangePassword(saveAs: true) }) {
                    HStack(spacing: 6) {
                        if isProcessing {
                            ProgressView()
                                .controlSize(.small)
                        }
                        Text("Update & Save As...")
                    }
                    .padding(.horizontal, 6)
                }
                .buttonStyle(.borderedProminent)
                .tint(.orange)
                .disabled(oldPassword.isEmpty || (newPassword.isEmpty && confirmNewPassword.isEmpty) || isProcessing)
            } else {
                // Protect New Actions
                if viewModel.currentUrl != nil {
                    Button(action: { applyProtection(saveAs: false) }) {
                        Text(isAlreadyProtected ? "Re-Protect File" : "Protect File")
                    }
                    .buttonStyle(.bordered)
                    .disabled(userPassword.isEmpty || isProcessing)
                }

                Button(action: { applyProtection(saveAs: true) }) {
                    HStack(spacing: 6) {
                        if isProcessing {
                            ProgressView()
                                .controlSize(.small)
                        }
                        Text("Protect & Save As...")
                    }
                    .padding(.horizontal, 6)
                }
                .buttonStyle(.borderedProminent)
                .disabled(userPassword.isEmpty || isProcessing)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
    }

    // MARK: - Logic Handlers

    private func applyChangePassword(saveAs: Bool) {
        if !confirmNewPassword.isEmpty && newPassword != confirmNewPassword {
            errorMessage = "New passwords do not match. Please re-enter."
            return
        }
        if oldPassword.isEmpty {
            errorMessage = "Please enter your current (old) password."
            return
        }
        errorMessage = nil

        let oldPwd = self.oldPassword
        let newPwd = self.newPassword
        let confirmPwd = self.confirmNewPassword.isEmpty ? newPwd : self.confirmNewPassword

        if saveAs {
            self.isPresented = false
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                let panel = NSSavePanel()
                panel.allowedContentTypes = [.pdf]
                let baseName = self.viewModel.currentUrl?.deletingPathExtension().lastPathComponent ?? "Document"
                panel.nameFieldStringValue = "\(baseName)_UpdatedPassword.pdf"
                panel.prompt = "Save PDF"

                if panel.runModal() == .OK, let dest = panel.url {
                    _ = self.viewModel.changeDocumentPassword(
                        oldPassword: oldPwd,
                        newPassword: newPwd,
                        confirmPassword: confirmPwd,
                        destination: dest
                    )
                }
            }
        } else {
            isProcessing = true
            let result = viewModel.changeDocumentPassword(
                oldPassword: oldPwd,
                newPassword: newPwd,
                confirmPassword: confirmPwd,
                destination: nil
            )
            isProcessing = false
            if result.success {
                self.isPresented = false
            } else {
                self.errorMessage = result.message
            }
        }
    }

    private func applyRemoveProtection() {
        guard !oldPassword.isEmpty else {
            errorMessage = "Please enter your current password to remove protection."
            return
        }
        isProcessing = true
        let result = viewModel.changeDocumentPassword(
            oldPassword: oldPassword,
            newPassword: "",
            confirmPassword: "",
            destination: nil
        )
        isProcessing = false
        if result.success {
            self.isPresented = false
        } else {
            self.errorMessage = result.message
        }
    }

    private func applyProtection(saveAs: Bool) {
        if !confirmUserPassword.isEmpty && userPassword != confirmUserPassword {
            errorMessage = "Passwords do not match. Please re-enter."
            return
        }
        if userPassword.isEmpty {
            errorMessage = "Please enter or generate a password."
            return
        }
        errorMessage = nil

        let userPwd = self.userPassword
        let ownerPwd = self.ownerPassword
        let allowPrint = self.allowPrinting
        let allowCopy = self.allowCopying

        if saveAs {
            // Dismiss sheet first to avoid AppKit modal deadlock with NSSavePanel
            self.isPresented = false

            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                let panel = NSSavePanel()
                panel.allowedContentTypes = [.pdf]
                let baseName = self.viewModel.currentUrl?.deletingPathExtension().lastPathComponent ?? "Document"
                panel.nameFieldStringValue = "\(baseName)_Protected.pdf"
                panel.prompt = "Save Protected PDF"

                if panel.runModal() == .OK, let dest = panel.url {
                    self.viewModel.encryptAndSaveDocument(
                        userPassword: userPwd,
                        ownerPassword: ownerPwd.isEmpty ? nil : ownerPwd,
                        allowPrinting: allowPrint,
                        allowCopying: allowCopy,
                        destination: dest
                    )
                }
            }
        } else {
            isProcessing = true
            viewModel.encryptAndSaveDocument(
                userPassword: userPwd,
                ownerPassword: ownerPwd.isEmpty ? nil : ownerPwd,
                allowPrinting: allowPrint,
                allowCopying: allowCopy,
                destination: nil
            )
            isProcessing = false
            self.isPresented = false
        }
    }
}

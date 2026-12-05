import SwiftUI
import AppKit

public struct PasswordUnlockModalView: View {
    @ObservedObject var viewModel: DocumentViewModel
    var onCancel: () -> Void

    @FocusState private var isFieldFocused: Bool
    @State private var showPasswordPlain: Bool = false

    public init(viewModel: DocumentViewModel, onCancel: @escaping () -> Void) {
        self.viewModel = viewModel
        self.onCancel = onCancel
    }

    private var documentName: String {
        (viewModel.pendingLockedUrl ?? viewModel.currentUrl)?.lastPathComponent ?? "PDF Document"
    }

    public var body: some View {
        ZStack {
            // Semi-transparent backdrop blur
            Color.black.opacity(0.4)
                .ignoresSafeArea()
                .onTapGesture {
                    // Prevent dismiss on outside tap to avoid losing state
                }

            // Dialog Window Card
            VStack(spacing: 20) {
                // Header Icon
                ZStack {
                    Circle()
                        .fill(Color.orange.opacity(0.15))
                        .frame(width: 58, height: 58)
                    Image(systemName: "lock.shield.fill")
                        .font(.system(size: 28, weight: .semibold))
                        .foregroundColor(.orange)
                }
                .padding(.top, 6)

                // Title and Subtitle
                VStack(spacing: 6) {
                    Text("Password Protected Document")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.primary)

                    Text("\"\(documentName)\" is encrypted. Enter the password to view, edit, and export this file.")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .lineLimit(3)
                        .padding(.horizontal, 10)
                }

                // Password Input Field
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        if showPasswordPlain {
                            TextField("Enter document password", text: $viewModel.passwordInput)
                                .textFieldStyle(.plain)
                                .focused($isFieldFocused)
                        } else {
                            SecureField("Enter document password", text: $viewModel.passwordInput)
                                .textFieldStyle(.plain)
                                .focused($isFieldFocused)
                        }

                        Button(action: {
                            showPasswordPlain.toggle()
                        }) {
                            Image(systemName: showPasswordPlain ? "eye.slash.fill" : "eye.fill")
                                .font(.system(size: 12))
                                .foregroundColor(.secondary)
                        }
                        .buttonStyle(.plain)
                        .help(showPasswordPlain ? "Hide password" : "Show password")
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color(NSColor.textBackgroundColor))
                    .cornerRadius(8)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(viewModel.passwordError != nil ? Color.red : Color.secondary.opacity(0.3), lineWidth: 1)
                    )
                    .onSubmit {
                        viewModel.unlockPendingDocument(password: viewModel.passwordInput)
                    }

                    // Error Message
                    if let error = viewModel.passwordError {
                        HStack(spacing: 4) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .font(.system(size: 11))
                                .foregroundColor(.red)
                            Text(error)
                                .font(.system(size: 11))
                                .foregroundColor(.red)
                        }
                        .padding(.top, 2)
                    }
                }
                .frame(maxWidth: .infinity)

                // Action Buttons
                HStack(spacing: 12) {
                    Button("Cancel") {
                        onCancel()
                    }
                    .buttonStyle(.bordered)
                    .keyboardShortcut(.cancelAction)

                    Button("Unlock PDF") {
                        viewModel.unlockPendingDocument(password: viewModel.passwordInput)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.orange)
                    .keyboardShortcut(.defaultAction)
                    .disabled(viewModel.passwordInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.top, 4)
            }
            .padding(24)
            .frame(width: 440)
            .background(Color(NSColor.windowBackgroundColor))
            .cornerRadius(14)
            .shadow(color: Color.black.opacity(0.35), radius: 24, x: 0, y: 12)
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .stroke(Color.secondary.opacity(0.2), lineWidth: 1)
            )
        }
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                isFieldFocused = true
            }
        }
    }
}

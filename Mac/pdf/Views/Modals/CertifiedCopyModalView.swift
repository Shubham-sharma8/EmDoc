import SwiftUI
import AppKit
import UniformTypeIdentifiers
import PDFKit

public struct CertifiedCopyModalView: View {
    @ObservedObject var viewModel: DocumentViewModel
    @Environment(\.presentationMode) var presentationMode

    @State private var signerName: String = "Authorized Signer"
    @State private var organization: String = "Offline Workstation"
    @State private var selectedReason: String = "I approve the contents of this document"
    @State private var appendAuditTrail: Bool = true
    @State private var liveDocSha256: String = "Computing fingerprint..."

    private let standardReasons = [
        "I approve the contents of this document",
        "I am the author of this document",
        "I have reviewed and accepted the terms",
        "Official company verification",
        "Custom reason..."
    ]

    public init(viewModel: DocumentViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 20))
                        .foregroundColor(.blue)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Save a Certified Copy")
                            .font(.system(size: 15, weight: .bold))
                        Text("Create a tamper-evident PDF with an official Audit Trail certificate.")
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

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    // Air-gapped trust badge
                    HStack(spacing: 12) {
                        Image(systemName: "shield.lefthalf.filled.badge.checkmark")
                            .font(.system(size: 24))
                            .foregroundColor(.green)

                        VStack(alignment: .leading, spacing: 2) {
                            Text("Air-Gapped Cryptographic Attestation")
                                .font(.system(size: 12, weight: .bold))
                            Text("Document data is hashed locally using Apple CryptoKit (SHA-256). Zero network transmission.")
                                .font(.system(size: 10))
                                .foregroundColor(.secondary)
                        }
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.green.opacity(0.08))
                    .cornerRadius(8)

                    // Signer details
                    VStack(alignment: .leading, spacing: 10) {
                        Text("SIGNER INFORMATION")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(.secondary)

                        VStack(alignment: .leading, spacing: 6) {
                            Text("Full Name / Signer Identity")
                                .font(.system(size: 11, weight: .medium))
                            TextField("Enter signer name", text: $signerName)
                                .textFieldStyle(.roundedBorder)
                        }

                        VStack(alignment: .leading, spacing: 6) {
                            Text("Organization / Department")
                                .font(.system(size: 11, weight: .medium))
                            TextField("Enter organization", text: $organization)
                                .textFieldStyle(.roundedBorder)
                        }

                        VStack(alignment: .leading, spacing: 6) {
                            Text("Reason for Signing")
                                .font(.system(size: 11, weight: .medium))
                            Picker("", selection: $selectedReason) {
                                ForEach(standardReasons, id: \.self) { r in
                                    Text(r).tag(r)
                                }
                            }
                            .labelsHidden()
                        }
                    }

                    Divider()

                    // Audit trail page option
                    VStack(alignment: .leading, spacing: 10) {
                        Text("CERTIFICATION OPTIONS")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(.secondary)

                        Toggle(isOn: $appendAuditTrail) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Append Certificate of Completion & Audit Trail Page")
                                    .font(.system(size: 12, weight: .medium))
                                Text("Attaches an official summary page with SHA-256 hash digests, timestamps, and signature records at the end of the document.")
                                    .font(.system(size: 10))
                                    .foregroundColor(.secondary)
                            }
                        }
                        .toggleStyle(.checkbox)
                    }

                    Divider()

                    // Document Fingerprint Preview
                    VStack(alignment: .leading, spacing: 6) {
                        Text("DOCUMENT SHA-256 FINGERPRINT")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(.secondary)

                        HStack {
                            Text(liveDocSha256)
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundColor(.primary)
                                .lineLimit(2)
                                .textSelection(.enabled)

                            Spacer()

                            Button(action: {
                                NSPasteboard.general.clearContents()
                                NSPasteboard.general.setString(liveDocSha256, forType: .string)
                            }) {
                                Image(systemName: "doc.on.doc")
                                    .font(.system(size: 11))
                            }
                            .buttonStyle(.plain)
                            .help("Copy SHA-256 hash to clipboard")
                        }
                        .padding(10)
                        .background(Color.secondary.opacity(0.08))
                        .cornerRadius(6)
                    }
                }
                .padding(18)
            }

            Divider()

            // Footer actions
            HStack {
                Button("Cancel") {
                    presentationMode.wrappedValue.dismiss()
                }
                .keyboardShortcut(.cancelAction)

                Spacer()

                Button("Save Certified Copy...") {
                    let record = AuditSignerRecord(
                        name: signerName.isEmpty ? "Authorized Signer" : signerName,
                        organization: organization.isEmpty ? "Offline Workstation" : organization,
                        reason: selectedReason,
                        signedDate: Date(),
                        signatureType: "Cryptographic Digital Signature"
                    )
                    presentationMode.wrappedValue.dismiss()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                        viewModel.saveCertifiedCopyWithAuditTrail(signer: record, appendAuditTrail: appendAuditTrail)
                    }
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
            }
            .padding(14)
            .background(Color(NSColor.windowBackgroundColor))
        }
        .frame(width: 500, height: 530)
        .onAppear {
            if let data = viewModel.pdfKitDoc?.dataRepresentation() {
                liveDocSha256 = CertifiedCopyAuditTrailEngine.shared.computeSha256(data: data)
            }
        }
    }
}

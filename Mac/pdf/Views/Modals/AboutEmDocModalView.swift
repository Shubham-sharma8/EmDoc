//
//  AboutEmDocModalView.swift
//  pdf
//
//  Created for EmDoc Stage 36 — App Store & Publisher Compliance
//

import SwiftUI
import AppKit

public struct AboutEmDocModalView: View {
    @ObservedObject var workspaceManager: WorkspaceManager
    @Environment(\.presentationMode) private var presentationMode

    public init(workspaceManager: WorkspaceManager) {
        self.workspaceManager = workspaceManager
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Header Graphic & Branding
            VStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [Color.blue, Color.purple],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 72, height: 72)
                        .shadow(color: Color.blue.opacity(0.3), radius: 8, y: 4)

                    Image(systemName: "doc.text.fill")
                        .font(.system(size: 34))
                        .foregroundColor(.white)
                }

                VStack(spacing: 4) {
                    Text("EmDoc Workstation")
                        .font(.system(size: 20, weight: .bold))
                    Text("Document. Simplified.")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.secondary)
                    Text("Version \(AppUpdateService.shared.currentVersion) • Build \(AppUpdateService.shared.currentBuild)")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundColor(.secondary)
                }
            }
            .padding(.top, 24)
            .padding(.bottom, 16)
            .frame(maxWidth: .infinity)
            .background(Color(NSColor.controlBackgroundColor))

            Divider()

            // Main Details
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    // Air-Gapped Privacy Box
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: "lock.shield.fill")
                            .font(.system(size: 20))
                            .foregroundColor(.green)

                        VStack(alignment: .leading, spacing: 4) {
                            Text("100% Air-Gapped Zero-Cloud Guarantee")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(.green)
                            Text("EmDoc processes all PDF documents, vector annotations, OCR recognition, and AES-256 password encryptions entirely on your local Mac processor. No analytics, telemetry, or remote servers are contacted.")
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                                .lineSpacing(2)
                        }
                    }
                    .padding(12)
                    .background(Color.green.opacity(0.08))
                    .cornerRadius(8)

                    // Enterprise Compliance & Architecture Information
                    VStack(alignment: .leading, spacing: 6) {
                        Text("ENTERPRISE SPECIFICATION")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(.secondary)

                        HStack {
                            Text("Edition:")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(.secondary)
                                .frame(width: 110, alignment: .leading)
                            Text("EmDoc Enterprise PDF Workstation v2.0")
                                .font(.system(size: 11, weight: .semibold))
                        }

                        HStack {
                            Text("Security Posture:")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(.secondary)
                                .frame(width: 110, alignment: .leading)
                            Text("100% Air-Gapped • App Sandbox • Zero Network Entitlements")
                                .font(.system(size: 11))
                        }

                        HStack {
                            Text("Standards:")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(.secondary)
                                .frame(width: 110, alignment: .leading)
                            Text("ISO 32000 PDF • FIPS AES-256 • X.509 / PKCS#7 • PDF/UA")
                                .font(.system(size: 11, weight: .medium))
                        }

                        HStack {
                            Text("Platforms:")
                                .font(.system(size: 11, weight: .medium))
                            .foregroundColor(.secondary)
                                .frame(width: 110, alignment: .leading)
                            Text("macOS (Universal Apple Silicon & Intel) & Windows 10/11")
                                .font(.system(size: 11))
                        }

                        HStack {
                            Text("Licensing:")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(.secondary)
                                .frame(width: 110, alignment: .leading)
                            Text("MIT Permissive License (Zero Copyleft / GPL)")
                                .font(.system(size: 11))
                        }
                    }
                    .padding(.horizontal, 4)

                    // User Guide & Docs
                    HStack(spacing: 12) {
                        Button(action: {
                            presentationMode.wrappedValue.dismiss()
                            workspaceManager.openUserGuide()
                        }) {
                            HStack(spacing: 6) {
                                Image(systemName: "book.pages.fill")
                                Text("Open Enterprise User Manual (PDF)")
                            }
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }
                .padding(20)
            }

            Divider()

            // Footer
            HStack {
                Text("© 2026 EmDoc Enterprise Project. All rights reserved.")
                    .font(.system(size: 10))
                    .foregroundColor(.secondary)

                Spacer()

                Button("Done") {
                    presentationMode.wrappedValue.dismiss()
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .keyboardShortcut(.defaultAction)
            }
            .padding(14)
            .background(Color(NSColor.controlBackgroundColor))
        }
        .frame(width: 520, height: 500)
    }
}

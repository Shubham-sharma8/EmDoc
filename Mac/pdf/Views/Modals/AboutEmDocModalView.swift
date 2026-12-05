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

                    // Publisher & Creator Information
                    VStack(alignment: .leading, spacing: 6) {
                        Text("PUBLISHER & CREATOR")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(.secondary)

                        HStack {
                            Text("Parent Company:")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(.secondary)
                                .frame(width: 110, alignment: .leading)
                            Link("Cogify (cogify.me)", destination: URL(string: "https://cogify.me")!)
                                .font(.system(size: 11, weight: .semibold))
                        }

                        HStack {
                            Text("About EmDoc:")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(.secondary)
                                .frame(width: 110, alignment: .leading)
                            Link("cogify.me/emdoc", destination: URL(string: "https://cogify.me/emdoc")!)
                                .font(.system(size: 11))
                        }

                        HStack {
                            Text("Creator & Architect:")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(.secondary)
                                .frame(width: 110, alignment: .leading)
                            Text("Shubham Sharma (Delhi)")
                                .font(.system(size: 11, weight: .medium))
                        }

                        HStack {
                            Text("Platforms:")
                                .font(.system(size: 11, weight: .medium))
                            .foregroundColor(.secondary)
                                .frame(width: 110, alignment: .leading)
                            Text("macOS (Universal Apple Silicon & Intel) • EmDoc 2.0")
                                .font(.system(size: 11))
                        }

                        HStack(spacing: 12) {
                            Text("Legal & Policies:")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(.secondary)
                                .frame(width: 110, alignment: .leading)
                            Link("Privacy Policy", destination: URL(string: "https://cogify.me/emdoc/privacy")!)
                                .font(.system(size: 11))
                            Text("•")
                                .foregroundColor(.secondary)
                            Link("Terms", destination: URL(string: "https://cogify.me/terms")!)
                                .font(.system(size: 11))
                            Text("•")
                                .foregroundColor(.secondary)
                            Link("Company Privacy", destination: URL(string: "https://cogify.me/privacy")!)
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
                                Text("User Guide (PDF)")
                            }
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)

                        Button(action: {
                            if let url = URL(string: "https://cogify.me/emdoc") {
                                NSWorkspace.shared.open(url)
                            }
                        }) {
                            HStack(spacing: 6) {
                                Image(systemName: "globe")
                                Text("cogify.me/emdoc")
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
                Text("© 2026 Cogify. All rights reserved.")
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

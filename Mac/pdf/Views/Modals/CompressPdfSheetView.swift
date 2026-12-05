import SwiftUI
import AppKit
import UniformTypeIdentifiers

public struct CompressPdfSheetView: View {
    @ObservedObject var viewModel: DocumentViewModel
    @Binding var isPresented: Bool
    @State private var selectedQuality: CompressionQuality = .medium
    @State private var isCompressing: Bool = false
    @State private var originalFileSizeString: String = "Calculating..."
    @State private var customTargetMbText: String = "2.0"

    public init(viewModel: DocumentViewModel, isPresented: Binding<Bool>) {
        self.viewModel = viewModel
        self._isPresented = isPresented
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack(spacing: 12) {
                Image(systemName: "arrow.down.doc.fill")
                    .font(.system(size: 24))
                    .foregroundColor(.accentColor)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Compress a PDF")
                        .font(.title3)
                        .fontWeight(.bold)
                    Text("Reduce file size while preserving high visual fidelity offline.")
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
            .padding(.bottom, 14)

            Divider()

            // Content
            VStack(alignment: .leading, spacing: 16) {
                // Document Info Box
                HStack(spacing: 14) {
                    Image(systemName: "doc.text.fill")
                        .font(.system(size: 32))
                        .foregroundColor(.red.opacity(0.8))

                    VStack(alignment: .leading, spacing: 4) {
                        Text(viewModel.currentUrl?.lastPathComponent ?? viewModel.documentTitle)
                            .font(.headline)
                            .lineLimit(1)
                        
                        HStack(spacing: 12) {
                            Text("\(viewModel.pageCount) Page(s)")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            Text("•")
                                .foregroundColor(.secondary)
                            Text("Current Size: \(originalFileSizeString)")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }

                    Spacer()
                }
                .padding(14)
                .background(Color(NSColor.controlBackgroundColor))
                .cornerRadius(10)

                // Compression Presets Selection
                Text("SELECT COMPRESSION LEVEL")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.secondary)

                VStack(spacing: 8) {
                    presetRow(
                        quality: .medium,
                        title: "Medium Compression (Recommended)",
                        description: "Balanced optimization. Ideal for enterprise sharing, email attachments, and archival.",
                        reduction: "Est. 40% - 55% reduction"
                    )

                    presetRow(
                        quality: .high,
                        title: "High Compression (Smallest Size)",
                        description: "Maximum file reduction. Downsamples images for lightweight storage.",
                        reduction: "Est. 60% - 75% reduction"
                    )

                    presetRow(
                        quality: .low,
                        title: "Low Compression (Highest Quality)",
                        description: "Lightweight optimization. Preserves crisp vector art and 300 DPI images.",
                        reduction: "Est. 20% - 30% reduction"
                    )

                    presetRow(
                        quality: .custom,
                        title: "Custom Target Size (MB)",
                        description: "Optimize assets dynamically to fit your target size limit in megabytes.",
                        reduction: selectedQuality == .custom ? "\(customTargetMbText) MB Max" : ""
                    )

                    if selectedQuality == .custom {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 8) {
                                Text("Target Limit:")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(.secondary)
                                TextField("2.0", text: $customTargetMbText)
                                    .textFieldStyle(.roundedBorder)
                                    .frame(width: 65)
                                Text("MB")
                                    .font(.system(size: 11, weight: .bold))

                                Spacer()

                                HStack(spacing: 4) {
                                    ForEach([0.5, 1.0, 2.0, 5.0, 10.0], id: \.self) { mbVal in
                                        let valStr = String(format: mbVal < 1 ? "%.1f" : "%.0f", mbVal)
                                        Button("\(valStr) MB") {
                                            customTargetMbText = valStr
                                        }
                                        .buttonStyle(.plain)
                                        .font(.system(size: 10, weight: .medium))
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 3)
                                        .background(customTargetMbText == valStr ? Color.accentColor.opacity(0.18) : Color.secondary.opacity(0.08))
                                        .foregroundColor(customTargetMbText == valStr ? .accentColor : .primary)
                                        .cornerRadius(4)
                                    }
                                }
                            }
                        }
                        .padding(8)
                        .background(Color.secondary.opacity(0.04))
                        .cornerRadius(6)
                    }
                }

                // Air-Gapped Security Notice
                HStack(spacing: 6) {
                    Image(systemName: "lock.shield.fill")
                        .foregroundColor(.green)
                    Text("100% On-Device Compression • Files never leave your Mac")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
                .padding(.top, 4)
            }
            .padding(20)

            Divider()

            // Bottom Actions
            HStack {
                Button("Cancel") {
                    isPresented = false
                }
                .keyboardShortcut(.cancelAction)

                Spacer()

                Button(action: executeCompression) {
                    HStack(spacing: 6) {
                        if isCompressing {
                            ProgressView()
                                .controlSize(.small)
                        }
                        Text("Compress & Save As...")
                    }
                    .padding(.horizontal, 8)
                }
                .buttonStyle(.borderedProminent)
                .disabled(isCompressing)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 14)
        }
        .frame(width: 520)
        .onAppear(perform: calculateFileSize)
    }

    private func presetRow(quality: CompressionQuality, title: String, description: String, reduction: String) -> some View {
        Button(action: { selectedQuality = quality }) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: selectedQuality == quality ? "largecircle.fill.circle" : "circle")
                    .font(.system(size: 15))
                    .foregroundColor(selectedQuality == quality ? .accentColor : .secondary)
                    .padding(.top, 2)

                VStack(alignment: .leading, spacing: 3) {
                    HStack {
                        Text(title)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.primary)
                        Spacer()
                        Text(reduction)
                            .font(.system(size: 10, weight: .bold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.green.opacity(0.12))
                            .foregroundColor(.green)
                            .cornerRadius(4)
                    }
                    Text(description)
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                        .lineLimit(2)
                }
            }
            .padding(10)
            .background(selectedQuality == quality ? Color.accentColor.opacity(0.08) : Color.clear)
            .cornerRadius(8)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(selectedQuality == quality ? Color.accentColor.opacity(0.5) : Color.gray.opacity(0.18), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func calculateFileSize() {
        if let url = viewModel.currentUrl,
           let attrs = try? FileManager.default.attributesOfItem(atPath: url.path),
           let size = attrs[.size] as? Int64 {
            let bcf = ByteCountFormatter()
            bcf.allowedUnits = [.useAll]
            bcf.countStyle = .file
            originalFileSizeString = bcf.string(fromByteCount: size)
        } else {
            originalFileSizeString = "~1.2 MB"
        }
    }

    private func executeCompression() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.pdf]
        let baseName = viewModel.currentUrl?.deletingPathExtension().lastPathComponent ?? "Document"
        panel.nameFieldStringValue = "\(baseName)_Compressed.pdf"
        panel.prompt = "Save Compressed PDF"

        if panel.runModal() == .OK, let dest = panel.url {
            isCompressing = true
            let customMB = Double(customTargetMbText.trimmingCharacters(in: .whitespaces)) ?? 2.0
            Task { @MainActor in
                let success = viewModel.compressDocument(preset: selectedQuality, destination: dest, targetSizeMB: customMB)
                self.isCompressing = false
                if success {
                    self.isPresented = false
                }
            }
        }
    }
}

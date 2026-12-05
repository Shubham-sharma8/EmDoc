import SwiftUI
import AppKit
import PDFKit

public struct AddLinkSheetView: View {
    @ObservedObject var viewModel: DocumentViewModel
    @Binding var isPresented: Bool

    @State private var linkType: LinkDestinationType = .webUrl
    @State private var urlString: String = "https://"
    @State private var targetPageNumber: Int = 1
    @State private var placementPreset: String = "Middle"

    let placementOptions = ["Top", "Middle", "Bottom"]

    public init(viewModel: DocumentViewModel, isPresented: Binding<Bool>) {
        self.viewModel = viewModel
        self._isPresented = isPresented
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Header Bar
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        Image(systemName: "link")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(.accentColor)
                        Text("Add Hyperlink or Destination")
                            .font(.system(size: 16, weight: .bold))
                    }
                    Text("Insert interactive clickable URLs or internal page jumps conforming to PDF standards.")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }

                Spacer()

                Button(action: { isPresented = false }) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 18))
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 24)
            .padding(.top, 20)
            .padding(.bottom, 14)

            Divider()

            VStack(alignment: .leading, spacing: 18) {
                // Link Type Picker
                VStack(alignment: .leading, spacing: 6) {
                    Text("LINK DESTINATION TYPE")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.secondary)

                    Picker("", selection: $linkType) {
                        Text("Web URL").tag(LinkDestinationType.webUrl)
                        Text("Page in Document").tag(LinkDestinationType.pageJump)
                    }
                    .pickerStyle(.segmented)
                }

                // Destination Details
                if linkType == .webUrl {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("WEB URL DESTINATION")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(.secondary)

                        TextField("https://example.com/document", text: $urlString)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 12))

                        Text("Clicking this link in any ISO 32000-compliant PDF viewer opens the target URL.")
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                    }
                    .padding(12)
                    .background(Color.secondary.opacity(0.04))
                    .cornerRadius(8)
                } else {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("TARGET PAGE")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(.secondary)

                        HStack(spacing: 12) {
                            Text("Jump to Page:")
                                .font(.system(size: 12))
                            Stepper("\(targetPageNumber) of \(max(1, viewModel.pageCount))", value: $targetPageNumber, in: 1...max(1, viewModel.pageCount))
                        }

                        Text("Clicking this link jumps immediately to the destination page in the reader.")
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                    }
                    .padding(12)
                    .background(Color.secondary.opacity(0.04))
                    .cornerRadius(8)
                }

                // Placement Preset
                VStack(alignment: .leading, spacing: 6) {
                    Text("LINK BOX PLACEMENT ON PAGE \(viewModel.currentPageIndex + 1)")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.secondary)

                    Picker("", selection: $placementPreset) {
                        Text("Top of Page").tag("Top")
                        Text("Middle of Page").tag("Middle")
                        Text("Bottom of Page").tag("Bottom")
                    }
                    .pickerStyle(.segmented)
                }

                // Standards Info Card
                HStack(spacing: 10) {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 16))
                        .foregroundColor(.blue)

                    Text("Standard ISO 32000 link annotations are rendered with subtle dashed outlines and work across all desktop and mobile PDF viewers.")
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                }
                .padding(10)
                .background(Color.blue.opacity(0.06))
                .cornerRadius(6)
            }
            .padding(24)

            Divider()

            // Bottom Action Buttons
            HStack {
                Button("Cancel") {
                    isPresented = false
                }
                .keyboardShortcut(.cancelAction)

                Spacer()

                Button("Create Link Annotation") {
                    apply()
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.regular)
                .keyboardShortcut(.defaultAction)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
        }
        .frame(width: 480, height: 440)
    }

    private func apply() {
        guard let page = viewModel.pdfKitDoc?.page(at: viewModel.currentPageIndex) else {
            isPresented = false
            return
        }

        let bounds = page.bounds(for: .cropBox)
        let linkWidth: CGFloat = min(300, bounds.width * 0.7)
        let linkHeight: CGFloat = 28
        let linkX = (bounds.width - linkWidth) / 2.0
        let linkY: CGFloat

        switch placementPreset {
        case "Top":
            linkY = bounds.height - 80
        case "Bottom":
            linkY = 60
        default: // Middle
            linkY = bounds.height / 2.0
        }

        let rect = CGRect(x: linkX, y: linkY, width: linkWidth, height: linkHeight)

        let config = LinkConfiguration(
            linkType: linkType,
            urlString: urlString,
            targetPageNumber: targetPageNumber,
            rect: rect
        )

        viewModel.addLinkAnnotation(config: config, onPage: viewModel.currentPageIndex)
        isPresented = false
    }
}

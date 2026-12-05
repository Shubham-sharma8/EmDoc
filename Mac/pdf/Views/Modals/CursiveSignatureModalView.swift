import SwiftUI
import AppKit
import UniformTypeIdentifiers
import PDFKit

public enum SignatureKind: String, CaseIterable {
    case signature = "Signature"
    case initials = "Initials"
}

public enum SignatureCreationMode: String, CaseIterable {
    case type = "Type"
    case draw = "Draw"
    case upload = "Image"
}

public struct CursiveSignatureModalView: View {
    @ObservedObject var viewModel: DocumentViewModel
    @Binding var isPresented: Bool

    @State private var selectedKind: SignatureKind = .signature
    @State private var creationMode: SignatureCreationMode = .type
    @State private var saveForFuture: Bool = true

    // Freehand drawing state
    @State private var drawnLines: [[CGPoint]] = []
    @State private var currentLine: [CGPoint] = []

    // Uploaded image state
    @State private var uploadedImage: NSImage? = nil

    private let signatureFonts: [(name: String, label: String)] = [
        ("Snell Roundhand", "Snell Roundhand (Classic Cursive)"),
        ("Savoye LET", "Savoye (Elegant Script)"),
        ("Apple Chancery", "Apple Chancery (Calligraphy)"),
        ("Zapfino", "Zapfino (Flourished Script)"),
        ("Brush Script MT", "Brush Script (Casual)"),
        ("Baskerville", "Baskerville (Formal Italic)")
    ]

    public init(viewModel: DocumentViewModel, isPresented: Binding<Bool>, initialKind: SignatureKind = .signature) {
        self.viewModel = viewModel
        self._isPresented = isPresented
        self._selectedKind = State(initialValue: initialKind)
    }

    public var body: some View {
        VStack(spacing: 16) {
            // Header
            HStack {
                Image(systemName: "signature")
                    .font(.title2)
                    .foregroundColor(.blue)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Create \(selectedKind.rawValue)")
                        .font(.headline)
                    Text("Personalize your \(selectedKind.rawValue.lowercased()) to sign documents locally and securely.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                Spacer()

                Button(action: { isPresented = false }) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(.secondary)
                        .font(.title3)
                }
                .buttonStyle(.plain)
            }

            // Kind Selector (Signature vs Initials) & Mode (Type vs Draw vs Upload)
            HStack(spacing: 20) {
                HStack(spacing: 8) {
                    Text("Kind:")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.secondary)
                        .fixedSize()
                    Picker("", selection: $selectedKind) {
                        ForEach(SignatureKind.allCases, id: \.self) { kind in
                            Text(kind.rawValue).tag(kind)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 170)
                }

                Spacer()

                HStack(spacing: 8) {
                    Text("Mode:")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.secondary)
                        .fixedSize()
                    Picker("", selection: $creationMode) {
                        ForEach(SignatureCreationMode.allCases, id: \.self) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 220)
                }
            }

            Divider()

            // Mode Views
            if creationMode == .type {
                typeModeView
            } else if creationMode == .draw {
                drawModeView
            } else {
                uploadModeView
            }

            Divider()

            // Save for future reuse toggle
            Toggle(isOn: $saveForFuture) {
                Text("Save \(selectedKind.rawValue.lowercased()) for 1-click reuse across documents")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
            }
            .toggleStyle(.checkbox)
            .frame(maxWidth: .infinity, alignment: .leading)

            // Action Buttons
            HStack {
                Button("Cancel") {
                    isPresented = false
                }
                .keyboardShortcut(.cancelAction)

                Spacer()

                Button(action: placeAndSave) {
                    HStack {
                        Image(systemName: "signature")
                        Text("Place on Document")
                    }
                    .font(.system(size: 13, weight: .semibold))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .disabled(isPlaceDisabled)
            }
        }
        .padding(20)
        .frame(width: 550)
    }

    private var isPlaceDisabled: Bool {
        switch creationMode {
        case .type:
            let txt = selectedKind == .signature ? viewModel.signatureTextInput : viewModel.initialsTextInput
            return txt.trimmingCharacters(in: .whitespaces).isEmpty
        case .draw:
            return drawnLines.isEmpty && currentLine.isEmpty
        case .upload:
            return uploadedImage == nil
        }
    }

    // MARK: - 1. Type Mode
    private var typeModeView: some View {
        VStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text(selectedKind == .signature ? "Signer Full Name" : "Signer Initials (2-3 Letters)")
                    .font(.subheadline)
                    .fontWeight(.medium)

                if selectedKind == .signature {
                    TextField("Enter full name...", text: $viewModel.signatureTextInput)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 14))
                } else {
                    TextField("e.g. JS", text: $viewModel.initialsTextInput)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 14))
                }
            }

            // Preview Box
            VStack(spacing: 4) {
                Text("Live Cursive Preview")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)

                ZStack {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color(NSColor.controlBackgroundColor))
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(Color.secondary.opacity(0.2), lineWidth: 1)
                        )

                    let previewText = selectedKind == .signature
                        ? (viewModel.signatureTextInput.isEmpty ? "Your Signature" : viewModel.signatureTextInput)
                        : (viewModel.initialsTextInput.isEmpty ? "JS" : viewModel.initialsTextInput)

                    Text(previewText)
                        .font(signaturePreviewFont)
                        .italic(viewModel.signatureIsItalic)
                        .foregroundColor(viewModel.activeInkColor)
                        .padding(.horizontal, 16)
                }
                .frame(height: 90)
            }

            // Font & Styling Controls
            Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 8) {
                GridRow {
                    Text("Script Font:")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    Picker("", selection: $viewModel.signatureFontName) {
                        ForEach(signatureFonts, id: \.name) { font in
                            Text(font.label).tag(font.name)
                        }
                    }
                    .pickerStyle(.menu)
                }

                GridRow {
                    Text("Size (\(Int(viewModel.signatureFontSize))pt):")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    Slider(value: $viewModel.signatureFontSize, in: 18...64, step: 1)
                }

                GridRow {
                    Text("Styling:")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    HStack(spacing: 16) {
                        Toggle("Bold", isOn: $viewModel.signatureIsBold)
                        Toggle("Italic", isOn: $viewModel.signatureIsItalic)
                    }
                    .font(.caption)
                }
            }
        }
    }

    // MARK: - 2. Draw Mode
    private var drawModeView: some View {
        VStack(spacing: 8) {
            HStack {
                Text("Draw your \(selectedKind.rawValue.lowercased()) below:")
                    .font(.caption)
                    .foregroundColor(.secondary)
                Spacer()
                Button("Clear") {
                    drawnLines.removeAll()
                    currentLine.removeAll()
                }
                .buttonStyle(.borderless)
                .font(.caption)
            }

            Canvas { context, size in
                for line in drawnLines {
                    var path = Path()
                    guard let first = line.first else { continue }
                    path.move(to: first)
                    for pt in line.dropFirst() {
                        path.addLine(to: pt)
                    }
                    context.stroke(path, with: .color(viewModel.activeInkColor), lineWidth: 2.5)
                }
                if let first = currentLine.first {
                    var path = Path()
                    path.move(to: first)
                    for pt in currentLine.dropFirst() {
                        path.addLine(to: pt)
                    }
                    context.stroke(path, with: .color(viewModel.activeInkColor), lineWidth: 2.5)
                }
            }
            .frame(height: 140)
            .background(Color(NSColor.controlBackgroundColor))
            .cornerRadius(8)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Color.secondary.opacity(0.3), lineWidth: 1)
            )
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { val in
                        currentLine.append(val.location)
                    }
                    .onEnded { _ in
                        drawnLines.append(currentLine)
                        currentLine.removeAll()
                    }
            )
        }
    }

    // MARK: - 3. Upload Mode
    private var uploadModeView: some View {
        VStack(spacing: 12) {
            if let img = uploadedImage {
                Image(nsImage: img)
                    .resizable()
                    .scaledToFit()
                    .frame(height: 120)
                    .padding(8)
                    .background(Color(NSColor.controlBackgroundColor))
                    .cornerRadius(8)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(Color.secondary.opacity(0.3), lineWidth: 1)
                    )

                Button("Choose Another Image...") {
                    pickSignatureImage()
                }
                .buttonStyle(.bordered)
            } else {
                VStack(spacing: 8) {
                    Image(systemName: "photo.badge.plus")
                        .font(.system(size: 32))
                        .foregroundColor(.blue)

                    Text("Upload an image of your signature")
                        .font(.subheadline)
                        .fontWeight(.medium)

                    Text("Supports PNG with transparent background, JPEG, TIFF")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    Button("Select Image...") {
                        pickSignatureImage()
                    }
                    .buttonStyle(.borderedProminent)
                    .padding(.top, 4)
                }
                .frame(maxWidth: .infinity, minHeight: 140)
                .background(Color(NSColor.controlBackgroundColor))
                .cornerRadius(8)
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .strokeBorder(Color.secondary.opacity(0.3), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                )
            }
        }
    }

    private func pickSignatureImage() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.png, .jpeg, .tiff]
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url, let img = NSImage(contentsOf: url) {
            self.uploadedImage = img
        }
    }

    private func renderDrawnLinesToImageData(drawnLines: [[CGPoint]], strokeColor: NSColor) -> Data? {
        let allPoints = drawnLines.flatMap { $0 }
        guard !allPoints.isEmpty else { return nil }

        let minX = allPoints.map(\.x).min() ?? 0
        let maxX = allPoints.map(\.x).max() ?? 100
        let minY = allPoints.map(\.y).min() ?? 0
        let maxY = allPoints.map(\.y).max() ?? 100

        let padding: CGFloat = 10
        let w = max(60, (maxX - minX) + padding * 2)
        let h = max(36, (maxY - minY) + padding * 2)

        let image = NSImage(size: NSSize(width: w, height: h))
        image.lockFocus()

        guard let ctx = NSGraphicsContext.current?.cgContext else {
            image.unlockFocus()
            return nil
        }

        ctx.setStrokeColor(strokeColor.cgColor)
        ctx.setLineWidth(2.5)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)

        for line in drawnLines {
            guard let first = line.first else { continue }
            ctx.beginPath()
            let startX = first.x - minX + padding
            let startY = h - (first.y - minY + padding)
            ctx.move(to: CGPoint(x: startX, y: startY))

            for pt in line.dropFirst() {
                let x = pt.x - minX + padding
                let y = h - (pt.y - minY + padding)
                ctx.addLine(to: CGPoint(x: x, y: y))
            }
            ctx.strokePath()
        }

        image.unlockFocus()

        guard let tiff = image.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff),
              let png = rep.representation(using: .png, properties: [:]) else {
            return nil
        }
        return png
    }

    private func placeAndSave() {
        let pageSize = (viewModel.currentPageIndex < viewModel.pageSizes.count)
            ? viewModel.pageSizes[viewModel.currentPageIndex]
            : CGSize(width: 612, height: 792)
        let centerPoint = CGPoint(x: pageSize.width / 2.0, y: pageSize.height / 2.0)

        if selectedKind == .signature {
            if creationMode == .type {
                if saveForFuture {
                    viewModel.savedSignatureText = viewModel.signatureTextInput
                    viewModel.savedSignatureFont = viewModel.signatureFontName
                    viewModel.savedSignatureImageData = nil
                    UserDefaults.standard.set(viewModel.signatureTextInput, forKey: "saved_signature_text")
                    UserDefaults.standard.set(viewModel.signatureFontName, forKey: "saved_signature_font")
                    UserDefaults.standard.removeObject(forKey: "saved_signature_image_data")
                }
                viewModel.placeCurrentCursiveSignature(at: centerPoint)
            } else if creationMode == .draw {
                if let pngData = renderDrawnLinesToImageData(drawnLines: drawnLines, strokeColor: NSColor(viewModel.activeInkColor)) {
                    if saveForFuture {
                        viewModel.savedSignatureImageData = pngData
                        viewModel.savedSignatureText = ""
                        UserDefaults.standard.set(pngData, forKey: "saved_signature_image_data")
                        UserDefaults.standard.removeObject(forKey: "saved_signature_text")
                    }
                    viewModel.placeDrawnSignature(imageData: pngData, at: centerPoint)
                }
            } else if let img = uploadedImage,
                      let tiff = img.tiffRepresentation,
                      let rep = NSBitmapImageRep(data: tiff),
                      let pngData = rep.representation(using: .png, properties: [:]) {
                if saveForFuture {
                    viewModel.savedSignatureImageData = pngData
                    viewModel.savedSignatureText = ""
                    UserDefaults.standard.set(pngData, forKey: "saved_signature_image_data")
                    UserDefaults.standard.removeObject(forKey: "saved_signature_text")
                }
                viewModel.placeDrawnSignature(imageData: pngData, at: centerPoint)
            }
        } else {
            // Initials
            if creationMode == .type {
                let initials = viewModel.initialsTextInput.isEmpty ? "JS" : viewModel.initialsTextInput
                if saveForFuture {
                    viewModel.savedInitialsText = initials
                    viewModel.savedInitialsFont = viewModel.signatureFontName
                    UserDefaults.standard.set(initials, forKey: "saved_initials_text")
                    UserDefaults.standard.set(viewModel.signatureFontName, forKey: "saved_initials_font")
                }
                viewModel.placeCursiveInitials(at: centerPoint)
            } else if creationMode == .draw {
                if let pngData = renderDrawnLinesToImageData(drawnLines: drawnLines, strokeColor: NSColor(viewModel.activeInkColor)) {
                    viewModel.placeDrawnSignature(imageData: pngData, at: centerPoint, size: CGSize(width: 100, height: 50))
                }
            } else if let img = uploadedImage,
                      let tiff = img.tiffRepresentation,
                      let rep = NSBitmapImageRep(data: tiff),
                      let pngData = rep.representation(using: .png, properties: [:]) {
                viewModel.placeDrawnSignature(imageData: pngData, at: centerPoint, size: CGSize(width: 100, height: 50))
            }
        }

        isPresented = false
    }

    private var signaturePreviewFont: Font {
        var baseFont = Font.custom(viewModel.signatureFontName, size: viewModel.signatureFontSize)
        if viewModel.signatureIsBold {
            baseFont = baseFont.bold()
        }
        return baseFont
    }
}

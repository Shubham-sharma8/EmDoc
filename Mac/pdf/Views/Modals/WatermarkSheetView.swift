import SwiftUI
import AppKit
import PDFKit

public struct WatermarkSheetView: View {
    @ObservedObject var viewModel: DocumentViewModel
    @Binding var isPresented: Bool

    @State private var watermarkText: String = "CONFIDENTIAL"
    @State private var selectedFont: String = "Helvetica-Bold"
    @State private var fontSize: CGFloat = 54
    @State private var selectedColor: Color = .red
    @State private var rotationAngle: Double = -45
    @State private var opacity: Double = 0.25
    @State private var rangeSelection: String = "All"
    @State private var customRangeText: String = ""

    let presets = ["CONFIDENTIAL", "DRAFT", "COPY", "DO NOT COPY", "SAMPLE", "URGENT"]
    let availableFonts = ["Helvetica-Bold", "Arial-BoldMT", "Times-Bold", "Courier-Bold", "Impact"]
    let colorPalette: [Color] = [.red, .gray, .blue, .orange, .purple, .green]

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
                        Image(systemName: "water.waves")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(.accentColor)
                        Text("Add Watermark")
                            .font(.system(size: 16, weight: .bold))
                    }
                    Text("Apply angled security stamps and background text across document pages.")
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

            HStack(spacing: 28) {
                // Controls Column (Left)
                VStack(alignment: .leading, spacing: 16) {
                    // Presets
                    VStack(alignment: .leading, spacing: 6) {
                        Text("QUICK PRESETS")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(.secondary)

                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                            ForEach(0..<presets.count, id: \.self) { idx in
                                let preset = presets[idx]
                                Button(action: { watermarkText = preset }) {
                                    Text(preset)
                                        .font(.system(size: 10, weight: watermarkText == preset ? .bold : .regular))
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 5)
                                        .background(watermarkText == preset ? Color.accentColor.opacity(0.18) : Color.secondary.opacity(0.08))
                                        .foregroundColor(watermarkText == preset ? .accentColor : .primary)
                                        .cornerRadius(5)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    // Watermark Text Input
                    VStack(alignment: .leading, spacing: 4) {
                        Text("WATERMARK TEXT")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(.secondary)

                        TextField("Watermark text", text: $watermarkText)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 12))
                    }

                    // Rotation Angle
                    VStack(alignment: .leading, spacing: 6) {
                        Text("ROTATION ANGLE")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(.secondary)

                        Picker("", selection: $rotationAngle) {
                            Text("-45° (Diagonal)").tag(-45.0)
                            Text("0° (Horizontal)").tag(0.0)
                            Text("45° (Inverted)").tag(45.0)
                            Text("90° (Vertical)").tag(90.0)
                        }
                        .pickerStyle(.segmented)
                    }

                    // Font, Size & Opacity
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 16) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("FONT")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundColor(.secondary)
                                Picker("", selection: $selectedFont) {
                                    ForEach(availableFonts, id: \.self) { f in
                                        Text(f).tag(f)
                                    }
                                }
                                .pickerStyle(.menu)
                                .frame(width: 140)
                            }

                            VStack(alignment: .leading, spacing: 4) {
                                Text("SIZE: \(Int(fontSize)) PT")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundColor(.secondary)
                                Slider(value: $fontSize, in: 24...84, step: 2)
                                    .frame(width: 120)
                            }
                        }

                        HStack(spacing: 16) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("OPACITY: \(Int(opacity * 100))%")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundColor(.secondary)
                                Slider(value: $opacity, in: 0.10...0.90, step: 0.05)
                                    .frame(width: 140)
                            }

                            VStack(alignment: .leading, spacing: 4) {
                                Text("COLOR")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundColor(.secondary)
                                HStack(spacing: 6) {
                                    ForEach(0..<colorPalette.count, id: \.self) { idx in
                                        let c = colorPalette[idx]
                                        Circle()
                                            .fill(c)
                                            .frame(width: 18, height: 18)
                                            .overlay(
                                                Circle()
                                                    .stroke(Color.primary, lineWidth: selectedColor == c ? 2 : 0)
                                            )
                                            .onTapGesture {
                                                selectedColor = c
                                            }
                                    }
                                    CustomColorWheelButton(selection: $selectedColor)
                                }
                            }
                        }
                    }

                    // Page Range
                    VStack(alignment: .leading, spacing: 6) {
                        Text("PAGE RANGE")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(.secondary)

                        HStack(spacing: 12) {
                            Picker("", selection: $rangeSelection) {
                                Text("All Pages").tag("All")
                                Text("Current Page Only").tag("Current")
                                Text("Custom Range").tag("Custom")
                            }
                            .pickerStyle(.segmented)
                            .frame(minWidth: 290, maxWidth: .infinity)

                            if rangeSelection == "Custom" {
                                TextField("1-3, 5", text: $customRangeText)
                                    .textFieldStyle(.roundedBorder)
                                    .frame(width: 80)
                            }
                        }
                    }
                }
                .frame(width: 410)
                .padding(.leading, 8)

                // Live Preview Column (Right)
                VStack(spacing: 8) {
                    Text("LIVE PREVIEW")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.secondary)

                    ZStack {
                        // Simulated Page Canvas
                        RoundedRectangle(cornerRadius: 6)
                            .fill(Color.white)
                            .shadow(color: Color.black.opacity(0.12), radius: 6, x: 0, y: 3)
                            .frame(width: 170, height: 220)
                            .overlay(
                                RoundedRectangle(cornerRadius: 6)
                                    .stroke(Color.secondary.opacity(0.2), lineWidth: 1)
                            )

                        // Sample Document Text Lines
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(0..<10, id: \.self) { _ in
                                RoundedRectangle(cornerRadius: 2)
                                    .fill(Color.secondary.opacity(0.12))
                                    .frame(width: CGFloat.random(in: 90...135), height: 5)
                            }
                        }
                        .frame(width: 150)

                        // Angled Watermark Over Page
                        Text(watermarkText)
                            .font(.custom(selectedFont, size: fontSize * 0.35))
                            .foregroundColor(selectedColor.opacity(opacity))
                            .rotationEffect(.degrees(rotationAngle))
                            .lineLimit(1)
                            .frame(width: 160)
                    }
                    .frame(width: 190, height: 240)
                    .background(Color.secondary.opacity(0.04))
                    .cornerRadius(8)
                }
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

                Button(action: {
                    viewModel.startDraggableWatermark(
                        text: watermarkText,
                        fontName: selectedFont,
                        fontSize: fontSize,
                        rotationAngle: rotationAngle,
                        color: selectedColor,
                        opacity: opacity
                    )
                    isPresented = false
                }) {
                    HStack(spacing: 5) {
                        Image(systemName: "hand.point.up.left.and.text")
                        Text("Add Draggable on Canvas")
                    }
                }
                .buttonStyle(.bordered)

                Button("Apply to Document") {
                    apply()
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.regular)
                .keyboardShortcut(.defaultAction)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
        }
        .frame(width: 720, height: 580)
    }

    private func apply() {
        let range: WatermarkPageRange
        switch rangeSelection {
        case "Current":
            range = .current
        case "Custom":
            range = .custom(range: customRangeText)
        default:
            range = .all
        }

        let config = WatermarkConfiguration(
            text: watermarkText,
            fontName: selectedFont,
            fontSize: fontSize,
            fontColor: selectedColor,
            rotationAngleDegrees: rotationAngle,
            opacity: opacity,
            isUnderContent: false,
            pageRange: range
        )

        viewModel.applyWatermark(config: config)
        isPresented = false
    }
}

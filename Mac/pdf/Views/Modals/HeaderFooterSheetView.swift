import SwiftUI
import AppKit
import PDFKit

public enum HeaderFooterSlot: String, CaseIterable, Identifiable {
    case headerLeft = "Header Left"
    case headerCenter = "Header Center"
    case headerRight = "Header Right"
    case footerLeft = "Footer Left"
    case footerCenter = "Footer Center"
    case footerRight = "Footer Right"

    public var id: String { rawValue }
}

public struct HeaderFooterSheetView: View {
    @ObservedObject var viewModel: DocumentViewModel
    @Binding var isPresented: Bool

    // Directive 8: Nothing should be by default
    @State private var headerLeft: String = ""
    @State private var headerCenter: String = ""
    @State private var headerRight: String = ""

    @State private var footerLeft: String = ""
    @State private var footerCenter: String = ""
    @State private var footerRight: String = ""

    // Active insertion slot
    @State private var activeSlot: HeaderFooterSlot = .headerLeft
    @FocusState private var focusedSlot: HeaderFooterSlot?

    // Margins (moveable interactively in live view)
    @State private var topMargin: CGFloat = 24
    @State private var bottomMargin: CGFloat = 24
    @State private var sideMargin: CGFloat = 36

    @State private var selectedFont: String = "Helvetica"
    @State private var fontSize: CGFloat = 10

    @State private var rangeSelection: String = "All"
    @State private var customRangeText: String = ""
    @State private var startPageNumber: Int = 1

    let availableFonts = ["Helvetica", "Helvetica-Bold", "Times-Roman", "Times-Bold", "Courier", "Courier-Bold", "ArialMT", "Georgia"]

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
                        Image(systemName: "rectangle.split.1x2")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(.accentColor)
                        Text("Add Header and Footer")
                            .font(.system(size: 16, weight: .bold))
                    }
                    Text("Place headers, page numbers, and custom metadata interactively with real-time live preview.")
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
            .padding(.top, 18)
            .padding(.bottom, 12)

            Divider()

            HStack(spacing: 0) {
                // Controls Column
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        // Dynamic Macro Insert Row into whichever field is focused / active
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Image(systemName: "cursorarrow.rays")
                                    .font(.system(size: 11))
                                    .foregroundColor(.accentColor)
                                Text("INSERTING MACRO INTO:")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundColor(.secondary)

                                Text(activeSlot.rawValue)
                                    .font(.system(size: 10, weight: .bold))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(Color.accentColor.opacity(0.15))
                                    .foregroundColor(.accentColor)
                                    .cornerRadius(4)

                                Spacer()
                            }

                            // Clean 2-row macro buttons layout preventing word-wrapping
                            VStack(alignment: .leading, spacing: 6) {
                                HStack(spacing: 6) {
                                    macroButton(title: "Page Number", macro: "<<Page>>")
                                    macroButton(title: "Total Pages", macro: "<<Pages>>")
                                    macroButton(title: "Page 1 of N", macro: "<<PageOfPages>>")
                                    macroButton(title: "Date", macro: "<<Date>>")
                                }

                                HStack(spacing: 6) {
                                    macroButton(title: "Doc Title", macro: "<<Title>>")
                                    macroButton(title: "Author", macro: "<<Author>>")

                                    Menu {
                                        Button("Long Date (e.g. September 5, 2026)") {
                                            insertMacro("<<LongDate>>")
                                        }
                                        Button("Current Time (e.g. 14:30)") {
                                            insertMacro("<<Time>>")
                                        }
                                        Button("File Name") {
                                            insertMacro("<<FileName>>")
                                        }
                                        Divider()
                                        Button("CONFIDENTIAL Notice") {
                                            insertMacro("<<Confidential>>")
                                        }
                                        Button("DRAFT Watermark Text") {
                                            insertMacro("<<Draft>>")
                                        }
                                        Button("ISO 8601 Timestamp") {
                                            insertMacro("<<ISO8601>>")
                                        }
                                    } label: {
                                        HStack(spacing: 4) {
                                            Text("More Macros")
                                                .font(.system(size: 10, weight: .semibold))
                                                .lineLimit(1)
                                            Image(systemName: "chevron.down")
                                                .font(.system(size: 8, weight: .bold))
                                        }
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(Color.secondary.opacity(0.12))
                                        .foregroundColor(.primary)
                                        .cornerRadius(4)
                                    }
                                    .menuStyle(.borderlessButton)
                                    .fixedSize(horizontal: true, vertical: false)
                                }
                            }
                        }

                        // Headers Box with click-to-activate slot
                        VStack(alignment: .leading, spacing: 8) {
                            Text("HEADER POSITIONS")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(.primary)

                            HStack(spacing: 10) {
                                slotInputField(title: "Left", slot: .headerLeft, text: $headerLeft, placeholder: "Header Left")
                                slotInputField(title: "Center", slot: .headerCenter, text: $headerCenter, placeholder: "Header Center")
                                slotInputField(title: "Right", slot: .headerRight, text: $headerRight, placeholder: "Header Right")
                            }
                        }
                        .padding(12)
                        .background(Color.secondary.opacity(0.04))
                        .cornerRadius(8)

                        // Footers Box with click-to-activate slot
                        VStack(alignment: .leading, spacing: 8) {
                            Text("FOOTER POSITIONS")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(.primary)

                            HStack(spacing: 10) {
                                slotInputField(title: "Left", slot: .footerLeft, text: $footerLeft, placeholder: "Footer Left")
                                slotInputField(title: "Center", slot: .footerCenter, text: $footerCenter, placeholder: "Footer Center")
                                slotInputField(title: "Right", slot: .footerRight, text: $footerRight, placeholder: "Footer Right")
                            }
                        }
                        .padding(12)
                        .background(Color.secondary.opacity(0.04))
                        .cornerRadius(8)

                        // Interactive Moveable Margin Sliders
                        VStack(alignment: .leading, spacing: 8) {
                            Text("MOVEABLE MARGINS (POINTS)")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(.primary)

                            HStack(spacing: 16) {
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        Text("Top:").font(.system(size: 10)).foregroundColor(.secondary)
                                        Text("\(Int(topMargin)) pt").font(.system(size: 10, weight: .bold))
                                    }
                                    Slider(value: $topMargin, in: 8...80, step: 2)
                                }

                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        Text("Bottom:").font(.system(size: 10)).foregroundColor(.secondary)
                                        Text("\(Int(bottomMargin)) pt").font(.system(size: 10, weight: .bold))
                                    }
                                    Slider(value: $bottomMargin, in: 8...80, step: 2)
                                }

                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        Text("Sides:").font(.system(size: 10)).foregroundColor(.secondary)
                                        Text("\(Int(sideMargin)) pt").font(.system(size: 10, weight: .bold))
                                    }
                                    Slider(value: $sideMargin, in: 12...100, step: 2)
                                }
                            }
                        }
                        .padding(12)
                        .background(Color.secondary.opacity(0.04))
                        .cornerRadius(8)

                        // Font & Page Range Options
                        HStack(spacing: 16) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Font").font(.system(size: 10, weight: .medium)).foregroundColor(.secondary)
                                Picker("", selection: $selectedFont) {
                                    ForEach(availableFonts, id: \.self) { f in Text(f).tag(f) }
                                }
                                .pickerStyle(.menu)
                            }

                            VStack(alignment: .leading, spacing: 4) {
                                Text("Size").font(.system(size: 10, weight: .medium)).foregroundColor(.secondary)
                                Picker("", selection: $fontSize) {
                                    ForEach([8, 9, 10, 11, 12, 14, 16], id: \.self) { s in Text("\(s) pt").tag(CGFloat(s)) }
                                }
                                .pickerStyle(.menu)
                                .frame(width: 80)
                            }

                            VStack(alignment: .leading, spacing: 4) {
                                Text("Apply To").font(.system(size: 10, weight: .medium)).foregroundColor(.secondary)
                                Picker("", selection: $rangeSelection) {
                                    Text("All Pages").tag("All")
                                    Text("Even Pages Only").tag("Even")
                                    Text("Odd Pages Only").tag("Odd")
                                    Text("Page Range").tag("Range")
                                }
                                .pickerStyle(.menu)
                            }
                        }
                    }
                    .padding(20)
                }
                .frame(width: 440)

                Divider()

                // Live Visual Interactive Preview (Directive 8)
                VStack(spacing: 8) {
                    HStack {
                        Text("LIVE PREVIEW (PAGE \(viewModel.currentPageIndex + 1))")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(.secondary)
                        Spacer()
                        Text("Interactive Drag Margins")
                            .font(.system(size: 9))
                            .foregroundColor(.secondary)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 14)

                    // Page Canvas Simulation
                    ZStack {
                        RoundedRectangle(cornerRadius: 6)
                            .fill(Color.white)
                            .shadow(color: Color.black.opacity(0.12), radius: 6, x: 0, y: 2)
                            .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.secondary.opacity(0.2), lineWidth: 1))

                        VStack(spacing: 0) {
                            // Moveable Header Box
                            VStack(spacing: 2) {
                                HStack(spacing: 4) {
                                    Text(previewText(headerLeft))
                                        .font(.system(size: 8))
                                        .foregroundColor(.black)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                    Text(previewText(headerCenter))
                                        .font(.system(size: 8))
                                        .foregroundColor(.black)
                                        .frame(maxWidth: .infinity, alignment: .center)
                                    Text(previewText(headerRight))
                                        .font(.system(size: 8))
                                        .foregroundColor(.black)
                                        .frame(maxWidth: .infinity, alignment: .trailing)
                                }
                                .padding(.horizontal, sideMargin * 0.4)
                                .padding(.top, topMargin * 0.5)

                                Rectangle()
                                    .strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [3, 2]))
                                    .foregroundColor(activeSlot.rawValue.contains("Header") ? .blue : .gray.opacity(0.4))
                                    .frame(height: 1)
                            }

                            Spacer()

                            // Simulated Page Body Area
                            VStack(spacing: 6) {
                                ForEach(0..<8, id: \.self) { _ in
                                    RoundedRectangle(cornerRadius: 2)
                                        .fill(Color.gray.opacity(0.12))
                                        .frame(height: 5)
                                }
                            }
                            .padding(.horizontal, 24)

                            Spacer()

                            // Moveable Footer Box
                            VStack(spacing: 2) {
                                Rectangle()
                                    .strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [3, 2]))
                                    .foregroundColor(activeSlot.rawValue.contains("Footer") ? .blue : .gray.opacity(0.4))
                                    .frame(height: 1)

                                HStack(spacing: 4) {
                                    Text(previewText(footerLeft))
                                        .font(.system(size: 8))
                                        .foregroundColor(.black)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                    Text(previewText(footerCenter))
                                        .font(.system(size: 8))
                                        .foregroundColor(.black)
                                        .frame(maxWidth: .infinity, alignment: .center)
                                    Text(previewText(footerRight))
                                        .font(.system(size: 8))
                                        .foregroundColor(.black)
                                        .frame(maxWidth: .infinity, alignment: .trailing)
                                }
                                .padding(.horizontal, sideMargin * 0.4)
                                .padding(.bottom, bottomMargin * 0.5)
                            }
                        }
                    }
                    .frame(width: 250, height: 330)
                    .padding(14)
                }
                .frame(maxWidth: .infinity)
                .background(Color(NSColor.windowBackgroundColor).opacity(0.5))
            }

            Divider()

            // Footer Actions
            HStack {
                Button("Clear All") {
                    headerLeft = ""
                    headerCenter = ""
                    headerRight = ""
                    footerLeft = ""
                    footerCenter = ""
                    footerRight = ""
                }
                .buttonStyle(.plain)
                .foregroundColor(.secondary)

                Spacer()

                Button("Cancel") {
                    isPresented = false
                }
                .keyboardShortcut(.cancelAction)

                Button("Apply Header & Footer") {
                    apply()
                    isPresented = false
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 14)
        }
        .frame(width: 760, height: 530)
    }

    @ViewBuilder
    private func slotInputField(title: String, slot: HeaderFooterSlot, text: Binding<String>, placeholder: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(title)
                    .font(.system(size: 10, weight: activeSlot == slot ? .bold : .medium))
                    .foregroundColor(activeSlot == slot ? .accentColor : .secondary)
                if activeSlot == slot {
                    Circle()
                        .fill(Color.accentColor)
                        .frame(width: 5, height: 5)
                }

                Spacer()

                Menu {
                    Button("Page Number (<<Page>>)") { activeSlot = slot; insertMacro("<<Page>>") }
                    Button("Total Pages (<<Pages>>)") { activeSlot = slot; insertMacro("<<Pages>>") }
                    Button("Page 1 of N (<<PageOfPages>>)") { activeSlot = slot; insertMacro("<<PageOfPages>>") }
                    Button("Short Date (<<Date>>)") { activeSlot = slot; insertMacro("<<Date>>") }
                    Button("Long Date (<<LongDate>>)") { activeSlot = slot; insertMacro("<<LongDate>>") }
                    Button("Current Time (<<Time>>)") { activeSlot = slot; insertMacro("<<Time>>") }
                    Button("Document Title (<<Title>>)") { activeSlot = slot; insertMacro("<<Title>>") }
                    Button("Author Name (<<Author>>)") { activeSlot = slot; insertMacro("<<Author>>") }
                    Button("File Name (<<FileName>>)") { activeSlot = slot; insertMacro("<<FileName>>") }
                    Divider()
                    Button("CONFIDENTIAL (<<Confidential>>)") { activeSlot = slot; insertMacro("<<Confidential>>") }
                    Button("DRAFT (<<Draft>>)") { activeSlot = slot; insertMacro("<<Draft>>") }
                    Button("ISO 8601 Timestamp (<<ISO8601>>)") { activeSlot = slot; insertMacro("<<ISO8601>>") }
                } label: {
                    HStack(spacing: 2) {
                        Image(systemName: "plus")
                            .font(.system(size: 8, weight: .bold))
                        Text("Macro")
                            .font(.system(size: 9))
                    }
                    .foregroundColor(.secondary)
                }
                .menuStyle(.borderlessButton)
            }

            TextField(placeholder, text: text)
                .textFieldStyle(.roundedBorder)
                .font(.system(size: 11))
                .focused($focusedSlot, equals: slot)
                .onChange(of: focusedSlot) { _, newSlot in
                    if let s = newSlot {
                        activeSlot = s
                    }
                }
                .onTapGesture {
                    activeSlot = slot
                    focusedSlot = slot
                }
        }
    }

    private func insertMacro(_ macro: String) {
        switch activeSlot {
        case .headerLeft:
            headerLeft = headerLeft.isEmpty ? macro : "\(headerLeft) \(macro)"
        case .headerCenter:
            headerCenter = headerCenter.isEmpty ? macro : "\(headerCenter) \(macro)"
        case .headerRight:
            headerRight = headerRight.isEmpty ? macro : "\(headerRight) \(macro)"
        case .footerLeft:
            footerLeft = footerLeft.isEmpty ? macro : "\(footerLeft) \(macro)"
        case .footerCenter:
            footerCenter = footerCenter.isEmpty ? macro : "\(footerCenter) \(macro)"
        case .footerRight:
            footerRight = footerRight.isEmpty ? macro : "\(footerRight) \(macro)"
        }
    }

    private func macroButton(title: String, macro: String) -> some View {
        Button(action: {
            insertMacro(macro)
        }) {
            HStack(spacing: 4) {
                Image(systemName: "plus.circle")
                    .font(.system(size: 10))
                Text(title)
                    .font(.system(size: 10, weight: .medium))
                    .lineLimit(1)
            }
            .padding(.horizontal, 7)
            .padding(.vertical, 4)
            .background(Color.accentColor.opacity(0.1))
            .foregroundColor(.accentColor)
            .cornerRadius(4)
        }
        .buttonStyle(.plain)
        .fixedSize(horizontal: true, vertical: false)
        .help(Text(verbatim: "Insert \(macro) into \(activeSlot.rawValue)"))
    }

    private func previewText(_ raw: String) -> String {
        let p = "\(viewModel.currentPageIndex + 1)"
        let total = "\(max(1, viewModel.pageCount))"
        let date = Date().formatted(date: .numeric, time: .omitted)
        let longDate = Date().formatted(date: .long, time: .omitted)
        let time = Date().formatted(date: .omitted, time: .shortened)
        let title = viewModel.documentTitle
        let author = NSFullUserName().isEmpty ? "EmDoc Author" : NSFullUserName()
        let fileName = viewModel.currentUrl?.lastPathComponent ?? "Document.pdf"
        let iso = ISO8601DateFormatter().string(from: Date())

        return raw
            .replacingOccurrences(of: "<<PageOfPages>>", with: "Page \(p) of \(total)")
            .replacingOccurrences(of: "<<Page>>", with: p)
            .replacingOccurrences(of: "<<Pages>>", with: total)
            .replacingOccurrences(of: "<<Date>>", with: date)
            .replacingOccurrences(of: "<<LongDate>>", with: longDate)
            .replacingOccurrences(of: "<<Time>>", with: time)
            .replacingOccurrences(of: "<<Title>>", with: title)
            .replacingOccurrences(of: "<<Author>>", with: author)
            .replacingOccurrences(of: "<<FileName>>", with: fileName)
            .replacingOccurrences(of: "<<Confidential>>", with: "CONFIDENTIAL")
            .replacingOccurrences(of: "<<Draft>>", with: "DRAFT")
            .replacingOccurrences(of: "<<ISO8601>>", with: iso)
    }

    private func apply() {
        let range: HeaderFooterPageRange
        switch rangeSelection {
        case "Even": range = .evenOnly
        case "Odd": range = .oddOnly
        case "Range": range = .custom(range: customRangeText)
        default: range = .all
        }

        let config = HeaderFooterConfiguration(
            headerLeft: headerLeft,
            headerCenter: headerCenter,
            headerRight: headerRight,
            footerLeft: footerLeft,
            footerCenter: footerCenter,
            footerRight: footerRight,
            fontName: selectedFont,
            fontSize: fontSize,
            topMargin: topMargin,
            bottomMargin: bottomMargin,
            sideMargin: sideMargin,
            pageRange: range,
            startPageNumber: startPageNumber
        )
        viewModel.applyHeaderFooter(config: config)
    }

    private func parseCustomRange(_ text: String, maxPages: Int) -> [Int] {
        var result = Set<Int>()
        let parts = text.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }

        for part in parts {
            if part.contains("-") {
                let rangeComponents = part.split(separator: "-").map { $0.trimmingCharacters(in: .whitespaces) }
                if rangeComponents.count == 2,
                   let start = Int(rangeComponents[0]),
                   let end = Int(rangeComponents[1]) {
                    let s = max(1, min(start, end))
                    let e = min(maxPages, max(start, end))
                    if s <= e {
                        for p in s...e {
                            result.insert(p - 1)
                        }
                    }
                }
            } else if let p = Int(part), p >= 1 && p <= maxPages {
                result.insert(p - 1)
            }
        }
        return Array(result).sorted()
    }
}

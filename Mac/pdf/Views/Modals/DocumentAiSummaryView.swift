import SwiftUI
import AppKit
import PDFKit

public struct DocumentAiSummaryView: View {
    @ObservedObject var viewModel: DocumentViewModel
    @Binding var isPresented: Bool
    @State private var summaryData: DocumentSummaryData?
    @State private var searchQuery: String = ""
    @State private var searchResults: [String] = []

    public init(viewModel: DocumentViewModel, isPresented: Binding<Bool>) {
        self.viewModel = viewModel
        self._isPresented = isPresented
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack(spacing: 12) {
                Image(systemName: "sparkles")
                    .font(.system(size: 24))
                    .foregroundColor(.purple)

                VStack(alignment: .leading, spacing: 2) {
                    Text("AI Document Intelligence")
                        .font(.title3)
                        .fontWeight(.bold)
                    Text("100% On-Device Natural Language Analysis & Executive Summary.")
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

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    // Document Analytics KPI Grid
                    if let data = summaryData {
                        HStack(spacing: 12) {
                            kpiCard(title: "WORD COUNT", value: "\(data.totalWords)", icon: "text.word.spacing")
                            kpiCard(title: "READING TIME", value: "\(data.readingTimeMinutes) min", icon: "clock")
                            kpiCard(title: "LANGUAGE", value: data.language, icon: "globe")
                            kpiCard(title: "COMPLEXITY", value: data.readabilityScore, icon: "chart.bar.xaxis")
                        }

                        // Executive Summary Section
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Image(systemName: "list.bullet.rectangle.portrait.fill")
                                    .foregroundColor(.accentColor)
                                Text("EXECUTIVE TAKEAWAYS")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundColor(.secondary)
                            }

                            VStack(alignment: .leading, spacing: 8) {
                                ForEach(Array(data.keyBulletPoints.enumerated()), id: \.offset) { idx, point in
                                    HStack(alignment: .top, spacing: 8) {
                                        Text("•")
                                            .foregroundColor(.accentColor)
                                            .fontWeight(.bold)
                                        Text(point)
                                            .font(.system(size: 12))
                                            .foregroundColor(.primary)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                }
                            }
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color(NSColor.controlBackgroundColor))
                            .cornerRadius(10)
                        }

                        // Quick Concept Search
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Image(systemName: "magnifyingglass")
                                    .foregroundColor(.accentColor)
                                Text("INSTANT DOCUMENT SEARCH & EXTRACTION")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundColor(.secondary)
                            }

                            HStack {
                                TextField("Ask or search concepts (e.g. date, agreement, party)...", text: $searchQuery)
                                    .textFieldStyle(.roundedBorder)
                                    .onSubmit(performSearch)

                                Button("Search", action: performSearch)
                                    .buttonStyle(.borderedProminent)
                            }

                            if !searchResults.isEmpty {
                                VStack(alignment: .leading, spacing: 6) {
                                    ForEach(searchResults.prefix(4), id: \.self) { res in
                                        Text(res)
                                            .font(.system(size: 11))
                                            .foregroundColor(.secondary)
                                            .padding(6)
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                            .background(Color.yellow.opacity(0.12))
                                            .cornerRadius(6)
                                    }
                                }
                            }
                        }
                    } else {
                        VStack(spacing: 12) {
                            ProgressView()
                            Text("Analyzing document structure...")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .frame(maxWidth: .infinity, minHeight: 180)
                    }

                    // Air-Gapped Privacy Guarantee Banner
                    HStack(spacing: 8) {
                        Image(systemName: "lock.shield.fill")
                            .foregroundColor(.green)
                        Text("Strict Air-Gapped Privacy: All textual analysis runs on Apple Neural Engine / CPU without cloud transmission.")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                    .padding(.top, 6)
                }
                .padding(20)
            }

            Divider()

            // Footer
            HStack {
                Button("Done") {
                    isPresented = false
                }
                .keyboardShortcut(.defaultAction)

                Spacer()

                Button("Copy Summary to Clipboard") {
                    copySummaryToClipboard()
                }
                .buttonStyle(.bordered)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
        .frame(width: 560, height: 500)
        .onAppear(perform: loadSummary)
    }

    private func kpiCard(title: String, value: String, icon: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: icon)
                    .font(.system(size: 11))
                    .foregroundColor(.accentColor)
                Text(title)
                    .font(.system(size: 9, weight: .bold))
                    .foregroundColor(.secondary)
            }
            Text(value)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(.primary)
                .lineLimit(1)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(NSColor.controlBackgroundColor))
        .cornerRadius(8)
    }

    private func loadSummary() {
        Task { @MainActor in
            self.summaryData = viewModel.generateExecutiveSummary()
        }
    }

    private func performSearch() {
        guard !searchQuery.trimmingCharacters(in: .whitespaces).isEmpty,
              let doc = viewModel.pdfKitDoc else { return }

        let matches = doc.findString(searchQuery, withOptions: [.caseInsensitive])
        searchResults = matches.compactMap { sel in
            sel.string?.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if searchResults.isEmpty {
            searchResults = ["No matching occurrences found for '\(searchQuery)'."]
        }
    }

    private func copySummaryToClipboard() {
        guard let data = summaryData else { return }
        var report = "Document Summary: \(data.title)\n"
        report += "Words: \(data.totalWords) | Pages: \(data.totalPages) | Reading Time: \(data.readingTimeMinutes) min\n\n"
        report += "Executive Takeaways:\n"
        for p in data.keyBulletPoints {
            report += "• \(p)\n"
        }
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(report, forType: .string)
        viewModel.saveStatusMessage = "Summary copied to clipboard."
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
            self.viewModel.saveStatusMessage = nil
        }
    }
}

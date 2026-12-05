import SwiftUI
import AppKit
import PDFKit
import UniformTypeIdentifiers

// MARK: - 1. Smart PII Pattern Search & Redact + Exemption Codes Studio

public struct SmartPiiRedactionSheetView: View {
    @ObservedObject public var viewModel: DocumentViewModel
    @Binding public var isPresented: Bool

    @State private var selectedCategories: Set<PiiPatternCategory> = [.email, .phone, .ssn, .creditCard]
    @State private var customRegex: String = ""
    @State private var exemptionCode: RedactionExemptionCode = .redacted
    @State private var detectedMatches: [PiiDetectedMatch] = []
    @State private var fauxFindings: [FauxRedactionFinding] = []
    @State private var hasScanned: Bool = false

    public init(viewModel: DocumentViewModel, isPresented: Binding<Bool>) {
        self.viewModel = viewModel
        self._isPresented = isPresented
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: "eye.trianglebadge.exclamationmark.fill")
                    .font(.system(size: 20))
                    .foregroundColor(.pink)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Smart PII Pattern Redaction & Compliance Scanner")
                        .font(.headline)
                    Text("Automatically locate SSNs, payment cards, emails, phones, IBANs, or custom patterns and apply FOIA/GDPR/HIPAA exemption codes.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                Spacer()
            }

            Divider()

            HStack(alignment: .top, spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("SENSITIVE PATTERNS TO DETECT")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.secondary)

                    ForEach(PiiPatternCategory.allCases) { cat in
                        Toggle(isOn: Binding(
                            get: { selectedCategories.contains(cat) },
                            set: { on in
                                if on { selectedCategories.insert(cat) }
                                else { selectedCategories.remove(cat) }
                            }
                        )) {
                            Text(cat.rawValue)
                                .font(.system(size: 11.5))
                        }
                        .toggleStyle(.checkbox)
                    }
                }
                .frame(width: 230, alignment: .leading)

                VStack(alignment: .leading, spacing: 10) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Custom Regex / Keyword Pattern (Optional):")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        TextField("e.g. ACCT-[0-9]{6} or Project Orion", text: $customRegex)
                            .textFieldStyle(.roundedBorder)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Exemption Overlay Code:")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Picker("", selection: $exemptionCode) {
                            ForEach(RedactionExemptionCode.allCases) { code in
                                Text(code.rawValue).tag(code)
                            }
                        }
                        .labelsHidden()
                    }

                    Button(action: runScan) {
                        Label("Scan Entire Document (\(viewModel.pageCount) Pages)", systemImage: "magnifyingglass")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.blue)
                }
            }

            if !fauxFindings.isEmpty {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.shield.fill")
                        .foregroundColor(.orange)
                    Text("Security Warning: \(fauxFindings.count) unburned redaction box(es) currently have extractable text underneath. Use 'Burn-In Export' to permanently sanitize.")
                        .font(.system(size: 11))
                        .foregroundColor(.orange)
                }
                .padding(8)
                .background(Color.orange.opacity(0.12))
                .cornerRadius(6)
            }

            if hasScanned {
                VStack(alignment: .leading, spacing: 6) {
                    Text("DETECTED MATCHES (\(detectedMatches.count))")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.secondary)

                    if detectedMatches.isEmpty {
                        Text("No matching sensitive PII patterns found across \(viewModel.pageCount) page(s).")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.vertical, 18)
                    } else {
                        ScrollView {
                            VStack(spacing: 4) {
                                ForEach(detectedMatches) { m in
                                    HStack {
                                        Text("p.\(m.pageIndex + 1)")
                                            .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                                            .frame(width: 38, alignment: .leading)
                                        Text(m.category)
                                            .font(.system(size: 10.5, weight: .semibold))
                                            .foregroundColor(.pink)
                                            .frame(width: 145, alignment: .leading)
                                        Text(m.matchedText)
                                            .font(.system(size: 11, design: .monospaced))
                                            .lineLimit(1)
                                        Spacer()
                                    }
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(Color(NSColor.controlBackgroundColor))
                                    .cornerRadius(5)
                                }
                            }
                        }
                        .frame(height: 130)
                    }
                }
            }

            Divider()

            HStack {
                Button("Close") { isPresented = false }
                Spacer()
                Button("Verify & Burn-In Redacted Copy…") {
                    isPresented = false
                    viewModel.showRedactionAuditSheet = true
                }
                .buttonStyle(.bordered)

                Button("Mark All (\(detectedMatches.count)) for Redaction") {
                    _ = viewModel.applyPiiRedactions(matches: detectedMatches, exemptionCode: exemptionCode)
                    fauxFindings = viewModel.auditFauxRedactions()
                    isPresented = false
                }
                .buttonStyle(.borderedProminent)
                .tint(.pink)
                .disabled(detectedMatches.isEmpty)
            }
        }
        .padding(20)
        .frame(width: 600)
        .onAppear {
            fauxFindings = viewModel.auditFauxRedactions()
        }
    }

    private func runScan() {
        detectedMatches = viewModel.scanForSensitivePii(categories: selectedCategories, customRegex: customRegex)
        fauxFindings = viewModel.auditFauxRedactions()
        hasScanned = true
    }
}

// MARK: - 2. Cryptographic X.509 / PKCS#12 Digital Signature & Verification Studio

public struct DigitalCertificateSignSheetView: View {
    @ObservedObject public var viewModel: DocumentViewModel
    @Binding public var isPresented: Bool

    @State private var tab: Int = 0
    @State private var signerName: String = NSFullUserName().isEmpty ? "Authorized Signatory" : NSFullUserName()
    @State private var organization: String = "Enterprise Operations"
    @State private var email: String = "compliance@enterprise.local"
    @State private var reason: String = "I approve this document"
    @State private var location: String = "Corporate Headquarters"
    @State private var placeVisibleSeal: Bool = true
    @State private var pkcs12Subject: String? = nil
    @State private var pkcs12Status: String? = nil
    @State private var verifiedList: [EnterpriseSignatureRecord] = []

    public init(viewModel: DocumentViewModel, isPresented: Binding<Bool>) {
        self.viewModel = viewModel
        self._isPresented = isPresented
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: "checkmark.seal.text.page.fill")
                    .font(.system(size: 20))
                    .foregroundColor(.blue)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Cryptographic Digital Signatures (X.509 / PKCS#12 / ECDSA-P256)")
                        .font(.headline)
                    Text("Sign documents with cryptographic SHA-256 digests or verify digital signature integrity offline.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                Spacer()
            }

            Picker("", selection: $tab) {
                Text("Sign Document").tag(0)
                Text("Verify Signatures (\(verifiedList.count))").tag(1)
            }
            .pickerStyle(.segmented)

            Divider()

            if tab == 0 {
                Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 8) {
                    GridRow {
                        Text("Signer Common Name:").font(.caption).foregroundColor(.secondary)
                        TextField("Full Name", text: $signerName).textFieldStyle(.roundedBorder)
                    }
                    GridRow {
                        Text("Organization / Dept:").font(.caption).foregroundColor(.secondary)
                        TextField("Organization", text: $organization).textFieldStyle(.roundedBorder)
                    }
                    GridRow {
                        Text("Email / Contact:").font(.caption).foregroundColor(.secondary)
                        TextField("Email", text: $email).textFieldStyle(.roundedBorder)
                    }
                    GridRow {
                        Text("Signing Reason:").font(.caption).foregroundColor(.secondary)
                        Picker("", selection: $reason) {
                            Text("I approve this document").tag("I approve this document")
                            Text("I am the author of this document").tag("I am the author of this document")
                            Text("Reviewed & Audited by Legal / Finance").tag("Reviewed & Audited by Legal / Finance")
                            Text("Certified True Original Copy").tag("Certified True Original Copy")
                        }
                        .labelsHidden()
                    }
                    GridRow {
                        Text("Location:").font(.caption).foregroundColor(.secondary)
                        TextField("City / Office", text: $location).textFieldStyle(.roundedBorder)
                    }
                }

                HStack {
                    Button("Load Optional PKCS#12 (.p12 / .pfx) Certificate…") {
                        promptPkcs12()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)

                    if let status = pkcs12Status {
                        Text(status)
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundColor(pkcs12Subject != nil ? .green : .orange)
                    }
                }

                Toggle("Place Visible Cryptographic Signature Seal on Page \(viewModel.currentPageIndex + 1)", isOn: $placeVisibleSeal)
                    .font(.caption)
            } else {
                if verifiedList.isEmpty {
                    Text("No cryptographic signature records found on this document yet.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.vertical, 36)
                } else {
                    ScrollView {
                        VStack(spacing: 8) {
                            ForEach(verifiedList) { rec in
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        Image(systemName: rec.isValid ? "checkmark.seal.fill" : "xmark.octagon.fill")
                                            .foregroundColor(rec.isValid ? .green : .red)
                                        Text("\(rec.signerName) (\(rec.organization))")
                                            .font(.system(size: 12, weight: .bold))
                                        Spacer()
                                        Text(rec.isValid ? "VALID • \(rec.algorithm)" : "MODIFIED / INVALID")
                                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                                            .foregroundColor(rec.isValid ? .green : .red)
                                    }
                                    Text("Reason: \(rec.reason) • Location: \(rec.location) • Signed: \(rec.signedAtISO)")
                                        .font(.system(size: 10.5))
                                        .foregroundColor(.secondary)
                                    Text("SHA-256 Digest: \(rec.documentSha256Hex.prefix(36))…")
                                        .font(.system(size: 9.5, design: .monospaced))
                                        .foregroundColor(.secondary)
                                }
                                .padding(10)
                                .background(Color(NSColor.controlBackgroundColor))
                                .cornerRadius(7)
                            }
                        }
                    }
                    .frame(height: 190)
                }
            }

            Divider()

            HStack {
                Button("Close") { isPresented = false }
                Spacer()
                if tab == 0 {
                    Button("Apply Cryptographic Signature") {
                        _ = viewModel.signDocumentWithDigitalCertificate(
                            signerName: signerName,
                            organization: organization,
                            email: email,
                            reason: reason,
                            location: location,
                            certificateSubjectOverride: pkcs12Subject,
                            placeVisibleSealOnCurrentPage: placeVisibleSeal
                        )
                        verifiedList = viewModel.verifyDigitalSignatures()
                        tab = 1
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
        }
        .padding(20)
        .frame(width: 580)
        .onAppear {
            verifiedList = viewModel.verifyDigitalSignatures()
        }
    }

    private func promptPkcs12() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [UTType.pkcs12]
        panel.allowsMultipleSelection = false
        panel.title = "Select PKCS#12 (.p12 / .pfx) Digital ID"
        if panel.runModal() == .OK, let url = panel.url {
            let alert = NSAlert()
            alert.messageText = "Enter PKCS#12 Certificate Passphrase"
            let input = NSSecureTextField(frame: NSRect(x: 0, y: 0, width: 240, height: 24))
            alert.accessoryView = input
            alert.addButton(withTitle: "Unlock Identity")
            alert.addButton(withTitle: "Cancel")
            if alert.runModal() == .alertFirstButtonReturn {
                switch viewModel.importPkcs12CertificateSubject(from: url, password: input.stringValue) {
                case .success(let subj):
                    pkcs12Subject = subj
                    pkcs12Status = "✓ \(subj)"
                case .failure(let err):
                    pkcs12Subject = nil
                    pkcs12Status = err.localizedDescription
                }
            }
        }
    }
}

// MARK: - 3. Embedded File Attachments & Portfolio Manager

public struct EmbeddedAttachmentsSheetView: View {
    @ObservedObject public var viewModel: DocumentViewModel
    @Binding public var isPresented: Bool
    @State private var descInput: String = ""

    public init(viewModel: DocumentViewModel, isPresented: Binding<Bool>) {
        self.viewModel = viewModel
        self._isPresented = isPresented
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: "paperclip.circle.fill")
                    .font(.system(size: 20))
                    .foregroundColor(.indigo)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Embedded File Attachments & PDF Portfolio")
                        .font(.headline)
                    Text("Attach XML e-invoices (ZUGFeRD/Factur-X), spreadsheets, schedules, or reference files inside this PDF.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                Spacer()
            }

            Divider()

            HStack(spacing: 8) {
                TextField("Optional attachment description (e.g. Factur-X Invoice XML)…", text: $descInput)
                    .textFieldStyle(.roundedBorder)
                Button("Attach File…") {
                    let panel = NSOpenPanel()
                    panel.allowsMultipleSelection = true
                    if panel.runModal() == .OK {
                        for u in panel.urls {
                            _ = viewModel.attachFileToDocument(url: u, descriptionText: descInput)
                        }
                        descInput = ""
                    }
                }
                .buttonStyle(.borderedProminent)
            }

            if viewModel.embeddedAttachments.isEmpty {
                Text("No embedded files attached yet. Click 'Attach File…' above to bundle supporting files.")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 36)
            } else {
                ScrollView {
                    VStack(spacing: 6) {
                        ForEach(viewModel.embeddedAttachments) { item in
                            HStack {
                                Image(systemName: "doc.zipper")
                                    .foregroundColor(.indigo)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.fileName)
                                        .font(.system(size: 12, weight: .semibold))
                                    Text("\(item.mimeType) • \(ByteCountFormatter.string(fromByteCount: Int64(item.data.count), countStyle: .file)) • \(item.descriptionText)")
                                        .font(.system(size: 10))
                                        .foregroundColor(.secondary)
                                }
                                Spacer()
                                Button("Save…") {
                                    let sp = NSSavePanel()
                                    sp.nameFieldStringValue = item.fileName
                                    if sp.runModal() == .OK, let dest = sp.url {
                                        try? item.data.write(to: dest)
                                    }
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)

                                Button(role: .destructive) {
                                    viewModel.removeEmbeddedAttachment(id: item.id)
                                } label: {
                                    Image(systemName: "trash")
                                }
                                .buttonStyle(.borderless)
                            }
                            .padding(8)
                            .background(Color(NSColor.controlBackgroundColor))
                            .cornerRadius(6)
                        }
                    }
                }
                .frame(height: 190)
            }

            Divider()

            HStack {
                Spacer()
                Button("Done") { isPresented = false }
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding(20)
        .frame(width: 560)
    }
}

// MARK: - 4. Enterprise PDF/UA Accessibility, Standards Preflight & Space Analyzer

public struct EnterprisePreflightSheetView: View {
    @ObservedObject public var viewModel: DocumentViewModel
    @Binding public var isPresented: Bool
    @State private var report: EnterprisePreflightReport? = nil

    public init(viewModel: DocumentViewModel, isPresented: Binding<Bool>) {
        self.viewModel = viewModel
        self._isPresented = isPresented
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: "checklist.checked")
                    .font(.system(size: 20))
                    .foregroundColor(.teal)
                VStack(alignment: .leading, spacing: 2) {
                    Text("PDF/UA Accessibility, Standards Preflight & Space Audit")
                        .font(.headline)
                    Text("Inspect ISO 32000 structure, accessibility compliance, byte-budget breakdown, and repair damaged XRef tables.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                Spacer()
            }

            Divider()

            if let rep = report {
                HStack(spacing: 12) {
                    statBadge(label: "PASSED", count: rep.passCount, color: .green)
                    statBadge(label: "WARNINGS", count: rep.warnCount, color: .orange)
                    statBadge(label: "CRITICAL", count: rep.failCount, color: .red)
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("Total Size: \(ByteCountFormatter.string(fromByteCount: rep.totalBytes, countStyle: .file))")
                            .font(.system(size: 11.5, weight: .bold))
                        Text("Images ~\(ByteCountFormatter.string(fromByteCount: rep.estimatedImageBytes, countStyle: .file)) • Streams ~\(ByteCountFormatter.string(fromByteCount: rep.estimatedTextAndStreamBytes, countStyle: .file))")
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                    }
                }

                ScrollView {
                    VStack(spacing: 5) {
                        ForEach(rep.rules) { rule in
                            HStack(alignment: .top, spacing: 8) {
                                Image(systemName: rule.status == .pass ? "checkmark.circle.fill" : (rule.status == .warning ? "exclamationmark.triangle.fill" : "xmark.octagon.fill"))
                                    .foregroundColor(rule.status == .pass ? .green : (rule.status == .warning ? .orange : .red))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("\(rule.category) — \(rule.title)")
                                        .font(.system(size: 11.5, weight: .semibold))
                                    Text(rule.detail)
                                        .font(.system(size: 10.5))
                                        .foregroundColor(.secondary)
                                }
                                Spacer()
                            }
                            .padding(8)
                            .background(Color(NSColor.controlBackgroundColor))
                            .cornerRadius(6)
                        }
                    }
                }
                .frame(height: 220)
            }

            Divider()

            HStack {
                Button("Close") { isPresented = false }
                Spacer()
                Button("Auto-Fix Metadata & Rebuild Clean XRef") {
                    viewModel.autoFixMetadataAndRepairStructure()
                    report = viewModel.runEnterprisePreflightAudit()
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(20)
        .frame(width: 600)
        .onAppear {
            report = viewModel.runEnterprisePreflightAudit()
        }
    }

    private func statBadge(label: String, count: Int, color: Color) -> some View {
        HStack(spacing: 5) {
            Text("\(count)")
                .font(.system(size: 13, weight: .heavy, design: .monospaced))
            Text(label)
                .font(.system(size: 9.5, weight: .bold))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(color.opacity(0.14))
        .foregroundColor(color)
        .cornerRadius(6)
    }
}

// MARK: - 5. Multi-File Enterprise Batch Pipeline Processor

public struct BatchPipelineProcessorSheetView: View {
    @Binding public var isPresented: Bool

    @State private var preset: BatchPipelinePreset = .externalDistribution
    @State private var batesPrefix: String = "CASE-"
    @State private var watermarkText: String = "CONFIDENTIAL"
    @State private var selectedUrls: [URL] = []
    @State private var logs: [BatchExecutionLogRow] = []

    public init(isPresented: Binding<Bool>) {
        self._isPresented = isPresented
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: "gearshape.2.fill")
                    .font(.system(size: 20))
                    .foregroundColor(.purple)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Enterprise Batch Pipeline & Action Processor")
                        .font(.headline)
                    Text("Execute automated multi-file document workflows with SHA-256 CSV compliance logging.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                Spacer()
            }

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                Text("Workflow Pipeline Preset:")
                    .font(.caption)
                    .foregroundColor(.secondary)
                Picker("", selection: $preset) {
                    ForEach(BatchPipelinePreset.allCases) { p in
                        Text(p.rawValue).tag(p)
                    }
                }
                .labelsHidden()
            }

            if preset == .legalDiscoveryBates {
                HStack {
                    Text("Sequential Bates Prefix:").font(.caption)
                    TextField("CASE-", text: $batesPrefix).textFieldStyle(.roundedBorder).frame(width: 160)
                }
            } else if preset == .externalDistribution {
                HStack {
                    Text("Distribution Watermark:").font(.caption)
                    TextField("CONFIDENTIAL", text: $watermarkText).textFieldStyle(.roundedBorder).frame(width: 220)
                }
            }

            HStack {
                Button("Select Input PDFs (\(selectedUrls.count) chosen)…") {
                    let op = NSOpenPanel()
                    op.allowedContentTypes = [.pdf]
                    op.allowsMultipleSelection = true
                    if op.runModal() == .OK {
                        selectedUrls = op.urls
                    }
                }
                .buttonStyle(.bordered)

                Spacer()

                if !logs.isEmpty {
                    Button("Export Audit CSV…") {
                        exportAuditCsv()
                    }
                    .buttonStyle(.bordered)
                }
            }

            if !logs.isEmpty {
                ScrollView {
                    VStack(spacing: 4) {
                        ForEach(logs) { row in
                            HStack {
                                Text(row.inputFile).font(.system(size: 11, weight: .semibold)).lineLimit(1)
                                Text("→ \(row.outputFile) (\(row.pagesProcessed)p)").font(.system(size: 10.5)).foregroundColor(.secondary)
                                Spacer()
                                Text(row.status).font(.system(size: 10, weight: .bold)).foregroundColor(.green)
                            }
                            .padding(6)
                            .background(Color(NSColor.controlBackgroundColor))
                            .cornerRadius(5)
                        }
                    }
                }
                .frame(height: 150)
            }

            Divider()

            HStack {
                Button("Close") { isPresented = false }
                Spacer()
                Button("Choose Output Folder & Run Batch Pipeline…") {
                    let dirPanel = NSOpenPanel()
                    dirPanel.canChooseFiles = false
                    dirPanel.canChooseDirectories = true
                    dirPanel.canCreateDirectories = true
                    dirPanel.prompt = "Run Pipeline Here"
                    if dirPanel.runModal() == .OK, let outDir = dirPanel.url {
                        logs = DocumentViewModel.executeBatchPipeline(
                            inputUrls: selectedUrls,
                            outputDir: outDir,
                            preset: preset,
                            batesPrefix: batesPrefix,
                            watermarkText: watermarkText
                        )
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(selectedUrls.isEmpty)
            }
        }
        .padding(20)
        .frame(width: 600)
    }

    private func exportAuditCsv() {
        let sp = NSSavePanel()
        sp.nameFieldStringValue = "EmDoc_Batch_Audit_Log.csv"
        if sp.runModal() == .OK, let dest = sp.url {
            var csv = "InputFile,OutputFile,Pages,Status,OutputSHA256\n"
            for r in logs {
                csv += "\"\(r.inputFile)\",\"\(r.outputFile)\",\(r.pagesProcessed),\"\(r.status)\",\(r.sha256Out)\n"
            }
            try? Data(csv.utf8).write(to: dest)
        }
    }
}

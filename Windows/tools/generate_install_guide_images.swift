import Cocoa

let outDir = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "docs/images")
let iconPath = CommandLine.arguments.count > 2 ? CommandLine.arguments[2] : "internal/ui/assets/app-icon.png"
try? FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

let appIcon = NSImage(contentsOfFile: iconPath)

func savePNG(width: CGFloat = 960, height: CGFloat = 580, name: String, drawBlock: (CGContext, CGFloat, CGFloat) -> Void) {
    let img = NSImage(size: NSSize(width: width, height: height))
    img.lockFocusFlipped(true)
    if let cg = NSGraphicsContext.current?.cgContext {
        drawBlock(cg, width, height)
    }
    img.unlockFocus()

    if let tiff = img.tiffRepresentation,
       let rep = NSBitmapImageRep(data: tiff),
       let data = rep.representation(using: .png, properties: [:]) {
        try? data.write(to: outDir.appendingPathComponent(name))
    }
}

func fillRounded(_ rect: NSRect, radius: CGFloat, color: NSColor, stroke: NSColor? = nil, lineWidth: CGFloat = 1) {
    let p = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
    color.setFill()
    p.fill()
    if let s = stroke {
        s.setStroke()
        p.lineWidth = lineWidth
        p.stroke()
    }
}

func drawText(_ str: String, x: CGFloat, y: CGFloat, size: CGFloat, weight: NSFont.Weight = .regular, color: NSColor = .white) {
    let attrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: size, weight: weight),
        .foregroundColor: color
    ]
    (str as NSString).draw(at: NSPoint(x: x, y: y), withAttributes: attrs)
}

func drawWizardChrome(activeStep: Int, windowTitle: String, w: CGFloat, h: CGFloat) {
    // Backdrop desktop gradient
    let bgGrad = NSGradient(starting: NSColor(calibratedRed: 0.04, green: 0.06, blue: 0.11, alpha: 1),
                            ending: NSColor(calibratedRed: 0.09, green: 0.12, blue: 0.22, alpha: 1))!
    bgGrad.draw(in: NSRect(x: 0, y: 0, width: w, height: h), angle: 35)

    // Wizard Window Frame
    let winRect = NSRect(x: 70, y: 40, width: w - 140, height: h - 80)
    fillRounded(winRect, radius: 14,
                color: NSColor(calibratedRed: 0.06, green: 0.08, blue: 0.13, alpha: 1),
                stroke: NSColor(white: 1, alpha: 0.16), lineWidth: 1.2)

    // Titlebar
    let tbRect = NSRect(x: winRect.minX, y: winRect.minY, width: winRect.width, height: 34)
    fillRounded(tbRect, radius: 14, color: NSColor(calibratedRed: 0.09, green: 0.12, blue: 0.19, alpha: 1))
    drawText(windowTitle, x: winRect.minX + 16, y: winRect.minY + 9, size: 12, weight: .semibold, color: NSColor(white: 0.85, alpha: 1))
    drawText("—    □    ✕", x: winRect.maxX - 78, y: winRect.minY + 9, size: 11, weight: .medium, color: NSColor(white: 0.65, alpha: 1))

    // Left Rail
    let railRect = NSRect(x: winRect.minX, y: winRect.minY + 34, width: 215, height: winRect.height - 34)
    fillRounded(railRect, radius: 0, color: NSColor(calibratedRed: 0.07, green: 0.09, blue: 0.15, alpha: 1), stroke: NSColor(white: 1, alpha: 0.08))

    if let icon = appIcon {
        icon.draw(in: NSRect(x: railRect.minX + 18, y: railRect.minY + 20, width: 40, height: 40))
    } else {
        fillRounded(NSRect(x: railRect.minX + 18, y: railRect.minY + 20, width: 40, height: 40), radius: 9, color: .systemRed)
    }
    drawText("EmDoc", x: railRect.minX + 68, y: railRect.minY + 20, size: 16, weight: .bold)
    fillRounded(NSRect(x: railRect.minX + 68, y: railRect.minY + 42, width: 68, height: 18), radius: 9, color: NSColor.systemBlue.withAlphaComponent(0.22), stroke: NSColor.systemBlue.withAlphaComponent(0.5))
    drawText("Version 2.0", x: railRect.minX + 76, y: railRect.minY + 44, size: 10, weight: .bold, color: NSColor(calibratedRed: 0.5, green: 0.78, blue: 1, alpha: 1))

    let steps = ["1  Welcome", "2  Privacy & License", "3  Install Location", "4  Explorer & Default", "5  Install & Finish"]
    for (idx, label) in steps.enumerated() {
        let sy = railRect.minY + 84 + CGFloat(idx) * 38
        let sRect = NSRect(x: railRect.minX + 14, y: sy, width: 187, height: 30)
        if idx + 1 == activeStep {
            fillRounded(sRect, radius: 8, color: NSColor.systemBlue.withAlphaComponent(0.24), stroke: NSColor.systemBlue.withAlphaComponent(0.6))
            drawText(label, x: sRect.minX + 12, y: sy + 7, size: 12, weight: .bold, color: .white)
        } else if idx + 1 < activeStep {
            fillRounded(sRect, radius: 8, color: NSColor.systemGreen.withAlphaComponent(0.12))
            drawText("✓ " + String(label.dropFirst(2)), x: sRect.minX + 12, y: sy + 7, size: 12, weight: .semibold, color: NSColor(calibratedRed: 0.45, green: 0.92, blue: 0.7, alpha: 1))
        } else {
            drawText(label, x: sRect.minX + 12, y: sy + 7, size: 12, weight: .medium, color: NSColor(white: 0.58, alpha: 1))
        }
    }

    // Green Offline Badge in Rail Footer
    let footRect = NSRect(x: railRect.minX + 14, y: winRect.maxY - 82, width: 187, height: 66)
    fillRounded(footRect, radius: 9, color: NSColor.systemGreen.withAlphaComponent(0.10), stroke: NSColor.systemGreen.withAlphaComponent(0.32))
    drawText("✓ 100% Offline Engine", x: footRect.minX + 10, y: footRect.minY + 10, size: 11, weight: .bold, color: NSColor(calibratedRed: 0.45, green: 0.94, blue: 0.72, alpha: 1))
    drawText("Zero Cloud • Zero Telemetry", x: footRect.minX + 10, y: footRect.minY + 28, size: 10, color: NSColor(white: 0.78, alpha: 1))
    drawText("No Admin Password Needed", x: footRect.minX + 10, y: footRect.minY + 44, size: 10, color: NSColor(white: 0.78, alpha: 1))
}

// IMAGE 1: Step 1 Welcome Wizard
savePNG(name: "step1-welcome-wizard.png") { _, w, h in
    drawWizardChrome(activeStep: 1, windowTitle: "EmDoc 2.0 Setup Wizard — Step 1 of 5: Welcome", w: w, h: h)
    let cx: CGFloat = 310
    drawText("Welcome to EmDoc Workstation 2.0", x: cx, y: 96, size: 22, weight: .bold)
    drawText("Double-click EmDoc-Setup-2.0.exe to launch the graphical Windows 10 & 11 installer.", x: cx, y: 126, size: 12.5, color: NSColor(white: 0.7, alpha: 1))

    let hero = NSRect(x: cx, y: 158, width: 555, height: 110)
    fillRounded(hero, radius: 11, color: NSColor(calibratedRed: 0.10, green: 0.14, blue: 0.24, alpha: 1), stroke: NSColor.systemBlue.withAlphaComponent(0.4))
    drawText("Enterprise-Grade ISO 32000 PDF Workstation — Native Architecture", x: cx + 20, y: 176, size: 14.5, weight: .bold, color: NSColor(calibratedRed: 0.58, green: 0.80, blue: 1, alpha: 1))
    drawText("• Smart Dark Night, Sepia & E-Ink Reading Modes (Ctrl+Alt+D)", x: cx + 20, y: 202, size: 12, color: NSColor(white: 0.85, alpha: 1))
    drawText("• Highlight, Sign, Edit Text, Stamp Offline QR Codes & Fill Forms", x: cx + 20, y: 222, size: 12, color: NSColor(white: 0.85, alpha: 1))
    drawText("• Merge, Split, N-Up, Booklet Imposition, Compare & AES-256 Security", x: cx + 20, y: 242, size: 12, color: NSColor(white: 0.85, alpha: 1))

    let cards = [
        ("⚡ Self-Contained ~48 MB Suite", "Bundled 4-Lang Neural OCR + Office Export."),
        ("🖱 Explorer Right-Click Menu", "Open, Compress & Markdown from Explorer."),
        ("✍ X.509 & PKCS#7 Signatures", "Sign & verify ECDSA-P256 / CMS digests."),
        ("🔐 Smart PII & Burn-In Redact", "Auto-find SSN/Cards + 220 DPI burn-in.")
    ]
    for (i, c) in cards.enumerated() {
        let col = CGFloat(i % 2)
        let row = CGFloat(i / 2)
        let r = NSRect(x: cx + col * 283, y: 284 + row * 82, width: 271, height: 72)
        fillRounded(r, radius: 9, color: NSColor(calibratedRed: 0.09, green: 0.12, blue: 0.19, alpha: 1), stroke: NSColor(white: 1, alpha: 0.1))
        drawText(c.0, x: r.minX + 14, y: r.minY + 14, size: 12.5, weight: .bold)
        drawText(c.1, x: r.minX + 14, y: r.minY + 38, size: 11, color: NSColor(white: 0.68, alpha: 1))
    }

    let nextBtn = NSRect(x: 745, y: 486, width: 120, height: 34)
    fillRounded(nextBtn, radius: 8, color: .systemBlue)
    drawText("Next Step →", x: nextBtn.minX + 20, y: nextBtn.minY + 9, size: 12.5, weight: .bold)
}

// IMAGE 2: Step 3 Destination Folder & Disk Space Comparison
savePNG(name: "step2-folder-location.png") { _, w, h in
    drawWizardChrome(activeStep: 3, windowTitle: "EmDoc 2.0 Setup Wizard — Step 3 of 5: Install Location", w: w, h: h)
    let cx: CGFloat = 310
    drawText("Choose Installation Folder", x: cx, y: 96, size: 22, weight: .bold)
    drawText("Installs cleanly in your Windows user profile — no UAC administrator prompt required.", x: cx, y: 126, size: 12.5, color: NSColor(white: 0.7, alpha: 1))

    drawText("DESTINATION DIRECTORY", x: cx, y: 168, size: 10.5, weight: .bold, color: NSColor(white: 0.6, alpha: 1))
    fillRounded(NSRect(x: cx, y: 188, width: 435, height: 38), radius: 8, color: NSColor(calibratedRed: 0.04, green: 0.06, blue: 0.10, alpha: 1), stroke: NSColor(white: 1, alpha: 0.2))
    drawText("C:\\Users\\YourName\\AppData\\Local\\Programs\\EmDoc", x: cx + 14, y: 199, size: 12.5, weight: .medium)

    fillRounded(NSRect(x: cx + 445, y: 188, width: 110, height: 38), radius: 8, color: NSColor(calibratedRed: 0.13, green: 0.17, blue: 0.26, alpha: 1), stroke: NSColor.systemBlue)
    drawText("📂 Browse…", x: cx + 462, y: 199, size: 12.5, weight: .semibold)

    let box = NSRect(x: cx, y: 250, width: 555, height: 150)
    fillRounded(box, radius: 11, color: NSColor(calibratedRed: 0.09, green: 0.12, blue: 0.19, alpha: 1), stroke: NSColor(white: 1, alpha: 0.1))
    drawText("EmDoc 2.0 Enterprise Suite (+ Neural OCR)", x: cx + 18, y: 270, size: 13, weight: .bold, color: NSColor(calibratedRed: 0.45, green: 0.94, blue: 0.72, alpha: 1))
    drawText("~48 MB Disk Space", x: cx + 415, y: 270, size: 12, weight: .bold, color: NSColor(calibratedRed: 0.45, green: 0.94, blue: 0.72, alpha: 1))
    fillRounded(NSRect(x: cx + 18, y: 294, width: 518, height: 10), radius: 5, color: NSColor(white: 1, alpha: 0.08))
    fillRounded(NSRect(x: cx + 18, y: 294, width: 26, height: 10), radius: 5, color: .systemGreen)

    drawText("Bundled Web-Runtime Desktop Suites", x: cx + 18, y: 326, size: 12.5, color: NSColor(white: 0.68, alpha: 1))
    drawText("~850 MB – 2,350 MB", x: cx + 402, y: 326, size: 12, color: NSColor(white: 0.68, alpha: 1))
    fillRounded(NSRect(x: cx + 18, y: 350, width: 518, height: 10), radius: 5, color: NSColor(white: 1, alpha: 0.08))
    fillRounded(NSRect(x: cx + 18, y: 350, width: 485, height: 10), radius: 5, color: .systemRed)

    fillRounded(NSRect(x: 745, y: 486, width: 120, height: 34), radius: 8, color: .systemBlue)
    drawText("Next Step →", x: 765, y: 495, size: 12.5, weight: .bold)
}

// IMAGE 3: Step 4 Explorer Right-Click Context Menu & Default PDF Integration
savePNG(name: "step3-explorer-integration.png") { _, w, h in
    drawWizardChrome(activeStep: 4, windowTitle: "EmDoc 2.0 Setup Wizard — Step 4 of 5: Windows 11 Integration", w: w, h: h)
    let cx: CGFloat = 310
    drawText("Windows Explorer & Default PDF Setup", x: cx, y: 96, size: 22, weight: .bold)
    drawText("Adds right-click PDF & Image quick tools in File Explorer and registers EmDoc.PDF.2.", x: cx, y: 126, size: 12.5, color: NSColor(white: 0.7, alpha: 1))

    // Left Card: Windows Explorer Context Menu Mockup
    let left = NSRect(x: cx, y: 162, width: 270, height: 275)
    fillRounded(left, radius: 11, color: NSColor(calibratedRed: 0.09, green: 0.12, blue: 0.19, alpha: 1), stroke: NSColor.systemBlue.withAlphaComponent(0.5))
    drawText("🖱 Right-Click Menu in Explorer", x: left.minX + 14, y: left.minY + 14, size: 13, weight: .bold)

    let menu = NSRect(x: left.minX + 14, y: left.minY + 44, width: 242, height: 150)
    fillRounded(menu, radius: 8, color: NSColor(calibratedRed: 0.14, green: 0.18, blue: 0.26, alpha: 1), stroke: NSColor(white: 1, alpha: 0.16))
    fillRounded(NSRect(x: menu.minX + 8, y: menu.minY + 10, width: 226, height: 30), radius: 6, color: .systemBlue)
    drawText("📄  Open in EmDoc", x: menu.minX + 18, y: menu.minY + 17, size: 12, weight: .bold)
    drawText("⇣   Compress PDF with EmDoc", x: menu.minX + 18, y: menu.minY + 50, size: 11.5, color: NSColor(white: 0.9, alpha: 1))
    drawText("📋  Convert PDF to Markdown", x: menu.minX + 18, y: menu.minY + 80, size: 11.5, color: NSColor(white: 0.9, alpha: 1))
    drawText("🖼  Convert Image to PDF", x: menu.minX + 18, y: menu.minY + 110, size: 11.5, color: NSColor(white: 0.9, alpha: 1))

    fillRounded(NSRect(x: left.minX + 14, y: left.maxY - 42, width: 18, height: 18), radius: 4, color: .systemBlue)
    drawText("✓", x: left.minX + 18, y: left.maxY - 41, size: 12, weight: .bold)
    drawText("Enable Explorer Right-Click", x: left.minX + 40, y: left.maxY - 40, size: 12, weight: .semibold)

    // Right Card: Default PDF App & Shortcuts
    let right = NSRect(x: cx + 285, y: 162, width: 270, height: 275)
    fillRounded(right, radius: 11, color: NSColor(calibratedRed: 0.09, green: 0.12, blue: 0.19, alpha: 1), stroke: NSColor(white: 1, alpha: 0.12))
    drawText("⭐ Default App & Shortcuts", x: right.minX + 14, y: right.minY + 14, size: 13, weight: .bold)

    let opts = [
        "Register as Default .pdf Handler",
        "Create Desktop Shortcut (EmDoc)",
        "Create Start Menu Folder",
        "Register emdoc:// URI Scheme",
        "Register Clean Uninstaller"
    ]
    for (idx, o) in opts.enumerated() {
        let oy = right.minY + 54 + CGFloat(idx) * 40
        fillRounded(NSRect(x: right.minX + 16, y: oy, width: 18, height: 18), radius: 4, color: .systemBlue)
        drawText("✓", x: right.minX + 20, y: oy + 1, size: 12, weight: .bold)
        drawText(o, x: right.minX + 42, y: oy + 1, size: 11.5, weight: .medium, color: NSColor(white: 0.9, alpha: 1))
    }

    fillRounded(NSRect(x: 705, y: 486, width: 160, height: 34), radius: 8, color: .systemBlue)
    drawText("Install EmDoc 2.0 Now", x: 720, y: 495, size: 12.5, weight: .bold)
}

// IMAGE 4: Windows 11 Settings -> Default Apps -> .pdf -> EmDoc PDF Workstation
savePNG(name: "step4-windows11-default-pdf.png") { _, w, h in
    let bgGrad = NSGradient(starting: NSColor(calibratedRed: 0.08, green: 0.11, blue: 0.18, alpha: 1),
                            ending: NSColor(calibratedRed: 0.13, green: 0.18, blue: 0.30, alpha: 1))!
    bgGrad.draw(in: NSRect(x: 0, y: 0, width: w, height: h), angle: 45)

    // Simulated Windows 11 Settings Window
    let win = NSRect(x: 90, y: 45, width: w - 180, height: h - 90)
    fillRounded(win, radius: 14, color: NSColor(calibratedRed: 0.12, green: 0.14, blue: 0.18, alpha: 1), stroke: NSColor(white: 1, alpha: 0.18))
    drawText("⚙  Windows Settings  ›  Apps  ›  Default apps", x: win.minX + 22, y: win.minY + 18, size: 14, weight: .semibold)

    drawText("Set default for file types", x: win.minX + 28, y: win.minY + 62, size: 20, weight: .bold)
    fillRounded(NSRect(x: win.minX + 28, y: win.minY + 98, width: 320, height: 36), radius: 8, color: NSColor(calibratedRed: 0.07, green: 0.09, blue: 0.12, alpha: 1), stroke: .systemBlue, lineWidth: 1.5)
    drawText("🔍  .pdf", x: win.minX + 42, y: win.minY + 108, size: 13, weight: .bold)
    drawText("Step 1: Type .pdf here", x: win.minX + 362, y: win.minY + 108, size: 12, weight: .bold, color: NSColor(calibratedRed: 0.45, green: 0.94, blue: 0.72, alpha: 1))

    // Popup Modal Selecting EmDoc
    let modal = NSRect(x: win.minX + 160, y: win.minY + 158, width: 460, height: 295)
    fillRounded(modal, radius: 12, color: NSColor(calibratedRed: 0.17, green: 0.20, blue: 0.26, alpha: 1), stroke: NSColor(white: 1, alpha: 0.22), lineWidth: 1.4)
    drawText("Select a default app for .pdf files", x: modal.minX + 22, y: modal.minY + 20, size: 15, weight: .bold)

    let selCard = NSRect(x: modal.minX + 20, y: modal.minY + 58, width: 420, height: 64)
    fillRounded(selCard, radius: 9, color: NSColor.systemBlue.withAlphaComponent(0.28), stroke: .systemBlue, lineWidth: 2)
    if let icon = appIcon {
        icon.draw(in: NSRect(x: selCard.minX + 14, y: selCard.minY + 12, width: 40, height: 40))
    }
    drawText("EmDoc PDF Workstation", x: selCard.minX + 68, y: selCard.minY + 14, size: 14, weight: .bold)
    drawText("Fast 100% Offline PDF Reader, Editor & Suite", x: selCard.minX + 68, y: selCard.minY + 35, size: 11.5, color: NSColor(white: 0.82, alpha: 1))

    let otherCard = NSRect(x: modal.minX + 20, y: modal.minY + 134, width: 420, height: 54)
    fillRounded(otherCard, radius: 9, color: NSColor(white: 1, alpha: 0.05))
    drawText("🌐  Microsoft Edge", x: otherCard.minX + 18, y: otherCard.minY + 18, size: 13, color: NSColor(white: 0.65, alpha: 1))

    let setBtn = NSRect(x: modal.maxX - 150, y: modal.maxY - 52, width: 130, height: 34)
    fillRounded(setBtn, radius: 8, color: .systemBlue)
    drawText("Set default", x: setBtn.minX + 28, y: setBtn.minY + 9, size: 13, weight: .bold)
    drawText("Step 2: Select EmDoc & click Set default →", x: modal.minX + 22, y: modal.maxY - 43, size: 11.5, weight: .bold, color: NSColor(calibratedRed: 0.45, green: 0.94, blue: 0.72, alpha: 1))
}

// IMAGE 5: EmDoc 2.0 Windows Workstation Running
savePNG(name: "step5-emdoc2-workstation.png") { _, w, h in
    fillRounded(NSRect(x: 0, y: 0, width: w, height: h), radius: 0, color: NSColor(calibratedRed: 0.06, green: 0.07, blue: 0.11, alpha: 1))

    // Top Tabbar & Toolbar
    fillRounded(NSRect(x: 24, y: 22, width: w - 48, height: h - 44), radius: 12, color: NSColor(calibratedRed: 0.09, green: 0.11, blue: 0.16, alpha: 1), stroke: NSColor(white: 1, alpha: 0.15))
    drawText("📄 EmDoc v2.0   |   ⌂ Home   [ Quarterly_Audit_2026.pdf  ✕ ]   [ Architecture_Plan.pdf  ✕ ]   ＋", x: 42, y: 34, size: 12, weight: .semibold)
    drawText("⌘ Ctrl+K", x: w - 115, y: 34, size: 11.5, weight: .bold, color: NSColor(calibratedRed: 0.55, green: 0.78, blue: 1, alpha: 1))

    fillRounded(NSRect(x: 25, y: 60, width: w - 50, height: 36), radius: 0, color: NSColor(calibratedRed: 0.11, green: 0.14, blue: 0.20, alpha: 1))
    drawText("◧ Pages   💾 Save   ↶ ↷      [ 👁 View | 🖍 Annotate & Sign | ✏ Edit | ☑ Forms | ⊞ Organize | 📏 Measure | ⬛ Redact ]      🌙 Smart Dark   ◫ Split", x: 42, y: 70, size: 11, weight: .medium, color: NSColor(white: 0.9, alpha: 1))

    // Left Thumbnails
    fillRounded(NSRect(x: 25, y: 96, width: 150, height: h - 144), radius: 0, color: NSColor(calibratedRed: 0.08, green: 0.10, blue: 0.15, alpha: 1))
    for i in 0..<3 {
        let ty = 114 + CGFloat(i) * 130
        fillRounded(NSRect(x: 52, y: ty, width: 92, height: 112), radius: 5, color: .white, stroke: i == 0 ? .systemBlue : nil, lineWidth: 2.5)
        drawText("Page \(i + 1)", x: 78, y: ty + 94, size: 10, weight: .bold, color: .darkGray)
    }

    // Center PDF Page with Annotations, Stamp & QR Code
    let page = NSRect(x: 235, y: 112, width: 460, height: 410)
    fillRounded(page, radius: 4, color: .white)
    drawText("QUARTERLY ENTERPRISE AUDIT — 2026", x: page.minX + 36, y: page.minY + 34, size: 16, weight: .bold, color: NSColor(calibratedRed: 0.08, green: 0.15, blue: 0.35, alpha: 1))
    fillRounded(NSRect(x: page.minX + 36, y: page.minY + 72, width: 340, height: 18), radius: 3, color: NSColor.systemYellow.withAlphaComponent(0.55))
    drawText("100% On-Device Vector Rendering, N-Up, Booklet & AES-256", x: page.minX + 40, y: page.minY + 74, size: 11.5, weight: .semibold, color: .black)

    for ln in 0..<6 {
        fillRounded(NSRect(x: page.minX + 36, y: page.minY + 108 + CGFloat(ln) * 22, width: ln % 2 == 0 ? 380 : 320, height: 8), radius: 4, color: NSColor(white: 0.84, alpha: 1))
    }

    // Rubber Stamp + Signature
    let stamp = NSRect(x: page.minX + 40, y: page.maxY - 96, width: 150, height: 42)
    fillRounded(stamp, radius: 6, color: NSColor.systemGreen.withAlphaComponent(0.10), stroke: .systemGreen, lineWidth: 2.5)
    drawText("APPROVED", x: stamp.minX + 26, y: stamp.minY + 11, size: 15, weight: .heavy, color: .systemGreen)

    drawText("Shubham Sharma", x: page.maxX - 185, y: page.maxY - 90, size: 19, weight: .semibold, color: .systemBlue)

    // Right Inspector
    fillRounded(NSRect(x: w - 225, y: 96, width: 200, height: h - 144), radius: 0, color: NSColor(calibratedRed: 0.08, green: 0.10, blue: 0.15, alpha: 1))
    drawText("BOOKMARKS & LAYERS", x: w - 210, y: 114, size: 10.5, weight: .bold, color: NSColor(white: 0.65, alpha: 1))
    fillRounded(NSRect(x: w - 212, y: 138, width: 174, height: 34), radius: 6, color: NSColor(white: 1, alpha: 0.06))
    drawText("🔖 Executive Summary  p.1", x: w - 202, y: 148, size: 11)
    fillRounded(NSRect(x: w - 212, y: 180, width: 174, height: 34), radius: 6, color: NSColor(white: 1, alpha: 0.06))
    drawText("🏷 Stamp [APPROVED]  p.1", x: w - 202, y: 190, size: 11)

    // Bottom Status Bar
    drawText("🔒 Offline Protected  •  Saved to Quarterly_Audit_2026.pdf", x: 42, y: h - 42, size: 10.5, color: NSColor(calibratedRed: 0.45, green: 0.94, blue: 0.72, alpha: 1))
    drawText("8.5 × 11.0 in  •  100%", x: w - 165, y: h - 42, size: 10.5, color: NSColor(white: 0.7, alpha: 1))
}

// IMAGE 6: macOS Native Workstation v2.0 (Dual-Pane Split View + Smart Dark Night Mode + Measure)
savePNG(name: "macos-workstation-v2.png") { _, w, h in
    let bgGrad = NSGradient(starting: NSColor(calibratedRed: 0.05, green: 0.07, blue: 0.13, alpha: 1),
                            ending: NSColor(calibratedRed: 0.10, green: 0.13, blue: 0.22, alpha: 1))!
    bgGrad.draw(in: NSRect(x: 0, y: 0, width: w, height: h), angle: 35)

    let win = NSRect(x: 24, y: 20, width: w - 48, height: h - 40)
    fillRounded(win, radius: 13, color: NSColor(calibratedRed: 0.09, green: 0.11, blue: 0.16, alpha: 1), stroke: NSColor(white: 1, alpha: 0.16))

    // macOS Traffic Lights + Tab Bar
    fillRounded(NSRect(x: 42, y: 34, width: 11, height: 11), radius: 5.5, color: .systemRed)
    fillRounded(NSRect(x: 60, y: 34, width: 11, height: 11), radius: 5.5, color: .systemYellow)
    fillRounded(NSRect(x: 78, y: 34, width: 11, height: 11), radius: 5.5, color: .systemGreen)
    drawText("EmDoc 2.0  |  ⌂  [ Board_Compliance_2026.pdf ]  [ Technical_Spec.pdf ]  +", x: 105, y: 32, size: 12, weight: .semibold)
    drawText("⌘K Commands", x: w - 130, y: 32, size: 11.5, weight: .bold, color: NSColor(calibratedRed: 0.55, green: 0.78, blue: 1, alpha: 1))

    // Toolbar
    fillRounded(NSRect(x: 25, y: 56, width: w - 50, height: 34), radius: 0, color: NSColor(calibratedRed: 0.12, green: 0.15, blue: 0.21, alpha: 1))
    drawText("← →   Page 4 / 42   |   100% ▾   |   🌙 Night   ◫ Split   📏 Measure   🔊 Read Aloud   |   [ View  Edit  Organize  Convert  E-Sign ]", x: 42, y: 66, size: 11, weight: .medium)

    // Left Pane (Smart Dark Night Paper)
    let leftPage = NSRect(x: 52, y: 108, width: 410, height: 416)
    fillRounded(leftPage, radius: 5, color: NSColor(calibratedRed: 0.08, green: 0.09, blue: 0.12, alpha: 1), stroke: NSColor.systemBlue.withAlphaComponent(0.6), lineWidth: 1.5)
    drawText("SECTION 4 — CRYPTOGRAPHIC ARCHITECTURE", x: leftPage.minX + 26, y: leftPage.minY + 28, size: 13.5, weight: .bold, color: NSColor(calibratedRed: 0.65, green: 0.82, blue: 1, alpha: 1))
    drawText("Smart Dark Night Mode (⌃⌘D) preserves natural chart & image hues.", x: leftPage.minX + 26, y: leftPage.minY + 54, size: 10.5, color: NSColor(white: 0.82, alpha: 1))
    for i in 0..<5 {
        fillRounded(NSRect(x: leftPage.minX + 26, y: leftPage.minY + 84 + CGFloat(i) * 22, width: i % 2 == 0 ? 350 : 295, height: 7), radius: 3.5, color: NSColor(white: 0.28, alpha: 1))
    }
    // Calibrated Measurement Callout
    fillRounded(NSRect(x: leftPage.minX + 26, y: leftPage.minY + 220, width: 220, height: 2), radius: 1, color: .systemPink)
    fillRounded(NSRect(x: leftPage.minX + 95, y: leftPage.minY + 200, width: 82, height: 18), radius: 9, color: .systemPink)
    drawText("4.00 ft (1:48)", x: leftPage.minX + 104, y: leftPage.minY + 202, size: 10, weight: .bold)

    // Right Split Reference Pane
    let rightPage = NSRect(x: 486, y: 108, width: 422, height: 416)
    fillRounded(rightPage, radius: 5, color: NSColor(calibratedRed: 0.08, green: 0.09, blue: 0.12, alpha: 1), stroke: NSColor(white: 1, alpha: 0.16))
    drawText("REFERENCE SPLIT PANE — APPENDIX B (p. 28/42)  [Sync ✓]", x: rightPage.minX + 22, y: rightPage.minY + 18, size: 11, weight: .bold, color: NSColor(calibratedRed: 0.45, green: 0.94, blue: 0.72, alpha: 1))
    for i in 0..<8 {
        fillRounded(NSRect(x: rightPage.minX + 22, y: rightPage.minY + 54 + CGFloat(i) * 24, width: i % 3 == 0 ? 370 : 320, height: 7), radius: 3.5, color: NSColor(white: 0.28, alpha: 1))
    }
    drawText("🔒 100% Air-Gapped Native Swift 6 + Metal + Vision Neural OCR  •  macOS Universal Binary", x: 42, y: h - 38, size: 10.5, color: NSColor(calibratedRed: 0.45, green: 0.94, blue: 0.72, alpha: 1))
}

// IMAGE 7: macOS Menu Bar Quick-Drop Extension & Home Dashboard
savePNG(name: "macos-menubar-extension-v2.png") { _, w, h in
    let bgGrad = NSGradient(starting: NSColor(calibratedRed: 0.07, green: 0.10, blue: 0.18, alpha: 1),
                            ending: NSColor(calibratedRed: 0.12, green: 0.16, blue: 0.28, alpha: 1))!
    bgGrad.draw(in: NSRect(x: 0, y: 0, width: w, height: h), angle: 60)

    // Top macOS Menu Bar
    fillRounded(NSRect(x: 0, y: 0, width: w, height: 28), radius: 0, color: NSColor(calibratedRed: 0.05, green: 0.07, blue: 0.11, alpha: 0.92))
    drawText("   EmDoc   File   Edit   Page   View   Tools   Insert   Window   Help", x: 18, y: 6, size: 12, weight: .semibold)
    fillRounded(NSRect(x: w - 210, y: 4, width: 88, height: 20), radius: 5, color: .systemBlue)
    drawText("📄 EmDoc 2.0", x: w - 202, y: 6, size: 11, weight: .bold)
    drawText("Sun 9:41 AM", x: w - 104, y: 6, size: 11.5)

    // MenuBarExtra Popover Window
    let pop = NSRect(x: w - 380, y: 36, width: 346, height: 486)
    fillRounded(pop, radius: 14, color: NSColor(calibratedRed: 0.10, green: 0.13, blue: 0.20, alpha: 0.98), stroke: NSColor(white: 1, alpha: 0.2), lineWidth: 1.2)
    if let icon = appIcon {
        icon.draw(in: NSRect(x: pop.minX + 16, y: pop.minY + 16, width: 32, height: 32))
    }
    drawText("EmDoc Quick Hub  v2.0", x: pop.minX + 58, y: pop.minY + 16, size: 13.5, weight: .bold)
    drawText("macOS Menu Bar Extension • Offline", x: pop.minX + 58, y: pop.minY + 34, size: 10.5, color: NSColor(white: 0.7, alpha: 1))

    let dropZone = NSRect(x: pop.minX + 16, y: pop.minY + 64, width: 314, height: 112)
    fillRounded(dropZone, radius: 10, color: NSColor.systemBlue.withAlphaComponent(0.14), stroke: .systemBlue, lineWidth: 1.5)
    drawText("⇣  Drop PDF or Image Files Here", x: dropZone.minX + 56, y: dropZone.minY + 34, size: 13, weight: .bold)
    drawText("Action: Quick Compress • Flatten • Markdown • Merge", x: dropZone.minX + 20, y: dropZone.minY + 62, size: 10.5, color: NSColor(white: 0.8, alpha: 1))

    let tiles = ["Open File", "New Blank", "Clipboard", "Images→PDF"]
    for (i, t) in tiles.enumerated() {
        let tx = pop.minX + 16 + CGFloat(i) * 79
        fillRounded(NSRect(x: tx, y: pop.minY + 190, width: 74, height: 48), radius: 8, color: NSColor(white: 1, alpha: 0.06))
        drawText(t, x: tx + 8, y: pop.minY + 216, size: 10, weight: .semibold)
    }

    drawText("ACTIVE DOCUMENT READING FILTER", x: pop.minX + 16, y: pop.minY + 254, size: 9.5, weight: .bold, color: NSColor(white: 0.6, alpha: 1))
    let filters = ["Day", "Night ✓", "Sepia", "E-Ink"]
    for (i, f) in filters.enumerated() {
        let fx = pop.minX + 16 + CGFloat(i) * 79
        fillRounded(NSRect(x: fx, y: pop.minY + 274, width: 74, height: 28), radius: 6, color: i == 1 ? .systemBlue : NSColor(white: 1, alpha: 0.08))
        drawText(f, x: fx + 15, y: pop.minY + 281, size: 10.5, weight: .bold)
    }

    drawText("RECENT & STARRED DOCUMENTS", x: pop.minX + 16, y: pop.minY + 320, size: 9.5, weight: .bold, color: NSColor(white: 0.6, alpha: 1))
    for (i, docName) in ["Enterprise_MSA_v4.pdf ⭐", "Q4_Financial_Report.pdf", "Architecture_Diagram.pdf"].enumerated() {
        let ry = pop.minY + 342 + CGFloat(i) * 42
        fillRounded(NSRect(x: pop.minX + 16, y: ry, width: 314, height: 36), radius: 7, color: NSColor(white: 1, alpha: 0.05))
        drawText("📄  " + docName, x: pop.minX + 26, y: ry + 10, size: 11.5, weight: .medium)
    }

    // Left Hero Caption
    drawText("EmDoc 2.0 for macOS", x: 54, y: 120, size: 32, weight: .heavy)
    drawText("Menu Bar Quick-Drop Extension + Full Native Workstation", x: 54, y: 164, size: 15, weight: .medium, color: NSColor(calibratedRed: 0.65, green: 0.82, blue: 1, alpha: 1))
    drawText("• Instant Drag-and-Drop PDF Compress, Flatten, Merge & Markdown\n• Native Finder Services & emdoc:// Automation URI Scheme\n• Universal Apple Silicon (M1–M4) & Intel Architecture", x: 54, y: 204, size: 13, color: NSColor(white: 0.85, alpha: 1))
}

print("Generated 7 Retina app & installation step images in \(outDir.path)")

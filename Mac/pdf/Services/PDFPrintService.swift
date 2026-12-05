#if os(macOS)
import AppKit
import PDFKit

/// Native macOS PDF Printing Service
/// Handles native print operations via PDFKit and AppKit, integrating directly
/// with Apple's native macOS Print Panel while preserving full vector quality.
@MainActor
public final class PDFPrintService {
    public static let shared = PDFPrintService()

    private init() {}

    /// Checks if any physical or network printers are configured in macOS
    public var hasInstalledPrinters: Bool {
        return !NSPrinter.printerNames.isEmpty
    }

    /// List of all installed printer names in macOS
    public var installedPrinterNames: [String] {
        return NSPrinter.printerNames
    }

    /// Name of the macOS system default printer
    public var defaultPrinterName: String? {
        return NSPrintInfo.defaultPrinter?.name
    }

    /// Opens macOS System Settings -> Printers & Scanners
    public func openPrinterSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.printfax") {
            NSWorkspace.shared.open(url)
        }
    }

    /// Main entry point for native macOS PDF printing
    /// - Parameters:
    ///   - document: The PDFKit document to print
    ///   - pdfView: Optional PDFView reference if available
    ///   - window: The target window to attach the print sheet to
    ///   - printerName: Optional specific printer name to target
    ///   - copies: Number of copies
    ///   - completion: Callback indicating whether print operation succeeded or was accepted
    public func print(
        document: PDFDocument?,
        pdfView: PDFView? = nil,
        from window: NSWindow? = nil,
        printerName: String? = nil,
        copies: Int = 1,
        completion: ((Bool) -> Void)? = nil
    ) {
        // 1. Resolve document from parameter or pdfView
        let resolvedDocument = document ?? pdfView?.document

        // 2. Validate that a valid PDFDocument is provided
        guard let doc = resolvedDocument, doc.pageCount > 0 else {
            NSSound.beep()
            completion?(false)
            return
        }

        // 3. Ensure all annotations are configured to print
        for i in 0..<doc.pageCount {
            if let page = doc.page(at: i) {
                for annot in page.annotations {
                    annot.shouldPrint = true
                }
            }
        }

        // 4. Configure standard calibrated NSPrintInfo
        let printInfo = (NSPrintInfo.shared.copy() as? NSPrintInfo) ?? NSPrintInfo()
        printInfo.horizontalPagination = .automatic
        printInfo.verticalPagination = .automatic
        printInfo.isHorizontallyCentered = true
        printInfo.isVerticallyCentered = true

        if let pName = printerName, let chosenPrinter = NSPrinter(name: pName) {
            printInfo.printer = chosenPrinter
        }

        if copies > 1 {
            printInfo.dictionary()[NSPrintInfo.AttributeKey.copies] = copies
        }

        // 5. Create the native PDFKit print operation
        // ScalingMode: .pageScaleToFit preserves 100% vector PDF quality, rendering sharp text and lines
        guard let printOperation = doc.printOperation(
            for: printInfo,
            scalingMode: .pageScaleToFit,
            autoRotate: true
        ) else {
            NSSound.beep()
            completion?(false)
            return
        }

        // 6. Configure Apple's native macOS print panel and progress UI
        printOperation.showsPrintPanel = true
        printOperation.showsProgressPanel = true

        // 7. Present on the target document window if available and free of modal sheets
        let targetWindow = window ?? NSApp.keyWindow ?? NSApp.mainWindow

        if let win = targetWindow, win.attachedSheet == nil {
            printOperation.runModal(
                for: win,
                delegate: nil,
                didRun: nil,
                contextInfo: nil
            )
            completion?(true)
        } else {
            // Fallback to application-modal print panel
            let success = printOperation.run()
            completion?(success)
        }
    }
}
#endif

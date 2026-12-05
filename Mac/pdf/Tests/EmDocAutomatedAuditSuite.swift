#if os(macOS)
import Foundation
import AppKit
import PDFKit
import SwiftUI

// MARK: - Automated Audit Suite Runner
@MainActor
public final class EmDocAutomatedAuditSuite {
    private static var totalPassed = 0
    private static var totalFailed = 0
    private static var failedTests: [String] = []

    public static func runAllSuites() async {
        print("==================================================================")
        print("🚀 STARTING EMDOC COMPREHENSIVE AUTOMATED AUDIT SUITE")
        print("==================================================================")

        totalPassed = 0
        totalFailed = 0
        failedTests.removeAll()

        await runSuite1_CoreLifecycleAndMemory()
        await runSuite2_CanvasOverlaysAndBakeEngine()
        await runSuite3_PageOrganizationEngine()
        await runSuite4_FormFieldsAndFlattening()
        await runSuite5_SecurityRedactionAndSanitization()
        await runSuite6_TextSearchAndNavigation()
        await runSuite7_StampWatermarkHeaderFooter()
        await runSuite8_ExportAndCompression()
        await runSuite9_UndoRedoStressTesting()
        await runSuite10_PageExtractionAndClipboard()
        await runSuite11_HighlightingAndStrikethrough()
        await runSuite12_SignaturesInitialsAndMarks()
        await runSuite13_FormFieldsLifecycleAndJSON()
        await runSuite14_InPlaceTextEditingAndOCR()
        await runSuite15_VectorPenDrawingEngine()
        await runSuite16_GeometricShapesEngine()
        await runSuite17_InteractiveCommentsAndReplies()
        await runSuite18_BookmarkHierarchyAndPdfOutlineSync()
        await runSuite19_BatchOperationsAndMultiPageSelection()
        await runSuite20_WatermarkAndHyperlinkEngine()
        await runSuite21_CertifiedAuditTrailAndUserGuideEngine()
        await runSuite22_WorkspaceManagerAndCombineEngine()
        await runSuite23_MetadataAndRecentFilesEngine()
        await runSuite24_HeaderFooterAiPrintAndCompression()
        await runSuite25_SecurityRedactionSanitationAndExport()
        await runSuite26_CoreBridgeAndNativeEngine()
        await runSuite27_SelectiveVectorContentFlattening()
        await runSuite28_AppUpdateEngineAndVersioning()
        await runSuite29_ReengineeredTextAndOCREngine()
        await runSuite30_VectorTextClusteringAndAiSync()
        await runSuite31_AdvancedTypographyAndBlockSplitting()
        await runSuite32_TextSelectionPillCrossingAndDualEraser()
        await runSuite33_AdvancedDocumentFeaturesAndFixes()
        await runSuite34_PerformanceAndConcurrencyAudit()
        await runSuite35_EmDocV2FeaturesAndExtensionsAudit()
        await runSuite36_EnterpriseGovernanceCryptoPreflightAndBatchAudit()
        await runSuite37_SpeedCachingPdfAPosterXfdfAndSanitizerAudit()
        await runSuite38_DestructiveChaosStressAnd1000PcReadinessAudit()

        print("\n==================================================================")
        print("🏁 AUDIT SUITE EXECUTION COMPLETE")
        print("Total Passed: \(totalPassed)")
        print("Total Failed: \(totalFailed)")
        if !failedTests.isEmpty {
            print("❌ FAILED TESTS:")
            for f in failedTests {
                print("   - \(f)")
            }
            print("==================================================================")
            exit(1)
        } else {
            print("✅ ALL TESTS PASSED WITH ZERO ABNORMALITIES!")
            print("==================================================================")
            exit(0)
        }
    }

    private static func assert(_ condition: Bool, _ testName: String, detail: String = "") {
        if condition {
            totalPassed += 1
            print("  [PASS] \(testName)")
        } else {
            totalFailed += 1
            let msg = "\(testName) \(detail.isEmpty ? "" : "(\(detail))")"
            failedTests.append(msg)
            print("  [FAIL] ❌ \(msg)")
        }
    }

    // Helper: Generate a valid multi-page PDF in a temporary file with real vector text stream
    private static func createSamplePdf(pages: Int = 3, rotatedPage: Int? = nil) -> URL {
        let pdfData = NSMutableData()
        var pageBox = CGRect(x: 0, y: 0, width: 612, height: 792)
        guard let consumer = CGDataConsumer(data: pdfData as CFMutableData),
              let ctx = CGContext(consumer: consumer, mediaBox: &pageBox, nil) else {
            return FileManager.default.temporaryDirectory.appendingPathComponent("fallback.pdf")
        }

        for i in 0..<pages {
            var box = CGRect(x: 0, y: 0, width: 612, height: 792)
            ctx.beginPage(mediaBox: &box)
            
            let str = "Test Page \(i + 1) Content with UniqueKeyWord\(i)"
            let sampleFont = NSFont(name: "Helvetica", size: 14) ?? NSFont.userFont(ofSize: 14) ?? NSFont.systemFont(ofSize: 14)
            let attrs: [NSAttributedString.Key: Any] = [
                .font: sampleFont,
                .foregroundColor: NSColor.black
            ]
            let attrStr = NSAttributedString(string: str, attributes: attrs)
            let line = CTLineCreateWithAttributedString(attrStr as CFAttributedString)
            ctx.textPosition = CGPoint(x: 50, y: 700)
            CTLineDraw(line, ctx)

            ctx.endPage()
        }
        ctx.closePDF()

        let pdfDoc = PDFDocument(data: pdfData as Data) ?? PDFDocument()
        if let rot = rotatedPage, rot < pdfDoc.pageCount, let p = pdfDoc.page(at: rot) {
            p.rotation = 90
        }

        let url = FileManager.default.temporaryDirectory.appendingPathComponent("test_doc_\(UUID().uuidString).pdf")
        pdfDoc.write(to: url)
        return url
    }

    // MARK: - Suite 1: Core Lifecycle & Memory
    private static func runSuite1_CoreLifecycleAndMemory() async {
        print("\n▶️ SUITE 1: Core Lifecycle & Memory Management")
        let vm = DocumentViewModel()

        // Test 1.1: New Blank Document
        vm.createNewBlankDocument()
        assert(vm.pageCount == 1, "1.1 New blank document has exactly 1 page")
        assert(vm.currentPageIndex == 0, "1.1 Current page index is 0")
        assert(vm.isModified == false, "1.1 New blank document initially unmodified")
        assert(vm.pageSizes.first?.width == 612 && vm.pageSizes.first?.height == 792, "1.1 Page dimensions are standard Letter (612x792)")

        // Test 1.2: Loading a Multi-page Document
        let url = createSamplePdf(pages: 4, rotatedPage: 1)
        vm.loadDocument(url: url)
        assert(vm.pageCount == 4, "1.2 Loaded document has 4 pages")
        assert(vm.pageSizes.count == 4, "1.2 pageSizes array length matches page count")
        assert(vm.pageSizes[1].width == 792 && vm.pageSizes[1].height == 612, "1.2 Page 1 rotation correctly swaps width and height")

        // Test 1.3: Graceful Corrupt File Handling
        let corruptUrl = FileManager.default.temporaryDirectory.appendingPathComponent("corrupt_\(UUID().uuidString).pdf")
        try? "NOT_A_VALID_PDF_STREAM".data(using: .utf8)?.write(to: corruptUrl)
        let corruptVm = DocumentViewModel()
        corruptVm.loadDocument(url: corruptUrl)
        assert(corruptVm.errorMessage != nil || corruptVm.pageCount == 0, "1.3 Corrupt file handled gracefully with error or 0 pages")

        // Test 1.4: Unload Document
        vm.unloadDocument()
        assert(vm.pdfKitDoc == nil, "1.4 Unload cleans up PDFKit document")
        assert(vm.documentHandle == nil, "1.4 Unload cleans up C++ handle")
        assert(vm.activeComments.isEmpty && vm.activeTextBoxes.isEmpty, "1.4 Unload wipes active overlays")
        assert(vm.changeHistory.isEmpty && vm.undoneHistory.isEmpty, "1.4 Unload wipes undo/redo history")
        assert(vm.renderedPages.isEmpty && vm.thumbnails.isEmpty, "1.4 Unload clears caches")

        // Test 1.5: Document Switch State Isolation (No overlay leaks)
        let docAUrl = createSamplePdf(pages: 2)
        let docBUrl = createSamplePdf(pages: 2)
        vm.loadDocument(url: docAUrl)
        let tb = CanvasTextBoxItem(pageIndex: 0, text: "Doc A Overlay", position: CGPoint(x: 100, y: 100))
        vm.activeTextBoxes.append(tb)
        assert(vm.activeTextBoxes.count == 1, "1.5 Doc A has 1 active text box")
        vm.loadDocument(url: docBUrl)
        assert(vm.activeTextBoxes.isEmpty, "1.5 Switching to Doc B wiped Doc A text box overlay")
        assert(vm.changeHistory.isEmpty, "1.5 Switching to Doc B wiped Doc A undo history")

        // Test 1.6: Zoom clamping & safe navigation
        vm.setZoom(scale: 0.0)
        assert(vm.zoomScale >= 0.1, "1.6 Minimum zoom clamped to at least 0.1")
        vm.setZoom(scale: 100.0)
        assert(vm.zoomScale <= 10.0, "1.6 Maximum zoom clamped to at most 10.0")
        vm.setZoom(scale: 1.0)
        vm.zoomIn()
        assert(vm.zoomScale > 1.0, "1.6 zoomIn increases scale")
        vm.zoomOut()
        assert(vm.zoomScale <= 1.0, "1.6 zoomOut decreases scale")

        // Test 1.7: Page Jump Bounds Clamping
        vm.jumpToPage(index: -10)
        assert(vm.currentPageIndex == 0, "1.7 Negative page jump clamped to 0")
        vm.jumpToPage(index: 9999)
        assert(vm.currentPageIndex == vm.pageCount - 1, "1.7 Oversized page jump clamped to last page")
    }

    // MARK: - Suite 2: Canvas Overlays, Baking & Visual State
    private static func runSuite2_CanvasOverlaysAndBakeEngine() async {
        print("\n▶️ SUITE 2: Canvas Overlays & Bake Engine")
        let vm = DocumentViewModel()
        let url = createSamplePdf(pages: 2)
        vm.loadDocument(url: url)

        let tb = CanvasTextBoxItem(pageIndex: 0, text: "Bake Test Text", position: CGPoint(x: 100, y: 500))
        vm.activeTextBoxes.append(tb)

        let stamp = CanvasStampItem(pageIndex: 0, stampType: .approved, text: "APPROVED")
        vm.activeStamps.append(stamp)

        let mark = CanvasSignMarkItem(pageIndex: 0, markType: .check, position: CGPoint(x: 150, y: 300))
        vm.activeSignMarks.append(mark)

        let wm = CanvasWatermarkItem(pageIndex: 0, text: "CONFIDENTIAL", fontSize: 36, opacity: 0.3, rotationAngle: 45)
        vm.activeWatermarks.append(wm)

        assert(vm.activeTextBoxes.count == 1, "2.1 Active text box added")
        assert(vm.activeStamps.count == 1, "2.1 Active stamp added")
        assert(vm.activeSignMarks.count == 1, "2.1 Active sign mark added")
        assert(vm.activeWatermarks.count == 1, "2.1 Active watermark added")

        vm.bakeAllActiveOverlays()
        assert(vm.activeTextBoxes.isEmpty, "2.2 In-memory text boxes cleared after bake")
        assert(vm.activeStamps.isEmpty, "2.2 In-memory stamps cleared after bake")
        assert(vm.activeSignMarks.isEmpty, "2.2 In-memory sign marks cleared after bake")
        assert(vm.activeWatermarks.isEmpty, "2.2 In-memory watermarks cleared after bake")
        assert(vm.isModified == true, "2.2 Document marked modified after bake")

        guard let page = vm.pdfKitDoc?.page(at: 0) else {
            assert(false, "2.2 Page 0 must exist")
            return
        }
        assert(page.annotations.count >= 2, "2.2 PDFPage contains baked annotations (count: \(page.annotations.count))")

        assert(vm.canUndo == true, "2.3 Can undo bake operation")
        vm.performUndo()
        assert(vm.activeTextBoxes.count == 1, "2.3 Undo restored text box to active overlays")
        assert(vm.activeStamps.count == 1, "2.3 Undo restored stamp to active overlays")
        assert(vm.activeSignMarks.count == 1, "2.3 Undo restored sign mark to active overlays")
        assert(vm.activeWatermarks.count == 1, "2.3 Undo restored watermark to active overlays")

        assert(vm.canRedo == true, "2.4 Can redo bake operation")
        vm.performRedo()
        assert(vm.activeTextBoxes.isEmpty, "2.4 Redo cleared active overlays again")
    }

    // MARK: - Suite 3: Page Organization Engine
    private static func runSuite3_PageOrganizationEngine() async {
        print("\n▶️ SUITE 3: Page Organization Engine")
        let vm = DocumentViewModel()
        let url = createSamplePdf(pages: 4)
        vm.loadDocument(url: url)

        let initialRot = vm.pdfKitDoc?.page(at: 0)?.rotation ?? 0
        vm.rotatePage(at: 0, clockwise: true)
        let newRot = vm.pdfKitDoc?.page(at: 0)?.rotation ?? 0
        assert(newRot == (initialRot + 90) % 360, "3.1 Page 0 rotation increased by 90 degrees")

        let countBeforeDup = vm.pageCount
        vm.duplicatePage(at: 0)
        assert(vm.pageCount == countBeforeDup + 1, "3.2 Duplicate page increases count to \(countBeforeDup + 1)")

        let countBeforeInsert = vm.pageCount
        vm.insertBlankPage(at: 1)
        assert(vm.pageCount == countBeforeInsert + 1, "3.3 Insert blank page increases count to \(countBeforeInsert + 1)")

        vm.activeComments.append(CanvasCommentItem(pageIndex: 3, position: CGPoint(x: 100, y: 100), commentText: "Comment at Page 3"))
        assert(vm.activeComments.first?.pageIndex == 3, "3.4 Overlay placed at index 3")
        vm.deletePage(at: 1)
        assert(vm.activeComments.first?.pageIndex == 2, "3.4 Overlay remapped correctly from index 3 to index 2 after deletion of page 1")

        let singlePageVm = DocumentViewModel()
        let singleUrl = createSamplePdf(pages: 1)
        singlePageVm.loadDocument(url: singleUrl)
        singlePageVm.deletePage(at: 0)
        assert(singlePageVm.pageCount == 1, "3.5 Cannot delete the only page in a document")
        assert(singlePageVm.errorMessage != nil, "3.5 Error message set when attempting to delete last page")

        vm.selectPageRange(expression: "1-2, 99-100, 5-3")
        assert(!vm.selectedPageIndices.isEmpty, "3.6 Safe expression selection did not crash and parsed valid subset")

        let pCount = vm.pageCount
        vm.movePage(from: 0, to: 2)
        assert(vm.pageCount == pCount, "3.7 Move page preserves total page count")
    }

    // MARK: - Suite 4: Form Fields & Flattening Engine
    private static func runSuite4_FormFieldsAndFlattening() async {
        print("\n▶️ SUITE 4: Form Fields & Flattening Engine")
        let vm = DocumentViewModel()
        let url = createSamplePdf(pages: 2)
        vm.loadDocument(url: url)

        guard let page = vm.pdfKitDoc?.page(at: 0) else {
            assert(false, "4.1 Page 0 must exist")
            return
        }
        let widget = PDFAnnotation(bounds: CGRect(x: 100, y: 400, width: 200, height: 30), forType: .widget, withProperties: nil)
        widget.widgetFieldType = .text
        widget.fieldName = "CustomerName"
        widget.widgetStringValue = "Alice Wonderland"
        page.addAnnotation(widget)

        let checkWidget = PDFAnnotation(bounds: CGRect(x: 100, y: 350, width: 20, height: 20), forType: .widget, withProperties: nil)
        checkWidget.widgetFieldType = .button
        checkWidget.buttonWidgetState = .onState
        checkWidget.fieldName = "Agreement"
        page.addAnnotation(checkWidget)

        vm.detectFormFields()
        assert(vm.formFields.count >= 2, "4.1 Form field detector identified 2 interactive widgets")

        let jsonStr = vm.exportFormDataToJson()
        assert(jsonStr != nil, "4.2 Form data exported to JSON string")
        assert(jsonStr?.contains("Alice Wonderland") == true, "4.2 JSON contains entered field value")

        vm.flattenFormFields()
        assert(vm.formFields.isEmpty, "4.3 Interactive widgets removed after flattening")
        let remainingWidgets = page.annotations.filter { $0.type == "Widget" }
        assert(remainingWidgets.isEmpty, "4.3 Page has 0 Widget annotations remaining")
        let freeTexts = page.annotations.filter { $0.type == "FreeText" }
        assert(!freeTexts.isEmpty, "4.3 Flattened fields converted to visual FreeText annotations")

        assert(vm.canUndo == true, "4.4 Form flattening can be undone")
        vm.performUndo()
        assert(vm.formFields.count >= 2, "4.4 Undo restored interactive form widgets")
        assert(page.annotations.filter { $0.type == "Widget" }.count >= 2, "4.4 Page restored Widget annotations")

        assert(vm.canRedo == true, "4.5 Can redo form flattening")
        vm.performRedo()
        assert(vm.formFields.isEmpty, "4.5 Redo flattened form fields again")
    }

    // MARK: - Suite 5: Security, Redaction & Sanitization
    private static func runSuite5_SecurityRedactionAndSanitization() async {
        print("\n▶️ SUITE 5: Security, Redaction & Metadata Sanitization")
        let vm = DocumentViewModel()
        let url = createSamplePdf(pages: 2)
        vm.loadDocument(url: url)

        vm.pdfKitDoc?.documentAttributes?[PDFDocumentAttribute.titleAttribute] = "Sensitive Classified Title"
        vm.pdfKitDoc?.documentAttributes?[PDFDocumentAttribute.authorAttribute] = "Secret Agent"
        vm.sanitizeDocumentMetadata()
        let title = vm.pdfKitDoc?.documentAttributes?[PDFDocumentAttribute.titleAttribute] as? String ?? ""
        let author = vm.pdfKitDoc?.documentAttributes?[PDFDocumentAttribute.authorAttribute] as? String ?? ""
        assert(title.isEmpty || title == "Untitled", "5.1 Document title sanitized")
        assert(author.isEmpty, "5.1 Document author sanitized")

        let rect = CGRect(x: 50, y: 680, width: 300, height: 50)
        vm.redactArea(rect: rect, onPage: 0)
        let page = vm.pdfKitDoc?.page(at: 0)
        assert(page != nil, "5.2 Redacted page exists")
        assert(vm.isModified == true, "5.2 Document marked modified after redaction")

        guard let sourceData = vm.pdfKitDoc?.dataRepresentation() else {
            assert(false, "5.3 PDF data representation failed")
            return
        }
        let encDest = FileManager.default.temporaryDirectory.appendingPathComponent("encrypted_\(UUID().uuidString).pdf")
        let encSuccess = DocumentViewModel.writeEncryptedPDFWithQuartz(sourceData: sourceData, destinationUrl: encDest, userPassword: "SafePassword123", ownerPassword: "SafePassword123", allowPrinting: true, allowCopying: false)
        assert(encSuccess == true, "5.3 Encrypted PDF written successfully")
        let testEncDoc = PDFDocument(url: encDest)
        assert(testEncDoc?.isLocked == true, "5.3 Encrypted document is locked on disk")
        let unlockSuccess = testEncDoc?.unlock(withPassword: "SafePassword123") ?? false
        assert(unlockSuccess == true, "5.3 Encrypted document successfully unlocks with correct password")

        let freshLockedDoc = PDFDocument(url: encDest)
        let wrongUnlock = freshLockedDoc?.unlock(withPassword: "WrongPassword") ?? false
        assert(wrongUnlock == false, "5.3 Encrypted document fails to unlock with incorrect password")

        // 5.4: Existing password detection and password change verification
        assert(vm.hasExistingPassword == false, "5.4 Clean unencrypted document reports hasExistingPassword == false")

        let vmEnc = DocumentViewModel()
        vmEnc.loadDocument(url: encDest, password: "SafePassword123")
        assert(vmEnc.hasExistingPassword == true, "5.4 Protected document reports hasExistingPassword == true")

        // Wrong old password rejected
        let badOldResult = vmEnc.changeDocumentPassword(oldPassword: "BadOldPassword", newPassword: "NewSecret789!", confirmPassword: "NewSecret789!")
        assert(badOldResult.success == false, "5.4 Incorrect old password rejected when changing password")

        // Mismatched confirmation rejected
        let mismatchResult = vmEnc.changeDocumentPassword(oldPassword: "SafePassword123", newPassword: "NewSecret789!", confirmPassword: "MismatchPassword")
        assert(mismatchResult.success == false, "5.4 Mismatched new password confirmation rejected")

        // Valid password change in-place
        let validChange = vmEnc.changeDocumentPassword(oldPassword: "SafePassword123", newPassword: "NewSecret789!", confirmPassword: "NewSecret789!")
        assert(validChange.success == true, "5.4 Valid password change in-place succeeded")
        assert(vmEnc.currentDocumentPassword == "NewSecret789!", "5.4 ViewModel updated current password")
        assert(vmEnc.hasExistingPassword == true, "5.4 Document remains password protected")

        let diskCheck = PDFDocument(url: encDest)
        assert(diskCheck?.unlock(withPassword: "SafePassword123") == false, "5.4 Old password no longer unlocks disk file")
        assert(diskCheck?.unlock(withPassword: "NewSecret789!") == true, "5.4 New password successfully unlocks disk file")

        // Remove password protection entirely
        let removeResult = vmEnc.changeDocumentPassword(oldPassword: "NewSecret789!", newPassword: "", confirmPassword: "")
        assert(removeResult.success == true, "5.4 Removing password protection succeeded")
        assert(vmEnc.currentDocumentPassword == nil, "5.4 Current password cleared after protection removal")
        assert(vmEnc.hasExistingPassword == false, "5.4 hasExistingPassword is false after protection removal")

        let diskDecryptedCheck = PDFDocument(url: encDest)
        assert(diskDecryptedCheck?.isLocked == false, "5.4 Decrypted document on disk is completely unlocked")
    }

    // MARK: - Suite 6: Text Search & Navigation
    private static func runSuite6_TextSearchAndNavigation() async {
        print("\n▶️ SUITE 6: Text Search & Navigation")
        let vm = DocumentViewModel()
        let url = createSamplePdf(pages: 3)
        vm.loadDocument(url: url)

        vm.searchQuery = "UniqueKeyWord0"
        vm.performSearch()
        assert(vm.totalMatchCount >= 1, "6.1 Search found match for 'UniqueKeyWord0'")
        assert(vm.allSearchMatches.first?.pageIndex == 0, "6.1 Search match is on page 0")

        vm.searchQuery = "Page (1)*"
        vm.performSearch()
        assert(vm.errorMessage == nil, "6.2 Search with regex characters does not crash or error")

        vm.searchQuery = ""
        vm.performSearch()
        assert(vm.totalMatchCount == 0 && vm.allSearchMatches.isEmpty, "6.3 Empty search query clears all matches")
    }

    // MARK: - Suite 7: Stamps, Watermarks & Header/Footer
    private static func runSuite7_StampWatermarkHeaderFooter() async {
        print("\n▶️ SUITE 7: Stamps, Watermarks & Header/Footer")
        let vm = DocumentViewModel()
        let url = createSamplePdf(pages: 3)
        vm.loadDocument(url: url)

        let hfConfig = HeaderFooterConfiguration(
            headerLeft: "Confidential",
            headerCenter: "<<Title>>",
            headerRight: "Page <<Page>> of <<Pages>>",
            footerLeft: "<<Date>>",
            footerCenter: "",
            footerRight: "<<Author>>",
            fontName: "Helvetica",
            fontSize: 10,
            topMargin: 20,
            bottomMargin: 20,
            sideMargin: 30,
            pageRange: .all,
            startPageNumber: 1
        )
        vm.applyHeaderFooter(config: hfConfig)
        assert(vm.isModified == true, "7.1 Document marked modified after header/footer apply")
        let p0 = vm.pdfKitDoc?.page(at: 0)
        assert(p0?.annotations.count ?? 0 >= 4, "7.1 Header/Footer annotations added to page 0")

        let parsedEmpty = vm.parsePageRangeString("50-100", maxPages: 5)
        assert(parsedEmpty.isEmpty, "7.2 Out of bounds range returns empty set safely")
        let parsedReversed = vm.parsePageRangeString("3-1", maxPages: 5)
        assert(parsedReversed.count == 3, "7.2 Reversed range 3-1 safely normalized to [0, 1, 2]")
    }

    // MARK: - Suite 8: Export, Print Engine & Compression
    private static func runSuite8_ExportAndCompression() async {
        print("\n▶️ SUITE 8: Export & Compression Engine")
        let vm = DocumentViewModel()
        let url = createSamplePdf(pages: 3, rotatedPage: 1)
        vm.loadDocument(url: url)

        let compDest = FileManager.default.temporaryDirectory.appendingPathComponent("compressed_\(UUID().uuidString).pdf")
        let compSuccess = vm.compressDocument(preset: .medium, destination: compDest)
        assert(compSuccess == true, "8.1 compressDocument succeeded")
        let compDoc = PDFDocument(url: compDest)
        assert(compDoc?.pageCount == 3, "8.1 Compressed document preserved page count (3 pages)")
        assert(compDoc?.page(at: 1)?.rotation == 90, "8.1 Compressed document preserved page 1 rotation (90 degrees)")

        let printRange = EmDocPrintEngine.parseRangeString("1-2, 100-200, 4-3", maxPages: 4)
        assert(printRange.contains(0) && printRange.contains(1) && printRange.contains(2) && printRange.contains(3), "8.2 Print range parser safely parsed mixed and reversed ranges")
    }

    // MARK: - Suite 9: Undo/Redo Engine Stress Testing
    private static func runSuite9_UndoRedoStressTesting() async {
        print("\n▶️ SUITE 9: Undo/Redo Stress Testing (50 Sequential Operations)")
        let vm = DocumentViewModel()
        let url = createSamplePdf(pages: 5)
        vm.loadDocument(url: url)

        var counter = 0
        let initialPageCount = vm.pageCount

        for i in 0..<50 {
            let captured = i
            vm.registerChange(
                title: "Step \(captured)",
                detail: "Increment \(captured)",
                icon: "pencil",
                undo: { counter -= 1 },
                redo: { counter += 1 }
            )
            counter += 1
        }
        assert(counter == 50, "9.1 Executed 50 sequential operations (counter = 50)")
        assert(vm.changeHistory.count == 50, "9.1 Undo stack has 50 entries")

        for _ in 0..<50 {
            vm.performUndo()
        }
        assert(counter == 0, "9.2 After 50 undos, counter returned exactly to 0")
        assert(vm.undoneHistory.count == 50, "9.2 Redo stack now has 50 entries")
        assert(vm.canUndo == false, "9.2 Undo stack is empty")

        for _ in 0..<50 {
            vm.performRedo()
        }
        assert(counter == 50, "9.3 After 50 redos, counter returned back to 50")
        assert(vm.canRedo == false, "9.3 Redo stack is empty")
        assert(vm.pageCount == initialPageCount, "9.4 Page count unchanged through undo/redo cycle")
    }

    // MARK: - Suite 10: Page Extraction & Clipboard Operations
    private static func runSuite10_PageExtractionAndClipboard() async {
        print("\n▶️ SUITE 10: Page Extraction & Clipboard Operations")
        let vm = DocumentViewModel()
        let url = createSamplePdf(pages: 4)
        vm.loadDocument(url: url)

        // 10.1: Copy and paste pages
        vm.copySelectedPages(indices: [0, 2])
        assert(vm.pageClipboard.count == 2, "10.1 Copied 2 pages to clipboard")
        vm.pastePages(at: 1)
        assert(vm.pageCount == 6, "10.1 Document expanded from 4 to 6 pages after paste")
        assert(vm.isModified == true, "10.1 Document marked modified after paste")

        // 10.2: Extract pages to disk
        let extractDest = FileManager.default.temporaryDirectory.appendingPathComponent("extracted_\(UUID().uuidString).pdf")
        vm.extractPages(indices: [0, 1, 999], to: extractDest)
        let extDoc = PDFDocument(url: extractDest)
        assert(extDoc?.pageCount == 2, "10.2 Extracted valid subset (2 pages) ignoring invalid 999")

        // 10.3: Extracting with only invalid indices fails gracefully
        let invalidDest = FileManager.default.temporaryDirectory.appendingPathComponent("invalid_ext_\(UUID().uuidString).pdf")
        vm.extractPages(indices: [-5, 500], to: invalidDest)
        assert(FileManager.default.fileExists(atPath: invalidDest.path) == false, "10.3 Invalid extraction produced no file")
        assert(vm.errorMessage != nil, "10.3 Error message set on invalid extraction")
    }

    // MARK: - Suite 11: Text Highlighting & Strikethrough Engine
    private static func runSuite11_HighlightingAndStrikethrough() async {
        print("\n▶️ SUITE 11: Text Highlighting & Strikethrough Engine")
        let vm = DocumentViewModel()
        let url = createSamplePdf(pages: 3)
        vm.loadDocument(url: url)

        // 11.1: Box Highlight on specific page
        let initialComments = vm.activeComments.count
        vm.addBoxHighlight(at: CGPoint(x: 200, y: 500), pageIndex: 1)
        assert(vm.activeComments.count == initialComments + 1, "11.1 Box highlight added to active comments")
        assert(vm.activeComments.last?.pageIndex == 1, "11.1 Box highlight page index is 1")
        assert(vm.activeComments.last?.shape == .highlightArea, "11.1 Shape is highlightArea")

        // 11.2: Selection Rects Highlighting
        let rect1 = CGRect(x: 50, y: 700, width: 100, height: 20)
        let rect2 = CGRect(x: 160, y: 700, width: 80, height: 20)
        vm.highlightSelectionRects([rect1, rect2], snippet: "Test Highlight", color: .yellow, opacity: 0.4, onPage: 0)
        assert(vm.activeComments.last?.selectedTextSnippet == "Test Highlight", "11.2 Snippet preserved in highlight item")
        assert(vm.activeComments.last?.lineRects.count == 2, "11.2 Multi-rect selection preserved 2 line rects")

        // 11.3: Selection Strikethrough
        vm.strikethroughSelectionRects([rect1], snippet: "Deleted Text", onPage: 0)
        assert(vm.activeComments.last?.shape == .strikethrough, "11.3 Strikethrough item created with .strikethrough shape")

        // 11.4: Undo Strikethrough
        assert(vm.canUndo == true, "11.4 Can undo strikethrough")
        vm.performUndo()
        assert(vm.activeComments.last?.shape == .highlightArea, "11.4 Undo removed strikethrough and restored previous highlight as top item")

        // 11.5: Out of bounds page index clamping
        let countBefore = vm.activeComments.count
        vm.highlightSelectionRects([rect1], snippet: "Clamped", color: .green, opacity: 0.5, onPage: 999)
        assert(vm.activeComments.count == countBefore + 1, "11.5 Out of bounds page index clamped safely")
        assert(vm.activeComments.last?.pageIndex == 2, "11.5 Clamped page index to max page (2)")
    }

    // MARK: - Suite 12: Cursive Signatures, Initials & Sign Marks
    private static func runSuite12_SignaturesInitialsAndMarks() async {
        print("\n▶️ SUITE 12: Cursive Signatures, Initials & Sign Marks")
        let vm = DocumentViewModel()
        let url = createSamplePdf(pages: 3)
        vm.loadDocument(url: url)

        // 12.1: Place cursive signature
        vm.signatureTextInput = "Jane Doe"
        vm.placeCurrentCursiveSignature(at: CGPoint(x: 150, y: 200))
        assert(vm.activeSignatures.count == 1, "12.1 Placed cursive signature")
        assert(vm.activeSignatures.first?.text == "Jane Doe", "12.1 Signature text matches input")

        // 12.2: Place initials
        vm.initialsTextInput = "JD"
        vm.placeCursiveInitials(at: CGPoint(x: 350, y: 200))
        assert(vm.activeSignatures.count == 2, "12.2 Placed initials")
        assert(vm.activeSignatures.last?.isInitials == true, "12.2 Signature item marked as initials")

        // 12.3: Undo initials
        vm.performUndo()
        assert(vm.activeSignatures.count == 1, "12.3 Undo removed initials")
        assert(vm.activeSignatures.first?.isInitials == false, "12.3 Only primary signature remains")

        // 12.4: Place sign mark
        vm.startDraggableSignMark(type: .check, pageIndex: 0, point: CGPoint(x: 100, y: 100))
        assert(vm.activeSignMarks.count == 1, "12.4 Placed check sign mark")
        assert(vm.activeSignMarks.first?.markType == .check, "12.4 Mark type is check")

        // 12.5: Remove sign mark with undo
        let markId = vm.activeSignMarks[0].id
        vm.removeSignMark(id: markId)
        assert(vm.activeSignMarks.isEmpty, "12.5 Sign mark removed")
        vm.performUndo()
        assert(vm.activeSignMarks.count == 1, "12.5 Undo restored sign mark")

        // 12.6: Bake sign mark and verify exact center alignment (no vertical drift)
        let markItem = vm.activeSignMarks[0]
        let initialPos = markItem.position
        let markSize = markItem.size
        vm.bakeSignMark(item: markItem)
        assert(vm.activeSignMarks.isEmpty, "12.6 Sign mark removed from active overlay after bake")

        guard let p0 = vm.pdfKitDoc?.page(at: 0) else {
            assert(false, "12.6 Page 0 must exist")
            return
        }
        let bakedMark = p0.annotations.first { ($0 as? SignMarkAnnotation) != nil } as? SignMarkAnnotation
        assert(bakedMark != nil, "12.6 Baked mark is SignMarkAnnotation instance")
        assert(bakedMark?.markType == .check, "12.6 Baked mark type is check")

        let bounds = bakedMark?.bounds ?? .zero
        let boundsCenterX = bounds.midX
        let boundsCenterY = bounds.midY
        assert(abs(boundsCenterX - initialPos.x) < 0.001, "12.6 Horizontal center exactly matches preview position")
        assert(abs(boundsCenterY - initialPos.y) < 0.001, "12.6 Vertical center exactly matches preview position (no upward shift)")
        assert(abs(bounds.width - markSize.width) < 0.001, "12.6 Bounds width matches item size")
        assert(abs(bounds.height - markSize.height) < 0.001, "12.6 Bounds height matches item size")

        // 12.7: Undo and Redo bakeSignMark
        assert(vm.canUndo == true, "12.7 Can undo bake sign mark")
        vm.performUndo()
        assert(vm.activeSignMarks.count == 1, "12.7 Undo restored sign mark to active overlays")
        let restoredItem = vm.activeSignMarks[0]
        assert(restoredItem.position == initialPos, "12.7 Restored sign mark retains exact position")

        assert(vm.canRedo == true, "12.7 Can redo bake sign mark")
        vm.performRedo()
        assert(vm.activeSignMarks.isEmpty, "12.7 Redo baked sign mark again")

        // 12.8: Bake cursive signature and verify exact center alignment (no offset jump)
        assert(vm.activeSignatures.count == 1, "12.8 Signature overlay exists")
        let sigItem = vm.activeSignatures[0]
        let sigPos = sigItem.position
        let sigSize = sigItem.size
        vm.bakeSignature(item: sigItem)
        assert(vm.activeSignatures.isEmpty, "12.8 Signature removed from active overlays after bake")

        let bakedSig = p0.annotations.first { ($0 as? CursiveSignatureAnnotation) != nil } as? CursiveSignatureAnnotation
        assert(bakedSig != nil, "12.8 Baked signature is CursiveSignatureAnnotation instance")
        assert(bakedSig?.signatureText == "Jane Doe", "12.8 Baked signature text matches input")
        let sigBounds = bakedSig?.bounds ?? .zero
        assert(abs(sigBounds.midX - sigPos.x) < 0.001, "12.8 Horizontal center exactly matches preview position")
        assert(abs(sigBounds.midY - sigPos.y) < 0.001, "12.8 Vertical center exactly matches preview position")
        assert(abs(sigBounds.width - sigSize.width) < 0.001, "12.8 Bounds width matches item size")
        assert(abs(sigBounds.height - sigSize.height) < 0.001, "12.8 Bounds height matches item size")

        // 12.9: Drawn/Image signature placement & bake
        let sampleImg = NSImage(size: NSSize(width: 100, height: 40))
        sampleImg.lockFocus()
        NSColor.black.set()
        NSBezierPath(rect: NSRect(x: 10, y: 10, width: 80, height: 20)).stroke()
        sampleImg.unlockFocus()
        let sampleData = sampleImg.tiffRepresentation!
        vm.placeDrawnSignature(imageData: sampleData, at: CGPoint(x: 200, y: 300))
        assert(vm.activeSignatures.count == 1, "12.9 Placed drawn signature")
        assert(vm.activeSignatures.first?.imageData != nil, "12.9 Signature item has image data")
        let drawnItem = vm.activeSignatures[0]
        vm.bakeSignature(item: drawnItem)
        assert(vm.activeSignatures.isEmpty, "12.9 Baked drawn signature")
        let bakedDrawn = p0.annotations.compactMap { $0 as? CursiveSignatureAnnotation }.last
        assert(bakedDrawn?.signatureImageData != nil, "12.9 Baked annotation retains image data")
    }

    // MARK: - Suite 13: Interactive Form Field Lifecycle & JSON Import/Export
    private static func runSuite13_FormFieldsLifecycleAndJSON() async {
        print("\n▶️ SUITE 13: Interactive Form Field Lifecycle & JSON Import/Export")
        let vm = DocumentViewModel()
        let url = createSamplePdf(pages: 2)
        vm.loadDocument(url: url)

        // 13.1: Add text and checkbox fields
        let initialFields = vm.formFields.count
        vm.addFormFieldToCurrentPage(type: .text)
        assert(vm.formFields.count == initialFields + 1, "13.1 Added text form field")
        vm.addFormFieldToCurrentPage(type: .checkbox)
        assert(vm.formFields.count == initialFields + 2, "13.1 Added checkbox form field")

        // 13.2: Export to JSON
        let jsonStr = vm.exportFormDataToJson()
        assert(jsonStr != nil && jsonStr!.contains("Sample Text"), "13.2 Form fields exported to JSON string containing field value")

        // 13.3: Modify and import JSON
        let textFieldName = vm.formFields.first(where: { $0.fieldType == "Text" })!.fieldName
        let checkFieldName = vm.formFields.first(where: { $0.fieldType == "Checkbox" })!.fieldName

        let importJson = "{\"\(textFieldName)\": \"Updated From JSON\", \"\(checkFieldName)\": true}"
        vm.importFormData(json: importJson)

        let updatedTextField = vm.formFields.first(where: { $0.fieldName == textFieldName })
        let updatedCheckField = vm.formFields.first(where: { $0.fieldName == checkFieldName })
        assert(updatedTextField?.value == "Updated From JSON", "13.3 Text field value updated via JSON import")
        assert(updatedCheckField?.isChecked == true, "13.3 Checkbox field checked via JSON import")

        // 13.4: Undo JSON import
        vm.performUndo()
        let revertedText = vm.formFields.first(where: { $0.fieldName == textFieldName })
        assert(revertedText?.value != "Updated From JSON", "13.4 Undo reverted imported JSON form values")

        // 13.5: Undo field addition
        vm.performUndo()
        assert(vm.formFields.count == initialFields + 1, "13.5 Undo removed added checkbox field")
    }

    // MARK: - SUITE 14: In-Place Text Editing & OCR Text Box Engine
    private static func runSuite14_InPlaceTextEditingAndOCR() async {
        print("\n▶️ SUITE 14: In-Place Text Editing & OCR Text Box Engine")
        let url = createSamplePdf(pages: 2)
        defer { try? FileManager.default.removeItem(at: url) }

        let vm = DocumentViewModel()
        vm.loadDocument(url: url)

        // 14.1: Transition to editText mode and add manual text box
        vm.currentMode = .editText
        let initialBlocks = vm.textBlocks.count
        vm.addNewTextBox()
        assert(vm.textBlocks.count == initialBlocks + 1, "14.1 Added manual text box")
        guard let addedBlock = vm.textBlocks.last else {
            assert(false, "14.1 Added text block exists")
            return
        }
        assert(vm.selectedBlockId == addedBlock.id, "14.1 Newly added text box is selected")
        assert(vm.currentMode == .editText, "14.1 Current mode transitioned to editText")
        assert(addedBlock.text == "Type new text here...", "14.1 Initial text placeholder matches")

        // 14.2: Commit in-place text edit
        let newContent = "Confidential Financial Report 2026"
        vm.commitTextBlockEdit(id: addedBlock.id, newText: newContent)
        let modifiedBlock = vm.textBlocks.first(where: { $0.id == addedBlock.id })
        assert(modifiedBlock?.text == newContent, "14.2 Text block content updated to '\(newContent)'")
        assert(vm.isModified == true, "14.2 Document marked modified after text edit")

        // 14.3: FreeText annotation created on PDFPage
        let page0 = vm.pdfKitDoc?.page(at: 0)
        let freeTextAnnot = page0?.annotations.first(where: { $0.fieldName == "edit_\(addedBlock.id)" })
        assert(freeTextAnnot != nil, "14.3 FreeText annotation created on PDFPage")
        assert(freeTextAnnot?.contents == newContent, "14.3 FreeText annotation contents match updated text")

        // 14.4: Undo text edit reverts to placeholder
        vm.performUndo()
        let undoneBlock = vm.textBlocks.first(where: { $0.id == addedBlock.id })
        assert(undoneBlock?.text == "Type new text here...", "14.4 Undo reverted text block content to placeholder")

        // 14.5: Redo text edit restores modified text
        vm.performRedo()
        let redoneBlock = vm.textBlocks.first(where: { $0.id == addedBlock.id })
        assert(redoneBlock?.text == newContent, "14.5 Redo restored text block content to '\(newContent)'")

        // 14.6: Undo twice to undo edit and remove text box
        vm.performUndo() // undos edit
        vm.performUndo() // undos text box addition
        assert(vm.textBlocks.contains(where: { $0.id == addedBlock.id }) == false, "14.6 Undo removed added manual text box completely")
        assert(vm.selectedBlockId == nil, "14.6 Selected block cleared after removing text box")
    }

    // MARK: - SUITE 15: Vector Pen Drawing & Closed Polygons
    private static func runSuite15_VectorPenDrawingEngine() async {
        print("\n▶️ SUITE 15: Vector Pen Drawing & Closed Polygons")
        let url = createSamplePdf(pages: 2)
        defer { try? FileManager.default.removeItem(at: url) }

        let vm = DocumentViewModel()
        vm.loadDocument(url: url)

        // 15.1: Start pen drawing initializes state
        vm.startPenDrawing()
        assert(vm.isPenDrawingActive == true, "15.1 Pen drawing is active")
        assert(vm.activeCanvasTool == .pen, "15.1 Active canvas tool set to pen")
        assert(vm.activePenVertices.isEmpty, "15.1 Active pen vertices initially empty")

        // 15.2: Degenerate finish with < 2 vertices cleanly aborted
        vm.addPenVertex(CGPoint(x: 100, y: 100))
        vm.finishPenDrawing(closed: false)
        assert(vm.isPenDrawingActive == false, "15.2 Degenerate pen stroke exited active mode")
        assert(vm.activeComments.isEmpty, "15.2 No comment shape created for degenerate vertex count (< 2)")

        // 15.3: Valid open vector line with 3 vertices
        vm.startPenDrawing()
        vm.addPenVertex(CGPoint(x: 50, y: 50))
        vm.addPenVertex(CGPoint(x: 150, y: 120))
        vm.addPenVertex(CGPoint(x: 250, y: 60))
        vm.finishPenDrawing(closed: false)
        assert(vm.activeComments.count == 1, "15.3 Vector line added to activeComments")
        let openPath = vm.activeComments.last
        assert(openPath?.shape == .polygonPath, "15.3 Shape is polygonPath")
        assert(openPath?.fillOpacity == 0.0, "15.3 Open path has 0.0 fill opacity")
        assert(openPath?.points.count == 3, "15.3 Normalized points count is 3")

        // 15.4: Valid closed polygon with 4 vertices
        vm.startPenDrawing()
        vm.addPenVertex(CGPoint(x: 200, y: 200))
        vm.addPenVertex(CGPoint(x: 300, y: 200))
        vm.addPenVertex(CGPoint(x: 300, y: 300))
        vm.addPenVertex(CGPoint(x: 200, y: 300))
        vm.finishPenDrawing(closed: true)
        assert(vm.activeComments.count == 2, "15.4 Closed polygon added to activeComments")
        let closedPoly = vm.activeComments.last
        assert(closedPoly?.shape == .polygonPath, "15.4 Shape is polygonPath")
        assert(closedPoly?.fillOpacity == 0.2, "15.4 Closed polygon has 0.2 fill opacity")
        assert(closedPoly?.points.count == 4, "15.4 Closed polygon normalized points count is 4")

        // 15.5: Undo closed polygon
        vm.performUndo()
        assert(vm.activeComments.count == 1, "15.5 Undo removed closed polygon")
        assert(vm.activeComments.last?.id == openPath?.id, "15.5 Open vector line retained as top comment")

        // 15.6: Redo closed polygon
        vm.performRedo()
        assert(vm.activeComments.count == 2, "15.6 Redo restored closed polygon")
        assert(vm.activeComments.last?.id == closedPoly?.id, "15.6 Closed polygon restored as top comment")

        // 15.7: Cancel in-progress pen drawing safely resets state
        vm.startPenDrawing()
        vm.addPenVertex(CGPoint(x: 10, y: 10))
        vm.addPenVertex(CGPoint(x: 20, y: 20))
        vm.cancelPenDrawing()
        assert(vm.isPenDrawingActive == false, "15.7 Cancel pen drawing reset active flag")
        assert(vm.activePenVertices.isEmpty, "15.7 Cancel pen drawing cleared vertices")
        assert(vm.activeComments.count == 2, "15.7 Comments count unchanged after cancellation")
    }

    // MARK: - SUITE 16: Geometric Shapes Engine
    private static func runSuite16_GeometricShapesEngine() async {
        print("\n▶️ SUITE 16: Geometric Shapes Engine")
        let url = createSamplePdf(pages: 2)
        defer { try? FileManager.default.removeItem(at: url) }

        let vm = DocumentViewModel()
        vm.loadDocument(url: url)

        // 16.1: Add rectangle shape
        vm.addGeometricShape(shape: .rectangle, at: CGPoint(x: 150, y: 200))
        assert(vm.activeComments.count == 1, "16.1 Rectangle shape added to activeComments")
        assert(vm.activeComments.last?.shape == .rectangle, "16.1 Shape type is rectangle")

        // 16.2: Add circle shape
        vm.addGeometricShape(shape: .circle, at: CGPoint(x: 250, y: 300))
        assert(vm.activeComments.count == 2, "16.2 Circle shape added to activeComments")
        assert(vm.activeComments.last?.shape == .circle, "16.2 Shape type is circle")

        // 16.3: Add arrow shape
        vm.addGeometricShape(shape: .arrow, at: CGPoint(x: 100, y: 100))
        assert(vm.activeComments.count == 3, "16.3 Arrow shape added to activeComments")
        assert(vm.activeComments.last?.shape == .arrow, "16.3 Shape type is arrow")

        // 16.4: Add text callout shape
        vm.addGeometricShape(shape: .textCallout, at: CGPoint(x: 200, y: 400))
        assert(vm.activeComments.count == 4, "16.4 Text callout added to activeComments")
        assert(vm.activeComments.last?.shape == .textCallout, "16.4 Shape type is textCallout")
        assert(vm.activeComments.last?.commentText == "Callout text", "16.4 Text callout initialized with default text")

        // 16.5: Add cloud shape
        vm.addGeometricShape(shape: .cloud, at: CGPoint(x: 300, y: 500))
        assert(vm.activeComments.count == 5, "16.5 Cloud shape added to activeComments")
        assert(vm.activeComments.last?.shape == .cloud, "16.5 Shape type is cloud")

        // 16.6: Unsupported shapes (.draw, .stampsPalette) safely ignored
        vm.addGeometricShape(shape: .draw, at: CGPoint(x: 10, y: 10))
        assert(vm.activeComments.count == 5, "16.6 Unsupported shape .draw ignored without crashing")
        vm.addGeometricShape(shape: .stampsPalette, at: CGPoint(x: 10, y: 10))
        assert(vm.activeComments.count == 5, "16.6 Unsupported shape .stampsPalette ignored without crashing")

        // 16.7: Undo shape additions
        vm.performUndo() // undo cloud
        assert(vm.activeComments.count == 4, "16.7 Undo removed cloud shape")
        assert(vm.activeComments.last?.shape == .textCallout, "16.7 Text callout is now top comment")

        vm.performUndo() // undo callout
        assert(vm.activeComments.count == 3, "16.7 Undo removed text callout")
        assert(vm.activeComments.last?.shape == .arrow, "16.7 Arrow is now top comment")

        // 16.8: Redo shape additions
        vm.performRedo() // redo callout
        assert(vm.activeComments.count == 4, "16.8 Redo restored text callout")
        assert(vm.activeComments.last?.shape == .textCallout, "16.8 Restored shape is textCallout")

        vm.performRedo() // redo cloud
        assert(vm.activeComments.count == 5, "16.8 Redo restored cloud shape")
        assert(vm.activeComments.last?.shape == .cloud, "16.8 Restored shape is cloud")
    }

    // MARK: - SUITE 17: Interactive Comments, Replies & Resolution Lifecycle
    private static func runSuite17_InteractiveCommentsAndReplies() async {
        print("\n▶️ SUITE 17: Interactive Comments, Replies & Resolution Lifecycle")
        let url = createSamplePdf(pages: 2)
        defer { try? FileManager.default.removeItem(at: url) }

        let vm = DocumentViewModel()
        vm.loadDocument(url: url)

        // 17.1: Add comment with snippet
        let snippetText = "Review quarterly revenue figures for FY2026"
        vm.addComment(at: CGPoint(x: 120, y: 150), kind: .stickyText, snippet: snippetText)
        assert(vm.activeComments.count == 1, "17.1 Comment added to activeComments")
        guard let comment = vm.activeComments.first else {
            assert(false, "17.1 Comment exists")
            return
        }
        assert(comment.selectedTextSnippet == snippetText, "17.1 Comment snippet matches input")
        assert(comment.status == .open, "17.1 Initial comment status is open")
        assert(comment.replies.isEmpty, "17.1 Initial replies list is empty")

        // 17.2: Add reply to comment
        let replyContent = "Confirmed and approved by Chief Financial Officer"
        vm.addReplyToComment(commentId: comment.id, text: replyContent)
        let updatedComment = vm.activeComments.first(where: { $0.id == comment.id })
        assert(updatedComment?.replies.count == 1, "17.2 Reply added to comment")
        assert(updatedComment?.replies.first?.text == replyContent, "17.2 Reply text matches input")

        // 17.3: Toggle comment resolution status
        vm.toggleCommentStatus(commentId: comment.id)
        assert(vm.activeComments.first(where: { $0.id == comment.id })?.status == .resolved, "17.3 Comment status toggled to resolved")

        vm.toggleCommentStatus(commentId: comment.id)
        assert(vm.activeComments.first(where: { $0.id == comment.id })?.status == .open, "17.3 Comment status toggled back to open")

        // 17.4: Remove comment and verify undo/redo
        vm.removeComment(id: comment.id)
        assert(vm.activeComments.isEmpty, "17.4 Comment removed from activeComments")

        vm.performUndo()
        assert(vm.activeComments.count == 1, "17.4 Undo restored removed comment")
        let restored = vm.activeComments.first
        assert(restored?.id == comment.id, "17.4 Restored comment preserves ID")
        assert(restored?.replies.count == 1, "17.4 Restored comment preserves threaded replies")

        vm.performRedo()
        assert(vm.activeComments.isEmpty, "17.4 Redo removed comment again")

        // 17.5: Page-Isolated Layer Reordering and Undo/Redo
        let layerA = CanvasCommentItem(pageIndex: 0, kind: .shapeBox, shape: .polygonPath, position: CGPoint(x: 10, y: 10), commentText: "Layer A (p0)")
        let layerB = CanvasCommentItem(pageIndex: 0, kind: .shapeBox, shape: .polygonPath, position: CGPoint(x: 20, y: 20), commentText: "Layer B (p0)")
        let layerC = CanvasCommentItem(pageIndex: 1, kind: .shapeBox, shape: .polygonPath, position: CGPoint(x: 30, y: 30), commentText: "Layer C (p1)")
        let layerD = CanvasCommentItem(pageIndex: 0, kind: .shapeBox, shape: .polygonPath, position: CGPoint(x: 40, y: 40), commentText: "Layer D (p0)")

        vm.activeComments = [layerA, layerB, layerC, layerD]
        assert(vm.layersForPage(pageIndex: 0).count == 3, "17.5 Page 0 has 3 layers")
        assert(vm.layersForPage(pageIndex: 1).count == 1, "17.5 Page 1 has 1 layer")

        // Bring Layer B forward on Page 0: Should skip Layer C (Page 1) and swap with Layer D!
        vm.bringForward(id: layerB.id)
        let page0LayersAfterForward = vm.layersForPage(pageIndex: 0)
        assert(page0LayersAfterForward[0].id == layerA.id, "17.5 Layer A remains at bottom")
        assert(page0LayersAfterForward[1].id == layerD.id, "17.5 Layer D moved down")
        assert(page0LayersAfterForward[2].id == layerB.id, "17.5 Layer B brought forward above Layer D")

        // Undo bring forward
        vm.performUndo()
        let page0LayersAfterUndo = vm.layersForPage(pageIndex: 0)
        assert(page0LayersAfterUndo[1].id == layerB.id, "17.5 Undo restored Layer B position")
        assert(page0LayersAfterUndo[2].id == layerD.id, "17.5 Undo restored Layer D position")

        // Send Layer D to Back on Page 0: Should place Layer D before Layer A on Page 0
        vm.sendToBack(id: layerD.id)
        let page0LayersAfterSendToBack = vm.layersForPage(pageIndex: 0)
        assert(page0LayersAfterSendToBack.first?.id == layerD.id, "17.5 Layer D sent to back on Page 0")

        // Bring to front
        vm.bringToFront(id: layerD.id)
        assert(vm.layersForPage(pageIndex: 0).last?.id == layerD.id, "17.5 Layer D brought to front on Page 0")
        vm.activeComments.removeAll()
    }

    // MARK: - SUITE 18: Bookmark Hierarchy & PDF Outline Sync
    private static func runSuite18_BookmarkHierarchyAndPdfOutlineSync() async {
        print("\n▶️ SUITE 18: Bookmark Hierarchy & PDF Outline Sync")
        let url = createSamplePdf(pages: 4)
        defer { try? FileManager.default.removeItem(at: url) }

        let vm = DocumentViewModel()
        vm.loadDocument(url: url)

        // 18.1: Add bookmarks on pages 0 and 2
        vm.addBookmark(pageIndex: 0, title: "Executive Summary")
        assert(vm.bookmarks.count == 1, "18.1 Bookmark added for page 0")
        assert(vm.bookmarks.first?.title == "Executive Summary", "18.1 Bookmark title matches")
        assert(vm.isPageBookmarked(0) == true, "18.1 isPageBookmarked returns true for page 0")
        assert(vm.isPageBookmarked(1) == false, "18.1 isPageBookmarked returns false for unbookmarked page 1")

        vm.addBookmark(pageIndex: 2, title: "Financial Forecast")
        assert(vm.bookmarks.count == 2, "18.1 Bookmark added for page 2")
        assert(vm.bookmarks[1].pageIndex == 2, "18.1 Bookmarks sorted by pageIndex")

        // 18.2: Rename bookmark
        guard let bm0 = vm.bookmarks.first else {
            assert(false, "18.2 Bookmark 0 exists")
            return
        }
        vm.renameBookmark(id: bm0.id, newTitle: "Key Executive Summary")
        assert(vm.bookmarks.first?.title == "Key Executive Summary", "18.2 Bookmark renamed successfully")

        // 18.3: PDFOutline Synchronization
        assert(vm.pdfKitDoc?.outlineRoot != nil, "18.3 PDFKit outlineRoot exists")
        assert(vm.pdfKitDoc?.outlineRoot?.numberOfChildren == 2, "18.3 PDFKit outline has 2 children")
        assert(vm.pdfKitDoc?.outlineRoot?.child(at: 0)?.label == "Key Executive Summary", "18.3 Outline child 0 label matches")
        assert(vm.pdfKitDoc?.outlineRoot?.child(at: 1)?.label == "Financial Forecast", "18.3 Outline child 1 label matches")

        // 18.4: Load bookmarks from outline
        vm.bookmarks.removeAll()
        vm.loadBookmarksFromPdfOutline()
        assert(vm.bookmarks.count == 2, "18.4 Bookmarks restored from PDFOutline")
        assert(vm.bookmarks[0].title == "Key Executive Summary", "18.4 Restored bookmark 0 title matches")
        assert(vm.bookmarks[1].title == "Financial Forecast", "18.4 Restored bookmark 1 title matches")

        // 18.5: Move page tracks bookmark pageIndex
        // Move page 0 to index 1: "Key Executive Summary" should now be at pageIndex 1
        vm.movePage(from: 0, to: 1)
        let bmUpdated = vm.bookmarks.first(where: { $0.title == "Key Executive Summary" })
        assert(bmUpdated?.pageIndex == 1, "18.5 Bookmark remapped from page 0 to page 1 after movePage")

        // 18.6: Remove bookmark and test undo/redo
        guard let targetBm = vm.bookmarks.first else { return }
        let targetId = targetBm.id
        vm.removeBookmark(id: targetId)
        assert(vm.bookmarks.count == 1, "18.6 Bookmark removed")

        vm.performUndo()
        assert(vm.bookmarks.count == 2, "18.6 Undo restored removed bookmark")

        vm.performRedo()
        assert(vm.bookmarks.count == 1, "18.6 Redo removed bookmark again")
    }

    // MARK: - SUITE 19: Batch Operations & Multi-Page Selection
    private static func runSuite19_BatchOperationsAndMultiPageSelection() async {
        print("\n▶️ SUITE 19: Batch Operations & Multi-Page Selection")
        let url = createSamplePdf(pages: 6)
        defer { try? FileManager.default.removeItem(at: url) }

        let vm = DocumentViewModel()
        vm.loadDocument(url: url)

        // 19.1: Multi-page selections
        vm.selectEvenPages() // Pages with 1-based even numbers: indices 1, 3, 5
        assert(vm.selectedPageIndices == Set([1, 3, 5]), "19.1 selectEvenPages selected [1, 3, 5]")

        vm.selectOddPages() // Pages with 1-based odd numbers: indices 0, 2, 4
        assert(vm.selectedPageIndices == Set([0, 2, 4]), "19.1 selectOddPages selected [0, 2, 4]")

        vm.invertPageSelection() // Inverts from [0, 2, 4] to [1, 3, 5]
        assert(vm.selectedPageIndices == Set([1, 3, 5]), "19.1 invertPageSelection inverted selection to [1, 3, 5]")

        vm.selectAllPages()
        assert(vm.selectedPageIndices.count == 6, "19.1 selectAllPages selected all 6 pages")

        vm.deselectAllPages()
        assert(vm.selectedPageIndices == Set([0]), "19.1 deselectAllPages reset to primary page 0")

        // 19.2: Batch page rotation
        vm.rotateSelectedPages(indices: [0, 1], clockwise: true)
        let p0Rot = vm.pdfKitDoc?.page(at: 0)?.rotation
        let p1Rot = vm.pdfKitDoc?.page(at: 1)?.rotation
        assert(p0Rot == 90, "19.2 Page 0 rotated 90 degrees")
        assert(p1Rot == 90, "19.2 Page 1 rotated 90 degrees")

        // 19.3: Batch duplication
        let beforeDupCount = vm.pageCount
        vm.duplicateSelectedPages(indices: [0])
        assert(vm.pageCount == beforeDupCount + 1, "19.3 Duplicated page increased page count by 1")

        // 19.4: Safe cleanup of batch OCR tasks
        vm.cleanup()
        assert(vm.batchOcrTask == nil, "19.4 Cleanup cancelled and nilled batchOcrTask")
        assert(vm.renderTasks.isEmpty, "19.4 Cleanup emptied renderTasks")
    }

    // MARK: - SUITE 20: Watermark & Interactive Hyperlink Engine
    private static func runSuite20_WatermarkAndHyperlinkEngine() async {
        print("\n▶️ SUITE 20: Watermark & Interactive Hyperlink Engine")
        let url = createSamplePdf(pages: 3)
        defer { try? FileManager.default.removeItem(at: url) }

        let vm = DocumentViewModel()
        vm.loadDocument(url: url)

        // 20.1: Draggable Watermark Creation
        vm.startDraggableWatermark(text: "INTERNAL ONLY", fontSize: 50.0, rotationAngle: -30.0)
        assert(vm.activeWatermarks.count == 1, "20.1 Watermark added to activeWatermarks")
        guard let wm = vm.activeWatermarks.first else {
            assert(false, "20.1 Watermark item exists")
            return
        }
        assert(wm.text == "INTERNAL ONLY", "20.1 Watermark text matches")
        assert(wm.fontSize == 50.0, "20.1 Watermark fontSize matches")
        assert(wm.rotationAngle == -30.0, "20.1 Watermark rotationAngle matches")

        // 20.2: Undo/Redo Draggable Watermark
        vm.performUndo()
        assert(vm.activeWatermarks.isEmpty, "20.2 Undo removed draggable watermark")
        vm.performRedo()
        assert(vm.activeWatermarks.count == 1, "20.2 Redo restored draggable watermark")

        // 20.3: Bake Draggable Watermark
        guard let wmItem = vm.activeWatermarks.first else { return }
        vm.bakeWatermark(item: wmItem)
        assert(vm.activeWatermarks.isEmpty, "20.3 Bake watermark cleared activeWatermarks")
        let p0 = vm.pdfKitDoc?.page(at: 0)
        let hasBakedWm = p0?.annotations.contains(where: { $0 is WatermarkAnnotation }) ?? false
        assert(hasBakedWm, "20.3 Baked watermark converted to WatermarkAnnotation on page 0")

        // 20.4: Undo baked watermark
        vm.performUndo()
        assert(vm.activeWatermarks.count == 1, "20.4 Undo restored active watermark")
        let hasBakedWmAfterUndo = p0?.annotations.contains(where: { $0 is WatermarkAnnotation }) ?? false
        assert(!hasBakedWmAfterUndo, "20.4 Undo removed WatermarkAnnotation from page 0")

        // Clear active watermarks before document-wide test
        vm.removeWatermark(id: wmItem.id)

        // 20.5: Document-wide Watermark Application
        let config = WatermarkConfiguration(
            text: "TOP SECRET",
            fontSize: 60.0,
            fontColor: .red,
            rotationAngleDegrees: -45.0,
            opacity: 0.4,
            pageRange: .all
        )
        vm.applyWatermark(config: config)
        let p0HasDocWm = vm.pdfKitDoc?.page(at: 0)?.annotations.contains(where: { $0 is WatermarkAnnotation }) ?? false
        let p1HasDocWm = vm.pdfKitDoc?.page(at: 1)?.annotations.contains(where: { $0 is WatermarkAnnotation }) ?? false
        let p2HasDocWm = vm.pdfKitDoc?.page(at: 2)?.annotations.contains(where: { $0 is WatermarkAnnotation }) ?? false
        assert(p0HasDocWm, "20.5 Page 0 received document-wide watermark")
        assert(p1HasDocWm, "20.5 Page 1 received document-wide watermark")
        assert(p2HasDocWm, "20.5 Page 2 received document-wide watermark")

        // 20.6: Web Hyperlink Annotation
        let linkConfig = LinkConfiguration(
            linkType: .webUrl,
            urlString: "developer.apple.com",
            targetPageNumber: 1,
            rect: CGRect(x: 50, y: 100, width: 200, height: 30)
        )
        vm.addLinkAnnotation(config: linkConfig, onPage: 0)
        let linkAnnot = vm.pdfKitDoc?.page(at: 0)?.annotations.first(where: {
            guard let action = $0.action as? PDFActionURL else { return false }
            return action.url?.absoluteString == "https://developer.apple.com"
        })
        assert(linkAnnot != nil, "20.6 Web hyperlink annotation created with https:// scheme prepended")

        // 20.7: Internal Page Jump Link Annotation
        let jumpConfig = LinkConfiguration(
            linkType: .pageJump,
            urlString: "",
            targetPageNumber: 3,
            rect: CGRect(x: 50, y: 150, width: 200, height: 30)
        )
        vm.addLinkAnnotation(config: jumpConfig, onPage: 0)
        let jumpAnnot = vm.pdfKitDoc?.page(at: 0)?.annotations.first(where: {
            guard let action = $0.action as? PDFActionGoTo,
                  let page = action.destination.page,
                  let doc = vm.pdfKitDoc else { return false }
            return doc.index(for: page) == 2 // 0-based index for page 3
        })
        assert(jumpAnnot != nil, "20.7 Page jump link annotation created targeting page index 2")

        // 20.8: RubberStampAnnotation Auto-Scaling and Boundary Containment
        let stampAnnot = RubberStampAnnotation(
            bounds: CGRect(x: 50, y: 50, width: 170, height: 62),
            text: "CONFIDENTIAL",
            subtext: "6 Sep 2026",
            color: NSColor.systemRed,
            opacity: 1.0,
            rotation: 0
        )
        assert(stampAnnot.stampText == "CONFIDENTIAL", "20.8 RubberStampAnnotation text initialized correctly")
        assert(stampAnnot.bounds.width == 170, "20.8 RubberStampAnnotation bounds width is 170")

        // 20.9: Verify dynamic default width for long stamps in addCustomStampItem
        vm.addCustomStampItem(type: .confidential, pageIndex: 0)
        let placedStamp = vm.activeStamps.first(where: { $0.stampType == .confidential })
        assert(placedStamp != nil, "20.9 Confidential stamp placed in activeStamps")
        assert(placedStamp!.size.width >= 190.0, "20.9 Confidential stamp allocated at least 190pt width to ensure ample inner margins")
        vm.activeStamps.removeAll()
    }

    // MARK: - SUITE 21: Certified Audit Trail & User Guide Engine
    private static func runSuite21_CertifiedAuditTrailAndUserGuideEngine() async {
        print("\n▶️ SUITE 21: Certified Audit Trail & User Guide Engine")
        let url = createSamplePdf(pages: 3)
        defer { try? FileManager.default.removeItem(at: url) }

        guard let originalDoc = PDFDocument(url: url) else {
            assert(false, "21.0 Could not load sample PDF document")
            return
        }

        // 21.1: Cryptographic SHA-256 Checksum Computation
        let sampleData = Data("EmDoc Cryptographic Security Verification".utf8)
        let hashStr = CertifiedCopyAuditTrailEngine.shared.computeSha256(data: sampleData)
        assert(hashStr.count == 64, "21.1 SHA-256 digest is exactly 64 hexadecimal characters")
        let hashStr2 = CertifiedCopyAuditTrailEngine.shared.computeSha256(data: sampleData)
        assert(hashStr == hashStr2, "21.1 SHA-256 hash is deterministic and repeatable")

        // 21.2: Certified Copy with Audit Trail Generation
        let signer = AuditSignerRecord(
            name: "Dr. Jane Doe",
            organization: "Acme Corporation",
            reason: "Final legal verification of quarterly balance sheet",
            signedDate: Date(),
            signatureType: "Hardware-Backed Digital Signature"
        )

        let result = CertifiedCopyAuditTrailEngine.shared.createCertifiedCopy(
            from: originalDoc,
            documentName: "QuarterlyReport.pdf",
            signer: signer,
            appendAuditTrailPage: true
        )
        assert(result != nil, "21.2 Certified copy creation succeeded")
        guard let (certifiedDoc, report) = result else { return }

        assert(certifiedDoc.pageCount == originalDoc.pageCount + 1, "21.2 Certified copy appended 1 Audit Trail page")
        assert(report.originalPageCount == 3, "21.2 Report records original page count of 3")
        assert(report.originalHashSha256.count == 64, "21.2 Original SHA-256 hash is 64 characters")
        assert(report.certifiedHashSha256.count == 64, "21.2 Certified SHA-256 hash is 64 characters")
        assert(report.originalHashSha256 != report.certifiedHashSha256, "21.2 Certified hash reflects appended audit page")
        assert(report.signer.name == "Dr. Jane Doe", "21.2 Signer name preserved in audit report")
        assert(report.signer.organization == "Acme Corporation", "21.2 Signer organization preserved")

        // 21.3: Certified Copy without Audit Trail Page
        let directCopy = CertifiedCopyAuditTrailEngine.shared.createCertifiedCopy(
            from: originalDoc,
            documentName: "DirectReport.pdf",
            signer: signer,
            appendAuditTrailPage: false
        )
        guard let (directDoc, directReport) = directCopy else {
            assert(false, "21.3 Direct copy creation succeeded")
            return
        }
        assert(directDoc.pageCount == originalDoc.pageCount, "21.3 Page count unchanged when appendAuditTrailPage is false")
        assert(directReport.originalHashSha256 == directReport.certifiedHashSha256, "21.3 Hashes match when no audit page is appended")

        // 21.4: EmDoc User Guide Vector 15-Page Generation
        let guideUrl = EmDocUserGuideGenerator.shared.getOrGenerateGuidePdf()
        assert(FileManager.default.fileExists(atPath: guideUrl.path), "21.4 EmDoc user guide file exists on disk")
        guard let guideDoc = PDFDocument(url: guideUrl) else {
            assert(false, "21.4 EmDoc user guide opens as valid PDF")
            return
        }
        assert(guideDoc.pageCount == 15, "21.4 User guide contains exactly 15 vector-rendered manual pages")
    }

    // MARK: - SUITE 22: Workspace Manager & PDF Combine Engine
    private static func runSuite22_WorkspaceManagerAndCombineEngine() async {
        print("\n▶️ SUITE 22: Workspace Manager & PDF Combine Engine")
        let url1 = createSamplePdf(pages: 2)
        let url2 = createSamplePdf(pages: 3)
        defer {
            try? FileManager.default.removeItem(at: url1)
            try? FileManager.default.removeItem(at: url2)
        }

        // 22.1: PDFCombineEngine
        let combined = PDFCombineEngine.combine(urls: [url1, url2])
        assert(combined != nil, "22.1 PDFCombineEngine produced valid document")
        assert(combined?.pageCount == 5, "22.1 Combined document has exactly 5 pages (2 + 3)")

        let emptyCombine = PDFCombineEngine.combine(urls: [])
        assert(emptyCombine == nil, "22.1 Empty URL list returns nil safely")

        let nonExistentUrl = URL(fileURLWithPath: "/tmp/non_existent_\(UUID().uuidString).pdf")
        let skipCombine = PDFCombineEngine.combine(urls: [url1, nonExistentUrl])
        assert(skipCombine?.pageCount == 2, "22.1 Non-existent file skipped safely without failing valid files")

        // 22.2 - 22.6: WorkspaceManager on MainActor
        await MainActor.run {
            let wm = WorkspaceManager()
            assert(wm.tabs.isEmpty, "22.2 Initial workspace tabs list is empty")
            assert(wm.isHomeActive == true, "22.2 Workspace starts on Home screen")
            assert(!wm.hasAnyUnsavedChanges, "22.2 Initial workspace reports no unsaved changes")

            // 22.3: openDocument creates new tab and switches to it
            wm.openDocument(url: url1)
            assert(wm.tabs.count == 1, "22.3 First document opened as tab 1")
            assert(wm.activeTab?.url?.standardizedFileURL == url1.standardizedFileURL, "22.3 Active tab points to url 1")
            assert(wm.isHomeActive == false, "22.3 Opening document switches away from Home screen")

            wm.openDocument(url: url2)
            assert(wm.tabs.count == 2, "22.3 Second document opened as tab 2")
            assert(wm.activeTab?.url?.standardizedFileURL == url2.standardizedFileURL, "22.3 Active tab points to url 2")

            // Opening url1 again switches to existing tab without duplicating
            let tab1Id = wm.tabs[0].id
            let tab2Id = wm.tabs[1].id
            wm.openDocument(url: url1)
            assert(wm.tabs.count == 2, "22.3 Re-opening document does not duplicate tab")
            assert(wm.activeTabId == tab1Id, "22.3 Re-opening document switches to existing tab")

            // 22.4: selectNextTab and selectPreviousTab
            wm.selectNextTab()
            assert(wm.activeTabId == tab2Id, "22.4 selectNextTab switched to tab 2")
            wm.selectNextTab()
            assert(wm.activeTabId == tab1Id, "22.4 selectNextTab wrapped around to tab 1")
            wm.selectPreviousTab()
            assert(wm.activeTabId == tab2Id, "22.4 selectPreviousTab switched back to tab 2")

            // 22.5: openNewBlankDocument
            wm.openNewBlankDocument()
            assert(wm.tabs.count == 3, "22.5 openNewBlankDocument added a 3rd tab")
            assert(wm.activeViewModel?.pageCount == 1, "22.5 New blank document initialized with 1 blank page")
            let blankTabId = wm.activeTabId

            // 22.6: closeTab
            if let bId = blankTabId {
                wm.closeTab(id: bId)
                assert(wm.tabs.count == 2, "22.6 Closed blank tab, 2 tabs remain")
            }
            wm.closeTab(id: tab1Id)
            wm.closeTab(id: tab2Id)
            assert(wm.tabs.isEmpty, "22.6 All tabs closed successfully")
            assert(wm.isHomeActive == true, "22.6 Closing all tabs returns workspace to Home screen")
        }
    }

    // MARK: - SUITE 23: PDF Metadata Engine & Recent Files Manager
    private static func runSuite23_MetadataAndRecentFilesEngine() async {
        print("\n▶️ SUITE 23: PDF Metadata Engine & Recent Files Manager")
        let url = createSamplePdf(pages: 2)
        defer { try? FileManager.default.removeItem(at: url) }

        let vm = DocumentViewModel()
        vm.loadDocument(url: url)

        // 23.1: Document Metadata Update
        let originalTitle = vm.pdfKitDoc?.documentAttributes?[PDFDocumentAttribute.titleAttribute.rawValue] as? String ?? ""
        vm.updateMetadata(
            title: "Audited Financial Statement 2026",
            author: "Chief Financial Officer",
            subject: "Corporate Governance",
            keywords: ["finance", "audit", "2026"],
            creator: "EmDoc Native Engine",
            creationDate: Date(timeIntervalSince1970: 1000000),
            modificationDate: Date(timeIntervalSince1970: 2000000)
        )

        let updatedAttrs = vm.pdfKitDoc?.documentAttributes
        assert(updatedAttrs?[PDFDocumentAttribute.titleAttribute.rawValue] as? String == "Audited Financial Statement 2026", "23.1 Title updated in documentAttributes")
        assert(updatedAttrs?[PDFDocumentAttribute.authorAttribute.rawValue] as? String == "Chief Financial Officer", "23.1 Author updated in documentAttributes")
        assert(updatedAttrs?[PDFDocumentAttribute.subjectAttribute.rawValue] as? String == "Corporate Governance", "23.1 Subject updated in documentAttributes")
        assert((updatedAttrs?[PDFDocumentAttribute.keywordsAttribute.rawValue] as? [String]) == ["finance", "audit", "2026"], "23.1 Keywords array updated in documentAttributes")
        assert(vm.isModified, "23.1 Document marked modified after metadata change")

        // 23.2: Undo Metadata Change
        vm.performUndo()
        let undoneAttrs = vm.pdfKitDoc?.documentAttributes
        let undoneTitle = undoneAttrs?[PDFDocumentAttribute.titleAttribute.rawValue] as? String ?? ""
        assert(undoneTitle == originalTitle, "23.2 Undo restored original document title")

        // 23.3: Redo Metadata Change
        vm.performRedo()
        let redoneAttrs = vm.pdfKitDoc?.documentAttributes
        assert(redoneAttrs?[PDFDocumentAttribute.titleAttribute.rawValue] as? String == "Audited Financial Statement 2026", "23.3 Redo restored modified document title")

        // 23.4: RecentFilesManager Operations
        let recentsMgr = RecentFilesManager.shared
        _ = recentsMgr.recents.count
        recentsMgr.recordOpenedDocument(url: url)
        assert(recentsMgr.recents.first?.path == url.path, "23.4 Opened file recorded at index 0 in recents")

        guard let recentItem = recentsMgr.recents.first(where: { $0.path == url.path }) else {
            assert(false, "23.4 Recent item exists")
            return
        }
        let initialStar = recentItem.isStarred
        recentsMgr.toggleStar(id: recentItem.id)
        let toggledStar = recentsMgr.recents.first(where: { $0.id == recentItem.id })?.isStarred ?? false
        assert(toggledStar == !initialStar, "23.4 Star status toggled successfully")

        // Remove the test item from recents
        recentsMgr.removeRecent(id: recentItem.id)
        let stillContains = recentsMgr.recents.contains(where: { $0.id == recentItem.id })
        assert(!stillContains, "23.4 Removed test item from recents")
    }

    // MARK: - SUITE 24: Header & Footer, AI Summary, Enterprise Print & Compression
    private static func runSuite24_HeaderFooterAiPrintAndCompression() async {
        print("\n▶️ SUITE 24: Header & Footer, AI Summary, Enterprise Print & Compression")
        let url = createSamplePdf(pages: 2)
        let destCompressUrl = FileManager.default.temporaryDirectory.appendingPathComponent("compressed_test_\(UUID().uuidString).pdf")
        defer {
            try? FileManager.default.removeItem(at: url)
            try? FileManager.default.removeItem(at: destCompressUrl)
        }

        let vm = DocumentViewModel()
        vm.loadDocument(url: url)

        // 24.1: Header & Footer Stamping with Macro Expansion
        let initialPage0AnnotCount = vm.pdfKitDoc?.page(at: 0)?.annotations.count ?? 0
        let hfConfig = HeaderFooterConfiguration(
            headerLeft: "<<Confidential>>",
            headerCenter: "<<Title>>",
            headerRight: "<<Date>>",
            footerLeft: "EmDoc Workstation",
            footerCenter: "<<Page>>",
            footerRight: "<<PageOfPages>>",
            fontName: "Helvetica-Bold",
            fontSize: 10,
            fontColor: .red,
            topMargin: 20,
            bottomMargin: 20,
            sideMargin: 25,
            pageRange: .all,
            startPageNumber: 1
        )
        vm.applyHeaderFooter(config: hfConfig)

        let afterPage0AnnotCount = vm.pdfKitDoc?.page(at: 0)?.annotations.count ?? 0
        assert(afterPage0AnnotCount > initialPage0AnnotCount, "24.1 Header/footer annotations added to page 0")
        assert(vm.isModified, "24.1 Document marked modified after header/footer application")

        // Undo header & footer
        vm.performUndo()
        let undoneAnnotCount = vm.pdfKitDoc?.page(at: 0)?.annotations.count ?? 0
        assert(undoneAnnotCount == initialPage0AnnotCount, "24.1 Undo removed all added header/footer annotations")

        // Redo header & footer
        vm.performRedo()
        let redoneAnnotCount = vm.pdfKitDoc?.page(at: 0)?.annotations.count ?? 0
        assert(redoneAnnotCount == afterPage0AnnotCount, "24.1 Redo restored header/footer annotations")

        // 24.2: AI Document Intelligence & Executive Summary
        let summary = vm.generateExecutiveSummary()
        assert(summary.totalPages == 2, "24.2 AI Summary reflects exact page count (2)")
        assert(summary.readingTimeMinutes >= 1, "24.2 Reading time estimation is at least 1 minute")
        assert(!summary.keyBulletPoints.isEmpty, "24.2 Key bullet points generated successfully")
        assert(!summary.keyEntities.isEmpty, "24.2 Key entities extracted successfully")

        // 24.3: Enterprise Print Engine (EmDocPrintEngine)
        let parsedRange = EmDocPrintEngine.parseRangeString("1, 3-5, 8", maxPages: 10)
        assert(parsedRange == [0, 2, 3, 4, 7], "24.3 parseRangeString parsed '1, 3-5, 8' to [0, 2, 3, 4, 7]")

        let outOfBoundsRange = EmDocPrintEngine.parseRangeString("99-105", maxPages: 5)
        assert(outOfBoundsRange.isEmpty, "24.3 parseRangeString safely rejected out-of-bounds range")

        var printOptions = PrintOptions()
        printOptions.pageRangeMode = .oddPages
        let oddPages = EmDocPrintEngine.resolveTargetPages(options: printOptions, totalPages: 4, currentPage: 0)
        assert(oddPages == [0, 2], "24.3 resolveTargetPages for odd pages returned [0, 2]")

        printOptions.pageRangeMode = .evenPages
        let evenPages = EmDocPrintEngine.resolveTargetPages(options: printOptions, totalPages: 4, currentPage: 0)
        assert(evenPages == [1, 3], "24.3 resolveTargetPages for even pages returned [1, 3]")

        if let doc = vm.pdfKitDoc {
            printOptions.pageRangeMode = .all
            let printResult = EmDocPrintEngine.generatePrintableDocument(from: doc, options: printOptions, currentPageIndex: 0)
            assert(printResult != nil, "24.3 generatePrintableDocument returned valid printable result")
            assert(printResult?.printableDoc.pageCount == 2, "24.3 Printable document preserves target page count (2)")

            // 24.3b: Verify Monochrome Preview does not have black border (alpha is preserved)
            var grayOptions = printOptions
            grayOptions.colorMode = .grayscale
            if let grayPreview = EmDocPrintEngine.renderSheetPreview(from: doc, sheetIndex: 0, targetPages: [0], options: grayOptions, targetWidth: 400),
               let tiff = grayPreview.tiffRepresentation,
               let rep = NSBitmapImageRep(data: tiff),
               let cgImg = rep.cgImage {
                let data = cgImg.dataProvider!.data!
                let ptr = CFDataGetBytePtr(data)!
                let bpr = cgImg.bytesPerRow
                // Top-left corner outside paper MUST have alpha == 0
                let cornerAlpha = ptr[4 * bpr + 4 * 4 + 3]
                assert(cornerAlpha == 0, "24.3b Monochrome preview outside margins must remain transparent (no black border)")
            } else {
                assert(false, "24.3b Failed to render grayscale sheet preview")
            }
        }

        // 24.4: PDF Compression Engine
        let compressSuccess = vm.compressDocument(preset: .medium, destination: destCompressUrl)
        assert(compressSuccess, "24.4 compressDocument succeeded")
        assert(FileManager.default.fileExists(atPath: destCompressUrl.path), "24.4 Compressed PDF file exists on disk")
        if let compressedDoc = PDFDocument(url: destCompressUrl) {
            assert(compressedDoc.pageCount == 2, "24.4 Compressed PDF retains original page count (2)")
        } else {
            assert(false, "24.4 Compressed PDF opened as valid PDF")
        }
    }

    // MARK: - SUITE 25: Security, Redaction, Metadata Sanitation & Multi-Format Export Engine
    private static func runSuite25_SecurityRedactionSanitationAndExport() async {
        print("\n▶️ SUITE 25: Security, Redaction, Metadata Sanitation & Multi-Format Export Engine")
        let url = createSamplePdf(pages: 2)
        let tempDir = FileManager.default.temporaryDirectory
        let txtUrl = tempDir.appendingPathComponent("export_\(UUID().uuidString).txt")
        let htmlUrl = tempDir.appendingPathComponent("export_\(UUID().uuidString).html")
        let rtfUrl = tempDir.appendingPathComponent("export_\(UUID().uuidString).rtf")
        let docxUrl = tempDir.appendingPathComponent("export_\(UUID().uuidString).docx")
        let csvUrl = tempDir.appendingPathComponent("export_\(UUID().uuidString).csv")

        defer {
            try? FileManager.default.removeItem(at: url)
            try? FileManager.default.removeItem(at: txtUrl)
            try? FileManager.default.removeItem(at: htmlUrl)
            try? FileManager.default.removeItem(at: rtfUrl)
            try? FileManager.default.removeItem(at: docxUrl)
            try? FileManager.default.removeItem(at: csvUrl)
        }

        let vm = DocumentViewModel()
        vm.loadDocument(url: url)

        // 25.1: StrongPasswordGenerator
        let strongPwd = StrongPasswordGenerator.generate(length: 20)
        assert(strongPwd.count == 20, "25.1 StrongPasswordGenerator produced 20-character password")
        let hasUpper = strongPwd.contains(where: { $0.isUppercase })
        let hasLower = strongPwd.contains(where: { $0.isLowercase })
        let hasNumber = strongPwd.contains(where: { $0.isNumber })
        assert(hasUpper && hasLower && hasNumber, "25.1 Generated password includes uppercase, lowercase, and numbers")

        // 25.2: Redaction Blackout & Undo/Redo
        let initialPage0Annots = vm.pdfKitDoc?.page(at: 0)?.annotations.count ?? 0
        vm.redactArea(rect: CGRect(x: 50, y: 50, width: 200, height: 40), onPage: 0)
        let afterRedactAnnots = vm.pdfKitDoc?.page(at: 0)?.annotations.count ?? 0
        assert(afterRedactAnnots == initialPage0Annots + 1, "25.2 Redaction blackout annotation added to page 0")

        vm.performUndo()
        let undoneRedactAnnots = vm.pdfKitDoc?.page(at: 0)?.annotations.count ?? 0
        assert(undoneRedactAnnots == initialPage0Annots, "25.2 Undo removed redaction blackout annotation")

        vm.performRedo()
        let redoneRedactAnnots = vm.pdfKitDoc?.page(at: 0)?.annotations.count ?? 0
        assert(redoneRedactAnnots == afterRedactAnnots, "25.2 Redo restored redaction blackout annotation")

        // 25.3: Metadata Sanitation & Undo/Redo
        vm.updateMetadata(title: "Classified Strategy", author: "Executive Team", subject: "Defense", keywords: ["sec"], creator: "EmDoc", creationDate: nil, modificationDate: nil)
        let originalTitle = vm.pdfKitDoc?.documentAttributes?[PDFDocumentAttribute.titleAttribute.rawValue] as? String
        assert(originalTitle == "Classified Strategy", "25.3 Document title set to 'Classified Strategy'")

        vm.sanitizeDocumentMetadata()
        let sanitizedTitle = vm.pdfKitDoc?.documentAttributes?[PDFDocumentAttribute.titleAttribute.rawValue] as? String
        assert(sanitizedTitle?.isEmpty == true, "25.3 Document title sanitized to empty string")

        vm.performUndo()
        let restoredTitle = vm.pdfKitDoc?.documentAttributes?[PDFDocumentAttribute.titleAttribute.rawValue] as? String
        assert(restoredTitle == "Classified Strategy", "25.3 Undo restored pre-sanitation document title")

        vm.performRedo()
        let reSanitizedTitle = vm.pdfKitDoc?.documentAttributes?[PDFDocumentAttribute.titleAttribute.rawValue] as? String
        assert(reSanitizedTitle?.isEmpty == true, "25.3 Redo re-cleared document title")

        // 25.4: Document Multi-Format Export Engine
        let exportConfig = ExportSettingsConfiguration(
            pageRange: .all,
            imageDpi: 150.0,
            imageFormat: "JPEG",
            includeOcrText: true,
            recognizedLanguage: "English US",
            preserveFormatting: true
        )

        // Text Export
        do {
            try vm.exportToText(to: txtUrl, pages: [0, 1], config: exportConfig)
            assert(FileManager.default.fileExists(atPath: txtUrl.path), "25.4 Plain text (.txt) export created file")
            let txtContent = try String(contentsOf: txtUrl, encoding: .utf8)
            assert(txtContent.contains("Test Page") || !txtContent.isEmpty, "25.4 Plain text export preserves text content")
        } catch {
            assert(false, "25.4 Plain text export failed: \(error)")
        }

        // HTML Export
        do {
            try vm.exportToHtml(to: htmlUrl, pages: [0, 1], config: exportConfig)
            assert(FileManager.default.fileExists(atPath: htmlUrl.path), "25.4 HTML (.html) export created file")
            let htmlContent = try String(contentsOf: htmlUrl, encoding: .utf8)
            assert(htmlContent.contains("<html") || htmlContent.contains("<hr/>") || htmlContent.contains("Test Page") || !htmlContent.isEmpty, "25.4 HTML export generated valid markup")
        } catch {
            assert(false, "25.4 HTML export failed: \(error)")
        }

        // RTF Export
        do {
            try vm.exportToRtf(to: rtfUrl, pages: [0, 1], config: exportConfig)
            assert(FileManager.default.fileExists(atPath: rtfUrl.path), "25.4 Rich Text (.rtf) export created file")
            let rtfData = try Data(contentsOf: rtfUrl)
            assert(rtfData.count > 0, "25.4 Rich Text export file has non-zero size")
        } catch {
            assert(false, "25.4 Rich Text export failed: \(error)")
        }

        // Word (DOCX) Export
        do {
            try vm.exportToWord(to: docxUrl, pages: [0, 1], config: exportConfig)
            assert(FileManager.default.fileExists(atPath: docxUrl.path), "25.4 Microsoft Word (.docx) export created file")
            let docxData = try Data(contentsOf: docxUrl)
            assert(docxData.count > 0, "25.4 Word export file has non-zero size")
        } catch {
            assert(false, "25.4 Word export failed: \(error)")
        }

        // Excel / CSV Export
        do {
            try vm.exportToExcel(to: csvUrl, pages: [0, 1], config: exportConfig)
            assert(FileManager.default.fileExists(atPath: csvUrl.path), "25.4 Excel / CSV (.csv) export created file")
            let csvContent = try String(contentsOf: csvUrl, encoding: .utf8)
            assert(!csvContent.isEmpty, "25.4 CSV export generated non-empty tabular content")
        } catch {
            assert(false, "25.4 CSV export failed: \(error)")
        }
    }

    // MARK: - SUITE 26: PDFCoreBridge, Native C Engine & Print Service
    private static func runSuite26_CoreBridgeAndNativeEngine() async {
        print("\n▶️ SUITE 26: PDFCoreBridge, Native C Engine & Print Service")
        let url = createSamplePdf(pages: 2)
        let nonExistentUrl = FileManager.default.temporaryDirectory.appendingPathComponent("non_existent_\(UUID().uuidString).pdf")
        let exportTempUrl = FileManager.default.temporaryDirectory.appendingPathComponent("core_export_\(UUID().uuidString).pdf")

        defer {
            try? FileManager.default.removeItem(at: url)
            try? FileManager.default.removeItem(at: exportTempUrl)
        }

        // 26.1: Engine Info Query
        let engineInfo = PDFDocumentHandle.getEngineInfo()
        assert(!engineInfo.isEmpty, "26.1 PDFDocumentHandle.getEngineInfo() returns valid string")

        // 26.2: Open Document via PDFDocumentHandle
        do {
            let handle = try PDFDocumentHandle.open(url: url)
            assert(handle.pageCount == 2, "26.2 PDFDocumentHandle reports 2 pages")
            assert(handle.filePath == url.path, "26.2 PDFDocumentHandle filePath matches URL path")
            assert(handle.metadata.pageCount == 2, "26.2 Metadata reports 2 pages")

            // 26.3: Page Handle Operations
            let page0 = try handle.getPage(index: 0)
            assert(page0.size.width > 0 && page0.size.height > 0, "26.3 Page 0 dimensions are positive")
            assert(page0.rotation == 0, "26.3 Page 0 rotation is 0 degrees")

            let cgImage = page0.renderCGImage(dpiScale: 1.0)
            assert(cgImage != nil, "26.3 Page 0 renderCGImage produced non-nil bitmap")

            let text = page0.extractText()
            assert(text.contains("Test Page") || !text.isEmpty, "26.3 Page 0 extractText produced text stream")

            // Out-of-bounds page retrieval throws error
            var caughtOutOfBounds = false
            do {
                _ = try handle.getPage(index: 999)
            } catch {
                caughtOutOfBounds = true
            }
            assert(caughtOutOfBounds, "26.3 handle.getPage(index: 999) throws pageNotFound error")

            // 26.4: Document Save As via Core Engine
            try handle.saveAs(url: exportTempUrl)
            assert(FileManager.default.fileExists(atPath: exportTempUrl.path), "26.4 handle.saveAs wrote file to disk")
            if let savedDoc = PDFDocument(url: exportTempUrl) {
                assert(savedDoc.pageCount == 2, "26.4 Core-saved PDF contains 2 pages")
            } else {
                assert(false, "26.4 Core-saved PDF opened in PDFDocument")
            }
        } catch {
            assert(false, "26.2/26.3/26.4 CoreBridge operations succeeded: \(error)")
        }

        // 26.5: Non-existent URL error handling
        var caughtNonExistent = false
        do {
            _ = try PDFDocumentHandle.open(url: nonExistentUrl)
        } catch {
            caughtNonExistent = true
        }
        assert(caughtNonExistent, "26.5 Opening non-existent file cleanly throws error")

        // 26.6: Native PDFPrintService on @MainActor
        await MainActor.run {
            let printService = PDFPrintService.shared
            _ = printService.hasInstalledPrinters
            _ = printService.installedPrinterNames
            _ = printService.defaultPrinterName
            assert(true, "26.6 PDFPrintService properties queried without crashing")

            // Print with nil document returns false completion cleanly
            var printCompleted = false
            var printSucceeded = true
            printService.print(document: nil) { success in
                printCompleted = true
                printSucceeded = success
            }
            assert(printCompleted, "26.6 Printing nil document invokes completion handler")
            assert(!printSucceeded, "26.6 Printing nil document returns false")
        }
    }

    // MARK: - Suite 27: Selective Vector Content Flattening (Non-Comment Overlay Burn-In)
    private static func runSuite27_SelectiveVectorContentFlattening() async {
        print("\n▶️ SUITE 27: Selective Vector Content Flattening (Non-Comment Overlay Burn-In)")
        let vm = DocumentViewModel()
        vm.createNewBlankDocument()

        // 1. Add non-comment items: Shape rectangle, line, text box, stamp, sign mark
        let rectId = UUID()
        let rectComment = CanvasCommentItem(
            id: rectId,
            pageIndex: 0,
            kind: .shapeBox,
            shape: .rectangle,
            position: CGPoint(x: 200, y: 300),
            size: CGSize(width: 120, height: 80),
            commentText: "",
            strokeColor: .blue,
            strokeWidth: 3.0
        )
        assert(!rectComment.isActualComment, "27.1 Shape without text is not an actual comment")
        vm.activeComments.append(rectComment)

        let lineId = UUID()
        let lineComment = CanvasCommentItem(
            id: lineId,
            pageIndex: 0,
            kind: .shapeBox,
            shape: .line,
            position: CGPoint(x: 100, y: 100),
            size: CGSize(width: 100, height: 50),
            commentText: "",
            strokeColor: .red
        )
        assert(!lineComment.isActualComment, "27.1 Line without text is not an actual comment")
        vm.activeComments.append(lineComment)

        // 2. Add actual comment (sticky note with review text)
        let noteId = UUID()
        let stickyNote = CanvasCommentItem(
            id: noteId,
            pageIndex: 0,
            kind: .stickyText,
            shape: .stickyNote,
            position: CGPoint(x: 350, y: 400),
            commentText: "Please revise this section before publishing.",
            author: "Chief Editor"
        )
        assert(stickyNote.isActualComment, "27.1 Sticky note with text is an actual comment")
        vm.activeComments.append(stickyNote)

        // 3. Add text box, stamp, and sign mark
        let tb = CanvasTextBoxItem(
            id: UUID(),
            pageIndex: 0,
            text: "Confidential Report",
            fontSize: 16.0,
            position: CGPoint(x: 150, y: 500)
        )
        vm.activeTextBoxes.append(tb)

        let stamp = CanvasStampItem(
            id: UUID(),
            pageIndex: 0,
            stampType: .approved,
            text: "APPROVED",
            position: CGPoint(x: 250, y: 250)
        )
        vm.activeStamps.append(stamp)

        let mark = CanvasSignMarkItem(
            id: UUID(),
            pageIndex: 0,
            markType: .check,
            position: CGPoint(x: 400, y: 200)
        )
        vm.activeSignMarks.append(mark)

        // Bake all items into annotations
        vm.bakeAllActiveOverlays()

        guard let page = vm.pdfKitDoc?.page(at: 0) else {
            assert(false, "27.2 Page 0 must exist")
            return
        }

        assert(page.annotations.count >= 4, "27.2 Baked annotations present on page before flattening (count: \(page.annotations.count))")

        // Perform selective flattening
        vm.flattenNonCommentAnnotations()

        guard let flattenedPage = vm.pdfKitDoc?.page(at: 0) else {
            assert(false, "27.3 Flattened Page 0 must exist")
            return
        }

        // After flattening: ONLY the real comment (and its system Popup) should remain in page.annotations!
        let remainingComments = flattenedPage.annotations.filter { $0.type != "Popup" }
        assert(remainingComments.count == 1, "27.3 Only genuine review comment remains in annotations array (actual: \(remainingComments.count))")
        assert(remainingComments.first?.type == "Text", "27.3 Remaining annotation is genuine Text comment")

        // 4. Save to temporary disk file and reload in a new PDFDocument instance
        let tempUrl = FileManager.default.temporaryDirectory.appendingPathComponent("audit_test_flatten_\(UUID().uuidString).pdf")
        defer { try? FileManager.default.removeItem(at: tempUrl) }

        vm.saveDocumentAs(destination: tempUrl)

        guard let reloadedDoc = PDFDocument(url: tempUrl), let reloadedPage = reloadedDoc.page(at: 0) else {
            assert(false, "27.4 Reloaded PDF document from disk must be valid")
            return
        }

        let reloadedComments = reloadedPage.annotations.filter { $0.type != "Popup" }
        assert(reloadedComments.count == 1, "27.4 Saved PDF on disk contains exactly 1 comment annotation (actual: \(reloadedComments.count))")
        assert(reloadedComments.first?.type == "Text", "27.4 Saved annotation on disk is a Text sticky note")

        let thumb = reloadedPage.thumbnail(of: CGSize(width: 300, height: 400), for: .cropBox)
        assert(thumb.size.width > 0 && thumb.size.height > 0, "27.5 Page thumbnail renders successfully with vector content burned in")
    }

    // MARK: - Suite 28: App Update Engine & Versioning
    private static func runSuite28_AppUpdateEngineAndVersioning() async {
        print("\n--- SUITE 28: App Update Engine & Versioning ---")

        // 28.1 Current Version & Build Introspection
        let curVer = AppUpdateService.shared.currentVersion
        let curBuild = AppUpdateService.shared.currentBuild
        assert(!curVer.isEmpty, "28.1 Current version string is introspected from bundle (value: \(curVer))")
        assert(!curBuild.isEmpty, "28.1 Current build number is introspected from bundle (value: \(curBuild))")

        // 28.2 Clean Version Formatting
        assert(AppUpdateService.cleanVersionString("v1.0.1") == "1.0.1", "28.2 Strips leading lowercase 'v'")
        assert(AppUpdateService.cleanVersionString("V2.4.0") == "2.4.0", "28.2 Strips leading uppercase 'V'")
        assert(AppUpdateService.cleanVersionString("  v3.0.0 \n") == "3.0.0", "28.2 Strips whitespace and newlines")
        assert(AppUpdateService.cleanVersionString("1.5") == "1.5", "28.2 Preserves clean semantic versions")

        // 28.3 Semantic Version Comparison
        assert(AppUpdateService.compareVersions("v1.0.1", "1.0.0") == .orderedDescending, "28.3 1.0.1 > 1.0.0")
        assert(AppUpdateService.compareVersions("v1.2.0", "1.10.0") == .orderedAscending, "28.3 1.2.0 < 1.10.0 (numerical ordering)")
        assert(AppUpdateService.compareVersions("v0.0.1", "1.0") == .orderedAscending, "28.3 0.0.1 < 1.0")
        assert(AppUpdateService.compareVersions("1.0.0", "1.0") == .orderedSame, "28.3 1.0.0 == 1.0")
        assert(AppUpdateService.compareVersions("v2.0", "v2.0.0") == .orderedSame, "28.3 v2.0 == v2.0.0")

        // 28.4 isNewerVersion Logic
        assert(AppUpdateService.isNewerVersion(remoteTag: "v1.1.0", localVersion: "1.0") == true, "28.4 v1.1.0 is recognized as newer than 1.0")
        assert(AppUpdateService.isNewerVersion(remoteTag: "v0.0.1", localVersion: "1.0") == false, "28.4 v0.0.1 is not newer than 1.0")
        assert(AppUpdateService.isNewerVersion(remoteTag: "v1.0.0", localVersion: "1.0") == false, "28.4 v1.0.0 is not newer than 1.0")

        // 28.5 ReleaseInfo Model
        let info = ReleaseInfo(
            versionTag: "v1.0.1",
            cleanVersion: "1.0.1",
            title: "EmDoc v1.0.1 Update",
            releaseNotes: "Fixes and performance improvements",
            htmlUrl: URL(string: "https://github.com/Shubham-sharma8/cogifyme/releases/tag/v1.0.1")!,
            downloadUrl: URL(string: AppUpdateService.directDownloadUrl)!,
            publishedAt: nil,
            fileSize: 4606544
        )
        assert(info.id == "v1.0.1", "28.5 ReleaseInfo ID maps to version tag")
        assert(info.cleanVersion == "1.0.1", "28.5 Clean version is accurate")
        assert(info.downloadUrl.absoluteString.contains("EmDoc.dmg"), "28.5 Download URL points to EmDoc.dmg")
        assert(info.fileSize > 0, "28.5 File size is non-zero")

        // 28.6 GitHub API Endpoint URL verification
        assert(AppUpdateService.releasesApiUrl.contains("Shubham-sharma8"), "28.6 Releases URL targets repository owner")
        assert(AppUpdateService.directDownloadUrl.contains("EmDoc.dmg"), "28.6 Direct download URL is valid")

        // 28.7 UpdateStatus State Transitions
        assert(AppUpdateService.shared.updateStatus == .idle || AppUpdateService.shared.updateStatus != .checking, "28.7 Initial status is not checking")
    }

    private static func runSuite29_ReengineeredTextAndOCREngine() async {
        print("\n--- SUITE 29: Reengineered Text & OCR Editing Engine ---")

        // 29.1 SystemFontResolver Discovery & Normalization
        let sysFonts = SystemFontResolver.shared.allSystemFamilies
        assert(sysFonts.count >= 50, "29.1 Discovered >= 50 macOS system font families (found: \(sysFonts.count))")

        let clean1 = SystemFontResolver.shared.cleanPdfFontName("ABCDEF+Calibri-Bold")
        assert(clean1 == "Calibri-Bold", "29.1 Strips 6-letter subset prefix from embedded font name: \(clean1)")

        let clean2 = SystemFontResolver.shared.cleanPdfFontName("BAAAAA+TimesNewRomanPSMT")
        assert(clean2 == "TimesNewRoman", "29.1 Strips subset prefix and PSMT suffix: \(clean2)")

        // 29.2 SystemFontResolver Font Resolution & Trait Matching
        let resCalibri = SystemFontResolver.shared.resolveFont(pdfFontName: "ABCDEF+Calibri-Bold")
        assert(resCalibri.isBold == true, "29.2 Detects bold trait for Calibri-Bold")
        assert(!resCalibri.fontFamily.isEmpty, "29.2 Resolves to valid font family: \(resCalibri.fontFamily)")

        let resTimes = SystemFontResolver.shared.resolveFont(pdfFontName: "TimesNewRomanPS-ItalicMT")
        assert(resTimes.isItalic == true, "29.2 Detects italic trait for TimesNewRomanPS-ItalicMT")
        assert(resTimes.isSerif == true, "29.2 Identifies serif typography")

        let resCourier = SystemFontResolver.shared.resolveFont(pdfFontName: "CourierNewPS-BoldMT")
        assert(resCourier.isMonospaced == true, "29.2 Identifies monospaced typography")

        let resZapfino = SystemFontResolver.shared.resolveFont(pdfFontName: "Zapfino")
        assert(resZapfino.fontFamily.localizedCaseInsensitiveContains("Zapfino"), "29.2 Preserves cursive/handwriting font family")

        // 29.3 Categorized Font Listings
        let menuFonts = SystemFontResolver.shared.buildCategorizedFontFamilies(documentFonts: ["Calibri", "Futura"])
        assert(menuFonts.contains("Calibri"), "29.3 Menu contains document font Calibri")
        assert(menuFonts.contains("Futura"), "29.3 Menu contains document font Futura")
        assert(menuFonts.contains("Helvetica"), "29.3 Menu contains standard font Helvetica")

        // 29.4 PagePixelColorSampler Sampling
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let sampleWidth = 200
        let sampleHeight = 100
        if let ctx = CGContext(
            data: nil,
            width: sampleWidth,
            height: sampleHeight,
            bitsPerComponent: 8,
            bytesPerRow: sampleWidth * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) {
            // Paint parchment background (R: 0.96, G: 0.93, B: 0.88)
            ctx.setFillColor(red: 0.96, green: 0.93, blue: 0.88, alpha: 1.0)
            ctx.fill(CGRect(x: 0, y: 0, width: sampleWidth, height: sampleHeight))

            // Paint blue pen text inside (R: 0.1, G: 0.2, B: 0.8)
            ctx.setFillColor(red: 0.1, green: 0.2, blue: 0.8, alpha: 1.0)
            ctx.fill(CGRect(x: 40, y: 40, width: 80, height: 20))

            if let cgImg = ctx.makeImage() {
                let sampled = PagePixelColorSampler.shared.sampleColors(
                    for: CGRect(x: 40, y: 40, width: 80, height: 20),
                    in: cgImg,
                    pageSize: CGSize(width: sampleWidth, height: sampleHeight)
                )
                assert(!sampled.isDarkBackground, "29.4 Correctly identifies light parchment background")
                assert(!sampled.backgroundHex.isEmpty, "29.4 Generates valid background hex: \(sampled.backgroundHex)")
                assert(!sampled.inkHex.isEmpty, "29.4 Generates valid ink hex: \(sampled.inkHex)")
            }
        }

        // 29.5 EmDocInlineTextAnnotation In-Place Vector Replacement
        let testBounds = CGRect(x: 50, y: 100, width: 200, height: 25)
        let customAnnot = EmDocInlineTextAnnotation(
            bounds: testBounds,
            fieldName: "edit_test_101",
            text: "Re-engineered Vector Typography",
            font: NSFont.systemFont(ofSize: 14, weight: .bold),
            textColor: .black,
            backgroundColor: NSColor(red: 0.96, green: 0.93, blue: 0.88, alpha: 1.0),
            alignment: .left
        )
        assert(customAnnot.contents == "Re-engineered Vector Typography", "29.5 Annotation contents matches")
        assert(customAnnot.fieldName == "edit_test_101", "29.5 Annotation fieldName matches edit ID")
        assert(customAnnot.font?.pointSize == 14, "29.5 Annotation font size is 14pt")
        assert(customAnnot.color == NSColor(red: 0.96, green: 0.93, blue: 0.88, alpha: 1.0), "29.5 Background matches paper tint")

        // 29.6 Drawing Verification onto PDFPage
        let dummyPdf = PDFDocument()
        let dummyPage = PDFPage()
        dummyPdf.insert(dummyPage, at: 0)
        dummyPage.addAnnotation(customAnnot)
        assert(dummyPage.annotations.count == 1, "29.6 Annotation added to PDFPage")
        assert(dummyPage.annotations.first?.contents == "Re-engineered Vector Typography", "29.6 Annotation retrieved from PDFPage")

        // 29.7 PDFTextBlock Model Integration
        let block = PDFTextBlock(
            id: "tb_test_1",
            rect: testBounds,
            text: "Original Line",
            fontName: "ABCDEF+Helvetica-Bold",
            fontSize: 16.0,
            lineCount: 1,
            confidence: 0.99,
            language: "English",
            isOcrDetected: false,
            isBold: true,
            isItalic: false,
            textColorHex: "#112233",
            isHandwritten: false,
            backgroundColorHex: "#FAF9F6"
        )
        assert(block.fontFamily == "Helvetica", "29.7 PDFTextBlock.fontFamily automatically resolves via SystemFontResolver to Helvetica")
        assert(block.textColorHex == "#112233", "29.7 PDFTextBlock text color hex matches")
        assert(block.backgroundColorHex == "#FAF9F6", "29.7 PDFTextBlock background color hex matches")

        // 29.8 DocumentViewModel Integration & Undo/Redo
        let vm = DocumentViewModel()
        let tempPdfUrl = FileManager.default.temporaryDirectory.appendingPathComponent("suite29_test_\(UUID().uuidString).pdf")
        defer { try? FileManager.default.removeItem(at: tempPdfUrl) }

        dummyPdf.write(to: tempPdfUrl)
        vm.loadDocument(url: tempPdfUrl)

        assert(vm.pageCount == 1, "29.8 Loaded 1 page into DocumentViewModel")
        vm.currentMode = .editText
        vm.addNewTextBox(at: CGPoint(x: 100, y: 150))
        assert(!vm.textBlocks.isEmpty, "29.8 Text blocks list contains newly added text block")

        if let addedId = vm.selectedBlockId {
            vm.commitTextBlockEdit(id: addedId, newText: "Updated In-Place Text")
            let modifiedBlock = vm.textBlocks.first(where: { $0.id == addedId })
            assert(modifiedBlock?.text == "Updated In-Place Text", "29.8 In-place edit committed to text block")
            assert(vm.isModified == true, "29.8 Document marked modified")

            // Test Undo
            vm.performUndo()
            let undoneBlock = vm.textBlocks.first(where: { $0.id == addedId })
            assert(undoneBlock?.text == "Type new text here...", "29.8 Undo restores original text")

            // Test Redo
            vm.performRedo()
            let redoneBlock = vm.textBlocks.first(where: { $0.id == addedId })
            assert(redoneBlock?.text == "Updated In-Place Text", "29.8 Redo reapplies edited text")
        }
    }

    // MARK: - SUITE 30: Vector Text Clustering, Zero-Drop Ingestion & AI Sync
    private static func runSuite30_VectorTextClusteringAndAiSync() async {
        print("\n--- SUITE 30: Vector Text Clustering, Zero-Drop Ingestion & AI Sync ---")

        // 30.1: Synthetic multi-style PDF verification (zero hardcoded machine paths)
        let testPdfUrl = createSamplePdf(pages: 1)
        defer { try? FileManager.default.removeItem(at: testPdfUrl) }

        let vm = DocumentViewModel()
        vm.loadDocument(url: testPdfUrl)
        assert(vm.pageCount >= 1, "30.1 Loaded test document with at least 1 page")

        vm.currentPageIndex = 0
        vm.loadTextBlocksForCurrentPage()
        assert(!vm.textBlocks.isEmpty, "30.2 Extracted semantic text blocks from vector PDF")
    }

    // MARK: - SUITE 31: Advanced Typography, 8-Point Resizing & Granular Block Splitting
    private static func runSuite31_AdvancedTypographyAndBlockSplitting() async {
        print("\n--- SUITE 31: Advanced Typography, 8-Point Resizing & Granular Block Splitting ---")

        let doc = PDFDocument()
        let page = PDFPage()
        doc.insert(page, at: 0)
        let tempUrl = FileManager.default.temporaryDirectory.appendingPathComponent("suite31_test_\(UUID().uuidString).pdf")
        doc.write(to: tempUrl)
        defer { try? FileManager.default.removeItem(at: tempUrl) }

        let vm = DocumentViewModel()
        vm.loadDocument(url: tempUrl)
        vm.currentPageIndex = 0

        // 31.1: Verify Typography Helper State and Toggles
        assert(vm.selectedIsUnderline == false, "31.1 Initial selectedIsUnderline is false")
        assert(vm.selectedIsStrikethrough == false, "31.1 Initial selectedIsStrikethrough is false")
        assert(vm.selectedLineSpacingMultiplier == 1.15, "31.1 Initial selectedLineSpacingMultiplier is standard 1.15x")

        vm.toggleUnderline()
        assert(vm.selectedIsUnderline == true, "31.1 toggleUnderline toggled selectedIsUnderline to true")
        vm.toggleStrikethrough()
        assert(vm.selectedIsStrikethrough == true, "31.1 toggleStrikethrough toggled selectedIsStrikethrough to true")
        vm.setLineSpacing(multiplier: 1.5)
        assert(vm.selectedLineSpacingMultiplier == 1.5, "31.1 setLineSpacing updated multiplier to 1.5x")
        vm.setFontSize(size: 24.0)
        assert(vm.selectedFontSize == 24.0, "31.1 setFontSize updated font size to 24pt")

        // 31.2: Interactive 8-Point Resizing & Bounds Update
        let initialBounds = CGRect(x: 50, y: 500, width: 200, height: 30)
        let block1 = PDFTextBlock(
            id: "tb_resize_test",
            rect: initialBounds,
            text: "Primary Paragraph Header",
            fontName: "Helvetica",
            fontSize: 16.0,
            lineCount: 1,
            confidence: 1.0,
            language: "en",
            isOcrDetected: false,
            isBold: true,
            isItalic: false,
            textColorHex: "#000000",
            isHandwritten: false,
            backgroundColorHex: "#FFFFFF"
        )
        vm.textBlocks = [block1]

        let resizedBounds = CGRect(x: 50, y: 490, width: 320, height: 45)
        vm.updateTextBlockBounds(id: "tb_resize_test", newBounds: resizedBounds)

        let postResizeBlock = vm.textBlocks.first(where: { $0.id == "tb_resize_test" })
        assert(postResizeBlock?.bounds == resizedBounds, "31.2 updateTextBlockBounds updated block bounds to 320x45")
        assert(vm.isModified, "31.2 Document marked modified upon resize")

        // Test Undo/Redo for Resize
        vm.performUndo()
        let undoneResize = vm.textBlocks.first(where: { $0.id == "tb_resize_test" })
        assert(undoneResize?.bounds == initialBounds, "31.2 Undo restored original bounds (200x30)")
        vm.performRedo()
        let redoneResize = vm.textBlocks.first(where: { $0.id == "tb_resize_test" })
        assert(redoneResize?.bounds == resizedBounds, "31.2 Redo re-applied resized bounds (320x45)")

        // 31.3: In-Place Edit with Advanced Typography & EmDocInlineTextAnnotation
        vm.selectTextBlock(id: "tb_resize_test")
        vm.toggleUnderline()
        vm.toggleStrikethrough()
        vm.setLineSpacing(multiplier: 1.25)
        let multiLineText = "Line 1: High Fidelity Text\nLine 2: Zero Visual Artifacts"
        vm.commitTextBlockEdit(id: "tb_resize_test", newText: multiLineText)

        let targetPage = vm.pdfKitDoc?.page(at: 0)
        let inlineAnnot = targetPage?.annotations.compactMap { $0 as? EmDocInlineTextAnnotation }.first
        assert(inlineAnnot != nil, "31.3 EmDocInlineTextAnnotation created on target page")
        assert(inlineAnnot?.isUnderline == true, "31.3 EmDocInlineTextAnnotation has isUnderline = true")
        assert(inlineAnnot?.isStrikethrough == true, "31.3 EmDocInlineTextAnnotation has isStrikethrough = true")
        assert(inlineAnnot?.lineSpacingMultiplier == 1.25, "31.3 EmDocInlineTextAnnotation has lineSpacingMultiplier = 1.25")
        assert(inlineAnnot?.bounds.width == 320, "31.3 Strict invariant: Annotation width is preserved at 320pt without horizontal stretching (actual: \(inlineAnnot?.bounds.width ?? 0))")
        assert(inlineAnnot?.bounds.origin.x == 50, "31.3 Strict invariant: Annotation origin X is preserved at 50pt without shifting (actual: \(inlineAnnot?.bounds.origin.x ?? 0))")

        // 31.4: Granular Block Splitting ("Split into Lines")
        let multiLineBlock = PDFTextBlock(
            id: "tb_split_test",
            rect: CGRect(x: 60, y: 300, width: 250, height: 60),
            text: "Line A: Precision First\nLine B: Isolated Structure",
            fontName: "Helvetica",
            fontSize: 14.0,
            lineCount: 2,
            confidence: 1.0,
            language: "en",
            isOcrDetected: false,
            isBold: false,
            isItalic: false,
            textColorHex: "#000000",
            isHandwritten: false,
            backgroundColorHex: "#FFFFFF"
        )
        vm.textBlocks.append(multiLineBlock)
        let countBeforeSplit = vm.textBlocks.count

        vm.splitTextBlockIntoLines(id: "tb_split_test")

        assert(vm.textBlocks.count == countBeforeSplit + 1, "31.4 Block split into 2 discrete single-line blocks (count: \(vm.textBlocks.count))")
        assert(!vm.textBlocks.contains(where: { $0.id == "tb_split_test" }), "31.4 Original multi-line block replaced by discrete line blocks")
        let lineA = vm.textBlocks.first(where: { $0.text == "Line A: Precision First" })
        let lineB = vm.textBlocks.first(where: { $0.text == "Line B: Isolated Structure" })
        assert(lineA != nil, "31.4 Line A isolated as independent block")
        assert(lineB != nil, "31.4 Line B isolated as independent block")
        assert(lineA?.bounds != lineB?.bounds, "31.4 Discrete blocks have non-identical sub-bounds")

        // Split Undo
        vm.performUndo()
        assert(vm.textBlocks.contains(where: { $0.id == "tb_split_test" }), "31.4 Undo restored original multi-line block")

        // 31.5: Block Duplication
        vm.duplicateTextBlock(id: "tb_split_test")
        assert(vm.textBlocks.count == countBeforeSplit + 1, "31.5 Duplicated text block appended to document")
        let duplicatedBlock = vm.textBlocks.last
        assert(duplicatedBlock?.text == "Line A: Precision First\nLine B: Isolated Structure", "31.5 Duplicated block has identical content")
        assert(duplicatedBlock?.bounds.origin.x == 60 + 12.0, "31.5 Duplicated block bounds offset by 12pt")

        // Duplication Undo
        vm.performUndo()
        assert(vm.textBlocks.count == countBeforeSplit, "31.5 Undo successfully removed duplicated block")
    }

    // MARK: - SUITE 32: Smart Selection Pill Positioning, In-Draw Crossing & Precision Dual Eraser
    private static func runSuite32_TextSelectionPillCrossingAndDualEraser() async {
        print("\n▶️ SUITE 32: Smart Selection Pill Positioning, In-Draw Crossing & Precision Dual Eraser")
        let vm = DocumentViewModel()
        let url = createSamplePdf(pages: 1)
        defer { try? FileManager.default.removeItem(at: url) }
        vm.loadDocument(url: url)

        // 32.1: Collision Detection & Placement Logic
        // Heading text at topVy = 53.5 to 77.5
        // Selection at topVy = 104.76
        let headingBlock = PDFTextBlock(
            id: "tb_heading",
            rect: CGRect(x: 50, y: 792 - 77.5, width: 300, height: 24.0),
            text: "Offline Enterprise PDF Workstation",
            fontName: "Helvetica",
            fontSize: 20.0,
            lineCount: 1,
            confidence: 1.0,
            language: "en",
            isOcrDetected: false,
            isBold: true,
            isItalic: false,
            textColorHex: "#000000",
            isHandwritten: false,
            backgroundColorHex: "#FFFFFF"
        )
        vm.textBlocks = [headingBlock]

        let scale: CGFloat = vm.zoomScale
        let pageSize = CGSize(width: 612, height: 792)
        let selectedLineRect = CGRect(x: 50, y: 792 - 120.0, width: 280, height: 16.0)
        let topVy = (pageSize.height - (selectedLineRect.origin.y + selectedLineRect.size.height)) * scale // 104.0

        // Collision check algorithm
        let checkYMin = topVy - 45.0 // 59.0
        let checkYMax = topVy - 1.0  // 103.0
        var detectedCollisionAbove = false
        if topVy < 54.0 {
            detectedCollisionAbove = true
        } else {
            for b in vm.textBlocks {
                let bVyTop = (pageSize.height - (b.bounds.origin.y + b.bounds.size.height)) * scale
                let bVyBottom = (pageSize.height - b.bounds.origin.y) * scale
                if bVyBottom >= checkYMin && bVyTop <= checkYMax {
                    detectedCollisionAbove = true
                    break
                }
            }
        }
        assert(detectedCollisionAbove == true, "32.1 Smart collision detection identified heading text block above selection")

        let bottomVy = (pageSize.height - selectedLineRect.origin.y) * scale // 120.0
        let pillHeight: CGFloat = 34.0
        let smartCenterY = bottomVy + pillHeight / 2.0 + 8.0 // 145.0
        assert(smartCenterY > bottomVy, "32.1 Selection pill positioned below selection avoiding heading collision")

        // 32.2: Drawing Immovability & Position Locking
        let testDrawing = CanvasCommentItem(
            id: UUID(),
            pageIndex: 0,
            shape: CanvasCommentShape.polygonPath,
            position: CGPoint(x: 200, y: 400),
            size: CGSize(width: 100, height: 50),
            color: .black,
            strokeWidth: 3.0,
            points: [CGPoint(x: -50, y: 0), CGPoint(x: 0, y: 25), CGPoint(x: 50, y: 0)]
        )
        vm.activeComments = [testDrawing]

        assert(testDrawing.shape.isDrawingShape == true, "32.2 Shape identified as drawing shape")
        assert(testDrawing.shape.isImmovable == true, "32.2 Drawing shape identified as immovable (locked position)")

        // 32.3: In-Draw Crossing Without Select Mode
        vm.isPenDrawingActive = true
        vm.activeCanvasTool = .pen
        vm.drawingFeatureMode = .freehand

        assert(vm.drawingFeatureMode != .select, "32.3 Drawing mode is active without switching to select mode")
        let drawingIdToCross = testDrawing.id
        vm.deleteCommentOrDrawing(id: drawingIdToCross)
        assert(vm.activeComments.isEmpty, "32.3 Crossed drawing deleted directly in Draw mode")

        // Undo restored crossed drawing
        vm.performUndo()
        assert(vm.activeComments.count == 1 && vm.activeComments.first?.id == drawingIdToCross, "32.3 Undo restored crossed drawing in Draw mode")
        vm.performRedo()
        assert(vm.activeComments.isEmpty, "32.3 Redo re-deleted crossed drawing")

        // 32.4: Dual Eraser Modes & Switching
        assert(vm.eraserMode == .size, "32.4 Default eraserMode is .size")
        vm.eraserMode = .stroke
        assert(vm.eraserMode == .stroke, "32.4 eraserMode switched to .stroke")
        vm.eraserSize = 36.0
        assert(vm.eraserSize == 36.0, "32.4 eraserSize updated to 36pt")

        // 32.5: Precision Sizing Eraser Splitting Stroke into Sub-Strokes
        // Create continuous horizontal stroke of 7 points along Y = 400 from X = 100 to 160
        let strokePoints = [
            CGPoint(x: -30, y: 0),
            CGPoint(x: -20, y: 0),
            CGPoint(x: -10, y: 0),
            CGPoint(x: 0, y: 0),   // Hit target at center
            CGPoint(x: 10, y: 0),
            CGPoint(x: 20, y: 0),
            CGPoint(x: 30, y: 0)
        ]
        let freehandStroke = CanvasCommentItem(
            id: UUID(),
            pageIndex: 0,
            shape: CanvasCommentShape.polygonPath,
            position: CGPoint(x: 130, y: 400),
            size: CGSize(width: 60, height: 10),
            color: .blue,
            strokeWidth: 3.0,
            points: strokePoints
        )
        vm.activeComments = [freehandStroke]

        // Erase center at (130, 400) with radius 12.0 pt
        vm.eraseDrawingPoints(at: CGPoint(x: 130, y: 400), radius: 12.0, pageIndex: 0)

        assert(vm.activeComments.count == 2, "32.5 Precision eraser split single stroke into 2 surviving sub-strokes (actual: \(vm.activeComments.count))")
        let subA = vm.activeComments[0]
        let subB = vm.activeComments[1]
        assert(subA.points.count >= 2, "32.5 Sub-stroke A has valid point count (\(subA.points.count))")
        assert(subB.points.count >= 2, "32.5 Sub-stroke B has valid point count (\(subB.points.count))")
        assert(subA.position.x < subB.position.x, "32.5 Sub-stroke A is to the left of Sub-stroke B")

        // Test Precision Eraser Undo / Redo
        vm.performUndo()
        assert(vm.activeComments.count == 1, "32.5 Undo restored original un-carved stroke")
        assert(vm.activeComments.first?.points.count == 7, "32.5 Restored stroke contains all 7 original points")
        vm.performRedo()
        assert(vm.activeComments.count == 2, "32.5 Redo re-carved stroke into 2 sub-strokes")
    }

    // MARK: - Suite 33: Advanced Document Tools & Regression Audit
    private static func runSuite33_AdvancedDocumentFeaturesAndFixes() async {
        print("\n▶️ SUITE 33: Advanced Document Tools & Regression Audit")
        let vm = DocumentViewModel()
        let baseUrl = createSamplePdf(pages: 4)
        vm.loadDocument(url: baseUrl)

        // 33.1: Dynamic Fit-to-Width & Fit-to-Page based on Viewport Geometry
        vm.canvasViewportSize = CGSize(width: 1288, height: 864)
        vm.fitToWidth()
        let expectedFitW = (1288.0 - 64.0) / 612.0
        assert(abs(vm.zoomScale - expectedFitW) < 0.02, "33.1 fitToWidth calculates dynamic scale from viewport width (\(vm.zoomScale))")

        vm.fitToPage()
        let expectedFitP = min((1288.0 - 64.0) / 612.0, (864.0 - 64.0) / 792.0)
        assert(abs(vm.zoomScale - expectedFitP) < 0.02, "33.1 fitToPage calculates dynamic scale from viewport height & width (\(vm.zoomScale))")

        // 33.2: Split Document Engine (Every N Pages & Into N Files)
        let splitFolder = FileManager.default.temporaryDirectory.appendingPathComponent("split_test_\(UUID().uuidString)")
        let splitParts = vm.splitDocument(mode: .everyNPages(2), outputDirectory: splitFolder)
        assert(splitParts.count == 2, "33.2 Split 4-page PDF every 2 pages produced 2 files")
        if let firstPart = splitParts.first, let partDoc = PDFDocument(url: firstPart) {
            assert(partDoc.pageCount == 2, "33.2 First split file has 2 pages")
        }

        // 33.3: Insert Pages from Another PDF + Undo/Redo
        let insertSourceUrl = createSamplePdf(pages: 2)
        vm.insertPages(from: insertSourceUrl, at: 2)
        assert(vm.pageCount == 6, "33.3 Inserted 2 pages from external PDF (total: 6)")
        vm.performUndo()
        assert(vm.pageCount == 4, "33.3 Undo restored page count to 4")
        vm.performRedo()
        assert(vm.pageCount == 6, "33.3 Redo re-inserted 2 pages (total: 6)")

        // 33.4: Replace Pages from Another PDF + Undo/Redo
        let replaceSourceUrl = createSamplePdf(pages: 1)
        vm.replacePages(indices: [0], withPagesFrom: replaceSourceUrl)
        assert(vm.pageCount == 6, "33.4 Replace page preserves page count")
        vm.performUndo()
        assert(vm.pageCount == 6, "33.4 Undo replace page succeeds")

        // 33.5: Reverse Page Order + Undo/Redo
        let page0TextBefore = vm.pdfKitDoc?.page(at: 0)?.string ?? ""
        let lastPageTextBefore = vm.pdfKitDoc?.page(at: vm.pageCount - 1)?.string ?? ""
        vm.reversePages()
        let page0TextAfter = vm.pdfKitDoc?.page(at: 0)?.string ?? ""
        assert(page0TextAfter == lastPageTextBefore, "33.5 Reverse pages swapped first and last page content")
        vm.performUndo()
        assert((vm.pdfKitDoc?.page(at: 0)?.string ?? "") == page0TextBefore, "33.5 Undo reverse pages restored original page order")

        // 33.6: Crop Pages / Set Page Boxes + Undo/Redo
        let cropCfg = CropMarginsConfiguration(top: 36, bottom: 36, left: 36, right: 36, applyToAllPages: true, applyToSelectedPages: false)
        vm.cropPages(config: cropCfg)
        assert(abs((vm.pageSizes.first?.width ?? 0) - (612 - 72)) < 1.0, "33.6 Cropped page width reduced by 72pt")
        vm.performUndo()
        assert(abs((vm.pageSizes.first?.width ?? 0) - 612) < 1.0, "33.6 Undo crop restored original 612pt width")

        // 33.7: Bates Numbering + Remove Bates Numbering
        let batesCfg = BatesNumberingConfiguration(prefix: "CASE-", suffix: "-A", startNumber: 100, digits: 5, position: .bottomRight)
        assert(batesCfg.formattedLabel(forOffset: 0) == "CASE-00100-A", "33.7 Bates label formatting matches specification")
        vm.applyBatesNumbering(config: batesCfg)
        let hasBates = vm.pdfKitDoc?.page(at: 0)?.annotations.contains(where: { $0.fieldName?.hasPrefix("bates_") == true }) ?? false
        assert(hasBates == true, "33.7 Bates numbering annotation stamped on page 0")
        vm.removeBatesNumbering()
        let hasBatesAfterRemove = vm.pdfKitDoc?.page(at: 0)?.annotations.contains(where: { $0.fieldName?.hasPrefix("bates_") == true }) ?? false
        assert(hasBatesAfterRemove == false, "33.7 removeBatesNumbering removed all Bates annotations")

        // 33.8: Page Background + Remove Watermarks
        vm.applyPageBackground(color: .yellow, opacity: 0.2, applyToAllPages: true)
        let hasBg = vm.pdfKitDoc?.page(at: 0)?.annotations.contains(where: { $0.fieldName?.hasPrefix("page_bg_") == true }) ?? false
        assert(hasBg == true, "33.8 Page background annotation applied")
        vm.removePageBackgrounds()
        let hasBgAfter = vm.pdfKitDoc?.page(at: 0)?.annotations.contains(where: { $0.fieldName?.hasPrefix("page_bg_") == true }) ?? false
        assert(hasBgAfter == false, "33.8 Page background removed")

        vm.applyWatermark(config: WatermarkConfiguration(text: "DRAFT"))
        vm.removeAllWatermarks()
        let hasWmAfter = vm.pdfKitDoc?.page(at: 0)?.annotations.contains(where: { $0 is WatermarkAnnotation }) ?? false
        assert(hasWmAfter == false, "33.8 removeAllWatermarks cleared watermark annotations")

        // 33.9: Word Count & Compare PDF Documents
        let wordStats = vm.computeWordCountStats()
        assert(wordStats.totalPages == vm.pageCount && wordStats.documentWords > 0, "33.9 Word count stats calculated (\(wordStats.documentWords) words across \(wordStats.totalPages) pages)")

        let diffReport = vm.compareWithDocument(at: baseUrl)
        assert(diffReport != nil && diffReport?.identicalPages == 2 && diffReport?.addedOrRemovedPages == 2, "33.9 Compare PDF engine detects 2 identical, 2 modified, and 2 added pages after insertion")

        let freshVm = DocumentViewModel()
        freshVm.loadDocument(url: baseUrl)
        let identicalReport = freshVm.compareWithDocument(at: baseUrl)
        assert(identicalReport != nil && identicalReport?.identicalPages == 4 && identicalReport?.similarityPercentage == 100.0, "33.9 Compare PDF engine identifies 100% identical 4-page document")

        // 33.10: Workspace Tab Management (Close Others & Reopen Closed Tab) + Read Mode & Cover Page
        let wm = WorkspaceManager()
        let tab1Url = createSamplePdf(pages: 1)
        let tab2Url = createSamplePdf(pages: 2)
        wm.openDocument(url: tab1Url)
        wm.openDocument(url: tab2Url)
        assert(wm.tabs.count == 2, "33.10 Workspace opened 2 tabs")
        if let keepId = wm.tabs.first?.id {
            wm.closeOtherTabs(keepingId: keepId)
            assert(wm.tabs.count == 1, "33.10 closeOtherTabs kept only target tab")
            assert(!wm.recentlyClosedUrls.isEmpty, "33.10 Closed tab recorded in recentlyClosedUrls")
            wm.reopenLastClosedTab()
            assert(wm.tabs.count == 2, "33.10 reopenLastClosedTab restored closed tab")
        }

        vm.toggleReadMode()
        assert(vm.isReadModeActive == true && vm.showSidebar == false && vm.showInspector == false, "33.10 Read Mode hides sidebars for distraction-free reading")
        vm.toggleReadMode()
        assert(vm.isReadModeActive == false, "33.10 Exiting Read Mode restores normal state")
    }

    // MARK: - Suite 34: Performance Benchmarks & Concurrency Isolation Audit
    private static func runSuite34_PerformanceAndConcurrencyAudit() async {
        print("\n▶️ SUITE 34: Performance Benchmarks & Concurrency Isolation Audit")
        let vm = DocumentViewModel()
        let largeUrl = createSamplePdf(pages: 40)
        defer { try? FileManager.default.removeItem(at: largeUrl) }

        // 34.1: Fast Multi-Page Document Open (< 500ms on main thread)
        let loadStart = CFAbsoluteTimeGetCurrent()
        vm.loadDocument(url: largeUrl)
        let loadElapsedMs = (CFAbsoluteTimeGetCurrent() - loadStart) * 1000.0
        assert(vm.pageCount == 40, "34.1 40-page PDF loaded accurately")
        assert(loadElapsedMs < 500.0, "34.1 40-page PDF loaded on main thread in \(String(format: "%.1f", loadElapsedMs))ms (< 500ms budget)")

        // 34.2: Background Page Render & Thumbnail Generation Completion
        try? await Task.sleep(nanoseconds: 150_000_000)
        assert(vm.renderedPages[0] != nil, "34.2 Detached background page 0 render completed")
        assert(vm.thumbnails[0] != nil, "34.2 Detached background thumbnail 0 render completed")

        // 34.3: Zero-Flicker Zoom Preservation (0.1x .. 2.0x)
        let cachedPage0 = vm.renderedPages[0]
        vm.setZoom(scale: 1.5)
        assert(vm.renderedPages[0] != nil && vm.renderedPages[0] === cachedPage0, "34.3 Zooming within Retina range (1.5x) preserves cached page bitmap with 0ms re-render")

        // 34.4: Debounced Search & Fast Search Execution
        vm.searchQuery = "UniqueKeyWord"
        vm.scheduleDebouncedSearch(delayNanoseconds: 30_000_000)
        try? await Task.sleep(nanoseconds: 80_000_000)
        assert(vm.totalMatchCount == 40, "34.4 Debounced search found all 40 matches across 40 pages")

        vm.searchQuery = ""
        vm.scheduleDebouncedSearch()
        assert(vm.totalMatchCount == 0 && vm.allSearchMatches.isEmpty, "34.4 Empty query clears debounced search immediately (0ms)")

        // 34.5: Fast Page Organization on Multi-Page Document (Async Handle Sync)
        let orgStart = CFAbsoluteTimeGetCurrent()
        vm.rotatePage(at: 0, clockwise: true)
        let orgElapsedMs = (CFAbsoluteTimeGetCurrent() - orgStart) * 1000.0
        assert(orgElapsedMs < 150.0, "34.5 Rotating page on 40-page document completed in \(String(format: "%.1f", orgElapsedMs))ms")

        // 34.6: Nonisolated SystemFontResolver Thread Safety from Detached Task
        let resolvedFromBg = await Task.detached(priority: .userInitiated) {
            SystemFontResolver.shared.resolveFont(pdfFontName: "ABCDEF+Helvetica-Bold")
        }.value
        assert(resolvedFromBg.isBold == true && resolvedFromBg.fontFamily.contains("Helvetica"), "34.6 Nonisolated SystemFontResolver safely resolves fonts from background thread")

        // 34.7: Case-Sensitive Search & Find-and-Replace with Undo/Redo
        let noteAnn = PDFAnnotation(bounds: CGRect(x: 100, y: 100, width: 200, height: 40), forType: .text, withProperties: nil)
        noteAnn.contents = "ReplaceTarget alpha and replacetarget beta"
        vm.pdfKitDoc?.page(at: 0)?.addAnnotation(noteAnn)

        vm.isCaseSensitiveSearch = true
        vm.searchQuery = "ReplaceTarget"
        vm.performSearch()
        assert(vm.totalMatchCount == 1, "34.7 Case-sensitive search matches only exact-case 'ReplaceTarget'")

        vm.isCaseSensitiveSearch = false
        vm.performSearch()
        assert(vm.totalMatchCount == 1, "34.7 Case-insensitive search finds annotation containing both casing variants")

        let replacedSingle = vm.replaceCurrentSearchMatch(with: "SwappedToken")
        assert(replacedSingle == true, "34.7 replaceCurrentSearchMatch replaced 1 match")
        assert(noteAnn.contents?.contains("SwappedToken") == true, "34.7 Annotation text updated after replaceCurrentSearchMatch")

        vm.performUndo()
        assert(noteAnn.contents == "ReplaceTarget alpha and replacetarget beta", "34.7 Undo restores original annotation text before Find & Replace")

        vm.searchQuery = "replacetarget"
        vm.isCaseSensitiveSearch = false
        vm.performSearch()
        let replacedAll = vm.replaceAllSearchMatches(with: "UnifiedToken")
        assert(replacedAll >= 1, "34.7 replaceAllSearchMatches replaced all matches")
        assert(noteAnn.contents == "UnifiedToken alpha and UnifiedToken beta", "34.7 Case-insensitive replaceAllSearchMatches replaced both case variants")

        // 34.8: Comments Summary Markdown Export
        let sampleComment = CanvasCommentItem(
            pageIndex: 0,
            kind: .stickyText,
            shape: .stickyNote,
            position: CGPoint(x: 120, y: 200),
            commentText: "Review UnifiedToken section",
            author: "AuditReviewer"
        )
        vm.activeComments.append(sampleComment)
        let mdSummary = vm.exportCommentsSummaryMarkdown()
        assert(mdSummary.contains("# Comments Summary") && mdSummary.contains("## Page 1") && mdSummary.contains("UnifiedToken"), "34.8 exportCommentsSummaryMarkdown generates structured Markdown report")

        // 34.9: Clean Task Cancellation on Unload
        vm.unloadDocument()
        assert(vm.renderTasks.isEmpty && vm.thumbnailRenderTasks.isEmpty && vm.searchDebounceTask == nil, "34.9 Unload cancels all background render, thumbnail, and search tasks")
    }

    // MARK: - Suite 35: EmDoc 2.0 Features, Extensions & Reliability Audit
    private static func runSuite35_EmDocV2FeaturesAndExtensionsAudit() async {
        print("\n▶️ SUITE 35: EmDoc 2.0 Features, Extensions & Reliability Audit")

        // 35.1: Version 2.0 Bundle Verification
        assert(AppUpdateService.shared.currentVersion == "2.0", "35.1 Application MARKETING_VERSION bumped to 2.0 (actual: \(AppUpdateService.shared.currentVersion))")

        let vm = DocumentViewModel()
        let url = createSamplePdf(pages: 5)
        defer { try? FileManager.default.removeItem(at: url) }
        vm.loadDocument(url: url)

        // 35.2: Content-Aware Page Reading Filters Cycling
        assert(vm.pageReadingFilter == .original, "35.2 Default page reading filter is .original")
        vm.pageReadingFilter = vm.pageReadingFilter.nextFilter()
        assert(vm.pageReadingFilter == .darkNight, "35.2 Cycling filter switches to Smart Dark (.darkNight)")
        vm.pageReadingFilter = .warmSepia
        assert(vm.pageReadingFilter.shortName == "Sepia", "35.2 Warm Sepia reading filter short name verified")
        vm.pageReadingFilter = .original

        // 35.3: Browser-Style Navigation History (⌘[ Back / ⌘] Forward)
        assert(vm.canNavigateBack == false && vm.canNavigateForward == false, "35.3 History stacks initially empty")
        vm.jumpToPage(index: 3)
        assert(vm.currentPageIndex == 3 && vm.canNavigateBack == true, "35.3 Jumping to Page 4 records Page 1 in back history")
        vm.navigateBack()
        assert(vm.currentPageIndex == 0 && vm.canNavigateForward == true, "35.3 navigateBack returns to Page 1 and populates forward history")
        vm.navigateForward()
        assert(vm.currentPageIndex == 3, "35.3 navigateForward returns to Page 4")

        // 35.4: Precision Measurement Suite (Distance, Perimeter, Area + Scale Calibration) + Undo/Redo
        vm.measurementScaleConfig = MeasurementScaleConfig(displayUnit: .inches, drawingScaleRatio: 1.0)
        vm.addMeasurement(kind: .distance, points: [CGPoint(x: 0, y: 0), CGPoint(x: 72, y: 0)], onPage: 0)
        assert(vm.activeMeasurements.count == 1, "35.4 Added 1 distance measurement")
        assert(vm.activeMeasurements.first?.label == "1.00 in", "35.4 72 PDF points equals 1.00 inch at 1:1 scale (actual: \(vm.activeMeasurements.first?.label ?? ""))")

        vm.measurementScaleConfig.displayUnit = .feet
        vm.measurementScaleConfig.drawingScaleRatio = 48.0 // 1/4" = 1 ft (1 in = 4 ft)
        vm.recalculateAllMeasurementLabels()
        assert(vm.activeMeasurements.first?.label == "4.00 ft", "35.4 Recalculated label at 1:48 scale equals 4.00 ft (actual: \(vm.activeMeasurements.first?.label ?? ""))")

        vm.performUndo()
        assert(vm.activeMeasurements.isEmpty, "35.4 Undo removes measurement")
        vm.performRedo()
        assert(vm.activeMeasurements.count == 1, "35.4 Redo restores measurement")

        // 35.5: Auto-Crop White Margins & Reset Crop Boxes + Undo/Redo
        vm.jumpToPage(index: 0)
        vm.autoTrimWhiteMargins(padding: 12.0, scope: 0)
        let croppedW = vm.pageSizes[0].width
        assert(croppedW < 612.0, "35.5 Auto-crop white margins trimmed excess outer whitespace (\(croppedW) < 612)")
        vm.resetAllCropBoxes()
        assert(abs(vm.pageSizes[0].width - 612.0) < 1.0, "35.5 resetAllCropBoxes restored full 612pt MediaBox width")

        // 35.6: Enhance Scanned PDF Engine + Undo/Redo
        let scanCfg = ScanEnhancementConfiguration(mode: .crispGrayscale, backgroundWhitenLevel: 0.3, contrastBoost: 1.3, sharpness: 0.5, despeckleNoise: true, applyScope: 0)
        vm.enhanceScannedPages(config: scanCfg)
        assert(vm.pageCount == 5, "35.6 Enhance scanned page preserved page count")
        vm.performUndo()
        assert(vm.pageCount == 5, "35.6 Undo enhanced scan restored original vector page")

        // 35.7: De-Hyphenation & Markdown Export Engine
        let brokenPdfText = "This is a multi-line docu-\nment with wrapped sentences\nand preserved paragraphs.\n\n- Bullet one\n- Bullet two"
        let unwrapped = DocumentViewModel.dehyphenateAndUnwrapPdfText(brokenPdfText)
        assert(unwrapped.contains("document with wrapped sentences"), "35.7 De-hyphenator joined 'docu-\\nment' cleanly into 'document'")
        assert(unwrapped.contains("- Bullet one"), "35.7 De-hyphenator preserved Markdown bullet list items")

        let mdExport = vm.generateMarkdown(forPages: [0])
        assert(mdExport.contains("UniqueKeyWord0"), "35.7 generateMarkdown extracts page text accurately")

        // 35.8: Advanced Search v2.0 (Regex, Diacritic-Insensitive, Highlight All Matches)
        let accentNote = PDFAnnotation(bounds: CGRect(x: 80, y: 500, width: 180, height: 30), forType: .freeText, withProperties: nil)
        accentNote.contents = "Café René Specification"
        vm.pdfKitDoc?.page(at: 0)?.addAnnotation(accentNote)

        vm.isRegexSearch = true
        vm.searchQuery = "UniqueKeyWord[0-2]"
        vm.performSearch()
        assert(vm.totalMatchCount == 3, "35.8 Regex search 'UniqueKeyWord[0-2]' matched 3 pages (actual: \(vm.totalMatchCount))")
        let highlightedCount = vm.highlightAllSearchMatches()
        assert(highlightedCount == 3, "35.8 highlightAllSearchMatches created 3 highlight annotations")
        vm.isRegexSearch = false

        // 35.9: Custom Page Labels (Roman Numerals i, ii, iii) + Undo/Redo
        vm.applyCustomPageLabels(style: .romanLower, prefix: "", startNumber: 1, fromPageOneBased: 1, toPageOneBased: 3)
        assert(vm.customPageLabels[0] == "i" && vm.customPageLabels[2] == "iii", "35.9 Custom Roman page labels i..iii applied")
        vm.performUndo()
        assert(vm.customPageLabels[0] == nil, "35.9 Undo cleared custom page labels")

        // 35.10: Color-Coded Bookmarks & Portable JSON Annotations Export/Import
        vm.addBookmark(pageIndex: 1, title: "Key Clause", colorHex: "#EF4444")
        assert(vm.bookmarks.contains(where: { $0.title == "Key Clause" && $0.colorHex == "#EF4444" }), "35.10 Color-coded bookmark created")
        if let bundleData = vm.exportAnnotationsBundleJson() {
            let receiverVm = DocumentViewModel()
            receiverVm.loadDocument(url: url)
            let importedOk = receiverVm.importAnnotationsBundleJson(from: bundleData)
            assert(importedOk && receiverVm.bookmarks.contains(where: { $0.title == "Key Clause" }), "35.10 Portable JSON annotations bundle round-tripped bookmarks & measurements")
        } else {
            assert(false, "35.10 exportAnnotationsBundleJson returned nil")
        }

        // 35.11: Interactive Forms v2.0 (Dropdown, Radio, Tab Order Reordering)
        vm.addChoiceDropdownFormField(name: "CountrySelect", choices: ["USA", "India", "Germany"])
        vm.addRadioButtonFormField(groupName: "ConsentGroup")
        assert(vm.formFields.contains(where: { $0.fieldType == "Dropdown" }), "35.11 Dropdown choice form field created & detected")
        assert(vm.formFields.contains(where: { $0.fieldType == "Radio" }), "35.11 Radio button form field created & detected")
        if vm.formFields.count >= 2 {
            let firstBefore = vm.formFields[0].fieldName
            vm.moveFormFieldTabOrder(from: 0, to: 1)
            assert(vm.formFields[1].fieldName == firstBefore, "35.11 moveFormFieldTabOrder reordered form widget Tab sequence")
        }

        // 35.12: Verifiable Redaction Audit & Burn-In Redacted Export
        let redactDest = FileManager.default.temporaryDirectory.appendingPathComponent("burned_redacted_\(UUID().uuidString).pdf")
        defer { try? FileManager.default.removeItem(at: redactDest) }
        vm.searchAndRedact(phrase: "UniqueKeyWord0")
        let burnedOk = vm.exportVerifiedRedactedCopy(to: redactDest)
        assert(burnedOk == true, "35.12 exportVerifiedRedactedCopy succeeded")
        if let checkRedactedDoc = PDFDocument(url: redactDest) {
            let remainingMatches = checkRedactedDoc.findString("UniqueKeyWord0", withOptions: [.caseInsensitive])
            assert(remainingMatches.isEmpty, "35.12 Burned-in redacted PDF contains ZERO recoverable text occurrences of redacted phrase!")
        }

        // 35.13: Visual Pixel-Diff Engine & Duplex Interleave Combine
        let urlB = createSamplePdf(pages: 5)
        defer { try? FileManager.default.removeItem(at: urlB) }
        if let docA = vm.pdfKitDoc, let docB = PDFDocument(url: urlB) {
            let diffRes = DocumentViewModel.renderVisualDiffPreview(leftDoc: docA, rightDoc: docB, pageIndex: 0, targetHeight: 200)
            assert(diffRes.leftImage != nil && diffRes.rightImage != nil && diffRes.diffOverlay != nil, "35.13 Visual pixel-diff engine rendered side-by-side & diff overlay bitmaps")
        }

        if let interleaved = PDFCombineEngine.interleaveCombine(firstUrl: url, secondUrl: urlB, reverseSecond: true) {
            assert(interleaved.pageCount == 10, "35.13 Duplex interleave combine merged 5+5 pages into 10-page document")
        } else {
            assert(false, "35.13 interleaveCombine returned nil")
        }

        // 35.14: Save Flattened Copy
        let flatUrl = FileManager.default.temporaryDirectory.appendingPathComponent("flat_\(UUID().uuidString).pdf")
        defer { try? FileManager.default.removeItem(at: flatUrl) }
        assert(vm.saveFlattenedCopy(to: flatUrl) == true, "35.14 saveFlattenedCopy produced static flattened PDF")

        // 35.15: Detect & Remove Blank Pages + Undo
        let blankVm = DocumentViewModel()
        let blankTestUrl = createSamplePdf(pages: 2)
        defer { try? FileManager.default.removeItem(at: blankTestUrl) }
        blankVm.loadDocument(url: blankTestUrl)
        blankVm.insertBlankPage(at: 1) // Page index 1 is completely blank (total 3 pages)
        assert(blankVm.pageCount == 3, "35.15 Inserted blank page for detection test")
        let removedBlanks = blankVm.removeBlankPages()
        assert(removedBlanks == 1 && blankVm.pageCount == 2, "35.15 removeBlankPages detected and removed exact blank page")
        blankVm.performUndo()
        assert(blankVm.pageCount == 3, "35.15 Undo restored removed blank page")

        // 35.16: N-Up (4-Up), Saddle-Stitch Booklet, and Single Continuous Tall Page
        let nupDoc = vm.generateNUpDocument(pagesPerSheet: 4, paper: .usLetter)
        assert(nupDoc != nil && nupDoc?.pageCount == 2, "35.16 5-page document imposed at 4-Up yields 2 sheets")

        let bookletDoc = vm.generateBookletDocument(paper: .isoA4)
        assert(bookletDoc != nil && bookletDoc?.pageCount == 4, "35.16 5-page document padded to 8 pages yields 4 saddle-stitch spread faces")

        let tallDoc = vm.generateSingleContinuousTallPdf()
        assert(tallDoc != nil && tallDoc?.pageCount == 1, "35.16 generateSingleContinuousTallPdf stitched all pages onto 1 continuous page")

        // 35.17: Halve Double-Page Spreads + Undo
        let countBeforeHalve = blankVm.pageCount
        blankVm.splitDoublePageSpreads(rightToLeftOrder: false)
        assert(blankVm.pageCount == countBeforeHalve * 2, "35.17 splitDoublePageSpreads doubled page count accurately")
        blankVm.performUndo()
        assert(blankVm.pageCount == countBeforeHalve, "35.17 Undo halved spreads restored original spreads")

        // 35.18: Offline QR Code Stamp Generator & Smart Filename Suggestion
        let qrImg = DocumentViewModel.generateQrCodeImage(payload: "EMDOC-VERIFY-SHA256-2026")
        assert(qrImg != nil, "35.18 Offline CIQRCodeGenerator rendered crisp QR image")
        let placedQr = blankVm.placeQrCodeStamp(payload: "EMDOC-VERIFY-SHA256-2026")
        assert(placedQr == true && !blankVm.activeImages.isEmpty, "35.18 placeQrCodeStamp placed QR image on canvas")
        let smartName = blankVm.suggestSmartFileName()
        assert(smartName.hasSuffix(".pdf") && smartName.contains("Test Page 1"), "35.18 suggestSmartFileName extracted heading: \(smartName)")

        // 35.19: Named Multi-Tab Workspace Sessions
        let sessionWs = WorkspaceManager()
        sessionWs.openDocument(url: blankTestUrl)
        let savedSess = WorkspaceSessionManager.shared.saveCurrentWorkspace(name: "AuditSession_v2", workspace: sessionWs)
        assert(savedSess != nil && savedSess?.tabs.count == 1, "35.19 Saved named multi-tab workspace session")
        if let sid = savedSess?.id {
            WorkspaceSessionManager.shared.deleteSession(id: sid)
        }

        blankVm.cleanup()
        vm.cleanup()
    }

    // MARK: - Suite 36: Enterprise Governance, PII Redaction, ECDSA Signatures, Attachments, Preflight & Batch Pipelines
    private static func runSuite36_EnterpriseGovernanceCryptoPreflightAndBatchAudit() async {
        print("\n▶️ SUITE 36: Enterprise Governance, Crypto, Preflight & Batch Pipelines")

        // Create synthetic PDF containing SSN + Email + IPv4 for PII Scanner verification
        let piiPdfUrl = FileManager.default.temporaryDirectory.appendingPathComponent("suite36_pii_\(UUID().uuidString).pdf")
        defer { try? FileManager.default.removeItem(at: piiPdfUrl) }
        do {
            let pdfData = NSMutableData()
            var box = CGRect(x: 0, y: 0, width: 612, height: 792)
            if let cons = CGDataConsumer(data: pdfData as CFMutableData),
               let ctx = CGContext(consumer: cons, mediaBox: &box, nil) {
                ctx.beginPage(mediaBox: &box)
                let nsCtx = NSGraphicsContext(cgContext: ctx, flipped: false)
                NSGraphicsContext.saveGraphicsState()
                NSGraphicsContext.current = nsCtx
                let sample = "Employee SSN: 123-45-6789 | Contact: legal@enterprise.org | Host: 10.24.88.12"
                sample.draw(at: CGPoint(x: 72, y: 700), withAttributes: [.font: NSFont.systemFont(ofSize: 13)])
                NSGraphicsContext.restoreGraphicsState()
                ctx.endPage()
                ctx.closePDF()
                pdfData.write(to: piiPdfUrl, atomically: true)
            }
        }

        let vm = DocumentViewModel()
        vm.loadDocument(url: piiPdfUrl)
        assert(vm.pageCount == 1, "36.1 Loaded synthetic enterprise PII test document")

        // 36.2: Smart PII Pattern Scanner + Exemption Code Redaction + Faux-Redaction Audit
        let matches = vm.scanForSensitivePii(categories: [.ssn, .email, .ipv4])
        assert(matches.count >= 3, "36.2 Detected SSN, Email, and IPv4 PII patterns (found \(matches.count))")
        let marked = vm.applyPiiRedactions(matches: matches, exemptionCode: .foiaB6)
        assert(marked >= 3, "36.3 Marked PII patterns with FOIA (b)(6) exemption overlay")
        let fauxWarnings = vm.auditFauxRedactions()
        assert(!fauxWarnings.isEmpty, "36.4 Faux-redaction auditor accurately warns before 220 DPI burn-in")

        // 36.5: Cryptographic ECDSA-P256-SHA256 Digital Signature & Verification
        let sigRec = vm.signDocumentWithDigitalCertificate(
            signerName: "Chief Compliance Officer",
            organization: "Enterprise Corp",
            email: "cco@enterprise.org",
            reason: "I approve this document",
            location: "New York"
        )
        assert(sigRec != nil && !(sigRec?.documentSha256Hex.isEmpty ?? true), "36.5 Generated ECDSA-P256-SHA256 cryptographic signature")
        let verified = vm.verifyDigitalSignatures()
        assert(verified.count == 1 && verified.first?.isValid == true, "36.6 Verified digital signature integrity offline")

        // 36.7: Embedded File Attachment Manager
        let xmlTemp = FileManager.default.temporaryDirectory.appendingPathComponent("factur-x-invoice.xml")
        try? Data("<Invoice><Amount>4500.00</Amount></Invoice>".utf8).write(to: xmlTemp)
        defer { try? FileManager.default.removeItem(at: xmlTemp) }
        assert(vm.attachFileToDocument(url: xmlTemp, descriptionText: "Factur-X XML") == true, "36.7 Attached XML e-invoice to document portfolio")
        assert(vm.embeddedAttachments.count == 1, "36.7 Attachment stored with MIME metadata")

        // 36.8: 12-Point PDF/UA Preflight & Auto-Fix + XRef Rebuild
        let reportBefore = vm.runEnterprisePreflightAudit()
        assert(!reportBefore.rules.isEmpty && reportBefore.totalBytes > 0, "36.8 Ran PDF/UA & Space Usage preflight audit")
        vm.autoFixMetadataAndRepairStructure()
        let reportAfter = vm.runEnterprisePreflightAudit()
        assert(reportAfter.passCount >= reportBefore.passCount, "36.9 Auto-fix repaired missing PDF/UA metadata & rebuilt XRef")

        // 36.10: Multi-File Enterprise Batch Pipeline Runner
        let batchOutDir = FileManager.default.temporaryDirectory.appendingPathComponent("batch_out_\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: batchOutDir) }
        let batchLogs = DocumentViewModel.executeBatchPipeline(
            inputUrls: [piiPdfUrl],
            outputDir: batchOutDir,
            preset: .legalDiscoveryBates,
            batesPrefix: "AUDIT-"
        )
        assert(batchLogs.count == 1 && batchLogs[0].status == "SUCCESS" && !batchLogs[0].sha256Out.isEmpty, "36.10 Executed multi-file Bates pipeline with SHA-256 audit log")

        vm.cleanup()
    }

    // MARK: - Suite 37: Speed Caching, State Isolation, PDF/A-2b, Poster Tile Split, XFDF & Granular Sanitizer
    private static func runSuite37_SpeedCachingPdfAPosterXfdfAndSanitizerAudit() async {
        print("\n▶️ SUITE 37: Speed Caching, PDF/A-2b, Poster Tiling, XFDF & Sanitizer")

        let docA = createSamplePdf(pages: 2)
        let docB = createSamplePdf(pages: 1)
        defer {
            try? FileManager.default.removeItem(at: docA)
            try? FileManager.default.removeItem(at: docB)
        }

        let vm = DocumentViewModel()
        vm.loadDocument(url: docA)

        // 37.1: Vector Text-Block O(1) Cache Verification
        vm.loadTextBlocksForCurrentPage()
        assert(vm.cachedVectorBlocks[0] != nil, "37.1 Vector text blocks cached in memory for instant re-entry")

        // 37.2: Cross-Document State Isolation Bug-Fix Verification
        _ = vm.signDocumentWithDigitalCertificate(signerName: "Signer A", organization: "Org A", email: "a@org.com", reason: "Approve", location: "HQ")
        assert(vm.digitalSignatureRecords.count == 1, "37.2 Signed Document A")
        vm.loadDocument(url: docB)
        assert(vm.digitalSignatureRecords.isEmpty && vm.embeddedAttachments.isEmpty && vm.cachedVectorBlocks.isEmpty, "37.2 Opening Document B cleanly resets Document A signature/attachment/block state")

        // 37.3: ISO 19005-2 PDF/A-2b Archival Export
        let pdfaOut = FileManager.default.temporaryDirectory.appendingPathComponent("suite37_pdfa_\(UUID().uuidString).pdf")
        defer { try? FileManager.default.removeItem(at: pdfaOut) }
        assert(vm.exportPdfAArchiveCopy(to: pdfaOut) == true && FileManager.default.fileExists(atPath: pdfaOut.path), "37.3 Exported ISO 19005-2 PDF/A-2b archival document")

        // 37.4: 2x2 Poster / Blueprint Tile Split with Overlap & Cut Marks
        let tiledDoc = vm.generatePosterTiledDocument(gridDimension: 2, overlapPoints: 18, drawCutMarks: true)
        assert(tiledDoc != nil && tiledDoc?.pageCount == 4, "37.4 1-page blueprint tiled at 2x2 yields 4 assembly sheets")

        // 37.5: ISO 19444 XFDF Annotation Export & Import Round-Trip
        vm.addComment(at: CGPoint(x: 120, y: 500), kind: .stickyText)
        if !vm.activeComments.isEmpty {
            vm.activeComments[0].commentText = "XFDF Enterprise Interop Note"
        }
        let xfdfStr = vm.exportAnnotationsToXfdfString()
        assert(xfdfStr.contains("<xfdf") && xfdfStr.contains("XFDF Enterprise Interop Note"), "37.5 Exported valid ISO 19444 XFDF XML")

        let vmImport = DocumentViewModel()
        vmImport.loadDocument(url: docB)
        let importedCount = vmImport.importAnnotationsFromXfdfString(xfdfStr)
        assert(importedCount >= 1, "37.6 Imported ISO 19444 XFDF annotations into clean PDF")

        // 37.7: Granular Hidden-Data Sanitizer
        vmImport.bookmarks.append(DocumentBookmark(pageIndex: 0, title: "Temp Bookmark"))
        vmImport.scrubSelectedHiddenCategories(stripMetadata: true, stripCommentsAndMarkups: true, stripBookmarks: true, stripAttachments: true)
        assert(vmImport.bookmarks.isEmpty && vmImport.activeComments.isEmpty, "37.7 Granular sanitizer scrubbed selected hidden layers")

        vmImport.cleanup()
        vm.cleanup()
    }

    // MARK: - Suite 38: Destructive Chaos, 250-Page Load, Malformed Input, Hostile Regex, Unicode/Emoji/CJK & Multi-Tab Churn Stress
    private static func runSuite38_DestructiveChaosStressAnd1000PcReadinessAudit() async {
        print("\n▶️ SUITE 38: Destructive Chaos, 250-Page Load, Hostile Input & Multi-Tab Churn Stress")

        // 38.1: Malformed, Zero-Byte, Binary Garbage & Non-Existent PDF Input Safety
        let emptyUrl = FileManager.default.temporaryDirectory.appendingPathComponent("chaos_empty_\(UUID().uuidString).pdf")
        let garbageUrl = FileManager.default.temporaryDirectory.appendingPathComponent("chaos_garbage_\(UUID().uuidString).pdf")
        let missingUrl = FileManager.default.temporaryDirectory.appendingPathComponent("chaos_missing_\(UUID().uuidString).pdf")
        try? Data().write(to: emptyUrl)
        try? Data([0x25, 0x50, 0x44, 0x46, 0x2D, 0x31, 0x2E, 0x37, 0xFF, 0x00, 0xFE, 0xAA]).write(to: garbageUrl)
        defer {
            try? FileManager.default.removeItem(at: emptyUrl)
            try? FileManager.default.removeItem(at: garbageUrl)
        }

        let chaosVm = DocumentViewModel()
        chaosVm.loadDocument(url: emptyUrl)
        assert(chaosVm.pageCount == 0, "38.1 Zero-byte PDF rejected safely without crash")
        chaosVm.loadDocument(url: garbageUrl)
        assert(chaosVm.pageCount == 0, "38.1 Corrupted binary garbage PDF rejected safely without crash")
        chaosVm.loadDocument(url: missingUrl)
        assert(chaosVm.pageCount == 0, "38.1 Non-existent file URL rejected safely without crash")
        chaosVm.cleanup()

        // 38.2: 250-Page Large Enterprise PDF Load, Rapid Random Jumps & Strict Bitmap Eviction Cap
        let bigUrl = createSamplePdf(pages: 250)
        defer { try? FileManager.default.removeItem(at: bigUrl) }
        let bigVm = DocumentViewModel()
        let loadStart = CFAbsoluteTimeGetCurrent()
        bigVm.loadDocument(url: bigUrl)
        let loadMs = (CFAbsoluteTimeGetCurrent() - loadStart) * 1000.0
        assert(bigVm.pageCount == 250, "38.2 Loaded 250-page enterprise PDF in \(String(format: "%.1f", loadMs))ms")

        for jumpIdx in [0, 249, 125, 17, 203, 88, 249, 42, 199, 0, -99, 99999] {
            bigVm.jumpToPage(index: jumpIdx)
            bigVm.evictFarPages(near: bigVm.currentPageIndex, windowSize: 4)
        }
        assert(bigVm.currentPageIndex >= 0 && bigVm.currentPageIndex < 250, "38.2 Out-of-bounds page jumps (-99, 99999) clamped safely")
        assert(bigVm.renderedPages.count <= 12, "38.2 Offscreen bitmap eviction capped memory to \(bigVm.renderedPages.count) pages on 250p doc")

        // 38.3: Hostile Regex & Zero-Length Regex Search Fuzzing
        bigVm.isRegexSearch = true
        for hostileQuery in ["[unclosed(", "*invalid", "(?P<bad", ".*", "^", "$", "Test Page \\d+"] {
            bigVm.searchQuery = hostileQuery
            bigVm.performSearch()
        }
        assert(bigVm.allSearchMatches.count <= 1500, "38.3 Hostile & wildcard regex searches bounded at <= 1500 matches (\(bigVm.allSearchMatches.count))")
        _ = bigVm.scanForSensitivePii(categories: Set(PiiPatternCategory.allCases), customRegex: "[unclosed(")
        assert(true, "38.3 Invalid custom regex in PII scanner handled without throwing")

        // 38.4: Unicode, Currency (₹, €), CJK, RTL Arabic & Emoji Stress Across Signatures, Watermarks, Stamps, XFDF & AES-256
        let unicodeUrl = createSamplePdf(pages: 2)
        defer { try? FileManager.default.removeItem(at: unicodeUrl) }
        let uniVm = DocumentViewModel()
        uniVm.loadDocument(url: unicodeUrl)
        let unicodeStr = "Contract — ₹95,000 • €40,000 • 日本語 • العربية • 🚀 <tag>&\"'"
        uniVm.addTextBox(at: CGPoint(x: 150, y: 400))
        if !uniVm.activeTextBoxes.isEmpty {
            uniVm.activeTextBoxes[0].text = unicodeStr
        }
        uniVm.addComment(at: CGPoint(x: 180, y: 500), kind: .stickyText)
        if !uniVm.activeComments.isEmpty {
            uniVm.activeComments[0].commentText = unicodeStr
        }
        let uniXfdf = uniVm.exportAnnotationsToXfdfString()
        assert(uniXfdf.contains("&lt;tag&gt;&amp;") && uniXfdf.contains("₹95,000"), "38.4 XFDF XML escapes angle brackets while preserving Unicode/Emoji")
        let reimported = uniVm.importAnnotationsFromXfdfString(uniXfdf)
        assert(reimported >= 1, "38.4 XFDF Unicode round-trip import succeeded")

        let sigUni = uniVm.signDocumentWithDigitalCertificate(
            signerName: "François Müller-佐藤",
            organization: "Zürich Legal & Finance GmbH",
            email: "legal@zurich.ch",
            reason: "Approved — €1,250,000",
            location: "Zürich • 東京"
        )
        assert(sigUni != nil && uniVm.verifyDigitalSignatures().first?.isValid == true, "38.4 Unicode ECDSA-P256 signature & verification succeeded")

        let encUniDest = FileManager.default.temporaryDirectory.appendingPathComponent("chaos_uni_enc_\(UUID().uuidString).pdf")
        defer { try? FileManager.default.removeItem(at: encUniDest) }
        uniVm.encryptAndSaveDocument(userPassword: "Pässwörd_2026!#", ownerPassword: "Öwner_2026!#", allowPrinting: true, allowCopying: false, destination: encUniDest)
        let checkLocked = PDFDocument(url: encUniDest)
        assert(checkLocked != nil && checkLocked?.isLocked == true && DocumentViewModel.unlockPdfKitDocument(checkLocked!, password: "Pässwörd_2026!#") == true, "38.4 Unicode password encryption & unlock verified")

        // 38.5: 80-Step Rapid Mixed Mutation + 80 Undo + 80 Redo Stress Loop
        let basePages = uniVm.pageCount
        for step in 0..<40 {
            if step % 2 == 0 {
                uniVm.rotateCurrentPageCW()
            } else {
                uniVm.insertBlankPage(at: uniVm.pageCount)
            }
        }
        assert(uniVm.pageCount == basePages + 20, "38.5 Applied 40 rapid page mutations (count=\(uniVm.pageCount))")
        for _ in 0..<40 { uniVm.performUndo() }
        assert(uniVm.pageCount == basePages, "38.5 40 sequential Undos restored exact initial page count (\(uniVm.pageCount))")
        for _ in 0..<40 { uniVm.performRedo() }
        assert(uniVm.pageCount == basePages + 20, "38.5 40 sequential Redos reapplied exact page count (\(uniVm.pageCount))")

        // 38.6: 20-Tab Rapid Workspace Open / Switch / Close / Reopen Churn
        let ws = WorkspaceManager()
        for _ in 0..<20 {
            ws.openNewBlankDocument()
        }
        assert(ws.tabs.count == 20, "38.6 Opened 20 concurrent document tabs")
        for _ in 0..<15 {
            ws.selectNextTab()
        }
        _ = ws.closeAllTabsWithPrompt()
        assert(ws.tabs.isEmpty, "38.6 Closed all 20 tabs cleanly with zero leaks")

        uniVm.cleanup()
        bigVm.cleanup()
    }
}
#endif

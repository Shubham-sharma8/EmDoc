#if os(macOS)
import SwiftUI
import AppKit

// MARK: - EmDoc Application Menu Commands Modular Structures

struct FileCommands: Commands {
    @ObservedObject var workspaceManager: WorkspaceManager

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("New Blank Document") {
                EmDocAppDelegate.reopenMainWindowHandler?()
                workspaceManager.openNewBlankDocument()
                workspaceManager.maximizeMainWindow()
            }
            .keyboardShortcut("n", modifiers: .command)

            Button("New Window") {
                EmDocAppDelegate.reopenMainWindowHandler?()
                workspaceManager.maximizeMainWindow()
            }
            .keyboardShortcut("n", modifiers: [.command, .shift])

            Button("Open PDF...") {
                EmDocAppDelegate.reopenMainWindowHandler?()
                workspaceManager.maximizeMainWindow()
                workspaceManager.presentOpenPanel()
            }
            .keyboardShortcut("o", modifiers: .command)

            Button("New Tab") {
                EmDocAppDelegate.reopenMainWindowHandler?()
                workspaceManager.maximizeMainWindow()
                workspaceManager.presentOpenPanel()
            }
            .keyboardShortcut("t", modifiers: .command)

            Button("Reopen Closed Tab") {
                workspaceManager.reopenLastClosedTab()
            }
            .disabled(workspaceManager.recentlyClosedUrls.isEmpty)

            Button("Saved Workspace Sessions…") {
                workspaceManager.showNamedSessionsModal = true
            }

            Button("Enterprise Batch Pipeline Processor…") {
                workspaceManager.showBatchPipelineModal = true
            }

            Divider()

            Button("Create PDF from Images…") {
                if workspaceManager.activeViewModel == nil {
                    workspaceManager.openNewBlankDocument()
                }
                workspaceManager.activeViewModel?.presentCreatePdfFromImagesPanel()
            }

            Button("Create PDF from Clipboard") {
                if workspaceManager.activeViewModel == nil {
                    workspaceManager.openNewBlankDocument()
                }
                _ = workspaceManager.activeViewModel?.createPdfFromClipboard()
            }

            Divider()

            Button("Home Dashboard") {
                workspaceManager.openHome()
            }
            .keyboardShortcut("h", modifiers: [.command, .option])

            Button("Close Tab") {
                workspaceManager.closeActiveTab()
            }
            .keyboardShortcut("w", modifiers: .command)
            .disabled(workspaceManager.tabs.isEmpty)

            Button("Close All Tabs") {
                _ = workspaceManager.closeAllTabsWithPrompt()
            }
            .keyboardShortcut("w", modifiers: [.command, .shift])
            .disabled(workspaceManager.tabs.isEmpty)
        }

        CommandGroup(replacing: .saveItem) {
            Button("Save") {
                workspaceManager.activeViewModel?.saveCurrentDocument()
            }
            .keyboardShortcut("s", modifiers: .command)
            .disabled(workspaceManager.activeViewModel == nil)

            Button("Save As...") {
                workspaceManager.activeViewModel?.saveDocumentAs()
            }
            .keyboardShortcut("s", modifiers: [.command, .shift])
            .disabled(workspaceManager.activeViewModel == nil)

            Button("Save Flattened Copy…") {
                workspaceManager.activeViewModel?.presentSaveFlattenedPanel()
            }
            .disabled(workspaceManager.activeViewModel == nil)

            Button("Save Grayscale Copy…") {
                workspaceManager.activeViewModel?.presentSaveGrayscalePanel()
            }
            .disabled(workspaceManager.activeViewModel == nil)

            Divider()

            Button("Export Annotations & Bookmarks (JSON)…") {
                workspaceManager.activeViewModel?.presentExportAnnotationsPanel()
            }
            .disabled(workspaceManager.activeViewModel == nil)

            Button("Import Annotations & Bookmarks (JSON)…") {
                workspaceManager.activeViewModel?.presentImportAnnotationsPanel()
            }
            .disabled(workspaceManager.activeViewModel == nil)

            Divider()

            Button("Revert to Saved") {
                workspaceManager.activeViewModel?.revertAllChanges()
            }
            .keyboardShortcut("u", modifiers: [.command, .shift])
            .disabled(workspaceManager.activeViewModel?.isModified != true)
        }

        CommandGroup(replacing: .printItem) {
            Button("Print…") {
                workspaceManager.activeViewModel?.printDocument()
            }
            .keyboardShortcut("p", modifiers: .command)
            .disabled(workspaceManager.activeViewModel?.hasLoadedDocument != true)

            Divider()

            Button("Document Properties & Metadata...") {
                workspaceManager.activeViewModel?.showMetadataEditorSheet = true
            }
            .keyboardShortcut("m", modifiers: [.command, .option])
            .disabled(workspaceManager.activeViewModel == nil)

            Button("Word Count & Statistics…") {
                workspaceManager.activeViewModel?.showWordCountSheet = true
            }
            .disabled(workspaceManager.activeViewModel == nil)

            Button("Compare PDF Files…") {
                workspaceManager.activeViewModel?.showComparePdfSheet = true
            }
            .disabled(workspaceManager.activeViewModel == nil)
        }
    }
}

// MARK: - Edit Menu
struct EditMenuCommands: Commands {
    @ObservedObject var workspaceManager: WorkspaceManager

    var body: some Commands {
        CommandGroup(replacing: .undoRedo) {
            let undoLabel = workspaceManager.activeViewModel?.changeHistory.last.map { "Undo \($0.title)" } ?? "Undo"
            let redoLabel = workspaceManager.activeViewModel?.undoneHistory.last.map { "Redo \($0.title)" } ?? "Redo"

            Button(undoLabel) {
                workspaceManager.activeViewModel?.performUndo()
            }
            .keyboardShortcut("z", modifiers: .command)
            .disabled(workspaceManager.activeViewModel?.canUndo != true)

            Button(redoLabel) {
                workspaceManager.activeViewModel?.performRedo()
            }
            .keyboardShortcut("z", modifiers: [.command, .shift])
            .disabled(workspaceManager.activeViewModel?.canRedo != true)

            Divider()

            Button("Revert All Changes") {
                workspaceManager.activeViewModel?.revertAllChanges()
            }
            .keyboardShortcut("r", modifiers: [.command, .shift])
            .disabled(workspaceManager.activeViewModel?.isModified != true)
        }

        CommandGroup(replacing: .pasteboard) {
            Button("Cut") {
                if let vm = workspaceManager.activeViewModel {
                    if vm.selectedCommentId != nil {
                        vm.cutSelectedComment()
                    } else if !vm.selectedPageIndices.isEmpty {
                        vm.cutSelectedPages()
                    }
                }
            }
            .keyboardShortcut("x", modifiers: .command)
            .disabled(workspaceManager.activeViewModel?.selectedCommentId == nil && workspaceManager.activeViewModel?.selectedPageIndices.isEmpty != false)

            Button("Copy") {
                if let vm = workspaceManager.activeViewModel {
                    if !vm.selectedPageIndices.isEmpty {
                        vm.copySelectedPages()
                    }
                }
            }
            .keyboardShortcut("c", modifiers: .command)
            .disabled(workspaceManager.activeViewModel?.selectedPageIndices.isEmpty != false)

            Button("Paste") {
                workspaceManager.activeViewModel?.pastePages()
            }
            .keyboardShortcut("v", modifiers: .command)
            .disabled(workspaceManager.activeViewModel == nil)

            Button("Delete") {
                if let vm = workspaceManager.activeViewModel {
                    if let selId = vm.selectedCommentId {
                        vm.removeComment(id: selId)
                    } else if !vm.selectedPageIndices.isEmpty {
                        vm.deleteSelectedPages()
                    }
                }
            }
            .keyboardShortcut(.delete, modifiers: [])
            .disabled(workspaceManager.activeViewModel?.selectedCommentId == nil && workspaceManager.activeViewModel?.selectedPageIndices.isEmpty != false)

            Divider()

            Button("Copy Page as Clean Markdown") {
                workspaceManager.activeViewModel?.copyCurrentPageAsMarkdown()
            }
            .keyboardShortcut("m", modifiers: [.command, .shift])
            .disabled(workspaceManager.activeViewModel == nil)

            Button("Copy Entire Document as Markdown") {
                workspaceManager.activeViewModel?.copyEntireDocumentAsMarkdown()
            }
            .keyboardShortcut("m", modifiers: [.command, .option, .shift])
            .disabled(workspaceManager.activeViewModel == nil)
        }
    }
}

struct PageMenuCommands: Commands {
    @ObservedObject var workspaceManager: WorkspaceManager

    var body: some Commands {
        CommandMenu("Page") {
            Button("Rotate Clockwise") {
                workspaceManager.activeViewModel?.rotateCurrentPageCW()
            }
            .keyboardShortcut("r", modifiers: .command)
            .disabled(workspaceManager.activeViewModel == nil)

            Button("Rotate Counter-Clockwise") {
                workspaceManager.activeViewModel?.rotateCurrentPageCCW()
            }
            .keyboardShortcut("r", modifiers: [.command, .shift])
            .disabled(workspaceManager.activeViewModel == nil)

            Divider()

            Button("Insert Pages from PDF…") {
                workspaceManager.activeViewModel?.presentInsertPagesPanel()
            }
            .disabled(workspaceManager.activeViewModel == nil)

            Button("Replace Selected Pages…") {
                workspaceManager.activeViewModel?.presentReplacePagesPanel()
            }
            .disabled(workspaceManager.activeViewModel == nil)

            Button("Split Document…") {
                workspaceManager.activeViewModel?.showSplitDocumentSheet = true
            }
            .disabled(workspaceManager.activeViewModel == nil)

            Button("Crop Pages / Set Page Boxes…") {
                workspaceManager.activeViewModel?.showCropPageSheet = true
            }
            .disabled(workspaceManager.activeViewModel == nil)

            Button("Auto-Crop White Margins (All Pages)") {
                workspaceManager.activeViewModel?.autoTrimWhiteMargins(padding: 14.0, scope: 2)
            }
            .disabled(workspaceManager.activeViewModel == nil)

            Button("Reset All Crop Boxes") {
                workspaceManager.activeViewModel?.resetAllCropBoxes()
            }
            .disabled(workspaceManager.activeViewModel == nil)

            Button("Custom Page Numbering / Labels…") {
                workspaceManager.activeViewModel?.showPageLabelsSheet = true
            }
            .disabled(workspaceManager.activeViewModel == nil)

            Button("Detect & Remove Blank Pages") {
                _ = workspaceManager.activeViewModel?.removeBlankPages()
            }
            .disabled((workspaceManager.activeViewModel?.pageCount ?? 0) <= 1)

            Button("Split Double-Page Spreads Down Middle") {
                workspaceManager.activeViewModel?.splitDoublePageSpreads(rightToLeftOrder: false)
            }
            .disabled(workspaceManager.activeViewModel == nil)

            Button("N-Up, Booklet Imposition & Page Sizing…") {
                workspaceManager.activeViewModel?.showLayoutImpositionSheet = true
            }
            .disabled(workspaceManager.activeViewModel == nil)

            Button("Reverse Page Order") {
                workspaceManager.activeViewModel?.reversePages()
            }
            .disabled((workspaceManager.activeViewModel?.pageCount ?? 0) <= 1)

            Divider()

            Button("Go to Page...") {
                workspaceManager.activeViewModel?.presentGoToPageDialog()
            }
            .keyboardShortcut("g", modifiers: [.command, .option])
            .disabled(workspaceManager.activeViewModel == nil)

            Button("Next Page") {
                workspaceManager.activeViewModel?.nextPage()
            }
            .keyboardShortcut(.downArrow, modifiers: .command)
            .disabled(workspaceManager.activeViewModel == nil)

            Button("Previous Page") {
                workspaceManager.activeViewModel?.previousPage()
            }
            .keyboardShortcut(.upArrow, modifiers: .command)
            .disabled(workspaceManager.activeViewModel == nil)

            Button("First Page") {
                workspaceManager.activeViewModel?.jumpToPage(index: 0)
            }
            .keyboardShortcut(.upArrow, modifiers: [.command, .option])
            .disabled(workspaceManager.activeViewModel == nil)

            Button("Last Page") {
                if let vm = workspaceManager.activeViewModel {
                    vm.jumpToPage(index: max(0, vm.pageCount - 1))
                }
            }
            .keyboardShortcut(.downArrow, modifiers: [.command, .option])
            .disabled(workspaceManager.activeViewModel == nil)
        }
    }
}

struct ViewMenuCommands: Commands {
    @ObservedObject var workspaceManager: WorkspaceManager

    var body: some Commands {
        CommandMenu("Tabs") {
            Button("Next Tab") {
                workspaceManager.selectNextTab()
            }
            .keyboardShortcut("]", modifiers: [.command, .shift])
            .disabled(workspaceManager.tabs.count <= 1)

            Button("Previous Tab") {
                workspaceManager.selectPreviousTab()
            }
            .keyboardShortcut("[", modifiers: [.command, .shift])
            .disabled(workspaceManager.tabs.count <= 1)
        }

        CommandGroup(after: .toolbar) {
            Button("Command Palette…") {
                workspaceManager.showCommandPalette = true
            }
            .keyboardShortcut("k", modifiers: .command)

            Divider()

            Button("Actual Size (100%)") {
                workspaceManager.activeViewModel?.actualSize()
            }
            .keyboardShortcut("0", modifiers: .command)
            .disabled(workspaceManager.activeViewModel == nil)

            Button("Zoom to Fit Page") {
                workspaceManager.activeViewModel?.zoomToFit()
            }
            .keyboardShortcut("9", modifiers: .command)
            .disabled(workspaceManager.activeViewModel == nil)

            Button("Zoom to Fit Width") {
                workspaceManager.activeViewModel?.fitToWidth()
            }
            .keyboardShortcut("8", modifiers: .command)
            .disabled(workspaceManager.activeViewModel == nil)

            Button("Navigate Back") {
                workspaceManager.activeViewModel?.navigateBack()
            }
            .keyboardShortcut("[", modifiers: .command)
            .disabled(workspaceManager.activeViewModel?.canNavigateBack != true)

            Button("Navigate Forward") {
                workspaceManager.activeViewModel?.navigateForward()
            }
            .keyboardShortcut("]", modifiers: .command)
            .disabled(workspaceManager.activeViewModel?.canNavigateForward != true)

            Button("Zoom In") {
                workspaceManager.activeViewModel?.zoomIn()
            }
            .keyboardShortcut("=", modifiers: .command)
            .disabled(workspaceManager.activeViewModel == nil)

            Button("Zoom Out") {
                workspaceManager.activeViewModel?.zoomOut()
            }
            .keyboardShortcut("-", modifiers: .command)
            .disabled(workspaceManager.activeViewModel == nil)

            Divider()

            Button("Toggle Cover Page in Two-Page View") {
                if let vm = workspaceManager.activeViewModel {
                    vm.pageLayoutMode = .facing
                    vm.showCoverPageInTwoUp.toggle()
                }
            }
            .disabled(workspaceManager.activeViewModel == nil)

            Button("Distraction-Free Read Mode") {
                workspaceManager.activeViewModel?.toggleReadMode()
            }
            .keyboardShortcut("h", modifiers: [.command, .control])
            .disabled(workspaceManager.activeViewModel == nil)

            Button("Full View Mode") {
                workspaceManager.activeViewModel?.toggleFullViewMode()
            }
            .keyboardShortcut("l", modifiers: .command)
            .disabled(workspaceManager.activeViewModel == nil)

            Button("Toggle Dual-Pane Split View") {
                workspaceManager.activeViewModel?.isSplitViewActive.toggle()
            }
            .keyboardShortcut("s", modifiers: [.command, .control])
            .disabled(workspaceManager.activeViewModel == nil)

            Menu("Page Reading Mode") {
                ForEach(PageReadingFilter.allCases) { filter in
                    Button(filter.displayName) {
                        workspaceManager.activeViewModel?.pageReadingFilter = filter
                    }
                }
            }
            .disabled(workspaceManager.activeViewModel == nil)

            Button("Cycle Smart Dark / Reading Filter") {
                if let vm = workspaceManager.activeViewModel {
                    vm.pageReadingFilter = vm.pageReadingFilter.nextFilter()
                }
            }
            .keyboardShortcut("d", modifiers: [.command, .control])
            .disabled(workspaceManager.activeViewModel == nil)

            Divider()

            Button("Document Inspector...") {
                workspaceManager.activeViewModel?.presentDocumentProperties()
            }
            .keyboardShortcut("i", modifiers: .command)
            .disabled(workspaceManager.activeViewModel == nil)
        }
    }
}

struct ToolsMenuCommands: Commands {
    @ObservedObject var workspaceManager: WorkspaceManager

    var body: some Commands {
        CommandMenu("Tools") {
            Button("Highlight & Markup") {
                if let vm = workspaceManager.activeViewModel {
                    vm.activeDrawerTab = .edit
                    vm.showLeftDrawer = true
                    vm.currentMode = .annotate
                    vm.activeCanvasTool = .highlighter
                    vm.isHighlightModeActive = true
                }
            }
            .keyboardShortcut("h", modifiers: [.command, .shift])
            .disabled(workspaceManager.activeViewModel == nil)

            Button("Add Comments") {
                if let vm = workspaceManager.activeViewModel {
                    vm.activeDrawerTab = .comments
                    vm.showLeftDrawer = true
                    vm.currentMode = .annotate
                    vm.activeCanvasTool = .comment
                }
            }
            .keyboardShortcut("c", modifiers: [.command, .shift])
            .disabled(workspaceManager.activeViewModel == nil)

            Button("Organize Pages") {
                if let vm = workspaceManager.activeViewModel {
                    vm.currentMode = .organize
                    vm.showLeftDrawer = false
                }
            }
            .keyboardShortcut("o", modifiers: [.command, .shift])
            .disabled(workspaceManager.activeViewModel == nil)

            Button("Export PDF...") {
                if let vm = workspaceManager.activeViewModel {
                    vm.activeDrawerTab = .convert
                    vm.showLeftDrawer = true
                }
            }
            .keyboardShortcut("e", modifiers: [.command, .shift])
            .disabled(workspaceManager.activeViewModel == nil)

            Button("Compress PDF...") {
                workspaceManager.activeViewModel?.showCompressSheet = true
            }
            .keyboardShortcut("c", modifiers: [.command, .option])
            .disabled(workspaceManager.activeViewModel == nil)

            Button("Fill & Sign") {
                if let vm = workspaceManager.activeViewModel {
                    vm.activeDrawerTab = .eSign
                    vm.showLeftDrawer = true
                }
            }
            .keyboardShortcut("f", modifiers: [.command, .shift])
            .disabled(workspaceManager.activeViewModel == nil)

            Button("Prepare a Form") {
                if let vm = workspaceManager.activeViewModel {
                    vm.currentMode = .forms
                    vm.activeDrawerTab = .forms
                    vm.showLeftDrawer = true
                }
            }
            .keyboardShortcut("p", modifiers: [.command, .shift])
            .disabled(workspaceManager.activeViewModel == nil)

            Button("Add Stamp") {
                workspaceManager.activeViewModel?.addCustomStampItem(type: .approved)
            }
            .keyboardShortcut("s", modifiers: [.command, .control])
            .disabled(workspaceManager.activeViewModel == nil)

            Divider()

            Button("Watermark...") {
                workspaceManager.activeViewModel?.showWatermarkSheet = true
            }
            .keyboardShortcut("w", modifiers: [.command, .option])
            .disabled(workspaceManager.activeViewModel == nil)

            Button("Header and Footer...") {
                workspaceManager.activeViewModel?.showHeaderFooterSheet = true
            }
            .keyboardShortcut("f", modifiers: [.command, .option])
            .disabled(workspaceManager.activeViewModel == nil)

            Button("Bates Numbering…") {
                workspaceManager.activeViewModel?.showBatesNumberingSheet = true
            }
            .disabled(workspaceManager.activeViewModel == nil)

            Button("Page Background Color…") {
                workspaceManager.activeViewModel?.showBackgroundSheet = true
            }
            .disabled(workspaceManager.activeViewModel == nil)

            Button("Remove All Watermarks") {
                workspaceManager.activeViewModel?.removeAllWatermarks()
            }
            .disabled(workspaceManager.activeViewModel == nil)

            Button("Remove All Headers & Footers") {
                workspaceManager.activeViewModel?.removeAllHeadersAndFooters()
            }
            .disabled(workspaceManager.activeViewModel == nil)

            let hasExistingPwd = workspaceManager.activeViewModel?.hasExistingPassword == true
            Button(hasExistingPwd ? "Change / Protect Password..." : "Protect PDF...") {
                workspaceManager.activeViewModel?.showProtectSheet = true
            }
            .keyboardShortcut("k", modifiers: [.command, .option])
            .disabled(workspaceManager.activeViewModel == nil)

            Button("Redact a PDF...") {
                if let vm = workspaceManager.activeViewModel {
                    vm.currentMode = .security
                    vm.activeDrawerTab = .security
                    vm.showLeftDrawer = true
                }
            }
            .keyboardShortcut("x", modifiers: [.command, .shift])
            .disabled(workspaceManager.activeViewModel == nil)

            Button("Verify Redaction & Privacy Audit…") {
                workspaceManager.activeViewModel?.showRedactionAuditSheet = true
            }
            .disabled(workspaceManager.activeViewModel == nil)

            Button("Smart PII Pattern Redaction (SSN / Cards / Emails)…") {
                workspaceManager.activeViewModel?.showSmartPiiRedactionSheet = true
            }
            .disabled(workspaceManager.activeViewModel == nil)

            Button("Cryptographic Digital Signature (X.509 / PKCS#12)…") {
                workspaceManager.activeViewModel?.showDigitalSignatureSheet = true
            }
            .disabled(workspaceManager.activeViewModel == nil)

            Button("Embedded File Attachments & Portfolio…") {
                workspaceManager.activeViewModel?.showAttachmentsSheet = true
            }
            .disabled(workspaceManager.activeViewModel == nil)

            Button("PDF/UA Accessibility, Preflight & Repair…") {
                workspaceManager.activeViewModel?.showPreflightAuditSheet = true
            }
            .disabled(workspaceManager.activeViewModel == nil)

            Divider()

            Button("Enhance Scanned Document…") {
                workspaceManager.activeViewModel?.showEnhanceScanSheet = true
            }
            .disabled(workspaceManager.activeViewModel == nil)

            Button("Measure Distance, Perimeter & Area…") {
                workspaceManager.activeViewModel?.showMeasureCalibrationSheet = true
            }
            .disabled(workspaceManager.activeViewModel == nil)

            Button("Read Document Out Loud") {
                if let vm = workspaceManager.activeViewModel {
                    if EmDocReadAloudService.shared.isSpeaking {
                        EmDocReadAloudService.shared.stop()
                    } else {
                        EmDocReadAloudService.shared.startReading(viewModel: vm)
                    }
                }
            }
            .disabled(workspaceManager.activeViewModel == nil)
        }
    }
}

struct InsertMenuCommands: Commands {
    @ObservedObject var workspaceManager: WorkspaceManager

    var body: some Commands {
        CommandMenu("Insert") {
            Button("Image from File...") {
                workspaceManager.activeViewModel?.presentImagePicker()
            }
            .keyboardShortcut("i", modifiers: [.command, .shift])
            .disabled(workspaceManager.activeViewModel == nil)

            Button("Text Box") {
                if let vm = workspaceManager.activeViewModel {
                    vm.activeCanvasTool = .textBox
                    let pageSize = (vm.currentPageIndex < vm.pageSizes.count)
                        ? vm.pageSizes[vm.currentPageIndex]
                        : CGSize(width: 612, height: 792)
                    vm.addTextBox(at: CGPoint(x: pageSize.width / 2.0, y: pageSize.height / 2.0))
                }
            }
            .keyboardShortcut("t", modifiers: [.command, .shift])
            .disabled(workspaceManager.activeViewModel == nil)

            Button("Sticky Note Comment") {
                if let vm = workspaceManager.activeViewModel {
                    let pageSize = (vm.currentPageIndex < vm.pageSizes.count)
                        ? vm.pageSizes[vm.currentPageIndex]
                        : CGSize(width: 612, height: 792)
                    vm.addComment(at: CGPoint(x: pageSize.width / 2.0, y: pageSize.height / 2.0), kind: .stickyText)
                }
            }
            .disabled(workspaceManager.activeViewModel == nil)

            Divider()

            Button("Approved Stamp") {
                workspaceManager.activeViewModel?.addCustomStampItem(type: .approved)
            }
            .disabled(workspaceManager.activeViewModel == nil)

            Button("Confidential Stamp") {
                workspaceManager.activeViewModel?.addCustomStampItem(type: .confidential)
            }
            .disabled(workspaceManager.activeViewModel == nil)

            Button("QR Code Stamp…") {
                workspaceManager.activeViewModel?.showQrStampSheet = true
            }
            .disabled(workspaceManager.activeViewModel == nil)
        }
    }
}

struct FindAndHelpCommands: Commands {
    @ObservedObject var workspaceManager: WorkspaceManager

    var body: some Commands {
        CommandMenu("Find") {
            Button("Find in Document...") {
                if let vm = workspaceManager.activeViewModel {
                    vm.isSearching = true
                }
            }
            .keyboardShortcut("f", modifiers: .command)
            .disabled(workspaceManager.activeViewModel == nil)

            Button("Find Next") {
                workspaceManager.activeViewModel?.nextSearchMatch()
            }
            .keyboardShortcut("g", modifiers: .command)
            .disabled(workspaceManager.activeViewModel == nil)

            Button("Find Previous") {
                workspaceManager.activeViewModel?.previousSearchMatch()
            }
            .keyboardShortcut("g", modifiers: [.command, .shift])
            .disabled(workspaceManager.activeViewModel == nil)
        }

        CommandGroup(replacing: .help) {
            Button("EmDoc User Guide & Manual (PDF)") {
                workspaceManager.openUserGuide()
            }
            .keyboardShortcut("?", modifiers: .command)

            Divider()

            Button("Keyboard Shortcuts Reference") {
                workspaceManager.openUserGuide()
            }

            Button("Privacy & Zero-Cloud Security Audit") {
                workspaceManager.openUserGuide()
            }

            Divider()

            Button("About EmDoc Enterprise…") {
                workspaceManager.showAboutModal = true
            }
        }
    }
}
#endif

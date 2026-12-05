#if os(macOS)
import Foundation
import AppKit

// MARK: - EmDoc Keyboard Shortcut Router
extension EmDocAppDelegate {
    func handleKeyDown(_ event: NSEvent) -> Bool {
        guard let wm = EmDocAppDelegate.currentWorkspaceManager else { return false }
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        let chars = event.charactersIgnoringModifiers?.lowercased() ?? ""

        // Allow text input without stealing normal typing
        if let responder = NSApp.keyWindow?.firstResponder {
            if (responder is NSTextView || responder is NSTextField) && !flags.contains(.command) && !flags.contains(.control) {
                return false
            }
        }

        // Cmd + K -> Command Palette
        if flags == .command && chars == "k" {
            wm.showCommandPalette.toggle()
            return true
        }
        // Cmd + L -> Full View Mode
        if flags == .command && chars == "l" {
            wm.activeViewModel?.toggleFullViewMode()
            return true
        }
        // Ctrl + Cmd + H -> Read Mode
        if flags == [.command, .control] && chars == "h" {
            wm.activeViewModel?.toggleReadMode()
            return true
        }
        // Opt + Cmd + H -> Home Dashboard
        if flags == [.command, .option] && chars == "h" {
            wm.openHome()
            return true
        }
        // Cmd + R -> Rotate Clockwise
        if flags == .command && chars == "r" {
            wm.activeViewModel?.rotateCurrentPageCW()
            return true
        }
        // Cmd + Shift + R -> Rotate Counter-Clockwise
        if flags == [.command, .shift] && chars == "r" {
            wm.activeViewModel?.rotateCurrentPageCCW()
            return true
        }
        // Cmd + P -> Print
        if flags == .command && chars == "p" {
            if let vm = wm.activeViewModel, vm.hasLoadedDocument {
                vm.printDocument(from: NSApp.keyWindow)
            } else {
                NSSound.beep()
            }
            return true
        }
        // Cmd + N -> New Blank Document
        if flags == .command && chars == "n" {
            wm.openNewBlankDocument()
            return true
        }
        // Cmd + O -> Open Document
        if flags == .command && chars == "o" {
            wm.presentOpenPanel()
            return true
        }
        // Cmd + S -> Save
        if flags == .command && chars == "s" {
            wm.activeViewModel?.saveCurrentDocument()
            return true
        }
        // Cmd + Shift + S -> Save As
        if flags == [.command, .shift] && chars == "s" {
            wm.activeViewModel?.saveDocumentAs()
            return true
        }
        // Cmd + W -> Close Tab
        if flags == .command && chars == "w" {
            wm.closeActiveTab()
            return true
        }
        // Cmd + Shift + W -> Close All
        if flags == [.command, .shift] && chars == "w" {
            _ = wm.closeAllTabsWithPrompt()
            return true
        }
        // Cmd + Z -> Undo
        if flags == .command && chars == "z" {
            wm.activeViewModel?.performUndo()
            return true
        }
        // Cmd + Shift + Z -> Redo
        if flags == [.command, .shift] && chars == "z" {
            wm.activeViewModel?.performRedo()
            return true
        }
        // Cmd + Plus / Equals -> Zoom In
        if flags == .command && (chars == "=" || chars == "+") {
            wm.activeViewModel?.zoomIn()
            return true
        }
        // Cmd + Minus -> Zoom Out
        if flags == .command && chars == "-" {
            wm.activeViewModel?.zoomOut()
            return true
        }
        // Cmd + 0 -> Actual Size
        if flags == .command && chars == "0" {
            wm.activeViewModel?.actualSize()
            return true
        }
        // Cmd + 9 -> Zoom to Fit
        if flags == .command && chars == "9" {
            wm.activeViewModel?.zoomToFit()
            return true
        }
        // Cmd + 8 -> Zoom to Fit Width
        if flags == .command && chars == "8" {
            wm.activeViewModel?.fitToWidth()
            return true
        }
        // Cmd + [ -> Navigate Back
        if flags == .command && chars == "[" {
            wm.activeViewModel?.navigateBack()
            return true
        }
        // Cmd + ] -> Navigate Forward
        if flags == .command && chars == "]" {
            wm.activeViewModel?.navigateForward()
            return true
        }
        // Ctrl + Cmd + D -> Cycle Page Reading Filter (Night/Sepia/E-Ink)
        if flags == [.command, .control] && chars == "d" {
            if let vm = wm.activeViewModel {
                vm.pageReadingFilter = vm.pageReadingFilter.nextFilter()
            }
            return true
        }
        // Ctrl + Cmd + S -> Toggle Dual-Pane Split View
        if flags == [.command, .control] && chars == "s" {
            wm.activeViewModel?.isSplitViewActive.toggle()
            return true
        }
        // Shift + Cmd + M -> Copy Page as Clean Markdown
        if flags == [.command, .shift] && chars == "m" {
            wm.activeViewModel?.copyCurrentPageAsMarkdown()
            return true
        }
        // Opt + Shift + Cmd + M -> Copy Entire Document as Markdown
        if flags == [.command, .option, .shift] && chars == "m" {
            wm.activeViewModel?.copyEntireDocumentAsMarkdown()
            return true
        }
        // Cmd + Option + M -> Edit Metadata
        if flags == [.command, .option] && chars == "m" {
            wm.activeViewModel?.showMetadataEditorSheet = true
            return true
        }
        // Cmd + I -> Document Properties
        if flags == .command && chars == "i" {
            wm.activeViewModel?.presentDocumentProperties()
            return true
        }
        // Cmd + Option + G -> Go to Page
        if flags == [.command, .option] && chars == "g" {
            wm.activeViewModel?.presentGoToPageDialog()
            return true
        }
        // Cmd + F -> Find
        if flags == .command && chars == "f" {
            wm.activeViewModel?.isSearching = true
            return true
        }
        // Cmd + G -> Find Next
        if flags == .command && chars == "g" {
            wm.activeViewModel?.nextSearchMatch()
            return true
        }
        // Cmd + Shift + G -> Find Previous
        if flags == [.command, .shift] && chars == "g" {
            wm.activeViewModel?.previousSearchMatch()
            return true
        }
        // Cmd + Shift + H -> Highlight
        if flags == [.command, .shift] && chars == "h" {
            if let vm = wm.activeViewModel {
                vm.activeDrawerTab = .edit
                vm.showLeftDrawer = true
                vm.currentMode = .annotate
                vm.activeCanvasTool = .highlighter
                vm.isHighlightModeActive = true
            }
            return true
        }
        // Cmd + Shift + C -> Add Comment
        if flags == [.command, .shift] && chars == "c" {
            if let vm = wm.activeViewModel {
                vm.activeDrawerTab = .comments
                vm.showLeftDrawer = true
                vm.currentMode = .annotate
                vm.activeCanvasTool = .comment
            }
            return true
        }
        // Cmd + Shift + T -> Text Box
        if flags == [.command, .shift] && chars == "t" {
            if let vm = wm.activeViewModel {
                vm.activeCanvasTool = .textBox
                let pageSize = (vm.currentPageIndex < vm.pageSizes.count)
                    ? vm.pageSizes[vm.currentPageIndex]
                    : CGSize(width: 612, height: 792)
                vm.addTextBox(at: CGPoint(x: pageSize.width / 2.0, y: pageSize.height / 2.0))
            }
            return true
        }
        // Cmd + Shift + I -> Image
        if flags == [.command, .shift] && chars == "i" {
            wm.activeViewModel?.presentImagePicker()
            return true
        }
        // Cmd + Shift + O -> Organize Pages
        if flags == [.command, .shift] && chars == "o" {
            if let vm = wm.activeViewModel {
                vm.currentMode = .organize
                vm.showLeftDrawer = false
            }
            return true
        }
        // Cmd + Shift + P -> Form Builder
        if flags == [.command, .shift] && chars == "p" {
            if let vm = wm.activeViewModel {
                vm.currentMode = .forms
                vm.activeDrawerTab = .forms
                vm.showLeftDrawer = true
            }
            return true
        }
        // Cmd + Shift + F -> Fill & Sign
        if flags == [.command, .shift] && chars == "f" {
            if let vm = wm.activeViewModel {
                vm.activeDrawerTab = .eSign
                vm.showLeftDrawer = true
            }
            return true
        }
        // Cmd + Shift + X -> Redact
        if flags == [.command, .shift] && chars == "x" {
            if let vm = wm.activeViewModel {
                vm.currentMode = .security
                vm.activeDrawerTab = .security
                vm.showLeftDrawer = true
            }
            return true
        }
        // Cmd + Option + C -> Compress
        if flags == [.command, .option] && chars == "c" {
            wm.activeViewModel?.showCompressSheet = true
            return true
        }
        // Cmd + Shift + E -> Export
        if flags == [.command, .shift] && chars == "e" {
            if let vm = wm.activeViewModel {
                vm.activeDrawerTab = .convert
                vm.showLeftDrawer = true
            }
            return true
        }
        // Cmd + Option + W -> Watermark
        if flags == [.command, .option] && chars == "w" {
            wm.activeViewModel?.showWatermarkSheet = true
            return true
        }
        // Cmd + Option + F -> Header & Footer
        if flags == [.command, .option] && chars == "f" {
            wm.activeViewModel?.showHeaderFooterSheet = true
            return true
        }
        // Cmd + Option + K -> Protect
        if flags == [.command, .option] && chars == "k" {
            wm.activeViewModel?.showProtectSheet = true
            return true
        }
        // Cmd + Shift + ] -> Next Tab
        if flags == [.command, .shift] && chars == "]" {
            wm.selectNextTab()
            return true
        }
        // Cmd + Shift + [ -> Previous Tab
        if flags == [.command, .shift] && chars == "[" {
            wm.selectPreviousTab()
            return true
        }
        // Control + Tab (keyCode 48) -> Next Tab
        if flags == .control && event.keyCode == 48 {
            wm.selectNextTab()
            return true
        }
        // Control + Shift + Tab -> Previous Tab
        if flags == [.control, .shift] && event.keyCode == 48 {
            wm.selectPreviousTab()
            return true
        }
        // Cmd + DownArrow (keyCode 125) -> Next Page
        if flags == .command && event.keyCode == 125 {
            wm.activeViewModel?.nextPage()
            return true
        }
        // Cmd + UpArrow (keyCode 126) -> Previous Page
        if flags == .command && event.keyCode == 126 {
            wm.activeViewModel?.previousPage()
            return true
        }
        // Cmd + Option + UpArrow -> First Page
        if flags == [.command, .option] && event.keyCode == 126 {
            wm.activeViewModel?.jumpToPage(index: 0)
            return true
        }
        // Cmd + Option + DownArrow -> Last Page
        if flags == [.command, .option] && event.keyCode == 125 {
            if let vm = wm.activeViewModel {
                vm.jumpToPage(index: max(0, vm.pageCount - 1))
            }
            return true
        }

        return false
    }
}
#endif

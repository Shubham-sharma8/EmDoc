import SwiftUI
import AppKit
import PDFKit

// MARK: - DocumentViewModel + Form Field Operations (Forms Mode)
extension DocumentViewModel {
    // MARK: - Form Field Operations (Forms Mode)

    public func detectFormFields() {
        guard let pdfDoc = pdfKitDoc else { return }
        var detected: [FormFieldItem] = []

        for pIdx in 0..<pdfDoc.pageCount {
            guard let page = pdfDoc.page(at: pIdx) else { continue }
            for annot in page.annotations {
                if annot.type == "Widget" {
                    let rawName = annot.fieldName?.trimmingCharacters(in: .whitespacesAndNewlines)
                    let fieldName = (rawName == nil || rawName!.isEmpty) ? "Field_\(pIdx)_\(detected.count + 1)" : rawName!
                    let fieldType: String
                    if annot.widgetFieldType == PDFAnnotationWidgetSubtype.button {
                        fieldType = (annot.widgetControlType == .radioButtonControl) ? "Radio" : "Checkbox"
                    } else if annot.widgetFieldType == PDFAnnotationWidgetSubtype.choice {
                        fieldType = "Dropdown"
                    } else if annot.widgetFieldType == PDFAnnotationWidgetSubtype.signature {
                        fieldType = "Signature"
                    } else {
                        fieldType = "Text"
                    }
                    let val = annot.widgetStringValue ?? annot.contents ?? ""
                    let isChecked = (annot.buttonWidgetState == .onState)

                    detected.append(FormFieldItem(
                        id: "\(pIdx)_\(fieldName)",
                        pageIndex: pIdx,
                        fieldName: fieldName,
                        fieldType: fieldType,
                        value: val,
                        isChecked: isChecked,
                        bounds: annot.bounds
                    ))
                }
            }
        }

        self.formFields = detected
    }

    public func addFormFieldToCurrentPage(type: FormFieldType) {
        guard let pdfDoc = pdfKitDoc, currentPageIndex < pdfDoc.pageCount, let page = pdfDoc.page(at: currentPageIndex) else { return }

        let pageSize = (currentPageIndex < pageSizes.count) ? pageSizes[currentPageIndex] : CGSize(width: 612, height: 792)
        let defaultRect = CGRect(x: 50, y: pageSize.height - 120, width: 200, height: 28)

        let annot = PDFAnnotation(bounds: defaultRect, forType: .widget, withProperties: nil)
        let fieldName = "Field_\(currentPageIndex)_\(formFields.count + 1)"
        annot.fieldName = fieldName

        switch type {
        case .text:
            annot.widgetFieldType = PDFAnnotationWidgetSubtype.text
            annot.widgetStringValue = "Sample Text"
            annot.backgroundColor = .white
            annot.font = NSFont.systemFont(ofSize: 12)
        case .checkbox:
            annot.widgetFieldType = PDFAnnotationWidgetSubtype.button
            annot.widgetControlType = .checkBoxControl
            annot.buttonWidgetState = .offState
        case .signature:
            annot.widgetFieldType = PDFAnnotationWidgetSubtype.signature
            annot.backgroundColor = NSColor.yellow.withAlphaComponent(0.2)
        case .dropdown:
            annot.widgetFieldType = PDFAnnotationWidgetSubtype.choice
            annot.choices = ["Option 1", "Option 2", "Option 3"]
            annot.widgetStringValue = "Option 1"
            annot.backgroundColor = .white
            annot.font = NSFont.systemFont(ofSize: 12)
        case .radio:
            annot.widgetFieldType = PDFAnnotationWidgetSubtype.button
            annot.widgetControlType = .radioButtonControl
            annot.buttonWidgetState = .offState
        }

        page.addAnnotation(annot)
        detectFormFields()
        isModified = true
        renderedPages.removeValue(forKey: currentPageIndex)
        requestPageRender(index: currentPageIndex)

        let actualItem = formFields.last
        let registeredId = actualItem?.id ?? fieldName
        let actualFieldName = actualItem?.fieldName ?? fieldName

        registerChange(
            title: "Added Form Field",
            detail: "\(actualFieldName) on Page \(currentPageIndex + 1)",
            icon: "plus.square",
            undo: { [weak self] in
                self?.removeFormField(id: registeredId)
            },
            redo: { [weak self] in
                self?.addFormFieldToCurrentPage(type: type)
            }
        )
    }

    public func updateFormFieldValue(id: String, value: String) {
        if let idx = formFields.firstIndex(where: { $0.id == id }) {
            let pIdx = formFields[idx].pageIndex
            formFields[idx].value = value
            applyFormValues(targetPageIndex: pIdx)
        }
    }

    public func toggleFormFieldCheckbox(id: String) {
        if let idx = formFields.firstIndex(where: { $0.id == id }) {
            let pIdx = formFields[idx].pageIndex
            formFields[idx].isChecked.toggle()
            applyFormValues(targetPageIndex: pIdx)
        }
    }

    public func updateFormFieldBounds(id: String, bounds: CGRect) {
        guard let idx = formFields.firstIndex(where: { $0.id == id }) else { return }
        let oldBounds = formFields[idx].bounds
        let pIdx = formFields[idx].pageIndex
        formFields[idx].bounds = bounds

        if let pdfDoc = pdfKitDoc, pIdx < pdfDoc.pageCount,
           let page = pdfDoc.page(at: pIdx) {
            for annot in page.annotations where annot.fieldName == formFields[idx].fieldName {
                annot.bounds = bounds
            }
        }
        isModified = true
        renderedPages.removeValue(forKey: pIdx)
        thumbnails.removeValue(forKey: pIdx)
        requestPageRender(index: pIdx)
        invalidateThumbnail(for: pIdx)

        registerChange(
            title: "Moved Form Field",
            detail: "\(formFields[idx].fieldName)",
            icon: "doc.text.fill.viewfinder",
            undo: { [weak self] in
                self?.updateFormFieldBounds(id: id, bounds: oldBounds)
            },
            redo: { [weak self] in
                self?.updateFormFieldBounds(id: id, bounds: bounds)
            }
        )
    }

    public func removeFormField(id: String) {
        guard let idx = formFields.firstIndex(where: { $0.id == id || $0.fieldName == id }) else { return }
        let item = formFields[idx]
        formFields.remove(at: idx)

        var removedAnnots: [PDFAnnotation] = []
        if let pdfDoc = pdfKitDoc, item.pageIndex < pdfDoc.pageCount,
           let page = pdfDoc.page(at: item.pageIndex) {
            removedAnnots = page.annotations.filter { $0.fieldName == item.fieldName }
            for a in removedAnnots {
                page.removeAnnotation(a)
            }
        }
        isModified = true
        renderedPages.removeValue(forKey: item.pageIndex)
        thumbnails.removeValue(forKey: item.pageIndex)
        requestPageRender(index: item.pageIndex)
        invalidateThumbnail(for: item.pageIndex)

        registerChange(
            title: "Removed Form Field",
            detail: "\(item.fieldName)",
            icon: "trash",
            undo: { [weak self] in
                guard let self = self else { return }
                self.formFields.insert(item, at: min(idx, self.formFields.count))
                if let pdfDoc = self.pdfKitDoc, item.pageIndex < pdfDoc.pageCount,
                   let page = pdfDoc.page(at: item.pageIndex) {
                    for a in removedAnnots {
                        page.addAnnotation(a)
                    }
                }
                self.isModified = true
                self.renderedPages.removeValue(forKey: item.pageIndex)
                self.thumbnails.removeValue(forKey: item.pageIndex)
                self.requestPageRender(index: item.pageIndex)
                self.invalidateThumbnail(for: item.pageIndex)
            },
            redo: { [weak self] in
                self?.removeFormField(id: id)
            }
        )
    }

    public func applyFormValues(targetPageIndex: Int? = nil) {
        guard let pdfDoc = pdfKitDoc else { return }

        for item in formFields {
            guard item.pageIndex < pdfDoc.pageCount, let page = pdfDoc.page(at: item.pageIndex) else { continue }
            for annot in page.annotations where annot.fieldName == item.fieldName {
                if item.fieldType == "Checkbox" {
                    annot.buttonWidgetState = item.isChecked ? .onState : .offState
                } else {
                    annot.widgetStringValue = item.value
                }
            }
        }
        isModified = true
        if let p = targetPageIndex {
            renderedPages.removeValue(forKey: p)
            thumbnails.removeValue(forKey: p)
            requestPageRender(index: p)
            invalidateThumbnail(for: p)
        } else {
            let affectedPages = Set(formFields.map { $0.pageIndex })
            for p in affectedPages {
                renderedPages.removeValue(forKey: p)
                thumbnails.removeValue(forKey: p)
                requestPageRender(index: p)
                invalidateThumbnail(for: p)
            }
        }
        if !renderedPages.keys.contains(currentPageIndex) {
            requestPageRender(index: currentPageIndex)
        }
    }

    public func exportFormDataToJson() -> String? {
        guard !formFields.isEmpty else { return nil }
        var dict: [String: Any] = [:]
        for item in formFields {
            let key = item.fieldName.isEmpty ? item.id : item.fieldName
            dict[key] = (item.fieldType == "Checkbox") ? item.isChecked : item.value
        }
        if let data = try? JSONSerialization.data(withJSONObject: dict, options: [.prettyPrinted]),
           let str = String(data: data, encoding: .utf8) {
            return str
        }
        return nil
    }

    public func importFormData(json: String) {
        guard let data = json.data(using: .utf8),
              let dict = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return }

        let oldFields = formFields
        for (k, v) in dict {
            if let idx = formFields.firstIndex(where: { $0.fieldName == k }) {
                if let b = v as? Bool {
                    formFields[idx].isChecked = b
                } else if let s = v as? String {
                    formFields[idx].value = s
                }
            }
        }
        applyFormValues()

        registerChange(
            title: "Imported Form Data",
            detail: "\(dict.count) values",
            icon: "square.and.arrow.down",
            undo: { [weak self] in
                self?.formFields = oldFields
                self?.applyFormValues()
            },
            redo: { [weak self] in
                self?.importFormData(json: json)
            }
        )
    }

    public func flattenFormFields() {
        guard let pdfDoc = pdfKitDoc else { return }
        var removedWidgets: [(PDFPage, PDFAnnotation)] = []
        var addedAnnotations: [(PDFPage, PDFAnnotation)] = []

        for pIdx in 0..<pdfDoc.pageCount {
            guard let page = pdfDoc.page(at: pIdx) else { continue }
            let widgets = page.annotations.filter { $0.type == "Widget" }
            for w in widgets {
                let rect = w.bounds
                let val = w.widgetStringValue ?? w.contents ?? ""
                let isChecked = (w.buttonWidgetState == .onState)
                page.removeAnnotation(w)
                removedWidgets.append((page, w))

                if w.widgetFieldType == .button {
                    if isChecked {
                        let checkFont = NSFont.pdfSafeFont(size: 14, bold: true)
                        let checkAnnot = PDFAnnotation(bounds: rect, forType: .freeText, withProperties: nil)
                        checkAnnot.contents = "✓"
                        checkAnnot.font = checkFont
                        checkAnnot.fontColor = NSColor.black
                        page.addAnnotation(checkAnnot)
                        addedAnnotations.append((page, checkAnnot))
                    }
                } else if !val.isEmpty {
                    let textFont: NSFont
                    if let wf = w.font, !wf.fontName.hasPrefix("."), !wf.fontName.hasPrefix("/") {
                        textFont = wf
                    } else {
                        textFont = NSFont.pdfSafeFont(size: w.font?.pointSize ?? 12)
                    }
                    let textColor = w.fontColor ?? NSColor.black
                    let freeText = PDFAnnotation(bounds: rect, forType: .freeText, withProperties: nil)
                    freeText.contents = val
                    freeText.font = textFont
                    freeText.fontColor = textColor
                    freeText.color = NSColor.clear
                    page.addAnnotation(freeText)
                    addedAnnotations.append((page, freeText))
                }
            }
        }
        detectFormFields()
        isModified = true
        renderedPages.removeAll()
        thumbnails.removeAll()
        generateThumbnails(limit: 8)
        requestPageRender(index: currentPageIndex)
        saveStatusMessage = "Form fields flattened."
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
            self?.saveStatusMessage = nil
        }

        registerChange(
            title: "Flatten Form Fields",
            detail: "\(removedWidgets.count) field(s)",
            icon: "doc.plaintext",
            undo: { [weak self] in
                guard let self = self else { return }
                for (page, annot) in addedAnnotations {
                    page.removeAnnotation(annot)
                }
                for (page, widget) in removedWidgets {
                    page.addAnnotation(widget)
                }
                self.detectFormFields()
                self.isModified = true
                self.renderedPages.removeAll()
                self.thumbnails.removeAll()
                self.generateThumbnails(limit: 8)
                self.requestPageRender(index: self.currentPageIndex)
            },
            redo: { [weak self] in
                self?.flattenFormFields()
            }
        )
    }

}

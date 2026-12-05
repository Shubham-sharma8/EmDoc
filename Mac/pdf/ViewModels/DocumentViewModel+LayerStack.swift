import Foundation
import SwiftUI
import AppKit
import PDFKit

// MARK: - DocumentViewModel + Layer Stack Management
extension DocumentViewModel {

    public func layersForPage(pageIndex: Int) -> [CanvasCommentItem] {
        return activeComments.filter { $0.pageIndex == pageIndex }
    }

    public func bringForward(id: UUID) {
        guard let idx = activeComments.firstIndex(where: { $0.id == id }) else { return }
        let targetPage = activeComments[idx].pageIndex
        guard let nextIdx = ((idx + 1)..<activeComments.count).first(where: { activeComments[$0].pageIndex == targetPage }) else { return }
        activeComments.swapAt(idx, nextIdx)
        invalidateThumbnail(for: targetPage)
        registerChange(
            title: "Bring Layer Forward",
            detail: "Page \(targetPage + 1)",
            icon: "arrow.up.square",
            undo: { [weak self] in self?.sendBackward(id: id) },
            redo: { [weak self] in self?.bringForward(id: id) }
        )
    }

    public func sendBackward(id: UUID) {
        guard let idx = activeComments.firstIndex(where: { $0.id == id }) else { return }
        let targetPage = activeComments[idx].pageIndex
        guard let prevIdx = (0..<idx).reversed().first(where: { activeComments[$0].pageIndex == targetPage }) else { return }
        activeComments.swapAt(idx, prevIdx)
        invalidateThumbnail(for: targetPage)
        registerChange(
            title: "Send Layer Backward",
            detail: "Page \(targetPage + 1)",
            icon: "arrow.down.square",
            undo: { [weak self] in self?.bringForward(id: id) },
            redo: { [weak self] in self?.sendBackward(id: id) }
        )
    }

    public func bringToFront(id: UUID) {
        guard let idx = activeComments.firstIndex(where: { $0.id == id }) else { return }
        let targetPage = activeComments[idx].pageIndex
        guard let lastIdx = (0..<activeComments.count).reversed().first(where: { activeComments[$0].pageIndex == targetPage }), lastIdx > idx else { return }
        let oldIdx = idx
        let item = activeComments.remove(at: idx)
        activeComments.insert(item, at: lastIdx)
        invalidateThumbnail(for: targetPage)
        registerChange(
            title: "Bring Layer to Front",
            detail: "Page \(targetPage + 1)",
            icon: "arrow.up.to.line",
            undo: { [weak self] in
                guard let self = self, let curr = self.activeComments.firstIndex(where: { $0.id == id }) else { return }
                let it = self.activeComments.remove(at: curr)
                self.activeComments.insert(it, at: oldIdx)
                self.invalidateThumbnail(for: targetPage)
            },
            redo: { [weak self] in self?.bringToFront(id: id) }
        )
    }

    public func sendToBack(id: UUID) {
        guard let idx = activeComments.firstIndex(where: { $0.id == id }) else { return }
        let targetPage = activeComments[idx].pageIndex
        guard let firstIdx = (0..<activeComments.count).first(where: { activeComments[$0].pageIndex == targetPage }), firstIdx < idx else { return }
        let oldIdx = idx
        let item = activeComments.remove(at: idx)
        activeComments.insert(item, at: firstIdx)
        invalidateThumbnail(for: targetPage)
        registerChange(
            title: "Send Layer to Back",
            detail: "Page \(targetPage + 1)",
            icon: "arrow.down.to.line",
            undo: { [weak self] in
                guard let self = self, let curr = self.activeComments.firstIndex(where: { $0.id == id }) else { return }
                let it = self.activeComments.remove(at: curr)
                self.activeComments.insert(it, at: oldIdx)
                self.invalidateThumbnail(for: targetPage)
            },
            redo: { [weak self] in self?.sendToBack(id: id) }
        )
    }

    public func removeBakedAnnotation(id: UUID, pageIndex: Int) {
        if let pdfDoc = pdfKitDoc, pageIndex >= 0 && pageIndex < pdfDoc.pageCount,
           let page = pdfDoc.page(at: pageIndex) {
            let targetPrefix = id.uuidString
            let existing = page.annotations.filter {
                guard let name = $0.fieldName else { return false }
                return name == targetPrefix || name.hasPrefix("\(targetPrefix)_")
            }
            for old in existing {
                page.removeAnnotation(old)
            }
        }
        renderedPages.removeValue(forKey: pageIndex)
        renderTasks[pageIndex]?.cancel()
        renderTasks.removeValue(forKey: pageIndex)
        requestPageRender(index: pageIndex)
    }

    public func deleteCommentOrDrawing(id: UUID) {
        guard let idx = activeComments.firstIndex(where: { $0.id == id }) else { return }
        let item = activeComments[idx]
        activeComments.remove(at: idx)
        if selectedCommentId == id {
            selectedCommentId = nil
        }
        removeBakedAnnotation(id: id, pageIndex: item.pageIndex)
        registerChange(
            title: "Delete Drawing / Layer",
            detail: "Page \(item.pageIndex + 1)",
            icon: "trash",
            undo: { [weak self] in
                var restored = item
                restored.isConfirmed = false
                self?.activeComments.insert(restored, at: min(idx, self?.activeComments.count ?? 0))
                self?.invalidateThumbnail(for: item.pageIndex)
                self?.requestPageRender(index: item.pageIndex)
            },
            redo: { [weak self] in
                self?.activeComments.removeAll { $0.id == id }
                self?.removeBakedAnnotation(id: id, pageIndex: item.pageIndex)
                self?.invalidateThumbnail(for: item.pageIndex)
            }
        )
    }

    public func eraseDrawingPoints(at pdfPoint: CGPoint, radius: CGFloat, pageIndex: Int) {
        let targets = activeComments.filter { item in
            guard item.pageIndex == pageIndex else { return false }
            let isDrawing = (item.shape == .polygonPath || item.shape == .line || item.shape == .arrow || item.shape == .rectangle || item.shape == .circle || item.shape == .roundedRectangle || item.shape == .ellipse)
            guard isDrawing else { return false }
            let dx = abs(item.position.x - pdfPoint.x)
            let dy = abs(item.position.y - pdfPoint.y)
            return dx < (item.size.width / 2.0 + radius + 10.0) && dy < (item.size.height / 2.0 + radius + 10.0)
        }
        guard !targets.isEmpty else { return }

        var modifiedAny = false
        var newComments = activeComments
        let snapshotOld = activeComments

        for t in targets {
            guard let idx = newComments.firstIndex(where: { $0.id == t.id }) else { continue }
            if t.shape == .polygonPath && !t.points.isEmpty {
                var runs: [[CGPoint]] = []
                var currentRun: [CGPoint] = []
                for pt in t.points {
                    let absPt = CGPoint(x: t.position.x + pt.x, y: t.position.y + pt.y)
                    let d = hypot(absPt.x - pdfPoint.x, absPt.y - pdfPoint.y)
                    if d > radius {
                        currentRun.append(absPt)
                    } else {
                        if currentRun.count >= 2 {
                            runs.append(currentRun)
                        }
                        currentRun.removeAll()
                    }
                }
                if currentRun.count >= 2 {
                    runs.append(currentRun)
                }

                newComments.remove(at: idx)
                removeBakedAnnotation(id: t.id, pageIndex: pageIndex)
                modifiedAny = true

                for run in runs {
                    var minX = run[0].x
                    var maxX = run[0].x
                    var minY = run[0].y
                    var maxY = run[0].y
                    for p in run {
                        minX = min(minX, p.x)
                        maxX = max(maxX, p.x)
                        minY = min(minY, p.y)
                        maxY = max(maxY, p.y)
                    }
                    let newCenter = CGPoint(x: (minX + maxX) / 2.0, y: (minY + maxY) / 2.0)
                    let newSize = CGSize(width: max(2.0, maxX - minX), height: max(2.0, maxY - minY))
                    let normalized = run.map { p in
                        CGPoint(x: p.x - newCenter.x, y: p.y - newCenter.y)
                    }
                    let subItem = CanvasCommentItem(
                        id: UUID(),
                        pageIndex: t.pageIndex,
                        kind: t.kind,
                        shape: t.shape,
                        position: newCenter,
                        size: newSize,
                        commentText: t.commentText,
                        author: t.author,
                        email: t.email,
                        date: t.date,
                        color: t.color,
                        strokeColor: t.strokeColor,
                        strokeWidth: t.strokeWidth,
                        fillOpacity: t.fillOpacity,
                        isExpanded: t.isExpanded,
                        isConfirmed: t.isConfirmed,
                        status: t.status,
                        replies: t.replies,
                        actionKind: t.actionKind,
                        selectedTextSnippet: t.selectedTextSnippet,
                        points: normalized,
                        opacity: t.opacity,
                        attachedFilePath: t.attachedFilePath,
                        replacementText: t.replacementText,
                        lineRects: t.lineRects
                    )
                    newComments.append(subItem)
                }
            } else {
                newComments.remove(at: idx)
                removeBakedAnnotation(id: t.id, pageIndex: pageIndex)
                modifiedAny = true
            }
        }

        if modifiedAny {
            activeComments = newComments
            isModified = true
            invalidateThumbnail(for: pageIndex)
            requestPageRender(index: pageIndex)
            let snapshotNew = newComments
            registerChange(
                title: "Precision Erased Drawing",
                detail: "Page \(pageIndex + 1)",
                icon: "eraser.fill",
                undo: { [weak self] in
                    self?.activeComments = snapshotOld
                    self?.invalidateThumbnail(for: pageIndex)
                    self?.requestPageRender(index: pageIndex)
                },
                redo: { [weak self] in
                    self?.activeComments = snapshotNew
                    self?.invalidateThumbnail(for: pageIndex)
                    self?.requestPageRender(index: pageIndex)
                }
            )
        }
    }

    public func updateSelectedCommentColor(_ newColor: Color) {
        guard let selId = selectedCommentId, let i = activeComments.firstIndex(where: { $0.id == selId }) else { return }
        let oldColor = activeComments[i].color
        let oldStroke = activeComments[i].strokeColor
        let pageIdx = activeComments[i].pageIndex
        activeComments[i].color = newColor
        activeComments[i].strokeColor = newColor
        isModified = true
        invalidateThumbnail(for: pageIdx)
        registerChange(
            title: "Change Drawing Color",
            detail: "Page \(pageIdx + 1)",
            icon: "paintpalette",
            undo: { [weak self] in
                guard let self = self, let idx = self.activeComments.firstIndex(where: { $0.id == selId }) else { return }
                self.activeComments[idx].color = oldColor
                self.activeComments[idx].strokeColor = oldStroke
                self.invalidateThumbnail(for: pageIdx)
            },
            redo: { [weak self] in
                guard let self = self, let idx = self.activeComments.firstIndex(where: { $0.id == selId }) else { return }
                self.activeComments[idx].color = newColor
                self.activeComments[idx].strokeColor = newColor
                self.invalidateThumbnail(for: pageIdx)
            }
        )
    }

    public func updateSelectedCommentStrokeWidth(_ newWidth: CGFloat) {
        guard let selId = selectedCommentId, let i = activeComments.firstIndex(where: { $0.id == selId }) else { return }
        let oldWidth = activeComments[i].strokeWidth
        let pageIdx = activeComments[i].pageIndex
        activeComments[i].strokeWidth = newWidth
        isModified = true
        invalidateThumbnail(for: pageIdx)
        registerChange(
            title: "Change Stroke Width",
            detail: "\(Int(newWidth))pt",
            icon: "lineweight",
            undo: { [weak self] in
                guard let self = self, let idx = self.activeComments.firstIndex(where: { $0.id == selId }) else { return }
                self.activeComments[idx].strokeWidth = oldWidth
                self.invalidateThumbnail(for: pageIdx)
            },
            redo: { [weak self] in
                guard let self = self, let idx = self.activeComments.firstIndex(where: { $0.id == selId }) else { return }
                self.activeComments[idx].strokeWidth = newWidth
                self.invalidateThumbnail(for: pageIdx)
            }
        )
    }

    public func updateSelectedCommentOpacity(_ newOpacity: Double) {
        guard let selId = selectedCommentId, let i = activeComments.firstIndex(where: { $0.id == selId }) else { return }
        let clamped = max(0.05, min(1.0, newOpacity))
        let oldOpacity = activeComments[i].opacity
        let pageIdx = activeComments[i].pageIndex
        activeComments[i].opacity = clamped
        isModified = true
        invalidateThumbnail(for: pageIdx)
        registerChange(
            title: "Change Layer Opacity",
            detail: "\(Int(clamped * 100))%",
            icon: "slider.horizontal.below.square.filled.and.square",
            undo: { [weak self] in
                guard let self = self, let idx = self.activeComments.firstIndex(where: { $0.id == selId }) else { return }
                self.activeComments[idx].opacity = oldOpacity
                self.invalidateThumbnail(for: pageIdx)
            },
            redo: { [weak self] in
                guard let self = self, let idx = self.activeComments.firstIndex(where: { $0.id == selId }) else { return }
                self.activeComments[idx].opacity = clamped
                self.invalidateThumbnail(for: pageIdx)
            }
        )
    }
}

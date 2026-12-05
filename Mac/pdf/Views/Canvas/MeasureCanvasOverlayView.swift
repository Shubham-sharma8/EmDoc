import SwiftUI
import AppKit

/// Interactive Canvas Overlay for Distance, Perimeter & Area Measurements on PDF Pages.
public struct MeasureCanvasOverlayView: View {
    public let pageIndex: Int
    public let pageSize: CGSize
    @ObservedObject public var viewModel: DocumentViewModel

    @State private var dragStartViewPt: CGPoint? = nil
    @State private var dragCurrentViewPt: CGPoint? = nil
    @State private var perimeterDraftPdfPts: [CGPoint] = []

    public init(pageIndex: Int, pageSize: CGSize, viewModel: DocumentViewModel) {
        self.pageIndex = pageIndex
        self.pageSize = pageSize
        self.viewModel = viewModel
    }

    private func toViewPoint(_ pdfPt: CGPoint) -> CGPoint {
        let scale = viewModel.zoomScale
        return CGPoint(x: pdfPt.x * scale, y: (pageSize.height - pdfPt.y) * scale)
    }

    private func toPdfPoint(_ viewPt: CGPoint) -> CGPoint {
        let scale = max(0.05, viewModel.zoomScale)
        let px = max(0, min(pageSize.width, viewPt.x / scale))
        let py = max(0, min(pageSize.height, pageSize.height - (viewPt.y / scale)))
        return CGPoint(x: px, y: py)
    }

    public var body: some View {
        let pageItems = viewModel.activeMeasurements.filter { $0.pageIndex == pageIndex }

        ZStack {
            // 1. Committed Measurements on this page
            ForEach(pageItems) { item in
                committedMeasurementShape(item: item)
            }

            // 2. Live Interactive Drag / Click Capture Layer when Measure Mode is Active
            if viewModel.isMeasureModeActive {
                Color.white.opacity(0.001)
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 2)
                            .onChanged { val in
                                if dragStartViewPt == nil {
                                    dragStartViewPt = val.startLocation
                                }
                                dragCurrentViewPt = val.location
                            }
                            .onEnded { val in
                                let p1 = toPdfPoint(val.startLocation)
                                let p2 = toPdfPoint(val.location)
                                if hypot(p2.x - p1.x, p2.y - p1.y) >= 3.0 {
                                    if viewModel.activeMeasureKind == .perimeter {
                                        if perimeterDraftPdfPts.isEmpty {
                                            perimeterDraftPdfPts = [p1, p2]
                                        } else {
                                            perimeterDraftPdfPts.append(p2)
                                        }
                                    } else {
                                        viewModel.addMeasurement(
                                            kind: viewModel.activeMeasureKind,
                                            points: [p1, p2],
                                            onPage: pageIndex
                                        )
                                    }
                                }
                                dragStartViewPt = nil
                                dragCurrentViewPt = nil
                            }
                    )

                // Live Rubber-Band Preview while dragging
                if let s = dragStartViewPt, let c = dragCurrentViewPt {
                    let pdfPts = [toPdfPoint(s), toPdfPoint(c)]
                    let liveLabel = viewModel.measurementScaleConfig.formatMeasurement(
                        kind: viewModel.activeMeasureKind,
                        points: pdfPts
                    )
                    livePreviewOverlay(start: s, current: c, label: liveLabel)
                }

                // Multi-segment Perimeter Draft Preview + Commit Pill
                if viewModel.activeMeasureKind == .perimeter && perimeterDraftPdfPts.count >= 2 {
                    let vPts = perimeterDraftPdfPts.map { toViewPoint($0) }
                    Path { path in
                        path.move(to: vPts[0])
                        for pt in vPts.dropFirst() {
                            path.addLine(to: pt)
                        }
                    }
                    .stroke(Color.pink, style: StrokeStyle(lineWidth: 2, dash: [5, 3]))

                    if let lastV = vPts.last {
                        Button("Finish Perimeter (\(viewModel.measurementScaleConfig.formatMeasurement(kind: .perimeter, points: perimeterDraftPdfPts)))") {
                            viewModel.addMeasurement(kind: .perimeter, points: perimeterDraftPdfPts, onPage: pageIndex)
                            perimeterDraftPdfPts.removeAll()
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.pink)
                        .controlSize(.mini)
                        .position(x: lastV.x, y: max(18, lastV.y - 22))
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func livePreviewOverlay(start: CGPoint, current: CGPoint, label: String) -> some View {
        ZStack {
            if viewModel.activeMeasureKind == .area {
                let rect = CGRect(
                    x: min(start.x, current.x),
                    y: min(start.y, current.y),
                    width: abs(current.x - start.x),
                    height: abs(current.y - start.y)
                )
                Rectangle()
                    .fill(Color.pink.opacity(0.14))
                    .overlay(Rectangle().stroke(Color.pink, style: StrokeStyle(lineWidth: 1.8, dash: [5, 3])))
                    .frame(width: rect.width, height: rect.height)
                    .position(x: rect.midX, y: rect.midY)
            } else {
                Path { p in
                    p.move(to: start)
                    p.addLine(to: current)
                }
                .stroke(Color.pink, style: StrokeStyle(lineWidth: 2.0, dash: [4, 2]))
            }

            Text(label)
                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                .foregroundColor(.white)
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(Capsule().fill(Color.pink))
                .position(x: (start.x + current.x) / 2.0, y: max(16, (start.y + current.y) / 2.0 - 16))
        }
    }

    @ViewBuilder
    private func committedMeasurementShape(item: MeasurementItem) -> some View {
        let vPts = item.points.map { toViewPoint($0) }
        if vPts.count >= 2 {
            ZStack {
                if item.kind == .area {
                    let minX = vPts.map(\.x).min() ?? 0
                    let maxX = vPts.map(\.x).max() ?? 0
                    let minY = vPts.map(\.y).min() ?? 0
                    let maxY = vPts.map(\.y).max() ?? 0
                    let w = maxX - minX
                    let h = maxY - minY
                    Rectangle()
                        .fill(Color.pink.opacity(0.10))
                        .overlay(Rectangle().stroke(Color.pink, lineWidth: 1.6))
                        .frame(width: w, height: h)
                        .position(x: minX + w / 2.0, y: minY + h / 2.0)
                } else {
                    Path { path in
                        path.move(to: vPts[0])
                        for pt in vPts.dropFirst() {
                            path.addLine(to: pt)
                        }
                    }
                    .stroke(Color.pink, lineWidth: 2.0)

                    ForEach(0..<vPts.count, id: \.self) { idx in
                        Circle()
                            .fill(Color.pink)
                            .frame(width: 6, height: 6)
                            .position(vPts[idx])
                    }
                }

                let midX = (vPts.first!.x + vPts.last!.x) / 2.0
                let midY = (vPts.first!.y + vPts.last!.y) / 2.0

                HStack(spacing: 4) {
                    Text(item.label)
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundColor(.white)
                    if viewModel.isMeasureModeActive {
                        Button(action: {
                            viewModel.removeMeasurement(id: item.id)
                        }) {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 10))
                                .foregroundColor(.white.opacity(0.9))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 7)
                .padding(.vertical, 2.5)
                .background(Capsule().fill(Color.pink.opacity(0.92)))
                .shadow(color: Color.black.opacity(0.2), radius: 2, y: 1)
                .position(x: midX, y: max(14, midY - 13))
            }
        }
    }
}

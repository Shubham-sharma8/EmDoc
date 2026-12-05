//
//  StampPlacementOverlayView.swift
//  pdf
//
//  Created by Antigravity on 06/09/26.
//

import SwiftUI

public struct StampPlacementOverlayView: View {
    public let stampType: CustomStampType
    public let pageSize: CGSize
    public let scale: CGFloat
    public let pageIndex: Int
    @ObservedObject public var viewModel: DocumentViewModel

    @State private var hoverLocation: CGPoint? = nil
    @State private var dragStart: CGPoint? = nil
    @State private var dragCurrent: CGPoint? = nil

    public init(
        stampType: CustomStampType,
        pageSize: CGSize,
        scale: CGFloat,
        pageIndex: Int,
        viewModel: DocumentViewModel
    ) {
        self.stampType = stampType
        self.pageSize = pageSize
        self.scale = scale
        self.pageIndex = pageIndex
        self.viewModel = viewModel
    }

    private var defaultStampSize: CGSize {
        let stampText = stampType == .dateStamp ? "RECEIVED" : stampType.rawValue
        let baseW: CGFloat = (stampType == .confidential || stampText.count >= 10) ? max(190.0, CGFloat(stampText.count) * 16.0) : 170.0
        return CGSize(width: baseW * scale, height: 62 * scale)
    }

    private var stampDateString: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter.string(from: Date())
    }

    private var stampSubtext: String {
        (stampType == .received || stampType == .dateStamp || stampType == .approved) ? stampDateString : ""
    }

    public var body: some View {
        let viewW = pageSize.width * scale
        let viewH = pageSize.height * scale

        ZStack(alignment: .topLeading) {
            // Full-page event interception layer
            Color.clear
                .contentShape(Rectangle())

            // 1. Live Rubberband Preview while dragging
            if let start = dragStart, let curr = dragCurrent {
                let rectW = max(defaultStampSize.width * 0.5, abs(curr.x - start.x))
                let rectH = max(defaultStampSize.height * 0.5, abs(curr.y - start.y))
                let midX = (start.x + curr.x) / 2.0
                let midY = (start.y + curr.y) / 2.0

                stampVisualPreview(width: rectW, height: rectH, opacity: 0.8)
                    .position(x: midX, y: midY)
            }
            // 2. Hover Cursor Preview when not dragging
            else if let hover = hoverLocation {
                stampVisualPreview(width: defaultStampSize.width, height: defaultStampSize.height, opacity: 0.6)
                    .position(x: hover.x, y: hover.y)
                    .allowsHitTesting(false)
            }
        }
        .frame(width: viewW, height: viewH)
        .onContinuousHover { phase in
            switch phase {
            case .active(let loc):
                hoverLocation = loc
            case .ended:
                hoverLocation = nil
            }
        }
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { val in
                    if dragStart == nil {
                        dragStart = val.startLocation
                    }
                    dragCurrent = val.location
                }
                .onEnded { val in
                    let start = dragStart ?? val.startLocation
                    let curr = val.location
                    let distance = hypot(curr.x - start.x, curr.y - start.y)

                    if distance < 10 {
                        // Click placement: centered at click coordinate
                        let centerPdfX = start.x / scale
                        let centerPdfY = pageSize.height - (start.y / scale)
                        viewModel.addCustomStampItem(
                            type: stampType,
                            pageIndex: pageIndex,
                            point: CGPoint(x: centerPdfX, y: centerPdfY),
                            size: CGSize(width: defaultStampSize.width / scale, height: 62)
                        )
                    } else {
                        // Drag placement: exact dragged rect dimensions and midpoint
                        let centerViewX = (start.x + curr.x) / 2.0
                        let centerViewY = (start.y + curr.y) / 2.0
                        let centerPdfX = centerViewX / scale
                        let centerPdfY = pageSize.height - (centerViewY / scale)
                        let pdfW = max(80.0, abs(curr.x - start.x) / scale)
                        let pdfH = max(30.0, abs(curr.y - start.y) / scale)
                        viewModel.addCustomStampItem(
                            type: stampType,
                            pageIndex: pageIndex,
                            point: CGPoint(x: centerPdfX, y: centerPdfY),
                            size: CGSize(width: pdfW, height: pdfH)
                        )
                    }

                    dragStart = nil
                    dragCurrent = nil
                    hoverLocation = nil
                }
        )
    }

    private func stampVisualPreview(width: CGFloat, height: CGFloat, opacity: Double) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 6)
                .strokeBorder(stampType.defaultColor.opacity(opacity), lineWidth: 3)
                .background(
                    RoundedRectangle(cornerRadius: 5)
                        .strokeBorder(stampType.defaultColor.opacity(opacity * 0.45), lineWidth: 1)
                        .padding(3)
                )
                .background(
                    RoundedRectangle(cornerRadius: 6)
                        .fill(stampType.defaultColor.opacity(opacity * 0.08))
                )

            VStack(spacing: 2) {
                Text(stampType == .dateStamp ? "RECEIVED" : stampType.rawValue)
                    .font(.system(size: max(10, height * 0.36), weight: .heavy, design: .monospaced))
                    .foregroundColor(stampType.defaultColor.opacity(opacity))
                    .textCase(.uppercase)
                    .tracking(1.8)
                    .lineLimit(1)
                    .minimumScaleFactor(0.4)

                if !stampSubtext.isEmpty {
                    Text(stampSubtext)
                        .font(.system(size: max(7, height * 0.22), weight: .bold))
                        .foregroundColor(stampType.defaultColor.opacity(opacity * 0.85))
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                }
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
        }
        .frame(width: width, height: height)
        .rotationEffect(.degrees(-5.0))
        .shadow(color: stampType.defaultColor.opacity(0.3), radius: 6, x: 0, y: 3)
    }
}

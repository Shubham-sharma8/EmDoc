import SwiftUI
import AppKit

struct SecurityRedactionCanvasView: View {
    let pageSize: CGSize
    let scale: CGFloat
    let pageIndex: Int
    @ObservedObject var viewModel: DocumentViewModel

    @State private var dragStart: CGPoint? = nil
    @State private var dragCurrent: CGPoint? = nil

    var body: some View {
        ZStack {
            // Text block click-to-redact buttons
            ForEach(viewModel.textBlocks) { block in
                let vx = block.bounds.origin.x * scale
                let vy = (pageSize.height - (block.bounds.origin.y + block.bounds.size.height)) * scale
                let vw = max(24.0, block.bounds.size.width * scale)
                let vh = max(18.0, block.bounds.size.height * scale)

                ZStack(alignment: .topTrailing) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color.red.opacity(0.08))
                        .overlay(
                            RoundedRectangle(cornerRadius: 2)
                                .stroke(Color.red.opacity(0.7), style: StrokeStyle(lineWidth: 1, dash: [4, 2]))
                        )

                    Button(action: {
                        viewModel.redactArea(rect: block.rect, onPage: pageIndex)
                    }) {
                        Image(systemName: "xmark.seal.fill")
                            .font(.system(size: 10))
                            .foregroundColor(.red)
                            .background(Color.white)
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .offset(x: 4, y: -4)
                    .help("Permanently redact this block")
                }
                .frame(width: vw, height: vh)
                .position(x: vx + vw / 2.0, y: vy + vh / 2.0)
            }

            // Drag marquee box
            if let start = dragStart, let curr = dragCurrent {
                let rect = CGRect(
                    x: min(start.x, curr.x),
                    y: min(start.y, curr.y),
                    width: abs(curr.x - start.x),
                    height: abs(curr.y - start.y)
                )

                Rectangle()
                    .fill(Color.red.opacity(0.3))
                    .border(Color.red, width: 2)
                    .frame(width: rect.width, height: rect.height)
                    .position(x: rect.midX, y: rect.midY)
            }
        }
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 4)
                .onChanged { value in
                    if dragStart == nil {
                        dragStart = value.startLocation
                    }
                    dragCurrent = value.location
                }
                .onEnded { value in
                    guard let start = dragStart else { return }
                    let curr = value.location
                    let viewRect = CGRect(
                        x: min(start.x, curr.x),
                        y: min(start.y, curr.y),
                        width: max(8, abs(curr.x - start.x)),
                        height: max(8, abs(curr.y - start.y))
                    )

                    // Convert view coordinates to PDF points (origin at bottom-left)
                    let pdfX = viewRect.origin.x / scale
                    let pdfY = pageSize.height - ((viewRect.origin.y + viewRect.size.height) / scale)
                    let pdfW = viewRect.size.width / scale
                    let pdfH = viewRect.size.height / scale
                    let pdfRect = CGRect(x: pdfX, y: pdfY, width: pdfW, height: pdfH)

                    viewModel.redactArea(rect: pdfRect, onPage: pageIndex)
                    dragStart = nil
                    dragCurrent = nil
                }
        )
    }
}


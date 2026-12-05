import SwiftUI
import AppKit

struct FormFieldCanvasItemView: View {
    let field: FormFieldItem
    let pageSize: CGSize
    let scale: CGFloat
    @ObservedObject var viewModel: DocumentViewModel

    @State private var dragOffset: CGSize = .zero
    @State private var isHovered: Bool = false
    @State private var currentWidth: CGFloat? = nil
    @State private var currentHeight: CGFloat? = nil

    var body: some View {
        let baseW = currentWidth ?? field.bounds.size.width
        let baseH = currentHeight ?? field.bounds.size.height
        let vw = max(24.0, baseW * scale)
        let vh = max(20.0, baseH * scale)

        let halfW = vw / 2.0
        let halfH = vh / 2.0
        let rawVx = (field.bounds.origin.x * scale) + dragOffset.width + halfW
        let rawVy = ((pageSize.height - (field.bounds.origin.y + baseH)) * scale) + dragOffset.height + halfH
        let minX = halfW
        let maxX = max(halfW, (pageSize.width * scale) - halfW)
        let minY = halfH
        let maxY = max(halfH, (pageSize.height * scale) - halfH)
        let vx = min(maxX, max(minX, rawVx))
        let vy = min(maxY, max(minY, rawVy))

        ZStack(alignment: .topTrailing) {
            // Interactive Form Field Content
            Group {
                if field.fieldType == "Checkbox" {
                    Toggle("", isOn: Binding(
                        get: { field.isChecked },
                        set: { _ in viewModel.toggleFormFieldCheckbox(id: field.id) }
                    ))
                    .toggleStyle(.checkbox)
                    .labelsHidden()
                    .frame(width: vw, height: vh)
                    .background(Color.blue.opacity(0.06))
                    .border(isHovered ? Color.blue : Color.blue.opacity(0.4), width: 1.5)
                } else {
                    TextField("", text: Binding(
                        get: { field.value },
                        set: { newVal in viewModel.updateFormFieldValue(id: field.id, value: newVal) }
                    ))
                    .textFieldStyle(.plain)
                    .font(.system(size: max(9, 11 * scale)))
                    .padding(.horizontal, 4)
                    .frame(width: vw, height: vh)
                    .background(Color.blue.opacity(isHovered ? 0.12 : 0.08))
                    .overlay(
                        Rectangle()
                            .stroke(isHovered ? Color.blue : Color.blue.opacity(0.6), lineWidth: isHovered ? 1.5 : 1)
                    )
                }
            }
            .frame(width: vw, height: vh)

            // Hover Controls: Field Name Header & Delete (✕) Badge
            if isHovered {
                HStack(spacing: 4) {
                    Text(field.fieldName)
                        .font(.system(size: 8, weight: .bold))
                        .foregroundColor(.white)
                        .lineLimit(1)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 1)
                        .background(Color.blue.opacity(0.85))
                        .cornerRadius(3)

                    Spacer(minLength: 0)

                    Button(action: {
                        withAnimation(.easeOut(duration: 0.15)) {
                            viewModel.removeFormField(id: field.id)
                        }
                    }) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(.red)
                            .background(Circle().fill(Color.white).frame(width: 10, height: 10))
                    }
                    .buttonStyle(.plain)
                    .help("Delete form field")
                }
                .offset(y: -18)
                .frame(width: max(vw, 80))

                // Bottom-right corner resize handle
                VStack {
                    Spacer()
                    HStack {
                        Spacer()
                        Circle()
                            .fill(Color.blue)
                            .frame(width: 12, height: 12)
                            .overlay(Circle().stroke(Color.white, lineWidth: 1.5))
                            .offset(x: 5, y: 5)
                            .gesture(
                                DragGesture()
                                    .onChanged { val in
                                        let maxAllowedW = max(24.0, pageSize.width - field.bounds.origin.x)
                                        let maxAllowedH = max(18.0, field.bounds.origin.y + field.bounds.size.height)
                                        let newW = min(maxAllowedW, max(24.0, field.bounds.size.width + (val.translation.width / scale)))
                                        let newH = min(maxAllowedH, max(18.0, field.bounds.size.height + (val.translation.height / scale)))
                                        currentWidth = newW
                                        currentHeight = newH
                                    }
                                    .onEnded { val in
                                        let maxAllowedW = max(24.0, pageSize.width - field.bounds.origin.x)
                                        let maxAllowedH = max(18.0, field.bounds.origin.y + field.bounds.size.height)
                                        let newW = min(maxAllowedW, max(24.0, field.bounds.size.width + (val.translation.width / scale)))
                                        let newH = min(maxAllowedH, max(18.0, field.bounds.size.height + (val.translation.height / scale)))
                                        let newRect = CGRect(x: field.bounds.origin.x, y: field.bounds.origin.y, width: newW, height: newH)
                                        viewModel.updateFormFieldBounds(id: field.id, bounds: newRect)
                                        currentWidth = nil
                                        currentHeight = nil
                                    }
                            )
                    }
                }
                .frame(width: vw, height: vh)
            }
        }
        .position(x: vx, y: vy)
        .onHover { h in isHovered = h }
        .gesture(
            DragGesture(minimumDistance: 2)
                .onChanged { val in
                    dragOffset = val.translation
                }
                .onEnded { val in
                    let deltaX = val.translation.width / scale
                    let deltaY = -val.translation.height / scale
                    let targetX = min(pageSize.width - field.bounds.size.width, max(0.0, field.bounds.origin.x + deltaX))
                    let targetY = min(pageSize.height - field.bounds.size.height, max(0.0, field.bounds.origin.y + deltaY))
                    let newRect = CGRect(origin: CGPoint(x: targetX, y: targetY), size: field.bounds.size)
                    viewModel.updateFormFieldBounds(id: field.id, bounds: newRect)
                    dragOffset = .zero
                }
        )
    }
}


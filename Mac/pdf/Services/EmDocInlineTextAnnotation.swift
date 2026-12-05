import AppKit
import Foundation
import PDFKit

/// Custom high-fidelity PDFAnnotation for seamless in-place text replacement.
/// Overrides `draw(with: in:)` to seamlessly fill the background with the exact sampled
/// paper tint (preventing harsh white rectangular seams on off-white or colored documents)
/// and renders crisp vector typography with exact baseline alignment.
public class EmDocInlineTextAnnotation: PDFAnnotation {
    public var renderedFont: NSFont
    public var renderedTextColor: NSColor
    public var renderedBackgroundColor: NSColor
    public var renderedAlignment: NSTextAlignment
    public var isUnderline: Bool = false
    public var isStrikethrough: Bool = false
    public var lineSpacingMultiplier: Double = 1.15

    public init(
        bounds: CGRect,
        fieldName: String,
        text: String,
        font: NSFont,
        textColor: NSColor,
        backgroundColor: NSColor,
        alignment: NSTextAlignment,
        isUnderline: Bool = false,
        isStrikethrough: Bool = false,
        lineSpacingMultiplier: Double = 1.15
    ) {
        self.renderedFont = font
        self.renderedTextColor = textColor
        self.renderedBackgroundColor = backgroundColor
        self.renderedAlignment = alignment
        self.isUnderline = isUnderline
        self.isStrikethrough = isStrikethrough
        self.lineSpacingMultiplier = lineSpacingMultiplier
        super.init(bounds: bounds, forType: .freeText, withProperties: nil)
        self.contents = text
        self.fieldName = fieldName
        self.font = font
        self.fontColor = textColor
        self.color = backgroundColor
        self.alignment = alignment
    }

    public required init?(coder: NSCoder) {
        self.renderedFont = NSFont.systemFont(ofSize: 12)
        self.renderedTextColor = .black
        self.renderedBackgroundColor = .white
        self.renderedAlignment = .left
        self.isUnderline = false
        self.isStrikethrough = false
        self.lineSpacingMultiplier = 1.15
        super.init(coder: coder)
    }

    public override func draw(with box: PDFDisplayBox, in context: CGContext) {
        context.saveGState()

        // 1. Seamlessly fill background with sampled paper tint to occlude original glyphs/raster
        context.setFillColor(renderedBackgroundColor.cgColor)
        context.fill(bounds)

        // 2. Render replacement string with sub-pixel CoreText typography
        let para = NSMutableParagraphStyle()
        para.alignment = renderedAlignment
        para.lineBreakMode = .byWordWrapping
        if lineSpacingMultiplier > 0.5 {
            para.lineHeightMultiple = CGFloat(lineSpacingMultiplier)
        }

        var attrs: [NSAttributedString.Key: Any] = [
            .font: renderedFont,
            .foregroundColor: renderedTextColor,
            .paragraphStyle: para
        ]
        if isUnderline {
            attrs[.underlineStyle] = NSUnderlineStyle.single.rawValue
        }
        if isStrikethrough {
            attrs[.strikethroughStyle] = NSUnderlineStyle.single.rawValue
        }

        let attrStr = NSAttributedString(string: contents ?? "", attributes: attrs)
        let drawRect = CGRect(x: bounds.origin.x, y: bounds.origin.y, width: bounds.width, height: bounds.height)

        let previousContext = NSGraphicsContext.current
        let graphicsContext = NSGraphicsContext(cgContext: context, flipped: false)
        NSGraphicsContext.current = graphicsContext

        attrStr.draw(in: drawRect)

        NSGraphicsContext.current = previousContext

        context.restoreGState()
    }
}

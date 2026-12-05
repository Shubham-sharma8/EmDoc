import Cocoa

let width: CGFloat = 660
let height: CGFloat = 440

func renderInstallerArtwork(scale: CGFloat) -> Data {
    let image = NSImage(size: NSSize(width: width, height: height))
    image.lockFocusFlipped(true)

    guard let context = NSGraphicsContext.current?.cgContext else {
        fatalError("No current graphics context")
    }

    let colorSpace = CGColorSpaceCreateDeviceRGB()

    // 1. Base Gradient Background (Deep dark obsidian #0A0D14 -> #121723)
    let topColor = NSColor(red: 0.045, green: 0.055, blue: 0.085, alpha: 1.0)
    let bottomColor = NSColor(red: 0.080, green: 0.100, blue: 0.148, alpha: 1.0)
    let baseGradient = NSGradient(starting: topColor, ending: bottomColor)!
    baseGradient.draw(in: NSRect(x: 0, y: 0, width: width, height: height), angle: 90.0)

    // 2. Ambient Radial Glows behind Left (Application) and Right (Applications folder) pedestals
    let leftCenter = CGPoint(x: 162, y: 204)
    let rightCenter = CGPoint(x: 498, y: 204)

    context.saveGState()
    let blueGlowColors = [
        NSColor(red: 0.16, green: 0.48, blue: 1.0, alpha: 0.30).cgColor,
        NSColor(red: 0.16, green: 0.48, blue: 1.0, alpha: 0.0).cgColor
    ] as CFArray
    if let blueGradient = CGGradient(colorsSpace: colorSpace, colors: blueGlowColors, locations: [0.0, 1.0]) {
        context.drawRadialGradient(
            blueGradient,
            startCenter: leftCenter,
            startRadius: 0,
            endCenter: leftCenter,
            endRadius: 175,
            options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
        )
    }
    context.restoreGState()

    context.saveGState()
    let purpleGlowColors = [
        NSColor(red: 0.52, green: 0.28, blue: 1.0, alpha: 0.26).cgColor,
        NSColor(red: 0.52, green: 0.28, blue: 1.0, alpha: 0.0).cgColor
    ] as CFArray
    if let purpleGradient = CGGradient(colorsSpace: colorSpace, colors: purpleGlowColors, locations: [0.0, 1.0]) {
        context.drawRadialGradient(
            purpleGradient,
            startCenter: rightCenter,
            startRadius: 0,
            endCenter: rightCenter,
            endRadius: 175,
            options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
        )
    }
    context.restoreGState()

    // 3. Subtle outer window inset frame
    let borderRect = NSRect(x: 8, y: 8, width: width - 16, height: height - 16)
    let borderPath = NSBezierPath(roundedRect: borderRect, xRadius: 16, yRadius: 16)
    borderPath.lineWidth = 1.0
    NSColor(white: 1.0, alpha: 0.08).setStroke()
    borderPath.stroke()

    // 4. Header: App Branding & Version Pill
    let centerStyle = NSMutableParagraphStyle()
    centerStyle.alignment = .center

    let brandTagRect = NSRect(x: 38, y: 24, width: 68, height: 22)
    let brandTagPath = NSBezierPath(roundedRect: brandTagRect, xRadius: 11, yRadius: 11)
    NSColor(red: 0.18, green: 0.44, blue: 0.96, alpha: 0.26).setFill()
    brandTagPath.fill()
    NSColor(red: 0.36, green: 0.62, blue: 1.0, alpha: 0.55).setStroke()
    brandTagPath.lineWidth = 1.0
    brandTagPath.stroke()

    let brandTagAttrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 10, weight: .bold),
        .foregroundColor: NSColor(red: 0.52, green: 0.78, blue: 1.0, alpha: 1.0),
        .paragraphStyle: centerStyle
    ]
    ("ENTERPRISE" as NSString).draw(in: NSRect(x: 34, y: 28, width: 76, height: 15), withAttributes: brandTagAttrs)

    // Title: EmDoc
    let titleAttrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 28, weight: .bold),
        .foregroundColor: NSColor.white
    ]
    ("EmDoc" as NSString).draw(at: NSPoint(x: 116, y: 18), withAttributes: titleAttrs)

    // Version Badge
    let verBadgeRect = NSRect(x: 224, y: 25, width: 46, height: 20)
    let verBadgePath = NSBezierPath(roundedRect: verBadgeRect, xRadius: 6, yRadius: 6)
    NSColor(white: 1.0, alpha: 0.09).setFill()
    verBadgePath.fill()
    NSColor(white: 1.0, alpha: 0.20).setStroke()
    verBadgePath.lineWidth = 1.0
    verBadgePath.stroke()

    let verAttrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 10.5, weight: .semibold),
        .foregroundColor: NSColor(white: 0.92, alpha: 1.0),
        .paragraphStyle: centerStyle
    ]
    ("v2.0" as NSString).draw(in: NSRect(x: 224, y: 28, width: 46, height: 14), withAttributes: verAttrs)

    // Verified Developer ID Pill on top-right
    let verifiedRect = NSRect(x: width - 208, y: 24, width: 170, height: 22)
    let verifiedPath = NSBezierPath(roundedRect: verifiedRect, xRadius: 11, yRadius: 11)
    NSColor(red: 0.08, green: 0.45, blue: 0.28, alpha: 0.28).setFill()
    verifiedPath.fill()
    NSColor(red: 0.22, green: 0.78, blue: 0.48, alpha: 0.48).setStroke()
    verifiedPath.lineWidth = 1.0
    verifiedPath.stroke()

    let verifiedAttrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 10, weight: .semibold),
        .foregroundColor: NSColor(red: 0.48, green: 0.94, blue: 0.68, alpha: 1.0),
        .paragraphStyle: centerStyle
    ]
    ("✓ Apple Developer Verified" as NSString).draw(
        in: NSRect(x: width - 208, y: 28, width: 170, height: 14),
        withAttributes: verifiedAttrs
    )

    // Subtitle
    let subtitleAttrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 12.5, weight: .regular),
        .foregroundColor: NSColor(red: 0.66, green: 0.73, blue: 0.84, alpha: 1.0)
    ]
    ("Professional Offline PDF Editor & Productivity Workstation for macOS" as NSString).draw(
        at: NSPoint(x: 38, y: 54),
        withAttributes: subtitleAttrs
    )

    // 5. Left & Right Glassmorphic Dock Pedestals (width 156 so center gap is 180pt wide -> zero overlap)
    func drawGlassPedestal(center: CGPoint, badgeTitle: String, stepText: String, isRight: Bool) {
        let cardW: CGFloat = 156
        let cardH: CGFloat = 212
        let cardRect = NSRect(x: center.x - cardW / 2, y: center.y - 98, width: cardW, height: cardH)
        let cardPath = NSBezierPath(roundedRect: cardRect, xRadius: 22, yRadius: 22)

        NSColor(white: 1.0, alpha: 0.038).setFill()
        cardPath.fill()

        let tintColors = isRight
            ? [NSColor(red: 0.52, green: 0.28, blue: 1.0, alpha: 0.11).cgColor, NSColor(white: 1.0, alpha: 0.0).cgColor] as CFArray
            : [NSColor(red: 0.16, green: 0.48, blue: 1.0, alpha: 0.13).cgColor, NSColor(white: 1.0, alpha: 0.0).cgColor] as CFArray
        if let tintGradient = CGGradient(colorsSpace: colorSpace, colors: tintColors, locations: [0.0, 1.0]) {
            context.saveGState()
            cardPath.addClip()
            context.drawLinearGradient(
                tintGradient,
                start: CGPoint(x: center.x, y: cardRect.minY),
                end: CGPoint(x: center.x, y: cardRect.maxY),
                options: []
            )
            context.restoreGState()
        }

        NSColor(white: 1.0, alpha: 0.13).setStroke()
        cardPath.lineWidth = 1.0
        cardPath.stroke()

        // Inner Dashed Drop Zone
        let innerRect = NSRect(x: center.x - 66, y: center.y - 66, width: 132, height: 136)
        let innerPath = NSBezierPath(roundedRect: innerRect, xRadius: 18, yRadius: 18)
        let dashPattern: [CGFloat] = [4.0, 4.0]
        innerPath.setLineDash(dashPattern, count: 2, phase: 0.0)
        innerPath.lineWidth = 1.0
        NSColor(white: 1.0, alpha: 0.14).setStroke()
        innerPath.stroke()

        // Top Card Label Pill
        let pillW: CGFloat = 104
        let pillH: CGFloat = 18
        let topPillRect = NSRect(x: center.x - (pillW / 2), y: cardRect.minY + 9, width: pillW, height: pillH)
        let topPillPath = NSBezierPath(roundedRect: topPillRect, xRadius: 9, yRadius: 9)
        NSColor(white: 1.0, alpha: 0.08).setFill()
        topPillPath.fill()
        NSColor(white: 1.0, alpha: 0.15).setStroke()
        topPillPath.lineWidth = 1.0
        topPillPath.stroke()

        let subAttrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 9.0, weight: .bold),
            .foregroundColor: NSColor(white: 0.82, alpha: 1.0),
            .paragraphStyle: centerStyle
        ]
        (badgeTitle as NSString).draw(
            in: NSRect(x: center.x - (pillW / 2), y: cardRect.minY + 12, width: pillW, height: 13),
            withAttributes: subAttrs
        )

        // Subtle caption below pedestal
        let capAttrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 10.5, weight: .medium),
            .foregroundColor: NSColor(red: 0.62, green: 0.70, blue: 0.82, alpha: 0.85),
            .paragraphStyle: centerStyle
        ]
        (stepText as NSString).draw(
            in: NSRect(x: center.x - 80, y: cardRect.maxY + 8, width: 160, height: 15),
            withAttributes: capAttrs
        )
    }

    drawGlassPedestal(center: leftCenter, badgeTitle: "1. EMDOC APP", stepText: "Hold & drag EmDoc.app", isRight: false)
    drawGlassPedestal(center: rightCenter, badgeTitle: "2. APPLICATIONS", stepText: "Drop into Applications", isRight: true)

    // 6. Center Flow Indicator: Glowing Arrow & Instruction Badge (strictly within x = 258..402)
    context.saveGState()

    // Subtle trail dots behind arrow
    for (idx, dotX) in [272.0, 284.0].enumerated() {
        let alpha = 0.35 + Double(idx) * 0.20
        let dotRect = NSRect(x: dotX - 2.5, y: 192 - 2.5, width: 5, height: 5)
        let dotPath = NSBezierPath(ovalIn: dotRect)
        NSColor(red: 0.38, green: 0.68, blue: 1.0, alpha: alpha).setFill()
        dotPath.fill()
    }

    // Arrow shaft
    let arrowPath = NSBezierPath()
    arrowPath.move(to: NSPoint(x: 296, y: 192))
    arrowPath.line(to: NSPoint(x: 382, y: 192))
    arrowPath.lineWidth = 3.5
    arrowPath.lineCapStyle = .round
    NSColor(red: 0.40, green: 0.68, blue: 1.0, alpha: 0.95).setStroke()
    arrowPath.stroke()

    // Arrowhead chevron
    let headPath = NSBezierPath()
    headPath.move(to: NSPoint(x: 371, y: 183))
    headPath.line(to: NSPoint(x: 384, y: 192))
    headPath.line(to: NSPoint(x: 371, y: 201))
    headPath.lineWidth = 3.5
    headPath.lineCapStyle = .round
    headPath.lineJoinStyle = .round
    NSColor(red: 0.40, green: 0.68, blue: 1.0, alpha: 0.95).setStroke()
    headPath.stroke()

    context.restoreGState()

    // Instruction Pill Badge cleanly centered between pedestals (x: 262..398, width: 136)
    let pillRect = NSRect(x: 262, y: 218, width: 136, height: 28)
    let pillPath = NSBezierPath(roundedRect: pillRect, xRadius: 14, yRadius: 14)
    NSColor(red: 0.14, green: 0.34, blue: 0.78, alpha: 0.48).setFill()
    pillPath.fill()
    NSColor(red: 0.38, green: 0.66, blue: 1.0, alpha: 0.65).setStroke()
    pillPath.lineWidth = 1.0
    pillPath.stroke()

    let pillAttrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 11.0, weight: .semibold),
        .foregroundColor: NSColor(red: 0.92, green: 0.96, blue: 1.0, alpha: 1.0),
        .paragraphStyle: centerStyle
    ]
    ("Drag to Install" as NSString).draw(
        in: NSRect(x: 262, y: 224, width: 136, height: 16),
        withAttributes: pillAttrs
    )

    // 7. Footer Divider & Highlights
    let dividerPath = NSBezierPath()
    dividerPath.move(to: NSPoint(x: 38, y: 368))
    dividerPath.line(to: NSPoint(x: width - 38, y: 368))
    dividerPath.lineWidth = 1.0
    NSColor(white: 1.0, alpha: 0.08).setStroke()
    dividerPath.stroke()

    let featureAttrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 11, weight: .medium),
        .foregroundColor: NSColor(red: 0.66, green: 0.73, blue: 0.84, alpha: 1.0),
        .paragraphStyle: centerStyle
    ]
    ("100% Offline & Private   •   Universal Apple Silicon & Intel   •   Signed & Verified Release" as NSString).draw(
        in: NSRect(x: 38, y: 380, width: width - 76, height: 16),
        withAttributes: featureAttrs
    )

    let footerAttrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 9.5, weight: .regular),
        .foregroundColor: NSColor(white: 0.46, alpha: 1.0),
        .paragraphStyle: centerStyle
    ]
    ("EmDoc Enterprise PDF Workstation v2.0 • MIT Permissive" as NSString).draw(
        in: NSRect(x: 38, y: 398, width: width - 76, height: 14),
        withAttributes: footerAttrs
    )

    image.unlockFocus()

    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: Int(width * scale),
        pixelsHigh: Int(height * scale),
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!
    rep.size = NSSize(width: width, height: height)

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    image.draw(in: NSRect(x: 0, y: 0, width: width, height: height))
    NSGraphicsContext.restoreGraphicsState()

    guard let pngData = rep.representation(using: .png, properties: [:]) else {
        fatalError("Failed to encode PNG data")
    }
    return pngData
}

let outputPath = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "background.png"
let outputUrl = URL(fileURLWithPath: outputPath)
let baseDir = outputUrl.deletingLastPathComponent()
let png1xUrl = baseDir.appendingPathComponent("dmg_bg_1x.png")
let png2xUrl = baseDir.appendingPathComponent("dmg_bg_2x.png")

try renderInstallerArtwork(scale: 1.0).write(to: png1xUrl)
try renderInstallerArtwork(scale: 2.0).write(to: png2xUrl)
try renderInstallerArtwork(scale: 1.0).write(to: outputUrl)

print("Generated @1x (\(png1xUrl.path)) and @2x (\(png2xUrl.path)) installer backgrounds.")

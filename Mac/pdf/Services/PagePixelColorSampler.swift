import AppKit
import CoreGraphics
import Foundation

public struct SampledBlockColors: Sendable {
    public let backgroundColor: NSColor
    public let backgroundHex: String
    public let inkColor: NSColor
    public let inkHex: String
    public let isDarkBackground: Bool

    public init(
        backgroundColor: NSColor,
        backgroundHex: String,
        inkColor: NSColor,
        inkHex: String,
        isDarkBackground: Bool
    ) {
        self.backgroundColor = backgroundColor
        self.backgroundHex = backgroundHex
        self.inkColor = inkColor
        self.inkHex = inkHex
        self.isDarkBackground = isDarkBackground
    }
}

public final class PagePixelColorSampler: @unchecked Sendable {
    public static let shared = PagePixelColorSampler()

    private init() {}

    /// Samples both the background paper tint and the foreground ink color for a text block.
    public func sampleColors(
        for rect: CGRect,
        in image: CGImage,
        pageSize: CGSize
    ) -> SampledBlockColors {
        let imgW = image.width
        let imgH = image.height
        guard imgW > 0, imgH > 0, pageSize.width > 0, pageSize.height > 0 else {
            return defaultWhiteColors()
        }

        // Convert PDF coordinates (origin bottom-left) to CGImage pixel coordinates (origin top-left)
        let scaleX = CGFloat(imgW) / pageSize.width
        let scaleY = CGFloat(imgH) / pageSize.height

        let pxX = Int(max(0, rect.origin.x * scaleX))
        let pxY = Int(max(0, (pageSize.height - (rect.origin.y + rect.size.height)) * scaleY))
        let pxW = Int(min(CGFloat(imgW - pxX), max(2.0, rect.size.width * scaleX)))
        let pxH = Int(min(CGFloat(imgH - pxY), max(2.0, rect.size.height * scaleY)))

        guard let dataProvider = image.dataProvider,
              let data = dataProvider.data,
              let ptr = CFDataGetBytePtr(data) else {
            return defaultWhiteColors()
        }

        let bytesPerRow = image.bytesPerRow
        let bytesPerPixel = max(4, image.bitsPerPixel / 8)

        // Helper to safely read RGBA at pixel coordinate
        func pixelAt(_ x: Int, _ y: Int) -> (r: CGFloat, g: CGFloat, b: CGFloat)? {
            guard x >= 0, x < imgW, y >= 0, y < imgH else { return nil }
            let offset = y * bytesPerRow + x * bytesPerPixel
            let r = CGFloat(ptr[offset]) / 255.0
            let g = CGFloat(ptr[offset + 1]) / 255.0
            let b = CGFloat(ptr[offset + 2]) / 255.0
            return (r, g, b)
        }

        // 1. Sample Background Color from perimeter around the text bounding box
        var bgR: [CGFloat] = []
        var bgG: [CGFloat] = []
        var bgB: [CGFloat] = []

        let margin = 3
        // Top perimeter
        let topY = max(0, pxY - margin)
        // Bottom perimeter
        let bottomY = min(imgH - 1, pxY + pxH + margin)
        // Left perimeter
        let leftX = max(0, pxX - margin)
        // Right perimeter
        let rightX = min(imgW - 1, pxX + pxW + margin)

        for step in 0...8 {
            let frac = CGFloat(step) / 8.0
            let curX = Int(CGFloat(pxX) + frac * CGFloat(pxW))
            if let pTop = pixelAt(curX, topY) {
                bgR.append(pTop.r); bgG.append(pTop.g); bgB.append(pTop.b)
            }
            if let pBot = pixelAt(curX, bottomY) {
                bgR.append(pBot.r); bgG.append(pBot.g); bgB.append(pBot.b)
            }

            let curY = Int(CGFloat(pxY) + frac * CGFloat(pxH))
            if let pLeft = pixelAt(leftX, curY) {
                bgR.append(pLeft.r); bgG.append(pLeft.g); bgB.append(pLeft.b)
            }
            if let pRight = pixelAt(rightX, curY) {
                bgR.append(pRight.r); bgG.append(pRight.g); bgB.append(pRight.b)
            }
        }

        let avgBgR = bgR.isEmpty ? 1.0 : bgR.reduce(0, +) / CGFloat(bgR.count)
        let avgBgG = bgG.isEmpty ? 1.0 : bgG.reduce(0, +) / CGFloat(bgG.count)
        let avgBgB = bgB.isEmpty ? 1.0 : bgB.reduce(0, +) / CGFloat(bgB.count)

        let bgLuma = 0.299 * avgBgR + 0.587 * avgBgG + 0.114 * avgBgB
        let isDark = bgLuma < 0.5

        let finalBgColor = NSColor(red: avgBgR, green: avgBgG, blue: avgBgB, alpha: 1.0)
        let finalBgHex = hexString(r: avgBgR, g: avgBgG, b: avgBgB)

        // 2. Sample Ink Color (contrast against background inside bounding box)
        var inkR: [CGFloat] = []
        var inkG: [CGFloat] = []
        var inkB: [CGFloat] = []

        let stepX = max(1, pxW / 16)
        let stepY = max(1, pxH / 8)

        for y in stride(from: pxY, to: pxY + pxH, by: stepY) {
            for x in stride(from: pxX, to: pxX + pxW, by: stepX) {
                if let p = pixelAt(x, y) {
                    let diffR = abs(p.r - avgBgR)
                    let diffG = abs(p.g - avgBgG)
                    let diffB = abs(p.b - avgBgB)
                    let dist = (diffR + diffG + diffB) / 3.0

                    // If pixel significantly contrasts with background, it's ink/text!
                    if dist > 0.15 {
                        inkR.append(p.r)
                        inkG.append(p.g)
                        inkB.append(p.b)
                    }
                }
            }
        }

        let finalInkR: CGFloat
        let finalInkG: CGFloat
        let finalInkB: CGFloat

        if !inkR.isEmpty {
            // Sort by luminance to find darkest/strongest ink
            finalInkR = inkR.reduce(0, +) / CGFloat(inkR.count)
            finalInkG = inkG.reduce(0, +) / CGFloat(inkG.count)
            finalInkB = inkB.reduce(0, +) / CGFloat(inkB.count)
        } else {
            // Fallback: high contrast against background
            if isDark {
                finalInkR = 1.0; finalInkG = 1.0; finalInkB = 1.0
            } else {
                finalInkR = 0.05; finalInkG = 0.05; finalInkB = 0.05
            }
        }

        let finalInkColor = NSColor(red: finalInkR, green: finalInkG, blue: finalInkB, alpha: 1.0)
        let finalInkHex = hexString(r: finalInkR, g: finalInkG, b: finalInkB)

        return SampledBlockColors(
            backgroundColor: finalBgColor,
            backgroundHex: finalBgHex,
            inkColor: finalInkColor,
            inkHex: finalInkHex,
            isDarkBackground: isDark
        )
    }

    private func hexString(r: CGFloat, g: CGFloat, b: CGFloat) -> String {
        let ri = Int(round(min(1.0, max(0.0, r)) * 255.0))
        let gi = Int(round(min(1.0, max(0.0, g)) * 255.0))
        let bi = Int(round(min(1.0, max(0.0, b)) * 255.0))
        return String(format: "#%02X%02X%02X", ri, gi, bi)
    }

    private func defaultWhiteColors() -> SampledBlockColors {
        return SampledBlockColors(
            backgroundColor: .white,
            backgroundHex: "#FFFFFF",
            inkColor: .black,
            inkHex: "#000000",
            isDarkBackground: false
        )
    }
}

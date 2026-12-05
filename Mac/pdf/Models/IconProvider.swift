import SwiftUI
import AppKit

/// Unified icon rendering component supporting custom downloaded SVG/PNGs with Apple SF Symbol fallback
public struct AppIconView: View {
    public let name: String
    public let sfSymbol: String
    public var size: CGFloat = 18
    public var color: Color = .primary
    public var renderingMode: SymbolRenderingMode? = nil

    public init(
        name: String,
        sfSymbol: String,
        size: CGFloat = 18,
        color: Color = .primary,
        renderingMode: SymbolRenderingMode? = nil
    ) {
        self.name = name
        self.sfSymbol = sfSymbol
        self.size = size
        self.color = color
        self.renderingMode = renderingMode
    }

    public var body: some View {
        Group {
            if let customImg = loadCustomImage(name: name) {
                Image(platformImage: customImg)
                    .resizable()
                    .scaledToFit()
                    .frame(width: size, height: size)
            } else {
                let baseImg = Image(systemName: sfSymbol)
                    .resizable()
                    .scaledToFit()
                    .frame(width: size, height: size)

                if let mode = renderingMode {
                    baseImg
                        .symbolRenderingMode(mode)
                        .foregroundColor(color)
                } else {
                    baseImg
                        .foregroundColor(color)
                }
            }
        }
    }

    private func loadCustomImage(name: String) -> PlatformImage? {
        // 1. Check in App Bundle resources
        if let bundleImg = Bundle.main.image(forResource: name) {
            return bundleImg
        }

        // 2. Check in application bundle resource directory
        let extensions = ["svg", "png", "pdf", "jpg"]
        let searchPaths = [
            Bundle.main.resourcePath.map { "\($0)/Icons" }
        ].compactMap { $0 }

        for dir in searchPaths {
            for ext in extensions {
                let filePath = "\(dir)/\(name).\(ext)"
                if FileManager.default.fileExists(atPath: filePath) {
                    if let img = NSImage(contentsOfFile: filePath) {
                        return img
                    }
                }
            }
        }

        return nil
    }
}

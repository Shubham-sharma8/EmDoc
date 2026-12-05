import AppKit
import Foundation
import NaturalLanguage
import Vision

public struct OcrBlockResult: Identifiable, Sendable {
    public let id: String
    public let rect: CGRect
    public let text: String
    public let confidence: Float
    public let detectedLanguage: String
    public let estimatedFontSize: Double
    public let estimatedFontName: String
    public let isBold: Bool
    public let isItalic: Bool
    public let isHandwritten: Bool
    public let textColorHex: String
    public let backgroundColorHex: String

    public init(
        id: String,
        rect: CGRect,
        text: String,
        confidence: Float,
        detectedLanguage: String,
        estimatedFontSize: Double,
        estimatedFontName: String,
        isBold: Bool = false,
        isItalic: Bool = false,
        isHandwritten: Bool = false,
        textColorHex: String = "#000000",
        backgroundColorHex: String = "#FFFFFF"
    ) {
        self.id = id
        self.rect = rect
        self.text = text
        self.confidence = confidence
        self.detectedLanguage = detectedLanguage
        self.estimatedFontSize = estimatedFontSize
        self.estimatedFontName = estimatedFontName
        self.isBold = isBold
        self.isItalic = isItalic
        self.isHandwritten = isHandwritten
        self.textColorHex = textColorHex
        self.backgroundColorHex = backgroundColorHex
    }
}

public final class OfflinePdfOcrEngine: @unchecked Sendable {
    public static let shared = OfflinePdfOcrEngine()

    private init() {}

    /// Performs high-accuracy offline Neural Engine text recognition on a rendered CGImage of a PDF page,
    /// detecting both printed typography and handwriting, with automatic ink and background color sampling.
    public func recognizePage(
        image: CGImage,
        pageSize: CGSize,
        pageIndex: Int
    ) async -> [OcrBlockResult] {
        return await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let requestHandler = VNImageRequestHandler(cgImage: image, options: [:])

                let request = VNRecognizeTextRequest { (request, error) in
                    guard error == nil, let observations = request.results as? [VNRecognizedTextObservation] else {
                        continuation.resume(returning: [])
                        return
                    }

                    // Determine stable dominant language across the page
                    let allPageText = observations.compactMap { $0.topCandidates(1).first?.string }.joined(separator: " ")
                    let pageLangRecognizer = NLLanguageRecognizer()
                    pageLangRecognizer.processString(allPageText)
                    let pageDominantLang = pageLangRecognizer.dominantLanguage?.rawValue ?? "en"
                    let pageLanguageName = Locale.current.localizedString(forIdentifier: pageDominantLang) ?? "English"

                    var results: [OcrBlockResult] = []

                    for (idx, observation) in observations.enumerated() {
                        guard let topCandidate = observation.topCandidates(1).first else { continue }

                        let candidateString = topCandidate.string.trimmingCharacters(in: .whitespacesAndNewlines)
                        if candidateString.isEmpty { continue }

                        let confidence = topCandidate.confidence

                        // Vision coordinates are normalized [0..1] with origin bottom-left
                        let vBox = observation.boundingBox
                        let pdfX = vBox.origin.x * pageSize.width
                        let pdfY = vBox.origin.y * pageSize.height
                        let pdfWidth = max(24.0, vBox.size.width * pageSize.width)
                        let pdfHeight = max(12.0, vBox.size.height * pageSize.height)
                        let blockRect = CGRect(x: pdfX, y: pdfY, width: pdfWidth, height: pdfHeight)

                        // Sample actual ink color and background paper tint from page bitmap
                        let colors = PagePixelColorSampler.shared.sampleColors(
                            for: blockRect,
                            in: image,
                            pageSize: pageSize
                        )

                        // Estimate font size based on bounding box height
                        let estimatedSize = max(9.0, Double(pdfHeight) * 0.78)
                        let isLikelyBold = estimatedSize >= 18.0 || candidateString.uppercased() == candidateString

                        // Detect handwriting heuristics (confidence patterns or character variances)
                        // In Apple Vision, lower confidence on clear text or specific bounding aspect often correlates with handwriting
                        let isLikelyHandwritten = confidence < 0.85 && candidateString.count > 3

                        let fontName: String
                        if isLikelyHandwritten {
                            fontName = "Zapfino"
                        } else if isLikelyBold {
                            fontName = "Helvetica-Bold"
                        } else {
                            fontName = "Helvetica"
                        }

                        let block = OcrBlockResult(
                            id: "ocr_p\(pageIndex)_\(idx)",
                            rect: blockRect,
                            text: candidateString,
                            confidence: confidence,
                            detectedLanguage: pageLanguageName,
                            estimatedFontSize: estimatedSize,
                            estimatedFontName: fontName,
                            isBold: isLikelyBold,
                            isItalic: false,
                            isHandwritten: isLikelyHandwritten,
                            textColorHex: colors.inkHex,
                            backgroundColorHex: colors.backgroundHex
                        )
                        results.append(block)
                    }

                    continuation.resume(returning: results)
                }

                request.recognitionLevel = .accurate
                request.usesLanguageCorrection = true
                if #available(macOS 13.0, *) {
                    request.automaticallyDetectsLanguage = true
                }
                request.recognitionLanguages = [
                    "en-US", "de-DE", "fr-FR", "es-ES", "it-IT", "pt-BR", "zh-Hans", "ja-JP"
                ]

                do {
                    try requestHandler.perform([request])
                } catch {
                    print("Offline OCR request failed: \(error)")
                    continuation.resume(returning: [])
                }
            }
        }
    }
}

import Foundation
@preconcurrency import Vision
import AppKit

enum OCRError: LocalizedError {
    case imageConversionFailed
    case recognitionFailed(String)
    case noTextFound

    var errorDescription: String? {
        switch self {
        case .imageConversionFailed:   return "图片格式无法识别,请尝试其他图片"
        case .recognitionFailed(let m): return "OCR 识别失败:\(m)"
        case .noTextFound:             return "未识别到任何文字"
        }
    }
}

enum OCRService {
    /// 识别 NSImage 中的文字
    static func recognize(image: NSImage, languages: [String]) async throws -> String {
        guard let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            throw OCRError.imageConversionFailed
        }
        return try await recognize(cgImage: cgImage, languages: languages)
    }

    static func recognize(cgImage: CGImage, languages: [String]) async throws -> String {
        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<String, Error>) in
            let request = VNRecognizeTextRequest { request, error in
                if let error = error {
                    cont.resume(throwing: OCRError.recognitionFailed(error.localizedDescription))
                    return
                }
                guard let observations = request.results as? [VNRecognizedTextObservation],
                      !observations.isEmpty else {
                    cont.resume(throwing: OCRError.noTextFound)
                    return
                }

                let lines = observations.compactMap { obs -> String? in
                    obs.topCandidates(1).first?.string
                }
                let text = lines.joined(separator: "\n")
                if text.isEmpty {
                    cont.resume(throwing: OCRError.noTextFound)
                } else {
                    cont.resume(returning: text)
                }
            }
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            if !languages.isEmpty {
                request.recognitionLanguages = languages
            }

            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            DispatchQueue.global(qos: .userInitiated).async {
                do {
                    try handler.perform([request])
                } catch {
                    cont.resume(throwing: OCRError.recognitionFailed(error.localizedDescription))
                }
            }
        }
    }

    /// 当前系统支持的识别语言代码
    static func supportedLanguages() -> [String] {
        let req = VNRecognizeTextRequest()
        req.recognitionLevel = .accurate
        return (try? req.supportedRecognitionLanguages()) ?? []
    }
}

import Foundation
import NaturalLanguage

/// 简单语种判断:用于自动决定翻译方向
enum LanguageDetector {
    /// 返回 (sourceCode, targetCode),用于 systemPrompt 提示。
    /// 规则:中文 → 英文,其他(英/日/韩/法…) → 中文。
    static func autoDirection(for text: String) -> (source: String, target: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return ("auto", "zh-Hans") }

        // 1. 先用字符比例做快速判断,避免 NaturalLanguage 把短词识别错
        let scalars = trimmed.unicodeScalars
        var hanCount = 0
        var latinLetterCount = 0
        for s in scalars {
            if isHan(s) { hanCount += 1 }
            else if isLatinLetter(s) { latinLetterCount += 1 }
        }
        let totalCJKOrLatin = hanCount + latinLetterCount
        if totalCJKOrLatin > 0 {
            // 中文字符占比 >= 30% 视为中文文本
            if Double(hanCount) / Double(totalCJKOrLatin) >= 0.3 {
                return ("zh-Hans", "en")
            }
            if latinLetterCount > 0 && hanCount == 0 {
                return ("en", "zh-Hans")
            }
        }

        // 2. 用 NaturalLanguage 兜底
        let recognizer = NLLanguageRecognizer()
        recognizer.processString(trimmed)
        guard let lang = recognizer.dominantLanguage else {
            return ("auto", "zh-Hans")
        }

        switch lang {
        case .simplifiedChinese, .traditionalChinese:
            return ("zh-Hans", "en")
        default:
            return (lang.rawValue, "zh-Hans")
        }
    }

    private static func isHan(_ s: Unicode.Scalar) -> Bool {
        switch s.value {
        case 0x4E00...0x9FFF,   // CJK Unified Ideographs
             0x3400...0x4DBF,   // CJK Extension A
             0x20000...0x2A6DF, // Extension B
             0xF900...0xFAFF:   // Compatibility
            return true
        default:
            return false
        }
    }

    private static func isLatinLetter(_ s: Unicode.Scalar) -> Bool {
        (s.value >= 0x41 && s.value <= 0x5A) || (s.value >= 0x61 && s.value <= 0x7A)
    }
}

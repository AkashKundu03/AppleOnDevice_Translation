import Foundation
import NaturalLanguage
import Translation

struct TranslationResult {
    let text: String
    let resolvedSourceUI: String
}

enum TranslationServiceError: LocalizedError {
    case sameLanguage
    case packUnavailable(String)
    case detectionFailed(String)
    case translateFailed(String)
    case unsupportedSource
    case unsupportedTarget
    
    var errorDescription: String? {
        switch self {
        case .sameLanguage:                 return "Source and target languages are the same."
        case .packUnavailable(let pair):    return "Translation pack for \(pair) is not available on this device yet."
        case .detectionFailed(let msg):     return msg
        case .translateFailed(let msg):     return msg
        case .unsupportedSource:            return "The detected source language isn’t supported."
        case .unsupportedTarget:            return "The selected target language isn’t supported."
        }
    }
}

final class TranslatorService {
    
    func translate(
        text: String,
        from fromUI: String,
        to toUI: String,
        completion: @escaping (Result<TranslationResult, Error>) -> Void
    ) {
        Task.detached(priority: .userInitiated) {
            do {
                let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty else {
                    throw TranslationServiceError.translateFailed("There's nothing to translate.")
                }
                
                // Resolve source (auto-detect if needed)
                let (srcTag, srcUI) = try await self.resolveSourceLanguage(
                    userPickedUIName: fromUI,
                    text: trimmed
                )
                
                // Resolve target
                guard let tgtTag = LanguageMaps.tag(forDisplay: toUI),
                      LanguageMaps.isSupported(tag: tgtTag) else {
                    throw TranslationServiceError.unsupportedTarget
                }
                
                // Prevent same-language
                if srcTag == tgtTag { throw TranslationServiceError.sameLanguage }
                
                // Build Locale.Language values
                let source = Locale.Language(identifier: srcTag)
                let target = Locale.Language(identifier: tgtTag)
                
                // Your SDK exposes this initializer:
                let session = TranslationSession(installedSource: source, target: target)
                
                // Ask the system to fetch/validate models if needed
                do {
                    try await session.prepareTranslation()
                } catch {
                    // If this hits with Code=16 (no-cellular download allowed), surface a helpful message
                    let pair = "\(srcTag) → \(tgtTag)"
                    throw TranslationServiceError.packUnavailable(pair)
                }
                
                // Translate
                let result = try await session.translate(trimmed)
                completion(.success(.init(text: result.targetText, resolvedSourceUI: srcUI)))
                
            } catch let e as TranslationServiceError {
                completion(.failure(e))
            } catch {
                completion(.failure(TranslationServiceError.translateFailed(error.localizedDescription)))
            }
        }
    }
    
    func identifySourceUI(for text: String, completion: @escaping (String) -> Void) {
        Task.detached(priority: .userInitiated) {
            do {
                let code = try await Self.detectLanguageCode(for: text)
                if let ui = LanguageMaps.display(forTag: code) {
                    completion(ui)
                } else {
                    completion("Unsupported")
                }
            } catch {
                completion("Auto-detect")
            }
        }
    }
    
    // MARK: - Helpers
    
    private func resolveSourceLanguage(
        userPickedUIName: String,
        text: String
    ) async throws -> (code: String, uiName: String) {
        if userPickedUIName != "Auto-detect",
           let code = LanguageMaps.tag(forDisplay: userPickedUIName),
           LanguageMaps.isSupported(tag: code) {
            return (code, userPickedUIName)
        }
        let detectedCode = try await Self.detectLanguageCode(for: text)
        guard LanguageMaps.isSupported(tag: detectedCode),
              let detectedUI = LanguageMaps.display(forTag: detectedCode) else {
            throw TranslationServiceError.unsupportedSource
        }
        return (detectedCode, detectedUI)
    }
    
    private static func detectLanguageCode(for text: String) async throws -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw TranslationServiceError.detectionFailed("Could not detect language.")
        }
        
        // Avoid flaky auto-detect on very short strings
        let collapsed = trimmed.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
        if collapsed.count < 12 { return "en" }
        
        let recognizer = NLLanguageRecognizer()
        recognizer.processString(trimmed)
        
        guard let (lang, confidence) = recognizer.languageHypotheses(withMaximum: 1).first,
              confidence > 0.35 else {
            throw TranslationServiceError.detectionFailed("Could not detect language confidently.")
        }
        
        return lang.rawValue
    }
}

import Foundation
import Translation

enum Languages {
    // Identificadores completos: "pt" e "en" podem não casar com o pacote instalado.
    static let source = Locale.Language(identifier: "pt-BR")
    static let target = Locale.Language(identifier: "en-US")

    static func statusText() async -> String {
        switch await LanguageAvailability().status(from: source, to: target) {
        case .installed: "instalados"
        case .supported: "não baixados"
        case .unsupported: "par não suportado"
        @unknown default: "situação desconhecida"
        }
    }
}

/// O mesmo teste roda no app e no teclado, para separar um problema da extensão de um do aparelho.
enum TranslationProbe {
    static func translate(_ text: String) async throws -> String {
        let session = TranslationSession(installedSource: Languages.source, target: Languages.target)
        return try await session.translate(text).targetText
    }

    /// `NSError.code` é sempre 1 para `TranslationError`, então o caso precisa ser identificado aqui.
    static func describe(_ error: any Error) -> String {
        switch error {
        case TranslationError.notInstalled: return "notInstalled"
        case TranslationError.nothingToTranslate: return "nothingToTranslate"
        case TranslationError.unableToIdentifyLanguage: return "unableToIdentifyLanguage"
        case TranslationError.unsupportedSourceLanguage: return "unsupportedSourceLanguage"
        case TranslationError.unsupportedTargetLanguage: return "unsupportedTargetLanguage"
        case TranslationError.unsupportedLanguagePairing: return "unsupportedLanguagePairing"
        case TranslationError.alreadyCancelled: return "alreadyCancelled"
        case TranslationError.internalError: return "internalError"
        case is CancellationError: return "cancelado"
        default:
            let nsError = error as NSError
            let reason = (error as? any LocalizedError)?.failureReason ?? error.localizedDescription
            return "\(nsError.domain) \(nsError.code): \(reason)"
        }
    }
}

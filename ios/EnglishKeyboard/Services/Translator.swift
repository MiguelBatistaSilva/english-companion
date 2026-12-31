import Foundation
import Translation

/// Traduz no aparelho reaproveitando a sessão, que é cara de criar.
@MainActor
final class Translator {
    private var session: TranslationSession?

    func translate(_ text: String) async throws -> String {
        let session = session ?? TranslationSession(
            installedSource: Languages.source, target: Languages.target
        )
        self.session = session
        do {
            return try await session.translate(text).targetText
        } catch {
            // Uma sessão com erro pode não se recuperar; a próxima tentativa cria outra.
            self.session = nil
            throw error
        }
    }
}

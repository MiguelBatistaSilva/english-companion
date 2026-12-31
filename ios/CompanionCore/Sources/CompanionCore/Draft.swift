/// Rascunho da mensagem antes do cursor.
///
/// Alguns apps, como o WhatsApp, entregam ao teclado só a última frase. O rascunho guarda o que
/// foi digitado aqui e usa o contexto do iOS para confirmar que o texto ainda é o mesmo.
/// Fica só na memória e deve ser zerado quando o teclado sai da tela.
public struct Draft: Equatable, Sendable {
    public static let maximumLength = 500

    /// Trecho em português que pode ser trocado pela tradução.
    public struct Pending: Equatable, Sendable {
        public let source: String
        /// Caracteres a apagar antes do cursor, incluindo os espaços no fim.
        public let deleteCount: Int
        public let trailingSpace: String
    }

    public private(set) var text = ""
    /// Início do texto que já foi trocado por inglês e não deve ser traduzido de novo.
    private var translatedCount = 0

    public init() {}

    public mutating func reset() {
        self = Draft()
    }

    public mutating func insert(_ newText: String) {
        text += newText
    }

    public mutating func deleteBackward() {
        guard !text.isEmpty else { return }
        text.removeLast()
        translatedCount = min(translatedCount, text.count)
    }

    /// Confere o rascunho com o que o iOS mostra. Chame só depois de uma pausa na digitação:
    /// durante a digitação rápida o contexto do iOS chega atrasado.
    public mutating func reconcile(contextBefore: String?, hasText: Bool) {
        guard hasText else { return reset() }
        let context = contextBefore ?? ""
        if context.isEmpty {
            // Depois de uma quebra de linha o iOS pode não informar contexto algum.
            if text.last?.isWhitespace != true { reset() }
        } else if text.hasSuffix(context) {
            return
        } else if context.hasSuffix(text) {
            if translatedCount > 0 { translatedCount += context.count - text.count }
            text = context
        } else {
            reset()
            text = context
        }
    }

    public var pending: Pending? {
        let candidate = text.dropFirst(translatedCount).drop(while: \.isWhitespace)
        guard let last = candidate.lastIndex(where: { !$0.isWhitespace }) else { return nil }
        let source = candidate[...last]
        guard source.contains(where: \.isLetter), source.count <= Self.maximumLength else { return nil }
        return Pending(
            source: String(source),
            deleteCount: candidate.count,
            trailingSpace: String(candidate[candidate.index(after: last)...])
        )
    }

    public var isTooLong: Bool {
        text.count - translatedCount > Self.maximumLength
    }

    /// Registra a troca do trecho pendente. Devolve o texto a inserir no campo.
    public mutating func replace(_ pending: Pending, with translation: String) -> String {
        let inserted = translation + pending.trailingSpace
        text.removeLast(min(pending.deleteCount, text.count))
        text += inserted
        translatedCount = text.count
        return inserted
    }
}

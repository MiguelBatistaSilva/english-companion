/// Mensagem que está sendo escrita, com a posição do cursor.
///
/// Alguns apps, como o WhatsApp, entregam ao teclado só a frase onde está o cursor. O rascunho
/// guarda a mensagem inteira e usa esse trecho para confirmar o texto e localizar o cursor.
/// Fica só na memória e deve ser zerado quando o teclado sai da tela.
public struct Draft: Equatable, Sendable {
    public static let maximumLength = 500

    /// Trecho em português que pode ser trocado pela tradução.
    public struct Pending: Equatable, Sendable {
        public let source: String
        /// Caracteres a apagar com o cursor no fim da mensagem, incluindo os espaços finais.
        public let deleteCount: Int
        public let trailingSpace: String
    }

    /// Como desfazer a última troca, com o cursor no fim da mensagem.
    public struct Reversal: Equatable, Sendable {
        public let translation: String
        public let deleteCount: Int
        /// Português original, mais o que foi digitado depois da troca.
        public let insertion: String
    }

    private struct Replacement: Equatable, Sendable {
        var start: Int
        let original: String
        let translation: String
    }

    public enum Match: Equatable, Sendable {
        /// O rascunho corresponde à mensagem inteira.
        case complete
        /// Há texto que não passou por este teclado; convém ler a mensagem com `MessageReader`.
        case partial
    }

    public private(set) var before = ""
    public private(set) var after = ""
    /// Início do texto que já foi trocado por inglês e não deve ser traduzido de novo.
    private var translatedCount = 0
    private var lastReplacement: Replacement?
    private var isUncertain = false

    public var text: String { before + after }

    public init() {}

    public mutating func reset() {
        self = Draft()
    }

    /// O texto mudou de um jeito que o teclado não acompanha, como ao substituir uma seleção.
    public mutating func markUncertain() {
        isUncertain = true
    }

    public mutating func insert(_ newText: String) {
        if before.count < translatedCount { translatedCount += newText.count }
        before += newText
    }

    public mutating func deleteBackward(_ count: Int = 1) {
        for _ in 0..<min(count, before.count) {
            if before.count <= translatedCount { translatedCount -= 1 }
            before.removeLast()
        }
    }

    public mutating func moveToEnd() {
        before += after
        after = ""
    }

    /// Substitui o rascunho pela mensagem lida diretamente do campo.
    public mutating func adopt(before newBefore: String, after newAfter: String) {
        let newText = newBefore + newAfter
        if translatedCount > 0, newText.hasSuffix(text) {
            let added = newText.count - text.count
            translatedCount += added
            lastReplacement?.start += added
        } else {
            translatedCount = 0
            lastReplacement = nil
        }
        before = newBefore
        after = newAfter
        isUncertain = false
    }

    /// Confere o rascunho com o que o iOS mostra. Chame só depois de uma pausa na digitação:
    /// durante a digitação rápida o contexto do iOS chega atrasado.
    public mutating func reconcile(
        contextBefore: String?, contextAfter: String?, hasText: Bool
    ) -> Match {
        guard hasText else {
            reset()
            return .complete
        }
        let contextBefore = contextBefore ?? ""
        let contextAfter = contextAfter ?? ""
        if !isUncertain, !text.isEmpty,
           let position = cursorPosition(before: contextBefore, after: contextAfter) {
            let full = text
            before = String(full.prefix(position))
            after = String(full.dropFirst(position))
            return .complete
        }
        adopt(before: contextBefore, after: contextAfter)
        return .partial
    }

    /// Posição compatível com o contexto mais próxima de onde o cursor estava.
    private func cursorPosition(before contextBefore: String, after contextAfter: String) -> Int? {
        let full = Array(text)
        let left = Array(contextBefore)
        let right = Array(contextAfter)
        guard left.count + right.count <= full.count else { return nil }
        return (left.count...(full.count - right.count))
            .filter { position in
                full[(position - left.count)..<position].elementsEqual(left)
                    && full[position..<(position + right.count)].elementsEqual(right)
            }
            .min { abs($0 - before.count) < abs($1 - before.count) }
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

    /// O cursor está dentro ou logo depois do inglês inserido.
    public var isInsideTranslation: Bool {
        translatedCount > 0 && before.count <= translatedCount
    }

    /// Disponível enquanto a tradução estiver intacta e só houver espaços, quebras de linha ou
    /// pontuação depois dela.
    public var reversal: Reversal? {
        guard let last = lastReplacement else { return nil }
        let tail = text.dropFirst(last.start)
        guard tail.hasPrefix(last.translation) else { return nil }
        let rest = tail.dropFirst(last.translation.count)
        guard !rest.contains(where: \.isLetter) else { return nil }
        return Reversal(
            translation: last.translation, deleteCount: tail.count, insertion: last.original + rest
        )
    }

    /// Registra o desfazer, com o cursor no fim. O português volta a ser traduzível.
    public mutating func revert(_ reversal: Reversal) {
        moveToEnd()
        before.removeLast(min(reversal.deleteCount, before.count))
        translatedCount = before.count
        before += reversal.insertion
        lastReplacement = nil
    }

    /// Registra a troca do trecho pendente, com o cursor no fim. Devolve o texto a inserir.
    public mutating func replace(_ pending: Pending, with translation: String) -> String {
        moveToEnd()
        let inserted = translation + pending.trailingSpace
        before.removeLast(min(pending.deleteCount, before.count))
        lastReplacement = Replacement(
            start: before.count, original: pending.source, translation: translation
        )
        before += inserted
        translatedCount = before.count
        return inserted
    }
}

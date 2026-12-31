/// Extrai a frase em que o cursor está, a partir do contexto parcial que o iOS entrega ao teclado.
public enum CurrentSentence {
    public static let maximumLength = 500

    public static func extract(before: String?, after: String?) -> String? {
        let before = before ?? ""
        let after = after ?? ""

        // Pontuação no fim do texto digitado ainda pertence à frase atual ("Tudo bem?|").
        let body = before.lastIndex { !$0.isWhitespace && !isTerminator($0) }
        guard let body else { return clean(String(leadingPart(of: after))) }

        let tail = before[before.index(after: body)...]
        let start = before[..<body].indices.last { index in
            isBoundary(at: index, in: before)
        }
        let head = start.map { before[before.index(after: $0)...] } ?? before[...]

        // Se já há um terminador antes do cursor, o que vem depois é outra frase.
        if tail.contains(where: isTerminator) { return clean(String(head)) }
        return clean(String(head) + String(leadingPart(of: after)))
    }

    private static func isTerminator(_ character: Character) -> Bool {
        ".!?…".contains(character) || character.isNewline
    }

    /// "3.50" e "site.com" não encerram frase: exige espaço depois do sinal.
    private static func isBoundary(at index: String.Index, in text: String) -> Bool {
        guard isTerminator(text[index]) else { return false }
        if text[index].isNewline { return true }
        let next = text.index(after: index)
        return next < text.endIndex && text[next].isWhitespace
    }

    private static func leadingPart(of text: String) -> Substring {
        for index in text.indices where isTerminator(text[index]) {
            if text[index].isNewline { return text[..<index] }
            let next = text.index(after: index)
            if next == text.endIndex || text[next].isWhitespace { return text[...index] }
        }
        return text[...]
    }

    private static func clean(_ text: String) -> String? {
        let start = text.firstIndex { !$0.isWhitespace }
        guard let start, let end = text.lastIndex(where: { !$0.isWhitespace }) else { return nil }
        let trimmed = text[start...end]
        guard trimmed.contains(where: \.isLetter), trimmed.count <= maximumLength else { return nil }
        return String(trimmed)
    }
}

import Foundation

public enum WordCorrection {
    /// Palavra que está sendo digitada, logo antes do cursor.
    public static func currentWord(in text: String) -> String {
        String(text.reversed().prefix { $0.isLetter }.reversed())
    }

    /// Caracteres a apagar para remover a última palavra e os espaços depois dela.
    public static func wordDeletionCount(in text: String) -> Int {
        let reversed = text.reversed()
        let spaces = reversed.prefix { $0.isWhitespace }.count
        let word = reversed.dropFirst(spaces).prefix { !$0.isWhitespace }.count
        return max(spaces + word, 1)
    }

    /// Correção segura para aplicar sozinha: só acrescenta acentos, como "voce" → "você".
    /// Com mais de uma opção ("avó" e "avô"), a escolha fica com o usuário.
    public static func accentFix(for word: String, guesses: [String]) -> String? {
        let candidates = Set(guesses.map { $0.lowercased() }.filter {
            $0 != word.lowercased() && plain($0) == plain(word)
        })
        guard candidates.count == 1, let fix = candidates.first else { return nil }
        return matchingCase(of: word, in: fix)
    }

    public static func matchingCase(of word: String, in replacement: String) -> String {
        if word.count > 1, word == word.uppercased() { return replacement.uppercased() }
        guard word.first?.isUppercase == true else { return replacement }
        return replacement.prefix(1).uppercased() + replacement.dropFirst()
    }

    private static func plain(_ word: String) -> String {
        word.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
    }
}

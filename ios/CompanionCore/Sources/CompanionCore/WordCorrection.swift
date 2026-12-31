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

    /// Correção de um único erro típico de toque, como "obrigdo" → "obrigado". Só vale quando
    /// uma única palavra explica o erro; nos outros casos, a escolha fica com o usuário.
    public static func typoFix(for word: String, guesses: [String], startsSentence: Bool) -> String? {
        guard word.count >= 4 else { return nil }
        // Maiúscula no meio da frase costuma ser nome próprio.
        if word.first?.isUppercase == true, !startsSentence { return nil }
        let typed = Array(plain(word))
        let options = Set(guesses.map { $0.lowercased() }.filter { $0.allSatisfy(\.isLetter) })
        guard !options.contains(where: { plain($0) == plain(word) }) else { return nil }
        let candidates = options.filter { isLikelySlip(typed: typed, intended: Array(plain($0))) }
        guard candidates.count == 1, let fix = candidates.first else { return nil }
        return matchingCase(of: word, in: fix)
    }

    /// Letra que faltou, letra repetida, duas letras trocadas de ordem ou tecla vizinha.
    private static func isLikelySlip(typed: [Character], intended: [Character]) -> Bool {
        let start = zip(typed, intended).prefix { $0 == $1 }.count
        let typedRest = typed[start...]
        let intendedRest = intended[start...]
        switch typed.count - intended.count {
        case -1:
            return typedRest.elementsEqual(intendedRest.dropFirst())
        case 1:
            return start > 0 && typedRest.first == typed[start - 1]
                && typedRest.dropFirst().elementsEqual(intendedRest)
        case 0:
            guard let wrong = typedRest.first, let right = intendedRest.first else { return false }
            if typedRest.dropFirst().elementsEqual(intendedRest.dropFirst()) {
                return areNeighbors(wrong, right)
            }
            return typedRest.count > 1 && typedRest.dropFirst().first == right
                && intendedRest.dropFirst().first == wrong
                && typedRest.dropFirst(2).elementsEqual(intendedRest.dropFirst(2))
        default:
            return false
        }
    }

    private static let keyPositions: [Character: (x: Double, y: Int)] = {
        var positions: [Character: (x: Double, y: Int)] = [:]
        for (y, row) in [("qwertyuiop", 0.0), ("asdfghjkl", 0.5), ("zxcvbnm", 1.5)].enumerated() {
            for (x, character) in row.0.enumerated() { positions[character] = (Double(x) + row.1, y) }
        }
        return positions
    }()

    private static func areNeighbors(_ first: Character, _ second: Character) -> Bool {
        guard let a = keyPositions[first], let b = keyPositions[second] else { return false }
        return abs(a.x - b.x) <= 1 && abs(a.y - b.y) <= 1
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

import CompanionCore
import UIKit

/// Ortografia em português com o corretor do próprio iOS. Nada é enviado pela rede.
@MainActor
final class SpellingAssistant {
    private let checker = UITextChecker()
    private let language = UITextChecker.availableLanguages.first { $0 == "pt_BR" }
        ?? UITextChecker.availableLanguages.first { $0.hasPrefix("pt") }

    var isAvailable: Bool { language != nil }

    /// Correções para uma palavra errada ou, se ela estiver certa, formas de completá-la.
    func suggestions(for word: String) -> [String] {
        guard let language, word.count > 1 else { return [] }
        let options = isMisspelled(word)
            ? guesses(for: word)
            : checker.completions(
                forPartialWordRange: range(of: word), in: word, language: language
            ) ?? []
        var seen: Set<String> = [word]
        return options
            .map { WordCorrection.matchingCase(of: word, in: $0) }
            .filter { seen.insert($0).inserted }
            .prefix(3)
            .map(\.self)
    }

    /// Correção aplicada sozinha ao terminar a palavra: acentos que faltam ou um erro de toque claro.
    func automaticFix(for word: String, startsSentence: Bool) -> String? {
        guard word.count > 1, isMisspelled(word) else { return nil }
        let guesses = guesses(for: word)
        return WordCorrection.accentFix(for: word, guesses: guesses)
            ?? WordCorrection.typoFix(for: word, guesses: guesses, startsSentence: startsSentence)
    }

    /// O usuário recusou a correção; não insiste nesta palavra.
    func ignore(_ word: String) {
        checker.ignoreWord(word)
    }

    private func isMisspelled(_ word: String) -> Bool {
        guard let language else { return false }
        return checker.rangeOfMisspelledWord(
            in: word, range: range(of: word), startingAt: 0, wrap: false, language: language
        ).location != NSNotFound
    }

    private func guesses(for word: String) -> [String] {
        guard let language else { return [] }
        return checker.guesses(forWordRange: range(of: word), in: word, language: language) ?? []
    }

    private func range(of word: String) -> NSRange {
        NSRange(location: 0, length: word.utf16.count)
    }
}

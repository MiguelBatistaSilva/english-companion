#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation
import Testing
@testable import CompanionCore

private func typed(_ text: String) -> Draft {
    var draft = Draft()
    for character in text { draft.insert(String(character)) }
    return draft
}

@Suite struct DraftTests {
    @Test func keepsTheWholeMessageWhenTheAppReportsOnlyTheLastSentence() {
        var draft = typed("Dormiu bem? Como vai?")
        #expect(draft.reconcile(contextBefore: "Como vai?", contextAfter: nil, hasText: true) == .complete)
        #expect(draft.pending?.source == "Dormiu bem? Como vai?")
        #expect(draft.pending?.deleteCount == 21)
    }

    /// Relatado no iPhone: quebrar a linha e juntar de novo fazia sumir a segunda frase.
    @Test func joiningLinesKeepsBothSentences() {
        var draft = typed("Dormiu bem?\nComo vai?")
        #expect(draft.reconcile(contextBefore: nil, contextAfter: "Como vai?", hasText: true) == .complete)
        #expect(draft.before == "Dormiu bem?\n")
        draft.deleteBackward()
        draft.insert(" ")
        #expect(draft.reconcile(contextBefore: "Dormiu bem? ", contextAfter: "Como vai?", hasText: true) == .complete)
        #expect(draft.pending?.source == "Dormiu bem? Como vai?")
    }

    @Test func followsTheCursorAndKeepsTheRest() {
        var draft = typed("Dormiu bem? Como vai?")
        #expect(draft.reconcile(contextBefore: "Dormiu", contextAfter: " bem? ", hasText: true) == .complete)
        #expect(draft.after == " bem? Como vai?")
        draft.insert(" mesmo")
        #expect(draft.pending?.source == "Dormiu mesmo bem? Como vai?")
    }

    @Test func choosesTheNearestPositionWhenTextRepeats() {
        var draft = typed("oi oi oi")
        _ = draft.reconcile(contextBefore: "oi", contextAfter: nil, hasText: true)
        #expect(draft.after.isEmpty)
    }

    @Test func reportsTextThatDidNotComeFromThisKeyboard() {
        var draft = Draft()
        #expect(draft.reconcile(contextBefore: "Tudo bem", contextAfter: nil, hasText: true) == .partial)
        #expect(draft.pending?.source == "Tudo bem")
        draft.adopt(before: "Oi. Tudo bem", after: "")
        #expect(draft.reconcile(contextBefore: "Tudo bem", contextAfter: nil, hasText: true) == .complete)
        #expect(draft.pending?.source == "Oi. Tudo bem")
    }

    @Test func replacingASelectionRequiresANewReading() {
        var draft = typed("Oi. Tudo bem")
        draft.markUncertain()
        draft.insert("x")
        #expect(draft.reconcile(contextBefore: "x", contextAfter: nil, hasText: true) == .partial)
    }

    @Test func dropsTheOldMessageAfterSending() {
        var draft = typed("Mensagem antiga")
        #expect(draft.reconcile(contextBefore: nil, contextAfter: nil, hasText: false) == .complete)
        draft.insert("Nova")
        #expect(draft.pending?.source == "Nova")
    }

    @Test func replacementKeepsTrailingSpaceAndIsNotTranslatedAgain() throws {
        var draft = typed("Bom dia ")
        let pending = try #require(draft.pending)
        #expect(pending.deleteCount == 8)
        #expect(draft.replace(pending, with: "Good morning") == "Good morning ")
        #expect(draft.pending == nil)
        for character in "Até logo" { draft.insert(String(character)) }
        _ = draft.reconcile(contextBefore: "Good morning Até logo", contextAfter: nil, hasText: true)
        let next = try #require(draft.pending)
        #expect(next.source == "Até logo")
        #expect(next.deleteCount == 8)
    }

    @Test func replacementCoversTheTextAfterTheCursor() throws {
        var draft = typed("Oi. Tchau")
        _ = draft.reconcile(contextBefore: "Oi", contextAfter: ". ", hasText: true)
        let pending = try #require(draft.pending)
        #expect(pending.deleteCount == 9)
        #expect(draft.replace(pending, with: "Hi. Bye") == "Hi. Bye")
        #expect(draft.text == "Hi. Bye")
    }

    /// Relatado no iPhone: uma quebra de linha depois da troca impedia de desfazer.
    @Test func replacementCanBeUndoneAfterALineBreak() throws {
        var draft = typed("Bom dia ")
        _ = draft.replace(try #require(draft.pending), with: "Good morning")
        draft.insert("\n")
        #expect(draft.reconcile(contextBefore: nil, contextAfter: nil, hasText: true) == .complete)
        let reversal = try #require(draft.reversal)
        #expect(reversal.deleteCount == 14)
        #expect(reversal.insertion == "Bom dia \n")
        draft.revert(reversal)
        #expect(draft.text == "Bom dia \n")
        #expect(draft.pending?.source == "Bom dia")
        #expect(draft.reversal == nil)
    }

    @Test func undoKeepsEarlierTranslationsAndStopsWhenTheTextChanges() throws {
        var draft = typed("Oi")
        _ = draft.replace(try #require(draft.pending), with: "Hi")
        draft.insert("\n")
        for character in "Tchau" { draft.insert(String(character)) }
        #expect(draft.reversal == nil)
        _ = draft.replace(try #require(draft.pending), with: "Bye")
        #expect(draft.isInsideTranslation)
        let reversal = try #require(draft.reversal)
        var edited = draft
        edited.deleteBackward()
        #expect(edited.reversal == nil)
        draft.revert(reversal)
        #expect(draft.text == "Hi\nTchau")
        #expect(draft.pending?.source == "Tchau")
    }

    @Test func editingInsideTheTranslationKeepsItMarked() throws {
        var draft = typed("Oi")
        _ = draft.replace(try #require(draft.pending), with: "Hi")
        _ = draft.reconcile(contextBefore: "H", contextAfter: "i", hasText: true)
        draft.insert("e")
        #expect(draft.pending == nil)
        draft.deleteBackward(10)
        #expect(draft.text == "i")
        #expect(draft.pending == nil)
    }

    @Test func ignoresTextWithoutLettersOrTooLong() {
        #expect(typed("123 456").pending == nil)
        #expect(typed("   ").pending == nil)
        let long = typed(String(repeating: "a", count: Draft.maximumLength + 1))
        #expect(long.pending == nil)
        #expect(long.isTooLong)
    }
}

/// Imita o WhatsApp: informa só a frase do cursor e nada além de uma quebra de linha.
@MainActor
private final class SentenceWindow: TextWindow {
    private let text: [Character]
    private(set) var cursor: Int

    init(_ text: String, cursor: Int? = nil) {
        self.text = Array(text)
        self.cursor = cursor ?? text.count
    }

    private func endsSentence(_ index: Int) -> Bool {
        text[index] == "\n" || (text[index] == " " && index > 0 && ".!?".contains(text[index - 1]))
    }

    var contextBefore: String {
        var start = cursor
        if start > 0, text[start - 1] == "\n" { return "" }
        while start > 0, start == cursor || !endsSentence(start - 1) { start -= 1 }
        return String(text[start..<cursor])
    }

    var contextAfter: String {
        var end = cursor
        while end < text.count, text[end] != "\n" {
            end += 1
            if endsSentence(end - 1) { break }
        }
        return String(text[cursor..<end])
    }

    func moveCursor(by offset: Int) { cursor = min(max(cursor + offset, 0), text.count) }
    func settle() async {}
}

@MainActor
@Suite struct MessageReaderTests {
    @Test(arguments: [
        "Dormiu bem? Como vai?", "Oi", "Primeira linha\nSegunda. Terceira!", "Um. Dois. Três. Quatro.",
    ])
    func readsEverythingFromAnyPositionAndRestoresTheCursor(text: String) async throws {
        for cursor in 0...text.count {
            let window = SentenceWindow(text, cursor: cursor)
            let message = try #require(await MessageReader.read(window))
            #expect(message.before == String(text.prefix(cursor)))
            #expect(message.after == String(text.dropFirst(cursor)))
            #expect(window.cursor == cursor)
        }
    }

    @Test func stopsAtEmojiWithoutLosingTheCursor() async throws {
        let window = SentenceWindow("Oi 😀. Tudo bem?")
        let message = try #require(await MessageReader.read(window))
        #expect(message.before == "Tudo bem?")
        #expect(window.cursor == 15)
    }
}

@Suite struct WordCorrectionTests {
    @Test func findsTheCurrentWord() {
        #expect(WordCorrection.currentWord(in: "Oi, voce") == "voce")
        #expect(WordCorrection.currentWord(in: "Oi ") == "")
    }

    @Test(arguments: [("Oi tudo bem", 3), ("Oi tudo ", 5), ("Oi", 2), ("", 1), ("  ", 2)])
    func countsWordDeletion(text: String, expected: Int) {
        #expect(WordCorrection.wordDeletionCount(in: text) == expected)
    }

    @Test(arguments: [
        ("obrigdo", ["obrigo", "obrigado"], "obrigado"),
        ("trabahlo", ["trabalho"], "trabalho"),
        ("mensagwm", ["mensagem"], "mensagem"),
        ("cassaa", ["cassa"], "cassa"),
        ("Amnhã", ["amanhã"], "Amanhã"),
    ])
    func fixesASingleSlip(word: String, guesses: [String], expected: String) {
        #expect(WordCorrection.typoFix(for: word, guesses: guesses, startsSentence: true) == expected)
    }

    @Test(arguments: [
        ("galo", ["gato", "galho", "galão"]),
        ("blza", ["beleza"]),
        ("vlw", ["vale"]),
        ("kkkk", ["cacique"]),
        ("fala", ["falá", "falta"]),
        ("derrepente", ["de repente"]),
    ])
    func leavesDoubtfulWordsAlone(word: String, guesses: [String]) {
        #expect(WordCorrection.typoFix(for: word, guesses: guesses, startsSentence: true) == nil)
    }

    @Test func leavesNamesAlone() {
        #expect(WordCorrection.typoFix(for: "Talia", guesses: ["tália", "talha"], startsSentence: false) == nil)
        #expect(WordCorrection.typoFix(for: "Cintra", guesses: ["cinta", "contra"], startsSentence: false) == nil)
    }

    @Test func appliesOnlySafeAccentFixes() {
        #expect(WordCorrection.accentFix(for: "voce", guesses: ["você", "voe"]) == "você")
        #expect(WordCorrection.accentFix(for: "Nao", guesses: ["Não", "não"]) == "Não")
        #expect(WordCorrection.accentFix(for: "NAO", guesses: ["não"]) == "NÃO")
        #expect(WordCorrection.accentFix(for: "avo", guesses: ["avó", "avô"]) == nil)
        #expect(WordCorrection.accentFix(for: "cassa", guesses: ["caça", "casa"]) == nil)
    }
}

@Suite struct RequestGateTests {
    @Test func onlyTheLatestRequestIsAccepted() {
        var gate = RequestGate()
        let old = gate.open()
        let current = gate.open()
        #expect(!gate.accepts(old))
        #expect(gate.accepts(current))
        gate.invalidate()
        #expect(!gate.accepts(current))
    }
}

@Suite struct TypingRulesTests {
    @Test(arguments: [
        ("", true), ("Oi. ", true), ("Oi! ", true), ("Oi\n", true), ("  ", true),
        ("Oi", false), ("Oi ", false), ("Oi.", false), ("3.5", false),
    ])
    func capitalizes(context: String, expected: Bool) {
        #expect(Capitalization.startsSentence(after: context) == expected)
    }

    @Test(arguments: [("Oi ", true), ("Oi", false), ("Oi. ", false), ("Oi  ", false), (" ", false), ("", false)])
    func doubleSpace(context: String, expected: Bool) {
        #expect(Capitalization.shouldInsertPeriod(after: context) == expected)
    }

    @Test func shiftTapsAndLocks() {
        var shift = ShiftState.off
        shift.tap(isDoubleTap: false)
        #expect(shift == .on)
        shift.tap(isDoubleTap: true)
        #expect(shift == .locked)
        shift.tap(isDoubleTap: false)
        #expect(shift == .off)
    }
}

@Suite struct KeyboardLayoutTests {
    private let size = CGSize(width: 390, height: 216)

    @Test(arguments: [KeyboardPage.letters, .numbers, .symbols], [true, false])
    func keysFitWithoutOverlap(page: KeyboardPage, needsNextKeyboardKey: Bool) {
        let keys = KeyboardLayout.place(page, needsNextKeyboardKey: needsNextKeyboardKey, in: size)
        let bounds = CGRect(origin: .zero, size: size).insetBy(dx: -0.01, dy: -0.01)
        for (index, key) in keys.enumerated() {
            #expect(bounds.contains(key.frame), "\(key.key)")
            #expect(KeyboardLayout.index(at: CGPoint(x: key.frame.midX, y: key.frame.midY), in: keys) == index)
            for other in keys[(index + 1)...] {
                #expect(!key.frame.insetBy(dx: 0.01, dy: 0.01).intersects(other.frame.insetBy(dx: 0.01, dy: 0.01)))
            }
        }
        #expect(keys.contains { $0.key == .nextKeyboard } == needsNextKeyboardKey)
        #expect(keys.contains { $0.key == .backspace })
    }

    @Test func touchesInTheMarginReachTheNearestKey() throws {
        let keys = KeyboardLayout.place(.letters, needsNextKeyboardKey: false, in: size)
        let index = try #require(KeyboardLayout.index(at: CGPoint(x: 1, y: 80), in: keys))
        #expect(keys[index].key == .character("a"))
    }

    @Test func everyPortugueseAccentIsReachable() {
        let keys = KeyboardLayout.place(.letters, needsNextKeyboardKey: false, in: size)
        let reachable = Set(keys.flatMap(\.key.alternates))
        for accent in "áãâàéêíóõôúüç" { #expect(reachable.contains(String(accent))) }
    }
}

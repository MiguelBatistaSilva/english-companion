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
        draft.reconcile(contextBefore: "Como vai?", hasText: true)
        #expect(draft.pending?.source == "Dormiu bem? Como vai?")
        #expect(draft.pending?.deleteCount == 21)
    }

    @Test func adoptsTextThatWasAlreadyInTheField() {
        var draft = Draft()
        draft.reconcile(contextBefore: "Oi. Tudo bem", hasText: true)
        #expect(draft.pending?.source == "Oi. Tudo bem")
    }

    @Test func recoversWhenAKeystrokeWasMissed() {
        var draft = typed("i")
        draft.reconcile(contextBefore: "Oi", hasText: true)
        #expect(draft.text == "Oi")
    }

    @Test func dropsTheOldMessageAfterSending() {
        var draft = typed("Mensagem antiga")
        draft.reconcile(contextBefore: nil, hasText: false)
        draft.insert("Nova")
        #expect(draft.pending?.source == "Nova")
    }

    @Test func followsTheCursorWhenItMoves() {
        var draft = typed("Dormiu bem? Como vai?")
        draft.reconcile(contextBefore: "Dormiu", hasText: true)
        #expect(draft.text == "Dormiu")
    }

    @Test func survivesAnEmptyContextOnlyAfterALineBreak() {
        var draft = typed("Oi\n")
        draft.reconcile(contextBefore: nil, hasText: true)
        #expect(draft.text == "Oi\n")
        var moved = typed("Oi")
        moved.reconcile(contextBefore: "", hasText: true)
        #expect(moved.text.isEmpty)
    }

    @Test func replacementKeepsTrailingSpaceAndIsNotTranslatedAgain() throws {
        var draft = typed("Bom dia ")
        let pending = try #require(draft.pending)
        #expect(pending.deleteCount == 8)
        #expect(draft.replace(pending, with: "Good morning") == "Good morning ")
        #expect(draft.text == "Good morning ")
        #expect(draft.pending == nil)
        for character in "Até logo" { draft.insert(String(character)) }
        draft.reconcile(contextBefore: "Good morning Até logo", hasText: true)
        let next = try #require(draft.pending)
        #expect(next.source == "Até logo")
        #expect(next.deleteCount == 8)
    }

    @Test func deletingIntoTheTranslationDoesNotBreakTheCount() throws {
        var draft = typed("Oi")
        _ = draft.replace(try #require(draft.pending), with: "Hi")
        draft.deleteBackward()
        draft.insert("ola")
        #expect(draft.pending?.source == "ola")
        for _ in 0..<10 { draft.deleteBackward() }
        #expect(draft.text.isEmpty)
    }

    @Test func ignoresTextWithoutLettersOrTooLong() {
        #expect(typed("123 456").pending == nil)
        #expect(typed("   ").pending == nil)
        let long = typed(String(repeating: "a", count: Draft.maximumLength + 1))
        #expect(long.pending == nil)
        #expect(long.isTooLong)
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

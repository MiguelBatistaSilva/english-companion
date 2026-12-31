import Testing
@testable import CompanionCore

@Suite struct CurrentSentenceTests {
    @Test(arguments: [
        ("Estou chegando, espere um pouco.", nil, "Estou chegando, espere um pouco."),
        ("Oi! Tudo bem?", nil, "Tudo bem?"),
        ("Oi! Tudo", " bem? Até logo.", "Tudo bem?"),
        ("Primeira linha\nsegunda", nil, "segunda"),
        ("Custa 3.50 reais", nil, "Custa 3.50 reais"),
        ("Que legal!!! ", nil, "Que legal!!!"),
        ("Acabou.", " Outra frase", "Acabou."),
        ("  você já vem", nil, "você já vem"),
        ("", "Bom dia. Tchau", "Bom dia."),
    ] as [(String, String?, String)])
    func extracts(before: String, after: String?, expected: String) {
        #expect(CurrentSentence.extract(before: before, after: after) == expected)
    }

    @Test func ignoresTextWithoutLetters() {
        #expect(CurrentSentence.extract(before: "123 456", after: nil) == nil)
        #expect(CurrentSentence.extract(before: "   ", after: nil) == nil)
        #expect(CurrentSentence.extract(before: nil, after: nil) == nil)
    }

    @Test func rejectsTextOverTheLimit() {
        let text = String(repeating: "a", count: CurrentSentence.maximumLength + 1)
        #expect(CurrentSentence.extract(before: text, after: nil) == nil)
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

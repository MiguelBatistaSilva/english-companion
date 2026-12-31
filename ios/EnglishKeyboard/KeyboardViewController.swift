import CompanionCore
import UIKit

/// Liga as teclas, o rascunho da mensagem e a tradução no aparelho.
/// O texto digitado fica só na memória e é descartado quando o teclado sai da tela.
final class KeyboardViewController: UIInputViewController {
    private enum Metrics {
        static let barHeight: CGFloat = 76
        static let suggestionsHeight: CGFloat = 34
        static let keysHeight: CGFloat = 216
        static let typingPause: Duration = .milliseconds(300)
        static let translationTimeout: TimeInterval = 6
        /// Os avisos do iOS sobre uma troca de texto chegam aos poucos; nesse intervalo são ignorados.
        static let replacementSettling: TimeInterval = 0.8
        static let doubleTapProtection: TimeInterval = 0.5
        static let editSettling: TimeInterval = 0.15
    }

    private struct Correction {
        let original: String
        let fixed: String
    }

    private static let automaticKey = "automaticTranslation"

    private let bar = TranslationBar()
    private let suggestionBar = SuggestionBar()
    private let keyboard = KeyboardView()
    private let spelling = SpellingAssistant()

    private var translator = Translator()
    private var draft = Draft()
    private var gate = RequestGate()
    private var pauseTask: Task<Void, Never>?
    private var runningSince: Date?
    private var shouldRunAgain = false
    private var lastResult: (source: String, translation: String)?
    private var replacedAt = Date.distantPast
    private var editedAt = Date.distantPast
    private var suggestionTask: Task<Void, Never>?
    /// Última correção automática; apagar logo em seguida a desfaz.
    private var lastCorrection: Correction?
    /// Enquanto o cursor é movido pelo teclado, as teclas esperam na fila.
    private var isMovingCursor = false
    private var queuedEdits: [() -> Void] = []
    private var lastReadContext: (before: String, after: String)?

    /// Guardado no próprio teclado: a instalação gratuita não oferece área compartilhada com o app.
    private var isAutomatic: Bool {
        get { UserDefaults.standard.object(forKey: Self.automaticKey) as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: Self.automaticKey) }
    }

    // MARK: - Ciclo de vida

    override func viewDidLoad() {
        super.viewDidLoad()
        for subview in [bar, suggestionBar, keyboard] {
            subview.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(subview)
        }
        let height = view.heightAnchor.constraint(equalToConstant:
            Metrics.barHeight + Metrics.suggestionsHeight + Metrics.keysHeight
        )
        height.priority = .init(999)
        NSLayoutConstraint.activate([
            height,
            bar.topAnchor.constraint(equalTo: view.topAnchor),
            bar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            bar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bar.heightAnchor.constraint(equalToConstant: Metrics.barHeight),
            suggestionBar.topAnchor.constraint(equalTo: bar.bottomAnchor),
            suggestionBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            suggestionBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            suggestionBar.heightAnchor.constraint(equalToConstant: Metrics.suggestionsHeight),
            keyboard.topAnchor.constraint(equalTo: suggestionBar.bottomAnchor),
            keyboard.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            keyboard.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            keyboard.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])

        keyboard.delegate = self
        keyboard.nextKeyboardButton.addTarget(
            self, action: #selector(handleInputModeList(from:with:)), for: .allTouchEvents
        )
        bar.onTap = { [weak self] in self?.tapTranslation() }
        suggestionBar.isAutomatic = isAutomatic
        suggestionBar.onToggleAutomatic = { [weak self] in self?.toggleAutomatic() }
        suggestionBar.onSelect = { [weak self] word in self?.useSuggestion(word) }
        suggestionBar.onShowDiagnostics = { [weak self] in self?.showDiagnostics() }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        keyboard.needsNextKeyboardKey = needsInputModeSwitchKey
        clear()
        updateField()
        contentChanged()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        // Os gestos do sistema atrasam os toques perto das bordas da tela.
        view.window?.gestureRecognizers?.forEach { $0.delaysTouchesBegan = false }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        keyboard.cancelPresses()
        clear()
    }

    override func textDidChange(_ textInput: (any UITextInput)?) {
        super.textDidChange(textInput)
        updateField()
        guard !isMovingCursor else { return }
        guard Date().timeIntervalSince(replacedAt) > Metrics.replacementSettling else { return }
        // Logo após uma tecla o iOS ainda pode informar o campo como vazio.
        if !textDocumentProxy.hasText, Date().timeIntervalSince(editedAt) > Metrics.editSettling {
            draft.reset()
            updateAutomaticShift()
        }
        scheduleTranslation()
    }

    private func clear() {
        pauseTask?.cancel()
        suggestionTask?.cancel()
        suggestionBar.suggestions = []
        queuedEdits = []
        isMovingCursor = false
        lastReadContext = nil
        lastCorrection = nil
        gate.invalidate()
        draft.reset()
        lastResult = nil
        runningSince = nil
        shouldRunAgain = false
        translator = Translator()
    }

    private func updateField() {
        let title = switch textDocumentProxy.returnKeyType ?? .default {
        case .send: "enviar"
        case .search, .google, .yahoo: "buscar"
        case .go: "ir"
        case .done: "OK"
        case .next: "próximo"
        default: "retorno"
        }
        if keyboard.enterTitle != title { keyboard.enterTitle = title }
    }

    // MARK: - Edição

    /// Aplica a edição agora ou depois que o cursor voltar ao lugar.
    private func edit(_ action: @escaping () -> Void) {
        if isMovingCursor { queuedEdits.append(action) } else { action() }
    }

    private func finishMovingCursor() {
        isMovingCursor = false
        let edits = queuedEdits
        queuedEdits = []
        edits.forEach { $0() }
    }

    private func prepareForEdit() {
        lastCorrection = nil
        replacedAt = .distantPast
        // Campo vazio é mensagem nova. Logo após uma tecla o iOS ainda pode informar vazio.
        if !textDocumentProxy.hasText, Date().timeIntervalSince(editedAt) > Metrics.editSettling {
            draft.reset()
        }
        if !(textDocumentProxy.selectedText ?? "").isEmpty { draft.markUncertain() }
        editedAt = Date()
    }

    private func insert(_ text: String) {
        prepareForEdit()
        textDocumentProxy.insertText(text)
        draft.insert(text)
        contentChanged()
    }

    private func delete(_ count: Int) {
        prepareForEdit()
        for _ in 0..<count { textDocumentProxy.deleteBackward() }
        draft.deleteBackward(count)
        contentChanged()
    }

    private var textBeforeCursor: String {
        draft.before.isEmpty ? textDocumentProxy.documentContextBeforeInput ?? "" : draft.before
    }

    private func contentChanged() {
        updateAutomaticShift()
        scheduleSuggestions()
        scheduleTranslation()
    }

    // MARK: - Ortografia

    private var allowsSpelling: Bool {
        textDocumentProxy.autocorrectionType != UITextAutocorrectionType.no
            // O corretor é de português e estragaria o inglês inserido.
            && !draft.isInsideTranslation
            && FieldPolicy.allowsTranslation(textDocumentProxy)
    }

    private func scheduleSuggestions() {
        suggestionTask?.cancel()
        suggestionTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(80))
            guard !Task.isCancelled, let self else { return }
            let word = WordCorrection.currentWord(in: self.textBeforeCursor)
            self.suggestionBar.suggestions = self.allowsSpelling ? self.spelling.suggestions(for: word) : []
        }
    }

    private func useSuggestion(_ suggestion: String) {
        edit { [weak self] in
            guard let self else { return }
            let word = WordCorrection.currentWord(in: self.textBeforeCursor)
            guard !word.isEmpty else { return }
            self.delete(word.count)
            self.insert(suggestion + " ")
        }
    }

    /// Termina a palavra com espaço ou pontuação, corrigindo acentos e erros de toque claros.
    private func insertSeparator(_ separator: String) {
        let text = textBeforeCursor
        let word = WordCorrection.currentWord(in: text)
        let startsSentence = Capitalization.startsSentence(after: String(text.dropLast(word.count)))
        guard allowsSpelling,
              let fixed = spelling.automaticFix(for: word, startsSentence: startsSentence)
        else {
            insert(separator)
            return
        }
        delete(word.count)
        insert(fixed + separator)
        lastCorrection = Correction(original: word, fixed: fixed + separator)
    }

    private func revert(_ correction: Correction) {
        spelling.ignore(correction.original)
        delete(correction.fixed.count)
        insert(correction.original)
    }

    private func updateAutomaticShift() {
        guard keyboard.shift != .locked else { return }
        let isAllowed = textDocumentProxy.autocapitalizationType != UITextAutocapitalizationType.none
        let shift: ShiftState = isAllowed && Capitalization.startsSentence(after: textBeforeCursor) ? .on : .off
        if keyboard.shift != shift { keyboard.shift = shift }
    }

    // MARK: - Tradução

    private func scheduleTranslation() {
        pauseTask?.cancel()
        gate.invalidate()
        if case .result(let text) = bar.state { bar.state = .working(previous: text) }
        pauseTask = Task { [weak self] in
            try? await Task.sleep(for: Metrics.typingPause)
            guard !Task.isCancelled else { return }
            self?.refreshTranslation(isRequested: false)
        }
    }

    private func refreshTranslation(isRequested: Bool) {
        guard !isMovingCursor else { return }
        gate.invalidate()
        guard FieldPolicy.allowsTranslation(textDocumentProxy) else {
            draft.reset()
            bar.state = .hint("Tradução desativada neste campo")
            return
        }
        let match = reconcileDraft()
        guard hasFullAccess else {
            bar.state = .hint("Para traduzir, ligue o Acesso Total nos Ajustes. Digitar funciona sem ele.")
            return
        }
        if match == .partial, shouldReadMessage() {
            readMessage(isRequested: isRequested)
            return
        }
        guard let pending = draft.pending else {
            if let reversal = draft.reversal {
                bar.state = .applied(reversal.translation)
                return
            }
            bar.state = .hint(
                draft.isTooLong ? "Texto longo demais para traduzir" : "Digite em português"
            )
            return
        }
        if let lastResult, lastResult.source == pending.source {
            show(lastResult.translation)
        } else if isAutomatic || isRequested {
            run(pending.source)
        } else {
            bar.state = .hint("Toque aqui para traduzir")
        }
    }

    private func reconcileDraft() -> Draft.Match {
        draft.reconcile(
            contextBefore: textDocumentProxy.documentContextBeforeInput,
            contextAfter: textDocumentProxy.documentContextAfterInput,
            hasText: textDocumentProxy.hasText
        )
    }

    /// Evita reler sem parar um campo que não corresponde ao que foi lido.
    private func shouldReadMessage() -> Bool {
        guard (textDocumentProxy.selectedText ?? "").isEmpty else { return false }
        let window = ProxyWindow(proxy: textDocumentProxy)
        guard let last = lastReadContext else { return true }
        return last != (window.contextBefore, window.contextAfter)
    }

    /// Texto colado ou escrito antes de abrir o teclado: percorre a mensagem para ler tudo.
    private func readMessage(isRequested: Bool) {
        isMovingCursor = true
        let window = ProxyWindow(proxy: textDocumentProxy)
        lastReadContext = (window.contextBefore, window.contextAfter)
        Task { [weak self] in
            let message = await MessageReader.read(window)
            // Se o teclado fechou durante a leitura, o texto lido é descartado.
            guard let self, self.isMovingCursor else { return }
            if let message { self.draft.adopt(before: message.before, after: message.after) }
            let hasQueuedEdits = !self.queuedEdits.isEmpty
            self.finishMovingCursor()
            if !hasQueuedEdits { self.refreshTranslation(isRequested: isRequested) }
        }
    }

    /// Uma tradução por vez. Se o texto mudar durante a espera, só a versão mais nova é traduzida.
    private func run(_ source: String) {
        if case .working = bar.state {} else { bar.state = .working(previous: nil) }
        if let runningSince {
            if Date().timeIntervalSince(runningSince) < Metrics.translationTimeout {
                shouldRunAgain = true
                return
            }
            translator = Translator()
        }
        let startedAt = Date()
        runningSince = startedAt
        shouldRunAgain = false
        let ticket = gate.open()
        Task { [weak self, translator] in
            let outcome: Result<String, any Error>
            do {
                outcome = .success(try await translator.translate(source))
            } catch {
                outcome = .failure(error)
            }
            guard let self, self.runningSince == startedAt else { return }
            self.runningSince = nil
            if self.gate.accepts(ticket) {
                switch outcome {
                case .success(let translation):
                    self.lastResult = (source, translation)
                    self.show(translation)
                case .failure(let error):
                    self.bar.state = .hint(Self.message(for: error))
                }
            } else if self.shouldRunAgain {
                self.shouldRunAgain = false
                self.refreshTranslation(isRequested: true)
            }
        }
    }

    private func show(_ translation: String) {
        bar.state = .result(translation)
    }

    private static func message(for error: any Error) -> String {
        let reason = TranslationFailure.describe(error)
        return reason == "notInstalled"
            ? "Abra o English Companion e baixe os idiomas"
            : "Não foi possível traduzir (\(reason))"
    }

    // MARK: - Botões da barra

    private func tapTranslation() {
        // Um toque duplo sem querer não pode trocar e desfazer em seguida.
        guard !isMovingCursor,
              Date().timeIntervalSince(replacedAt) > Metrics.doubleTapProtection else { return }
        switch bar.state {
        case .hint: refreshTranslation(isRequested: true)
        case .result: useTranslation()
        case .applied: undoReplacement()
        case .working: break
        }
    }

    private func useTranslation() {
        // Confere o campo antes de apagar: só troca o texto que gerou esta tradução.
        guard reconcileDraft() == .complete || !shouldReadMessage(),
              let pending = draft.pending, let lastResult, lastResult.source == pending.source
        else {
            refreshTranslation(isRequested: true)
            return
        }
        withCursorAtEnd { controller in
            let inserted = controller.draft.replace(pending, with: lastResult.translation)
            controller.replaceText(deleting: pending.deleteCount, inserting: inserted)
            controller.bar.state = .applied(lastResult.translation)
        }
    }

    private func undoReplacement() {
        // Sem correspondência com o campo, a mensagem já foi enviada ou alterada.
        guard reconcileDraft() == .complete, let reversal = draft.reversal else {
            refreshTranslation(isRequested: false)
            return
        }
        withCursorAtEnd { controller in
            controller.draft.revert(reversal)
            controller.replaceText(deleting: reversal.deleteCount, inserting: reversal.insertion)
            controller.show(reversal.translation)
        }
    }

    /// Leva o cursor ao fim da mensagem, se preciso, e só então altera o texto.
    private func withCursorAtEnd(_ change: @escaping (KeyboardViewController) -> Void) {
        pauseTask?.cancel()
        suggestionTask?.cancel()
        suggestionBar.suggestions = []
        lastCorrection = nil
        gate.invalidate()
        guard !draft.after.isEmpty else {
            change(self)
            updateAutomaticShift()
            return
        }
        isMovingCursor = true
        let window = ProxyWindow(proxy: textDocumentProxy)
        window.moveCursor(by: draft.after.count)
        Task { [weak self] in
            await window.settle()
            await window.settle()
            guard let self, self.isMovingCursor else { return }
            var moved = self.draft
            moved.moveToEnd()
            if window.contextAfter.isEmpty, moved.before.hasSuffix(window.contextBefore) {
                self.draft = moved
                change(self)
                self.updateAutomaticShift()
            } else {
                self.bar.state = .hint("Leve o cursor até o fim da mensagem e tente de novo")
            }
            self.finishMovingCursor()
        }
    }

    private func replaceText(deleting count: Int, inserting text: String) {
        replacedAt = Date()
        for _ in 0..<count { textDocumentProxy.deleteBackward() }
        textDocumentProxy.insertText(text)
    }

    private func toggleAutomatic() {
        isAutomatic.toggle()
        suggestionBar.isAutomatic = isAutomatic
        refreshTranslation(isRequested: false)
    }

    /// Aparece ao segurar "Auto". Não inclui nada do que foi digitado.
    private func showDiagnostics() {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
        bar.state = .hint("v\(version), iOS \(UIDevice.current.systemVersion)\n\(MemoryMeter.summary())\nCorretor: \(spelling.isAvailable ? "ativo" : "indisponível")")
    }
}

extension KeyboardViewController: KeyboardViewDelegate {
    func keyboardView(_ view: KeyboardView, didInsert text: String) {
        edit { [weak self] in
            if [".", ",", "?", "!"].contains(text) { self?.insertSeparator(text) } else { self?.insert(text) }
        }
    }

    func keyboardViewDidTapSpace(_ view: KeyboardView) {
        let isTypingLetters = view.page == .letters
        edit { [weak self] in
            guard let self else { return }
            if isTypingLetters, Capitalization.shouldInsertPeriod(after: self.draft.before) {
                self.delete(1)
                self.insert(". ")
            } else {
                self.insertSeparator(" ")
            }
        }
        view.show(.letters)
    }

    func keyboardViewDidTapEnter(_ view: KeyboardView) {
        edit { [weak self] in self?.insert("\n") }
        view.show(.letters)
    }

    func keyboardViewDidDeleteBackward(_ view: KeyboardView) {
        edit { [weak self] in
            guard let self else { return }
            if let correction = self.lastCorrection { self.revert(correction) } else { self.delete(1) }
        }
    }

    func keyboardViewDidDeleteWord(_ view: KeyboardView) {
        edit { [weak self] in
            guard let self else { return }
            self.delete(WordCorrection.wordDeletionCount(in: self.textBeforeCursor))
        }
    }
}

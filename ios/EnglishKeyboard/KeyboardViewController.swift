import AVFoundation
import CompanionCore
import UIKit

/// Liga as teclas, o rascunho da mensagem e a tradução no aparelho.
/// O texto digitado fica só na memória e é descartado quando o teclado sai da tela.
final class KeyboardViewController: UIInputViewController {
    private enum Metrics {
        static let barHeight: CGFloat = 62
        static let keysHeight: CGFloat = 216
        static let typingPause: Duration = .milliseconds(300)
        static let translationTimeout: TimeInterval = 6
        /// Os avisos do iOS sobre uma troca de texto chegam aos poucos; nesse intervalo são ignorados.
        static let replacementSettling: TimeInterval = 0.8
        static let editSettling: TimeInterval = 0.15
    }

    private struct Undo {
        let original: String
        let insertedCount: Int
        let draft: Draft
    }

    private static let automaticKey = "automaticTranslation"

    private let bar = TranslationBar()
    private let keyboard = KeyboardView()
    private let synthesizer = AVSpeechSynthesizer()

    private var translator = Translator()
    private var draft = Draft()
    private var gate = RequestGate()
    private var pauseTask: Task<Void, Never>?
    private var runningSince: Date?
    private var shouldRunAgain = false
    private var lastResult: (source: String, translation: String)?
    private var undo: Undo?
    private var replacedAt = Date.distantPast
    private var editedAt = Date.distantPast

    /// Guardado no próprio teclado: a instalação gratuita não oferece área compartilhada com o app.
    private var isAutomatic: Bool {
        get { UserDefaults.standard.object(forKey: Self.automaticKey) as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: Self.automaticKey) }
    }

    // MARK: - Ciclo de vida

    override func viewDidLoad() {
        super.viewDidLoad()
        for subview in [bar, keyboard] {
            subview.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(subview)
        }
        let height = view.heightAnchor.constraint(equalToConstant: Metrics.barHeight + Metrics.keysHeight)
        height.priority = .init(999)
        NSLayoutConstraint.activate([
            height,
            bar.topAnchor.constraint(equalTo: view.topAnchor),
            bar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            bar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bar.heightAnchor.constraint(equalToConstant: Metrics.barHeight),
            keyboard.topAnchor.constraint(equalTo: bar.bottomAnchor),
            keyboard.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            keyboard.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            keyboard.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])

        keyboard.delegate = self
        keyboard.nextKeyboardButton.addTarget(
            self, action: #selector(handleInputModeList(from:with:)), for: .allTouchEvents
        )
        bar.isAutomatic = isAutomatic
        bar.onPrimary = { [weak self] action in self?.perform(action) }
        bar.onSpeak = { [weak self] in self?.speak() }
        bar.onToggleAutomatic = { [weak self] in self?.toggleAutomatic() }
        bar.onShowDiagnostics = { [weak self] in self?.showDiagnostics() }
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
        synthesizer.stopSpeaking(at: .immediate)
        clear()
    }

    override func textDidChange(_ textInput: (any UITextInput)?) {
        super.textDidChange(textInput)
        updateField()
        guard Date().timeIntervalSince(replacedAt) > Metrics.replacementSettling else { return }
        // Logo após uma tecla o iOS ainda pode informar o campo como vazio.
        if !textDocumentProxy.hasText, Date().timeIntervalSince(editedAt) > Metrics.editSettling {
            draft.reset()
            undo = nil
            updateAutomaticShift()
        }
        scheduleTranslation()
    }

    private func clear() {
        pauseTask?.cancel()
        gate.invalidate()
        draft.reset()
        undo = nil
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

    private func prepareForEdit() {
        undo = nil
        replacedAt = .distantPast
        editedAt = Date()
        // Campo vazio é mensagem nova; seleção é substituída. Nos dois casos o rascunho não vale mais.
        if !textDocumentProxy.hasText || !(textDocumentProxy.selectedText ?? "").isEmpty {
            draft.reset()
        }
    }

    private func insert(_ text: String) {
        prepareForEdit()
        textDocumentProxy.insertText(text)
        draft.insert(text)
        contentChanged()
    }

    private func deleteBackward() {
        prepareForEdit()
        textDocumentProxy.deleteBackward()
        draft.deleteBackward()
        contentChanged()
    }

    private func contentChanged() {
        updateAutomaticShift()
        scheduleTranslation()
    }

    private func updateAutomaticShift() {
        guard keyboard.shift != .locked else { return }
        let context = draft.text.isEmpty ? textDocumentProxy.documentContextBeforeInput ?? "" : draft.text
        let isAllowed = textDocumentProxy.autocapitalizationType != UITextAutocapitalizationType.none
        let shift: ShiftState = isAllowed && Capitalization.startsSentence(after: context) ? .on : .off
        if keyboard.shift != shift { keyboard.shift = shift }
    }

    // MARK: - Tradução

    private func scheduleTranslation() {
        pauseTask?.cancel()
        guard undo == nil else { return }
        gate.invalidate()
        if case .result(let text, _) = bar.state { bar.state = .working(previous: text) }
        pauseTask = Task { [weak self] in
            try? await Task.sleep(for: Metrics.typingPause)
            guard !Task.isCancelled else { return }
            self?.refreshTranslation(isRequested: false)
        }
    }

    private func refreshTranslation(isRequested: Bool) {
        guard undo == nil else { return }
        gate.invalidate()
        guard FieldPolicy.allowsTranslation(textDocumentProxy) else {
            draft.reset()
            bar.state = .hint("Tradução desativada neste campo")
            return
        }
        draft.reconcile(
            contextBefore: textDocumentProxy.documentContextBeforeInput,
            hasText: textDocumentProxy.hasText
        )
        guard hasFullAccess else {
            bar.state = .hint("Para traduzir, ligue o Acesso Total nos Ajustes. Digitar funciona sem ele.")
            return
        }
        guard let pending = draft.pending else {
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
            bar.state = .hint("Toque em Traduzir")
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
        // Com texto depois do cursor, trocar a mensagem deixaria um resto em português.
        let after = textDocumentProxy.documentContextAfterInput ?? ""
        bar.state = .result(translation, canUse: after.allSatisfy(\.isWhitespace))
    }

    private static func message(for error: any Error) -> String {
        let reason = TranslationFailure.describe(error)
        return reason == "notInstalled"
            ? "Abra o English Companion e baixe os idiomas"
            : "Não foi possível traduzir (\(reason))"
    }

    // MARK: - Botões da barra

    private func perform(_ action: TranslationBar.PrimaryAction) {
        switch action {
        case .translate: refreshTranslation(isRequested: true)
        case .use: useTranslation()
        case .undo: undoReplacement()
        }
    }

    private func useTranslation() {
        // Confere o campo antes de apagar: só troca o texto que gerou esta tradução.
        draft.reconcile(
            contextBefore: textDocumentProxy.documentContextBeforeInput,
            hasText: textDocumentProxy.hasText
        )
        guard let pending = draft.pending, let lastResult, lastResult.source == pending.source else {
            refreshTranslation(isRequested: true)
            return
        }
        pauseTask?.cancel()
        gate.invalidate()
        let previous = draft
        let original = String(draft.text.suffix(pending.deleteCount))
        let inserted = draft.replace(pending, with: lastResult.translation)
        replaceText(deleting: pending.deleteCount, inserting: inserted)
        undo = Undo(original: original, insertedCount: inserted.count, draft: previous)
        bar.state = .applied(lastResult.translation)
        updateAutomaticShift()
    }

    private func undoReplacement() {
        guard let undo else { return }
        // A mensagem já foi enviada: não há o que desfazer.
        guard textDocumentProxy.hasText else {
            self.undo = nil
            refreshTranslation(isRequested: false)
            return
        }
        replaceText(deleting: undo.insertedCount, inserting: undo.original)
        draft = undo.draft
        self.undo = nil
        if let lastResult { show(lastResult.translation) }
        updateAutomaticShift()
    }

    private func replaceText(deleting count: Int, inserting text: String) {
        replacedAt = Date()
        for _ in 0..<count { textDocumentProxy.deleteBackward() }
        textDocumentProxy.insertText(text)
    }

    private func toggleAutomatic() {
        isAutomatic.toggle()
        bar.isAutomatic = isAutomatic
        refreshTranslation(isRequested: false)
    }

    private func speak() {
        guard let translation = lastResult?.translation else { return }
        synthesizer.stopSpeaking(at: .immediate)
        try? AVAudioSession.sharedInstance().setCategory(.playback, options: .duckOthers)
        let utterance = AVSpeechUtterance(string: translation)
        utterance.voice = AVSpeechSynthesisVoice(language: "en-US")
        synthesizer.speak(utterance)
    }

    /// Aparece ao segurar "Auto". Não inclui nada do que foi digitado.
    private func showDiagnostics() {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
        bar.state = .hint("v\(version), iOS \(UIDevice.current.systemVersion)\n\(MemoryMeter.summary())")
    }
}

extension KeyboardViewController: KeyboardViewDelegate {
    func keyboardView(_ view: KeyboardView, didInsert text: String) {
        insert(text)
    }

    func keyboardViewDidTapSpace(_ view: KeyboardView) {
        if view.page == .letters, Capitalization.shouldInsertPeriod(after: draft.text) {
            deleteBackward()
            insert(". ")
        } else {
            insert(" ")
        }
        view.show(.letters)
    }

    func keyboardViewDidTapEnter(_ view: KeyboardView) {
        insert("\n")
        view.show(.letters)
    }

    func keyboardViewDidDeleteBackward(_ view: KeyboardView) {
        deleteBackward()
    }
}

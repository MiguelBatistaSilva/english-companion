import AVFoundation
import CompanionCore
import Translation
import UIKit

/// Teclado descartável da prova técnica (T1 a T5). Não é o teclado do produto.
/// O diagnóstico mostra tamanhos, tempos e códigos de erro; nada é gravado nem enviado.
final class KeyboardViewController: UIInputViewController {
    private let translationLabel = UILabel()
    private let diagnosticsLabel = UILabel()
    private let nextKeyboardButton = UIButton(type: .system)
    private let synthesizer = AVSpeechSynthesizer()

    private var gate = RequestGate()
    private var translationTask: Task<Void, Never>?
    private var translatedText: String?
    private var translationStatus = "não testado"
    private var speechStatus = "não testado"
    private var isUppercase = false
    private var letterButtons: [UIButton] = []

    override func viewDidLoad() {
        super.viewDidLoad()
        synthesizer.delegate = self
        buildInterface()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        nextKeyboardButton.isHidden = !needsInputModeSwitchKey
        updateDiagnostics()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        resetTranslation()
    }

    override func textDidChange(_ textInput: (any UITextInput)?) {
        super.textDidChange(textInput)
        resetTranslation()
        updateDiagnostics()
    }

    // MARK: - Tradução

    private func resetTranslation() {
        gate.invalidate()
        translationTask?.cancel()
        translatedText = nil
        translationLabel.text = "Digite em português e toque em Traduzir"
    }

    private func translate() {
        resetTranslation()
        guard let sentence = CurrentSentence.extract(
            before: textDocumentProxy.documentContextBeforeInput,
            after: textDocumentProxy.documentContextAfterInput
        ) else {
            translationLabel.text = "Nada para traduzir"
            return
        }

        translationLabel.text = "Traduzindo…"
        let ticket = gate.open()
        let start = ContinuousClock.now
        translationTask = Task { [weak self] in
            let outcome: Result<String, any Error>
            do {
                let session = TranslationSession(
                    installedSource: Languages.source,
                    target: Languages.target
                )
                outcome = .success(try await session.translate(sentence).targetText)
            } catch {
                outcome = .failure(error)
            }
            guard let self, self.gate.accepts(ticket) else { return }
            self.show(outcome, elapsed: start.duration(to: .now))
        }
    }

    private func show(_ outcome: Result<String, any Error>, elapsed: Duration) {
        let time = elapsed.formatted(.units(allowed: [.milliseconds], width: .narrow))
        switch outcome {
        case .success(let text):
            translatedText = text
            translationLabel.text = text
            translationStatus = "OK em \(time)"
        case .failure(let error):
            translationLabel.text = "A tradução falhou"
            translationStatus = "FALHOU: \(Self.describe(error))"
        }
        updateDiagnostics()
    }

    private static func describe(_ error: any Error) -> String {
        switch error {
        case TranslationError.notInstalled: return "idiomas não instalados"
        case TranslationError.unsupportedLanguagePairing: return "par não suportado"
        case TranslationError.internalError: return "erro interno do Translation"
        default:
            let error = error as NSError
            return "\(error.domain) \(error.code)"
        }
    }

    // MARK: - Voz

    private func speak() {
        guard let translatedText else {
            speechStatus = "traduza algo antes"
            updateDiagnostics()
            return
        }
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, options: .duckOthers)
            try AVAudioSession.sharedInstance().setActive(true)
            speechStatus = "iniciando"
        } catch {
            speechStatus = "sessão de áudio recusada (\((error as NSError).code))"
        }
        let utterance = AVSpeechUtterance(string: translatedText)
        utterance.voice = AVSpeechSynthesisVoice(language: "en-US")
        synthesizer.speak(utterance)
        updateDiagnostics()
    }

    // MARK: - Diagnóstico

    private func updateDiagnostics() {
        let before = textDocumentProxy.documentContextBeforeInput?.count ?? 0
        let after = textDocumentProxy.documentContextAfterInput?.count ?? 0
        diagnosticsLabel.text = """
        Acesso Total: \(hasFullAccess ? "LIGADO" : "DESLIGADO")
        T1 tradução: \(translationStatus)
        T2 memória: \(MemoryMeter.summary())
        T3 contexto: \(before) antes, \(after) depois
        T4 configuração: \(SharedStore.readStatus())
        T5 voz: \(speechStatus)
        """
    }

    // MARK: - Interface

    private func buildInterface() {
        translationLabel.font = .preferredFont(forTextStyle: .headline)
        translationLabel.numberOfLines = 2
        diagnosticsLabel.font = .monospacedSystemFont(ofSize: 10, weight: .regular)
        diagnosticsLabel.numberOfLines = 0
        diagnosticsLabel.textColor = .secondaryLabel

        let stack = UIStackView(arrangedSubviews: [translationLabel, diagnosticsLabel, actionRow()])
        stack.axis = .vertical
        stack.spacing = 6
        for letters in ["qwertyuiop", "asdfghjklç", "zxcvbnmãé"] {
            stack.addArrangedSubview(letterRow(letters))
        }
        stack.addArrangedSubview(bottomRow())
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 4),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -4),
            stack.topAnchor.constraint(equalTo: view.topAnchor, constant: 6),
            stack.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -4),
        ])
        resetTranslation()
    }

    private func actionRow() -> UIStackView {
        row([
            key("Traduzir") { [weak self] in self?.translate() },
            key("Ouvir") { [weak self] in self?.speak() },
        ])
    }

    private func letterRow(_ letters: String) -> UIStackView {
        let buttons = letters.map { letter in
            let button = key(String(letter)) {}
            button.addAction(UIAction { [weak self, weak button] _ in
                self?.textDocumentProxy.insertText(button?.currentTitle ?? "")
            }, for: .touchDown)
            return button
        }
        letterButtons += buttons
        return row(buttons)
    }

    private func bottomRow() -> UIStackView {
        nextKeyboardButton.setImage(UIImage(systemName: "globe"), for: .normal)
        nextKeyboardButton.accessibilityLabel = "Próximo teclado"
        nextKeyboardButton.addTarget(
            self, action: #selector(handleInputModeList(from:with:)), for: .allTouchEvents
        )
        return row([
            nextKeyboardButton,
            key("⇧") { [weak self] in self?.toggleCase() },
            key("?") { [weak self] in self?.textDocumentProxy.insertText("?") },
            key("espaço") { [weak self] in self?.textDocumentProxy.insertText(" ") },
            key(".") { [weak self] in self?.textDocumentProxy.insertText(".") },
            key("⌫") { [weak self] in self?.textDocumentProxy.deleteBackward() },
            key("⏎") { [weak self] in self?.textDocumentProxy.insertText("\n") },
        ])
    }

    private func toggleCase() {
        isUppercase.toggle()
        for button in letterButtons {
            let title = button.currentTitle ?? ""
            button.setTitle(isUppercase ? title.uppercased() : title.lowercased(), for: .normal)
        }
    }

    private func key(_ title: String, action: @escaping () -> Void) -> UIButton {
        let button = UIButton(type: .system)
        button.setTitle(title, for: .normal)
        button.titleLabel?.font = .systemFont(ofSize: title.count > 1 ? 15 : 20)
        button.titleLabel?.adjustsFontSizeToFitWidth = true
        button.backgroundColor = .secondarySystemBackground
        button.layer.cornerRadius = 5
        button.addAction(UIAction { _ in action() }, for: .touchUpInside)
        return button
    }

    private func row(_ views: [UIView]) -> UIStackView {
        let row = UIStackView(arrangedSubviews: views)
        row.distribution = .fillEqually
        row.spacing = 4
        let height = row.heightAnchor.constraint(equalToConstant: 38)
        height.priority = .init(999)
        height.isActive = true
        return row
    }
}

extension KeyboardViewController: AVSpeechSynthesizerDelegate {
    nonisolated func speechSynthesizer(
        _ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance
    ) {
        Task { @MainActor [weak self] in
            self?.speechStatus = "terminou; você ouviu a frase?"
            self?.updateDiagnostics()
        }
    }
}

import UIKit

/// Faixa superior com a tradução e os botões.
final class TranslationBar: UIView {
    enum State: Equatable {
        case hint(String)
        case working(previous: String?)
        case result(String, canUse: Bool)
        case applied(String)
    }

    enum PrimaryAction { case translate, use, undo }

    var onPrimary: ((PrimaryAction) -> Void)?
    var onSpeak: (() -> Void)?
    var onToggleAutomatic: (() -> Void)?
    var onShowDiagnostics: (() -> Void)?

    var state = State.hint("") { didSet { refresh() } }
    var isAutomatic = true { didSet { refresh() } }

    private let label = UILabel()
    private let automaticButton = UIButton(type: .system)
    private let speakButton = UIButton(type: .system)
    private let primaryButton = UIButton(type: .system)
    private var primaryAction = PrimaryAction.translate

    override init(frame: CGRect) {
        super.init(frame: frame)
        label.numberOfLines = 3
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.7
        label.setContentHuggingPriority(.defaultLow, for: .horizontal)
        label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        var speakStyle = UIButton.Configuration.plain()
        speakStyle.image = UIImage(systemName: "speaker.wave.2.fill")
        speakStyle.contentInsets = .init(top: 8, leading: 8, bottom: 8, trailing: 8)
        speakButton.configuration = speakStyle
        speakButton.accessibilityLabel = "Ouvir em inglês"

        speakButton.addAction(UIAction { [weak self] _ in self?.onSpeak?() }, for: .touchUpInside)
        automaticButton.addAction(
            UIAction { [weak self] _ in self?.onToggleAutomatic?() }, for: .touchUpInside
        )
        primaryButton.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.onPrimary?(self.primaryAction)
        }, for: .touchUpInside)
        automaticButton.addGestureRecognizer(
            UILongPressGestureRecognizer(target: self, action: #selector(showDiagnostics))
        )

        let stack = UIStackView(arrangedSubviews: [label, speakButton, automaticButton, primaryButton])
        stack.alignment = .center
        stack.spacing = 4
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6),
            stack.topAnchor.constraint(equalTo: topAnchor, constant: 4),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -2),
        ])
        for button in [speakButton, automaticButton, primaryButton] {
            button.setContentCompressionResistancePriority(.required, for: .horizontal)
        }
        refresh()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) não é usado") }

    @objc private func showDiagnostics(_ gesture: UILongPressGestureRecognizer) {
        if gesture.state == .began { onShowDiagnostics?() }
    }

    private func refresh() {
        var hasTranslation = false
        var isPrimaryEnabled = true
        label.textColor = .label
        label.font = .systemFont(ofSize: 17, weight: .medium)

        switch state {
        case .hint(let text):
            label.text = text
            label.font = .systemFont(ofSize: 14)
            label.textColor = .secondaryLabel
            primaryAction = .translate
        case .working(let previous):
            label.text = previous ?? "Traduzindo…"
            label.textColor = .tertiaryLabel
            primaryAction = .use
            isPrimaryEnabled = false
        case .result(let text, let canUse):
            label.text = text
            hasTranslation = true
            primaryAction = .use
            isPrimaryEnabled = canUse
        case .applied(let text):
            label.text = text
            hasTranslation = true
            primaryAction = .undo
        }

        speakButton.isHidden = !hasTranslation
        let title = switch primaryAction {
        case .translate: "Traduzir"
        case .use: "Usar"
        case .undo: "Desfazer"
        }
        var primaryStyle = UIButton.Configuration.filled()
        primaryStyle.title = title
        primaryStyle.buttonSize = .small
        primaryButton.configuration = primaryStyle
        primaryButton.isEnabled = isPrimaryEnabled

        var automaticStyle: UIButton.Configuration = isAutomatic ? .tinted() : .gray()
        automaticStyle.title = "Auto"
        automaticStyle.buttonSize = .small
        automaticButton.configuration = automaticStyle
        automaticButton.accessibilityLabel = "Tradução automática"
        automaticButton.accessibilityValue = isAutomatic ? "ligada" : "desligada"
    }
}

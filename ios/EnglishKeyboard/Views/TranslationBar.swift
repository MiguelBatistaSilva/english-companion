import UIKit

/// Faixa superior com a tradução e os botões.
final class TranslationBar: UIView {
    enum State: Equatable {
        case hint(String)
        case working(previous: String?)
        case result(String)
        case applied(String)
    }

    enum PrimaryAction { case translate, use, undo }

    var onPrimary: ((PrimaryAction) -> Void)?
    var onToggleAutomatic: (() -> Void)?
    var onShowDiagnostics: (() -> Void)?

    var state = State.hint("") { didSet { refresh() } }
    var isAutomatic = true { didSet { refresh() } }

    /// Rola quando a tradução não cabe na faixa.
    private let textView = UITextView()
    private let automaticButton = UIButton(type: .system)
    private let primaryButton = UIButton(type: .system)
    private var primaryAction = PrimaryAction.translate

    override init(frame: CGRect) {
        super.init(frame: frame)
        textView.isEditable = false
        textView.isSelectable = false
        textView.backgroundColor = UIColor(white: 0.5, alpha: 0.01)
        textView.textContainerInset = .init(top: 6, left: 4, bottom: 4, right: 4)
        textView.setContentHuggingPriority(.defaultLow, for: .horizontal)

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

        let buttons = UIStackView(arrangedSubviews: [primaryButton, automaticButton])
        buttons.axis = .vertical
        buttons.distribution = .fillEqually
        buttons.spacing = 4
        for subview in [textView, buttons] {
            subview.translatesAutoresizingMaskIntoConstraints = false
            addSubview(subview)
        }
        NSLayoutConstraint.activate([
            textView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 4),
            textView.trailingAnchor.constraint(equalTo: buttons.leadingAnchor, constant: -4),
            textView.topAnchor.constraint(equalTo: topAnchor, constant: 4),
            textView.bottomAnchor.constraint(equalTo: bottomAnchor),
            buttons.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6),
            buttons.topAnchor.constraint(equalTo: topAnchor, constant: 6),
            buttons.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -2),
            buttons.widthAnchor.constraint(equalToConstant: 92),
        ])
        refresh()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) não é usado") }

    @objc private func showDiagnostics(_ gesture: UILongPressGestureRecognizer) {
        if gesture.state == .began { onShowDiagnostics?() }
    }

    private func refresh() {
        var isPrimaryEnabled = true
        switch state {
        case .hint(let text):
            show(text, color: .secondaryLabel, size: 14)
            primaryAction = .translate
        case .working(let previous):
            show(previous ?? "Traduzindo…", color: .tertiaryLabel)
            primaryAction = .use
            isPrimaryEnabled = false
        case .result(let text):
            show(text, color: .label)
            primaryAction = .use
        case .applied(let text):
            show(text, color: .label)
            primaryAction = .undo
        }

        let title = switch primaryAction {
        case .translate: "Traduzir"
        case .use: "Usar"
        case .undo: "Desfazer"
        }
        var primaryStyle = UIButton.Configuration.filled()
        primaryStyle.title = title
        primaryStyle.buttonSize = .small
        primaryStyle.titleLineBreakMode = .byTruncatingTail
        primaryButton.configuration = primaryStyle
        primaryButton.isEnabled = isPrimaryEnabled

        var automaticStyle: UIButton.Configuration = isAutomatic ? .tinted() : .gray()
        automaticStyle.title = "Auto"
        automaticStyle.buttonSize = .small
        automaticButton.configuration = automaticStyle
        automaticButton.accessibilityLabel = "Tradução automática"
        automaticButton.accessibilityValue = isAutomatic ? "ligada" : "desligada"
    }

    private func show(_ text: String, color: UIColor, size: CGFloat? = nil) {
        textView.font = .systemFont(ofSize: size ?? (text.count > 90 ? 15 : 17), weight: size == nil ? .medium : .regular)
        textView.textColor = color
        guard textView.text != text else { return }
        textView.text = text
        // Mostra o fim da tradução, que corresponde ao que acabou de ser digitado.
        textView.layoutIfNeeded()
        let overflow = textView.contentSize.height - textView.bounds.height
        textView.setContentOffset(CGPoint(x: 0, y: max(overflow, 0)), animated: false)
    }
}

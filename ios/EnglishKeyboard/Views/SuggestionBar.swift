import UIKit

/// Botão Auto e até três sugestões de palavras. Depois de uma troca, as sugestões dão lugar a Desfazer.
final class SuggestionBar: UIView {
    var onSelect: ((String) -> Void)?
    var onUndo: (() -> Void)?
    var onToggleAutomatic: (() -> Void)?
    var onShowDiagnostics: (() -> Void)?

    var isAutomatic = true { didSet { refreshAutomatic() } }
    var canUndo = false {
        didSet {
            undoButton.isHidden = !canUndo
            stack.isHidden = canUndo
        }
    }

    var suggestions: [String] = [] {
        didSet {
            guard suggestions != oldValue else { return }
            for (index, button) in buttons.enumerated() {
                let suggestion = suggestions.indices.contains(index) ? suggestions[index] : nil
                button.setTitle(suggestion, for: .normal)
                button.isEnabled = suggestion != nil
                button.isAccessibilityElement = suggestion != nil
            }
        }
    }

    private let buttons = (0..<3).map { _ in UIButton(type: .system) }
    private lazy var stack = UIStackView(arrangedSubviews: buttons)
    private let automaticButton = UIButton(type: .system)
    private let undoButton = UIButton(type: .system)

    override init(frame: CGRect) {
        super.init(frame: frame)
        stack.distribution = .fillEqually
        for subview in [automaticButton, stack, undoButton] {
            subview.translatesAutoresizingMaskIntoConstraints = false
            addSubview(subview)
        }
        automaticButton.addAction(
            UIAction { [weak self] _ in self?.onToggleAutomatic?() }, for: .touchUpInside
        )
        automaticButton.addGestureRecognizer(
            UILongPressGestureRecognizer(target: self, action: #selector(showDiagnostics))
        )
        var undoStyle = UIButton.Configuration.tinted()
        undoStyle.title = "Desfazer"
        undoStyle.image = UIImage(systemName: "arrow.uturn.backward")
        undoStyle.imagePadding = 6
        undoStyle.buttonSize = .small
        undoButton.configuration = undoStyle
        undoButton.isHidden = true
        undoButton.addAction(UIAction { [weak self] _ in self?.onUndo?() }, for: .touchUpInside)
        NSLayoutConstraint.activate([
            automaticButton.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 4),
            automaticButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            automaticButton.widthAnchor.constraint(equalToConstant: 64),
            undoButton.centerXAnchor.constraint(equalTo: stack.centerXAnchor),
            undoButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            stack.leadingAnchor.constraint(equalTo: automaticButton.trailingAnchor, constant: 4),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor),
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
        for button in buttons {
            button.isEnabled = false
            button.tintColor = .label
            button.titleLabel?.font = .systemFont(ofSize: 17)
            button.titleLabel?.adjustsFontSizeToFitWidth = true
            // Áreas totalmente transparentes não recebem toques em teclados.
            button.backgroundColor = UIColor(white: 0.5, alpha: 0.01)
            button.addAction(UIAction { [weak self, weak button] _ in
                if let title = button?.currentTitle { self?.onSelect?(title) }
            }, for: .touchUpInside)
        }
        refreshAutomatic()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) não é usado") }

    @objc private func showDiagnostics(_ gesture: UILongPressGestureRecognizer) {
        if gesture.state == .began { onShowDiagnostics?() }
    }

    private func refreshAutomatic() {
        var style: UIButton.Configuration = isAutomatic ? .tinted() : .gray()
        style.title = "Auto"
        style.buttonSize = .small
        automaticButton.configuration = style
        automaticButton.accessibilityLabel = "Tradução automática"
        automaticButton.accessibilityValue = isAutomatic ? "ligada" : "desligada"
    }
}

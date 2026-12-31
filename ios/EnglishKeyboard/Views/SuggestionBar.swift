import UIKit

/// Até três sugestões para a palavra que está sendo digitada.
final class SuggestionBar: UIView {
    var onSelect: ((String) -> Void)?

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

    override init(frame: CGRect) {
        super.init(frame: frame)
        let stack = UIStackView(arrangedSubviews: buttons)
        stack.distribution = .fillEqually
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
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
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) não é usado") }
}

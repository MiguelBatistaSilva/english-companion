import UIKit

/// Faixa superior com a tradução. A própria frase é o botão: tocar nela troca o
/// português pelo inglês, e tocar de novo desfaz.
final class TranslationBar: UIView {
    enum State: Equatable {
        case hint(String)
        case working(previous: String?)
        case result(String)
        case applied(String)
    }

    var onTap: (() -> Void)?

    var state = State.hint("") { didSet { refresh() } }

    /// Rola quando a tradução não cabe na faixa.
    private let textView = UITextView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        textView.isEditable = false
        textView.isSelectable = false
        textView.backgroundColor = UIColor(white: 0.5, alpha: 0.01)
        textView.textContainerInset = .init(top: 6, left: 4, bottom: 4, right: 4)
        textView.layer.cornerRadius = 8
        textView.translatesAutoresizingMaskIntoConstraints = false
        // O toque simples convive com a rolagem: arrastar não aciona a troca.
        textView.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tap)))
        addSubview(textView)
        NSLayoutConstraint.activate([
            textView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 4),
            textView.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -4),
            textView.topAnchor.constraint(equalTo: topAnchor, constant: 4),
            textView.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
        refresh()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) não é usado") }

    @objc private func tap() {
        onTap?()
    }

    private func refresh() {
        var tapHint: String?
        switch state {
        case .hint(let text):
            show(text, color: .secondaryLabel, size: 14)
        case .working(let previous):
            show(previous ?? "Traduzindo…", color: .tertiaryLabel)
        case .result(let text):
            show(text, color: .label)
            tapHint = "Troca o português pelo inglês"
        case .applied(let text):
            show(text, color: .secondaryLabel)
            tapHint = "Desfaz a troca"
        }
        // O fundo de tecla indica que a frase pode ser tocada.
        textView.backgroundColor = tapHint != nil ? .regularKey : UIColor(white: 0.5, alpha: 0.01)
        textView.accessibilityTraits = tapHint != nil ? .button : .staticText
        textView.accessibilityHint = tapHint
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

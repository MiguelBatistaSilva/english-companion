import UIKit

/// Balão acima da tecla: mostra a letra pressionada ou as opções de acento.
final class KeyPopup: UIView {
    let options: [String]
    private(set) var selectedIndex: Int
    private var labels: [UILabel] = []
    private static let optionWidth: CGFloat = 38
    private static let height: CGFloat = 48

    var selected: String { options[selectedIndex] }

    init(options: [String], above anchor: CGRect, within bounds: CGRect) {
        // Na metade direita as opções abrem para a esquerda; a letra fica sempre sob o dedo.
        let opensLeft = options.count > 1 && anchor.midX > bounds.midX
        let options = opensLeft ? options.reversed() : options
        self.options = options
        selectedIndex = opensLeft ? options.count - 1 : 0
        let width = max(CGFloat(options.count) * Self.optionWidth, anchor.width)
        let ideal = options.count == 1 ? anchor.midX - width / 2
            : opensLeft ? anchor.maxX - width : anchor.minX
        let x = min(max(ideal, bounds.minX + 2), bounds.maxX - width - 2)
        super.init(frame: CGRect(x: x, y: anchor.minY - Self.height + 4, width: width, height: Self.height))
        isUserInteractionEnabled = false
        backgroundColor = .regularKey
        layer.cornerRadius = 8
        layer.shadowOpacity = 0.3
        layer.shadowRadius = 3
        layer.shadowOffset = CGSize(width: 0, height: 1)
        let optionWidth = width / CGFloat(options.count)
        for (index, option) in options.enumerated() {
            let label = UILabel(frame: CGRect(
                x: CGFloat(index) * optionWidth, y: 0, width: optionWidth, height: Self.height
            ).insetBy(dx: 2, dy: 4))
            label.text = option
            label.textAlignment = .center
            label.font = .systemFont(ofSize: options.count == 1 ? 30 : 24)
            label.layer.cornerRadius = 6
            label.clipsToBounds = true
            addSubview(label)
            labels.append(label)
        }
        updateSelection()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) não é usado") }

    func select(at x: CGFloat) {
        let index = Int((x - frame.minX) / (frame.width / CGFloat(options.count)))
        selectedIndex = min(max(index, 0), options.count - 1)
        updateSelection()
    }

    private func updateSelection() {
        guard options.count > 1 else { return }
        for (index, label) in labels.enumerated() {
            label.backgroundColor = index == selectedIndex ? .systemBlue : .clear
            label.textColor = index == selectedIndex ? .white : .label
        }
    }
}

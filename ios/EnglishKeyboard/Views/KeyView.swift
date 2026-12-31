import CompanionCore
import UIKit

/// Desenho de uma tecla. Os toques são tratados pelo `KeyboardView`.
final class KeyView: UIView {
    let key: Key
    var onActivate: (() -> Void)?
    var isHighlighted = false { didSet { updateColors() } }

    private let face = UIView()
    private let label = UILabel()
    private let icon = UIImageView()

    init(key: Key) {
        self.key = key
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        isAccessibilityElement = true
        accessibilityTraits = .keyboardKey
        face.layer.cornerRadius = 6
        face.layer.shadowOffset = CGSize(width: 0, height: 1)
        face.layer.shadowRadius = 0
        face.layer.shadowOpacity = 0.25
        label.textAlignment = .center
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.6
        icon.contentMode = .center
        icon.tintColor = .label
        addSubview(face)
        face.addSubview(label)
        face.addSubview(icon)
        updateColors()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) não é usado") }

    override func layoutSubviews() {
        super.layoutSubviews()
        face.frame = bounds.insetBy(dx: 3, dy: 5)
        label.frame = face.bounds.insetBy(dx: 2, dy: 0)
        icon.frame = face.bounds
        face.layer.shadowPath = UIBezierPath(roundedRect: face.bounds, cornerRadius: 6).cgPath
    }

    override func accessibilityActivate() -> Bool {
        onActivate?()
        return true
    }

    func update(shift: ShiftState, enterTitle: String) {
        switch key {
        case .character(let character):
            show(shift.isUppercase ? character.uppercased() : character, size: 23)
        case .space:
            show("espaço", size: 16)
        case .enter:
            show(enterTitle, size: 16)
        case .page(.letters):
            show("ABC", size: 16)
        case .page(.numbers):
            show("123", size: 16)
        case .page(.symbols):
            show("#+=", size: 16)
        case .backspace:
            show(symbol: "delete.left", spoken: "apagar")
        case .nextKeyboard:
            show(symbol: "globe", spoken: "próximo teclado")
        case .shift:
            let symbol = switch shift {
            case .off: "shift"
            case .on: "shift.fill"
            case .locked: "capslock.fill"
            }
            show(symbol: symbol, spoken: "maiúsculas")
        }
    }

    private func show(_ title: String, size: CGFloat) {
        label.text = title
        label.font = .systemFont(ofSize: size)
        accessibilityLabel = title
    }

    private func show(symbol: String, spoken: String) {
        icon.image = UIImage(
            systemName: symbol, withConfiguration: UIImage.SymbolConfiguration(pointSize: 18)
        )
        accessibilityLabel = spoken
    }

    private func updateColors() {
        let isSpecial = switch key {
        case .character, .space: false
        default: true
        }
        face.backgroundColor = isSpecial != isHighlighted ? .specialKey : .regularKey
    }
}

extension UIColor {
    static let regularKey = UIColor { traits in
        traits.userInterfaceStyle == .dark ? UIColor(white: 0.42, alpha: 1) : .white
    }
    static let specialKey = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(white: 0.27, alpha: 1)
            : UIColor(red: 0.67, green: 0.69, blue: 0.73, alpha: 1)
    }
}

import CompanionCore
import UIKit

@MainActor
protocol KeyboardViewDelegate: AnyObject {
    func keyboardView(_ view: KeyboardView, didInsert text: String)
    func keyboardViewDidTapSpace(_ view: KeyboardView)
    func keyboardViewDidTapEnter(_ view: KeyboardView)
    func keyboardViewDidDeleteBackward(_ view: KeyboardView)
    func keyboardViewDidDeleteWord(_ view: KeyboardView)
}

/// Desenha as teclas e trata todos os toques. Uma tecla é confirmada ao soltar o dedo ou quando
/// o próximo dedo toca a tela, para não perder nem inverter letras com dois polegares.
final class KeyboardView: UIView {
    weak var delegate: (any KeyboardViewDelegate)?
    let nextKeyboardButton = UIButton(type: .custom)

    var needsNextKeyboardKey = false {
        didSet { if oldValue != needsNextKeyboardKey { rebuild() } }
    }
    var enterTitle = "retorno" { didSet { refreshKeys() } }
    var shift = ShiftState.off { didSet { refreshKeys() } }
    private(set) var page = KeyboardPage.letters

    private final class Press {
        var index: Int
        var popup: KeyPopup?
        var timer: Timer?
        init(index: Int) { self.index = index }
    }

    private var keys: [PlacedKey] = []
    private var keyViews: [KeyView] = []
    private var presses: [UITouch: Press] = [:]
    private var laidOutSize = CGSize.zero
    private var lastShiftTap: TimeInterval = 0

    override init(frame: CGRect) {
        super.init(frame: frame)
        isMultipleTouchEnabled = true
        // Em teclados, o iOS ignora toques em áreas totalmente transparentes.
        backgroundColor = UIColor(white: 0.5, alpha: 0.01)
        addSubview(nextKeyboardButton)
        rebuild()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) não é usado") }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard laidOutSize != bounds.size else { return }
        cancelPresses()
        laidOutSize = bounds.size
        placeKeys()
    }

    func show(_ newPage: KeyboardPage) {
        guard page != newPage else { return }
        page = newPage
        rebuild()
    }

    func cancelPresses() {
        for press in presses.values { release(press) }
        presses.removeAll()
    }

    // MARK: - Montagem

    private func rebuild() {
        cancelPresses()
        keyViews.forEach { $0.removeFromSuperview() }
        keys = KeyboardLayout.place(page, needsNextKeyboardKey: needsNextKeyboardKey, in: bounds.size)
        keyViews = keys.map { placed in
            let view = KeyView(key: placed.key)
            view.onActivate = { [weak self] in self?.activate(placed.key) }
            insertSubview(view, belowSubview: nextKeyboardButton)
            return view
        }
        nextKeyboardButton.isHidden = !needsNextKeyboardKey
        nextKeyboardButton.accessibilityLabel = "próximo teclado"
        placeKeys()
        refreshKeys()
    }

    private func placeKeys() {
        keys = KeyboardLayout.place(page, needsNextKeyboardKey: needsNextKeyboardKey, in: bounds.size)
        for (view, placed) in zip(keyViews, keys) {
            view.frame = placed.frame
            if placed.key == .nextKeyboard { nextKeyboardButton.frame = placed.frame }
        }
    }

    private func refreshKeys() {
        keyViews.forEach { $0.update(shift: shift, enterTitle: enterTitle) }
    }

    // MARK: - Toques

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches.sorted(by: { $0.timestamp < $1.timestamp }) {
            for other in Array(presses.keys) {
                // Confirmar uma tecla pode trocar o layout e cancelar as demais.
                if let press = presses.removeValue(forKey: other) { commit(press) }
            }
            begin(touch)
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            guard let press = presses[touch] else { continue }
            let point = touch.location(in: self)
            if let popup = press.popup, popup.options.count > 1 {
                popup.select(at: point.x)
            } else if case .character = keys[press.index].key,
                      let index = KeyboardLayout.index(at: point, in: keys), index != press.index,
                      case .character = keys[index].key {
                release(press)
                press.index = index
                highlight(press)
            }
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            if let press = presses.removeValue(forKey: touch) { commit(press) }
        }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            if let press = presses.removeValue(forKey: touch) { release(press) }
        }
    }

    private func begin(_ touch: UITouch) {
        guard let index = KeyboardLayout.index(at: touch.location(in: self), in: keys) else { return }
        switch keys[index].key {
        case .shift:
            tapShift(at: touch.timestamp)
        case .backspace:
            let press = Press(index: index)
            presses[touch] = press
            keyViews[index].isHighlighted = true
            delegate?.keyboardViewDidDeleteBackward(self)
            repeatDelete(press, after: 0.45, count: 0)
        case .nextKeyboard:
            break
        default:
            let press = Press(index: index)
            presses[touch] = press
            highlight(press)
        }
    }

    private func highlight(_ press: Press) {
        let placed = keys[press.index]
        keyViews[press.index].isHighlighted = true
        guard case .character(let character) = placed.key else { return }
        showPopup([display(character)], for: press)
        let alternates = placed.key.alternates
        guard !alternates.isEmpty else { return }
        press.timer = schedule(after: 0.35) { [weak self, weak press] in
            guard let self, let press else { return }
            self.showPopup(alternates.map(self.display), for: press)
        }
    }

    private func showPopup(_ options: [String], for press: Press) {
        press.popup?.removeFromSuperview()
        let popup = KeyPopup(options: options, above: keys[press.index].frame, within: bounds)
        addSubview(popup)
        press.popup = popup
    }

    private func release(_ press: Press) {
        press.timer?.invalidate()
        press.timer = nil
        press.popup?.removeFromSuperview()
        press.popup = nil
        if keyViews.indices.contains(press.index) { keyViews[press.index].isHighlighted = false }
    }

    private func commit(_ press: Press) {
        let text = press.popup?.selected
        let key = keys[press.index].key
        release(press)
        if key == .backspace { return }
        if let text {
            insert(text)
        } else {
            activate(key)
        }
    }

    private func repeatDelete(_ press: Press, after delay: TimeInterval, count: Int) {
        press.timer = schedule(after: delay) { [weak self, weak press] in
            guard let self, let press else { return }
            // Como no teclado da Apple: depois de algumas letras, passa a apagar palavras.
            let deletesWords = count >= 10
            if deletesWords {
                self.delegate?.keyboardViewDidDeleteWord(self)
            } else {
                self.delegate?.keyboardViewDidDeleteBackward(self)
            }
            self.repeatDelete(press, after: deletesWords ? 0.22 : 0.1, count: count + 1)
        }
    }

    private func schedule(after delay: TimeInterval, _ action: @escaping @MainActor () -> Void) -> Timer {
        let timer = Timer(timeInterval: delay, repeats: false) { _ in
            MainActor.assumeIsolated { action() }
        }
        RunLoop.main.add(timer, forMode: .common)
        return timer
    }

    // MARK: - Ações

    private func activate(_ key: Key) {
        switch key {
        case .character(let character): insert(display(character))
        case .space: delegate?.keyboardViewDidTapSpace(self)
        case .enter: delegate?.keyboardViewDidTapEnter(self)
        case .backspace: delegate?.keyboardViewDidDeleteBackward(self)
        case .shift: tapShift(at: ProcessInfo.processInfo.systemUptime)
        case .page(let page): show(page)
        case .nextKeyboard: nextKeyboardButton.sendActions(for: .touchUpInside)
        }
    }

    private func insert(_ text: String) {
        delegate?.keyboardView(self, didInsert: text)
    }

    private func tapShift(at time: TimeInterval) {
        shift.tap(isDoubleTap: time - lastShiftTap < 0.3)
        lastShiftTap = time
    }

    private func display(_ character: String) -> String {
        shift.isUppercase && page == .letters ? character.uppercased() : character
    }
}

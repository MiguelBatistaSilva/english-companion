#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation

public enum KeyboardPage: Equatable, Sendable {
    case letters, numbers, symbols
}

public enum Key: Equatable, Sendable {
    case character(String)
    case space, enter, backspace, shift, nextKeyboard
    case page(KeyboardPage)

    /// Opções exibidas ao segurar a tecla; a primeira é a própria tecla.
    public var alternates: [String] {
        guard case .character(let character) = self else { return [] }
        let options: [String: [String]] = [
            "a": ["á", "ã", "â", "à"], "e": ["é", "ê"], "i": ["í"],
            "o": ["ó", "õ", "ô"], "u": ["ú", "ü"], "c": ["ç"],
            ".": ["?", "!", ","], "$": ["R$", "€", "£"], "-": ["–", "—"],
        ]
        return options[character].map { [character] + $0 } ?? []
    }
}

public struct PlacedKey: Equatable, Sendable {
    public let key: Key
    /// Área de toque. O desenho da tecla é menor que ela.
    public let frame: CGRect
}

public enum KeyboardLayout {
    private typealias Item = (key: Key, width: CGFloat)
    /// Cada linha tem dez unidades de largura.
    private static let unitsPerRow: CGFloat = 10

    public static func place(
        _ page: KeyboardPage, needsNextKeyboardKey: Bool, in size: CGSize
    ) -> [PlacedKey] {
        let rows = rows(for: page, needsNextKeyboardKey: needsNextKeyboardKey)
        let unit = size.width / unitsPerRow
        let height = size.height / CGFloat(rows.count)
        return rows.enumerated().flatMap { index, row in
            let total = row.reduce(0) { $0 + $1.width }
            var x = (unitsPerRow - total) / 2 * unit
            return row.map { item in
                defer { x += item.width * unit }
                return PlacedKey(key: item.key, frame: CGRect(
                    x: x, y: CGFloat(index) * height, width: item.width * unit, height: height
                ))
            }
        }
    }

    /// Tecla mais próxima do toque, para que os vãos entre teclas também respondam.
    public static func index(at point: CGPoint, in keys: [PlacedKey]) -> Int? {
        keys.indices.min { distance(point, keys[$0].frame) < distance(point, keys[$1].frame) }
    }

    private static func distance(_ point: CGPoint, _ frame: CGRect) -> CGFloat {
        let dx = max(frame.minX - point.x, 0, point.x - frame.maxX)
        let dy = max(frame.minY - point.y, 0, point.y - frame.maxY)
        return dx * dx + dy * dy
    }

    private static func rows(for page: KeyboardPage, needsNextKeyboardKey: Bool) -> [[Item]] {
        let content: [[Item]] = switch page {
        case .letters:
            [
                characters("qwertyuiop"),
                characters("asdfghjkl"),
                [(.shift, 1.5)] + characters("zxcvbnm") + [(.backspace, 1.5)],
            ]
        case .numbers:
            [
                characters("1234567890"),
                characters("-/:;()$&@\""),
                [(.page(.symbols), 1.5)] + characters(".,?!'", width: 1.4) + [(.backspace, 1.5)],
            ]
        case .symbols:
            [
                characters("[]{}#%^*+="),
                characters("_\\|~<>€£¥•"),
                [(.page(.numbers), 1.5)] + characters(".,?!'", width: 1.4) + [(.backspace, 1.5)],
            ]
        }
        let pageKey: Item = (.page(page == .letters ? .numbers : .letters), 1.5)
        let nextKeyboard: [Item] = needsNextKeyboardKey ? [(.nextKeyboard, 1.2)] : []
        let spaceWidth: CGFloat = needsNextKeyboardKey ? 4 : 5.2
        return content + [
            [pageKey] + nextKeyboard + [(.space, spaceWidth), (.character("."), 1.1), (.enter, 2.2)],
        ]
    }

    private static func characters(_ text: String, width: CGFloat = 1) -> [Item] {
        text.map { (.character(String($0)), width) }
    }
}

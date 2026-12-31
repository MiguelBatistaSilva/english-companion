public enum ShiftState: Equatable, Sendable {
    case off, on, locked

    public var isUppercase: Bool { self != .off }

    /// Toque simples alterna; toque duplo trava as maiúsculas.
    public mutating func tap(isDoubleTap: Bool) {
        switch self {
        case .off: self = isDoubleTap ? .locked : .on
        case .on: self = isDoubleTap ? .locked : .off
        case .locked: self = .off
        }
    }
}

public enum Capitalization {
    /// Maiúscula automática no começo do texto e depois de encerrar uma frase.
    public static func startsSentence(after context: String) -> Bool {
        guard let last = context.last else { return true }
        if last.isNewline { return true }
        guard last.isWhitespace else { return false }
        guard let previous = context.last(where: { !$0.isWhitespace }) else { return true }
        return ".!?…".contains(previous)
    }

    /// Dois espaços seguidos viram ponto e espaço, como no teclado da Apple.
    public static func shouldInsertPeriod(after context: String) -> Bool {
        guard context.last == " " else { return false }
        guard let previous = context.dropLast().last else { return false }
        return previous.isLetter || previous.isNumber
    }
}

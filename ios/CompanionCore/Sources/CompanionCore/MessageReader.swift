/// Campo de texto visto pelo teclado: só o trecho em volta do cursor.
@MainActor
public protocol TextWindow {
    var contextBefore: String { get }
    var contextAfter: String { get }
    func moveCursor(by offset: Int)
    /// Espera o app aplicar o movimento do cursor.
    func settle() async
}

/// Lê a mensagem inteira andando com o cursor, frase por frase, e o devolve ao lugar.
/// Nenhuma tecla pode ser aplicada durante a leitura.
@MainActor
public enum MessageReader {
    private static let maximumSteps = 20

    public static func read(_ window: some TextWindow) async -> (before: String, after: String)? {
        let start = (before: window.contextBefore, after: window.contextAfter)
        let before = await walk(window, direction: -1)
        guard await goBack(window, to: start, by: before.count) else { return nil }
        let after = await walk(window, direction: 1)
        guard await goBack(window, to: start, by: -after.count) else { return nil }
        return (before, after)
    }

    private static func walk(_ window: some TextWindow, direction: Int) async -> String {
        var collected = ""
        for _ in 0..<maximumSteps where collected.count <= Draft.maximumLength {
            let old = (before: window.contextBefore, after: window.contextAfter)
            var piece = direction < 0 ? old.before : old.after
            // Emojis podem valer mais de uma posição; não arrisca perder o lugar do cursor.
            guard piece.allSatisfy({ $0.utf16.count == 1 }) else { break }
            // Sem contexto pode ser o fim do texto ou uma quebra de linha.
            if piece.isEmpty { piece = "\n" }
            window.moveCursor(by: direction * piece.count)
            guard await waitUntil(window, { $0.contextBefore != old.before || $0.contextAfter != old.after })
            else { break }
            collected = direction < 0 ? piece + collected : collected + piece
        }
        return collected
    }

    private static func goBack(
        _ window: some TextWindow, to start: (before: String, after: String), by offset: Int
    ) async -> Bool {
        guard offset != 0 else { return true }
        window.moveCursor(by: offset)
        return await waitUntil(window) {
            $0.contextBefore == start.before && $0.contextAfter == start.after
        }
    }

    /// Alguns apps demoram a informar o novo trecho; confere mais de uma vez antes de desistir.
    private static func waitUntil<Window: TextWindow>(
        _ window: Window, _ condition: (Window) -> Bool
    ) async -> Bool {
        for _ in 0..<3 {
            await window.settle()
            if condition(window) { return true }
        }
        return false
    }
}

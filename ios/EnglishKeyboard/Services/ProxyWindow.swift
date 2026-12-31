import CompanionCore
import UIKit

/// Liga o leitor de mensagens ao campo de texto do app.
struct ProxyWindow: TextWindow {
    let proxy: any UITextDocumentProxy

    var contextBefore: String { proxy.documentContextBeforeInput ?? "" }
    var contextAfter: String { proxy.documentContextAfterInput ?? "" }

    func moveCursor(by offset: Int) {
        proxy.adjustTextPosition(byCharacterOffset: offset)
    }

    func settle() async {
        try? await Task.sleep(for: .milliseconds(60))
    }
}

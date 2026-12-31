import Foundation

/// O app escreve; o teclado apenas lê. O iOS permite a leitura mesmo sem Full Access.
enum SharedStore {
    private static let fileName = "spike-config.txt"

    /// Vem do Info.plist porque ferramentas de instalação podem trocar o identificador do grupo.
    private static var groupIdentifier: String {
        // Chave gravada pelo AltStore ao reassinar; ausente nas demais instalações.
        if let groups = Bundle.main.object(forInfoDictionaryKey: "ALTAppGroups") as? [String],
           let first = groups.first {
            return first
        }
        return Bundle.main.object(forInfoDictionaryKey: "ECAppGroup") as? String ?? ""
    }

    private static var fileURL: URL? {
        FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: groupIdentifier)?
            .appendingPathComponent(fileName)
    }

    static func write(_ value: String) throws {
        guard let fileURL else { throw CocoaError(.fileNoSuchFile) }
        try Data(value.utf8).write(to: fileURL, options: .atomic)
    }

    static func readStatus() -> String {
        guard let fileURL else { return "FALHOU: grupo indisponível nesta instalação" }
        do {
            return "OK, código \(try String(contentsOf: fileURL, encoding: .utf8))"
        } catch {
            return "FALHOU: arquivo ilegível ou ainda não gravado pelo app"
        }
    }
}

enum Languages {
    // Identificadores completos: "pt" e "en" podem não casar com o pacote instalado.
    static let source = Locale.Language(identifier: "pt-BR")
    static let target = Locale.Language(identifier: "en-US")
}

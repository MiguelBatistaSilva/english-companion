import Foundation

/// O app escreve; o teclado apenas lê. O iOS permite a leitura mesmo sem Full Access.
enum SharedStore {
    private static let fileName = "spike-config.txt"

    /// Ferramentas de instalação podem trocar o identificador do grupo ao reassinar.
    /// O perfil de assinatura embutido diz qual grupo foi realmente concedido.
    private static var candidateGroups: [String] {
        let declared = Bundle.main.object(forInfoDictionaryKey: "ECAppGroup") as? String
        let altStore = Bundle.main.object(forInfoDictionaryKey: "ALTAppGroups") as? [String]
        return SigningProfile.appGroups().sorted() + (altStore ?? []) + [declared].compactMap(\.self)
    }

    private static var fileURL: URL? {
        for group in candidateGroups {
            if let url = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group) {
                return url.appendingPathComponent(fileName)
            }
        }
        return nil
    }

    static func write(_ value: String) throws {
        guard let fileURL else { throw CocoaError(.fileNoSuchFile) }
        try Data(value.utf8).write(to: fileURL, options: .atomic)
    }

    static func readStatus() -> String {
        guard let fileURL else { return "FALHOU: sem grupo (\(SigningProfile.appGroups().count) na assinatura)" }
        do {
            return "OK, código \(try String(contentsOf: fileURL, encoding: .utf8))"
        } catch {
            return "FALHOU: arquivo ilegível ou ainda não gravado pelo app"
        }
    }
}

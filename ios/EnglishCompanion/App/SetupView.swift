import SwiftUI
import Translation

/// Tela única da prova técnica: prepara o aparelho e oferece um campo para testar o teclado.
struct SetupView: View {
    @State private var downloadRequest: TranslationSession.Configuration?
    @State private var languageStatus = "Verificando…"
    @State private var sharedStatus = "Ainda não gravado"
    @State private var sample = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("1. Baixar os idiomas") {
                    Text(languageStatus)
                    Button("Baixar português e inglês") {
                        if downloadRequest == nil {
                            downloadRequest = .init(source: Languages.source, target: Languages.target)
                        } else {
                            downloadRequest?.invalidate()
                        }
                    }
                }
                Section("2. Gravar a configuração de teste") {
                    Text(sharedStatus)
                    Button("Gravar código") { writeCode() }
                }
                Section("3. Ativar o teclado") {
                    Text("Ajustes → Geral → Teclado → Teclados → Adicionar Novo Teclado → English Companion. Deixe o Acesso Total desligado no começo.")
                }
                Section("4. Testar aqui") {
                    TextField("Segure o 🌐 e escolha English Companion", text: $sample, axis: .vertical)
                        .lineLimit(3...6)
                }
            }
            .navigationTitle("Prova técnica")
        }
        .translationTask(downloadRequest) { session in
            do {
                try await session.prepareTranslation()
            } catch {
                languageStatus = "O download falhou ou foi cancelado"
                return
            }
            await refreshLanguageStatus()
        }
        .task { await refreshLanguageStatus() }
    }

    private func refreshLanguageStatus() async {
        switch await LanguageAvailability().status(from: Languages.source, to: Languages.target) {
        case .installed: languageStatus = "Idiomas instalados"
        case .supported: languageStatus = "Disponíveis, mas ainda não baixados"
        case .unsupported: languageStatus = "Par de idiomas não suportado neste aparelho"
        @unknown default: languageStatus = "Situação desconhecida"
        }
    }

    private func writeCode() {
        let code = String(Int.random(in: 1000...9999))
        do {
            try SharedStore.write(code)
            sharedStatus = "Código gravado: \(code). O teclado deve mostrar o mesmo."
        } catch {
            sharedStatus = "Falha ao gravar: grupo compartilhado indisponível nesta instalação"
        }
    }
}

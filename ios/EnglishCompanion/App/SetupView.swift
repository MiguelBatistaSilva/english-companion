import SwiftUI
import Translation

/// Tela única da prova técnica: prepara o aparelho e oferece um campo para testar o teclado.
struct SetupView: View {
    @State private var downloadRequest: TranslationSession.Configuration?
    @State private var languageStatus = "Verificando…"
    @State private var downloadStatus = ""
    @State private var probeStatus = "Ainda não testado"
    @State private var sharedStatus = "Ainda não gravado"
    @State private var sample = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("1. Baixar os idiomas") {
                    Text(languageStatus)
                    if !downloadStatus.isEmpty { Text(downloadStatus).foregroundStyle(.secondary) }
                    Button("Baixar português e inglês") {
                        downloadStatus = "Pedindo ao iOS…"
                        if downloadRequest == nil {
                            downloadRequest = .init(source: Languages.source, target: Languages.target)
                        } else {
                            downloadRequest?.invalidate()
                        }
                    }
                }
                Section("Testar a tradução dentro do app") {
                    Text(probeStatus)
                    Button("Traduzir uma frase de exemplo") { Task { await probe() } }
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
                downloadStatus = "O iOS concluiu o pedido"
            } catch {
                downloadStatus = "FALHOU: \(TranslationProbe.describe(error))"
            }
            await refreshLanguageStatus()
        }
        .task { await refreshLanguageStatus() }
    }

    private func refreshLanguageStatus() async {
        languageStatus = "Idiomas: \(await Languages.statusText())"
    }

    private func probe() async {
        probeStatus = "Traduzindo…"
        do {
            probeStatus = "OK: \(try await TranslationProbe.translate("Estou chegando, espere um pouco."))"
        } catch {
            probeStatus = "FALHOU: \(TranslationProbe.describe(error))"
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

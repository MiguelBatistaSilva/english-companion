import SwiftUI
import Translation

/// Prepara o iPhone para usar o teclado e oferece um campo de teste.
struct SetupView: View {
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @State private var downloadRequest: TranslationSession.Configuration?
    @State private var languageStatus = "verificando…"
    @State private var downloadStatus = ""
    @State private var sample = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("1. Idiomas") {
                    LabeledContent("Português e inglês", value: languageStatus)
                    if !downloadStatus.isEmpty { Text(downloadStatus).foregroundStyle(.secondary) }
                    Button("Baixar idiomas") {
                        downloadStatus = "Pedindo ao iOS…"
                        if downloadRequest == nil {
                            downloadRequest = .init(source: Languages.source, target: Languages.target)
                        } else {
                            downloadRequest?.invalidate()
                        }
                    }
                }
                Section {
                    Text("Ajustes → Geral → Teclado → Teclados → Adicionar Novo Teclado → English Companion")
                    Text("Toque em English Companion na lista e ligue Permitir Acesso Total.")
                    Button("Abrir Ajustes") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    }
                } header: {
                    Text("2. Teclado")
                } footer: {
                    Text("O iOS só permite traduzir dentro do teclado com o Acesso Total. O texto é traduzido no próprio iPhone: o English Companion não o guarda nem o envia pela internet. Sem o Acesso Total, o teclado digita, mas não traduz.")
                }
                Section {
                    TextField("Segure o 🌐 e escolha English Companion", text: $sample, axis: .vertical)
                        .lineLimit(3...6)
                } header: {
                    Text("3. Experimentar")
                } footer: {
                    Text("Toque na tradução para trocar o português pelo inglês e toque de novo para desfazer. Auto: liga ou desliga a tradução enquanto você digita. Segure uma letra para ver os acentos.")
                }
            }
            .navigationTitle("English Companion")
        }
        .translationTask(downloadRequest) { session in
            do {
                try await session.prepareTranslation()
                downloadStatus = "O iOS concluiu o pedido"
            } catch {
                downloadStatus = "Não foi possível baixar: \(TranslationFailure.describe(error))"
            }
            await refreshLanguageStatus()
        }
        .task(id: scenePhase) {
            if scenePhase == .active { await refreshLanguageStatus() }
        }
    }

    private func refreshLanguageStatus() async {
        languageStatus = await Languages.statusText()
    }
}

# English Companion

Teclado para iPhone que mostra, enquanto você digita em português, a tradução em inglês.

**Situação:** protótipo (versão 0.4.0). A tradução acontece no próprio iPhone, sem servidor, e exige iOS 26 e o Acesso Total ligado.

- [Planejamento](docs/PLANEJAMENTO.md)
- [Como instalar e testar no iPhone](docs/PROVA_TECNICA.md)

## Testar a lógica central

Funciona no Windows com o [Swift](https://www.swift.org/install/windows/) instalado:

```bash
swift test --package-path ios/CompanionCore
```

O app e o teclado só compilam em macOS. O GitHub Actions faz isso a cada push e publica o arquivo `EnglishCompanion-ipa`.

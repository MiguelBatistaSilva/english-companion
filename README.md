# English Companion

Teclado para iPhone que mostra, enquanto você digita em português, a tradução em inglês.

**Situação:** prova técnica (Fase 1). O teclado atual é descartável e serve só para responder aos testes T1 a T5.

- [Planejamento](docs/PLANEJAMENTO.md)
- [Como instalar e testar no iPhone](docs/PROVA_TECNICA.md)

## Testar a lógica central

Funciona no Windows com o [Swift](https://www.swift.org/install/windows/) instalado:

```bash
swift test --package-path ios/CompanionCore
```

O app e o teclado só compilam em macOS. O GitHub Actions faz isso a cada push e publica o arquivo `EnglishCompanion-ipa`.

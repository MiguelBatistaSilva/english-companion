# English Companion: planejamento técnico (Fase 1)

Situação: **arquitetura aprovada**; caminho gratuito escolhido. Prova técnica [concluída](PROVA_TECNICA.md). Em andamento: Fase 2, com a tradução local da Fase 3a.

**Mudanças depois da prova técnica**
- Tradução local exige Full Access (T1).
- O WhatsApp informa só a última frase (T3). O teclado guarda em memória o que foi digitado nele para traduzir a mensagem inteira; para texto colado ou digitado em outro teclado, a 0.4.0 lê a mensagem movendo o cursor e o devolve ao lugar.
- Sem App Group na instalação gratuita (T4), as preferências ficam no próprio teclado. O compartilhamento com o app volta se houver conta paga.
- O áudio funciona (T5), mas saiu do teclado na 0.4.0 para dar espaço à tradução. Memória entre 17 e 18 MB (T2).
- Botão "Usar" aprovado: troca o português pelo inglês, com "Desfazer". Na 0.5.0 a própria tradução virou o botão; "Auto" fica na faixa de sugestões. Na 0.6.0, tocar de novo na frase desfaz a troca.
- Ortografia (0.4.0): sugestões do corretor do iOS; sozinho, o teclado só acrescenta acentos sem ambiguidade. A 0.7.0 também corrige um erro de toque por palavra quando há uma única opção; ⌫ desfaz.
Os riscos vêm antes das soluções, como pedido; por isso o item 9 da sua lista aparece como seção 2.

**Como ler as afirmações:** `[Doc]` está na documentação oficial (links no fim). `[Relato]` vem de desenvolvedores, sem confirmação da Apple. `[Validar]` precisa de teste em iPhone. Metas e números de projeto são propostas minhas.

---

## 1. Avaliação de viabilidade

**Conclusão: viável, com uma mudança importante na arquitetura.** A especificação faz toda tradução depender de backend, e portanto de Allow Full Access. A Apple exige que o teclado "permaneça funcional sem acesso completo à rede e sem exigir acesso completo" (diretriz 4.4.1) `[Doc]`. Proponho dois motores: tradução **no próprio iPhone** como padrão e **IA na nuvem** como opção.

| Requisito | Viável? | Condição |
|---|---|---|
| Teclado com letras, números, símbolos, shift, enter, backspace | Sim | Tudo é construído do zero; ver risco R2 |
| Alternar para outro teclado | Sim | Obrigatório. O sistema informa quando a tecla precisa aparecer `[Doc]` |
| Área superior de tradução | Sim | Só dentro da área do próprio teclado `[Doc]` |
| Tradução automática | Sim | Sobre o trecho próximo ao cursor, não sobre a conversa |
| Tradução no aparelho | **Sim, com Full Access** | iOS 26+, idiomas já baixados. Confirmado em iPhone (T1) |
| Tradução por IA | Sim | Full Access + consentimento explícito |
| Consulta de palavra | Sim, adaptada | O teclado não seleciona texto do app. O usuário toca nas palavras **exibidas na nossa barra** |
| Pronúncia em áudio | Condicional | Sem Full Access não há acesso ao alto-falante `[Doc]`. Com ele: `[Validar]` |
| Pronúncia escrita (IPA) | Só pela nuvem | Não encontrei API nativa que forneça isso |
| Senhas | Não se aplica | O iOS troca pelo teclado do sistema `[Doc]` |

### Por que tradução no aparelho

O framework Translation da Apple processa o texto no dispositivo e, desde o iOS 26, permite criar uma sessão sem interface SwiftUI, desde que os idiomas estejam instalados `[Doc]`.

| | No aparelho | IA na nuvem |
|---|---|---|
| Full Access | Obrigatório, segundo o T1 | Obrigatório |
| Privacidade | Texto não sai do iPhone | Texto passa pelo backend e pelo provedor |
| Custo por uso | Zero | Por token |
| Offline | Sim | Não |
| Naturalidade e gírias | A medir | Expectativa de ser melhor; a medir |
| iOS mínimo | 26.0 | Não depende disso |

**Resultado do T1 (31/12/2026, instalação gratuita):** no teclado, a tradução falhou com `unsupportedSourceLanguage` com Full Access desligado e funcionou em 673 ms com ele ligado. No app, funcionou. A documentação da Apple não descreve essa exigência.

Consequência: sem Full Access o produto é um teclado comum, que digita mas não traduz. O motor local continua sendo o padrão, porque o texto não sai do iPhone. Isso precisa ficar claro na tela de ativação.

---

## 2. Riscos técnicos da Custom Keyboard Extension

| # | Risco | Impacto | Prob. | Resposta |
|---|---|---|---|---|
| R1 | Translation só funciona no teclado com Full Access (T1); uma versão futura do iOS pode mudar isso | Alto | Média | Teclado digita sem Full Access; nuvem como alternativa; repetir o T1 a cada versão do iOS |
| R2 | **Perda da experiência do teclado Apple**: autocorreção, digitação por deslize e ditado não vêm prontos | Alto | Certa | MVP com acentos e digitação confiável; decidir autocorreção (dúvida 3) |
| R3 | Contexto incompleto: a API devolve o texto "ao redor" do cursor, sem garantir o campo inteiro. Há relato de só duas frases após colar `[Relato]` | Médio | Alta | Traduzir a frase atual; nunca prometer o texto todo |
| R4 | Encerramento por memória. A Apple não publica o limite; relatos vão de 30 a 60 MB `[Relato]` | Alto | Média | UIKit puro, sem bibliotecas pesadas; meta de 30 MB; medir em aparelho |
| R5 | Rejeição na App Store: 4.4.1 (Full Access) ou 5.1.2(i) (IA de terceiros sem consentimento claro) | Alto | Média | Funcionar sem Full Access; tela de consentimento que nomeia o provedor |
| R6 | Usuário recusar Full Access, pois o aviso do iOS assusta | Alto | Alta | A digitação funciona sem ele; explicar que a tradução é local e que nada sai do iPhone |
| R7 | Áudio não tocar a partir do teclado | Médio | Média | Testar (T5); se falhar, sai do MVP |
| R8 | Digitação travar ou perder letras | Alto | Média | Tradução nunca roda na thread principal; teste de digitação rápida |
| R9 | App hospedeiro bloquear teclados, ou o iOS trocar o teclado em campos de senha e telefone `[Doc]` | Baixo | Certa | Explicar no app; sem contorno |
| R10 | Tradução antiga aparecer sobre texto novo, ou de outra conversa | Alto | Alta | Revisão numerada + identificador do documento (seção 5) |
| R11 | Backend usado por terceiros, gerando custo | Alto | Média | Token por instalação, cotas e teto de gasto (seção 9) |
| R12 | Depurar sem Mac local torna cada correção mais lenta | Médio | Certa | Máximo de lógica testável no Windows; CI; Mac alugado só quando necessário |
| R13 | Idioma "suportado" mas não instalado, por usar `en` em vez de `en-US` `[Relato]` | Baixo | Média | Sempre usar identificador completo: `pt-BR`, `en-US` |

---

## 3. Arquitetura técnica recomendada

### Princípios

1. O teclado digita primeiro e traduz depois. Falha de tradução nunca afeta a digitação.
2. O caminho padrão não usa rede.
3. O motor de tradução é uma interface; interface visual e regras não sabem qual está em uso.
4. O app principal escreve as configurações; o teclado apenas lê. Isso funciona sem Full Access, porque a leitura do contêiner compartilhado é permitida e a escrita não `[Doc]`.

### Responsabilidades

| Componente | Faz | Não faz |
|---|---|---|
| **App iOS** (SwiftUI) | Configurações, tutorial de ativação, download dos idiomas, consentimento, obtenção do token do backend | Não recebe texto digitado |
| **Teclado** (UIKit) | Teclas, leitura do contexto, barra de tradução, escolha do motor | Não guarda histórico nem abre outros apps (proibido por 4.4.1) |
| **CompanionCore** (pacote Swift puro) | Debounce, descarte de respostas, filtros de privacidade, extração da frase, modelos e contratos | Não importa UIKit, SwiftUI nem Translation. Assim **compila e testa no Windows** |
| **Backend** (FastAPI) | Validação, cotas, chamada à IA, resposta em JSON | Não grava nem registra textos |

### Interfaces

| Interface | Onde | Implementações |
|---|---|---|
| `TranslationEngine` | CompanionCore | `OnDeviceEngine`, `CloudEngine`, `FakeEngine` (testes) |
| `SettingsStore` | CompanionCore | App Group; memória (testes) |
| `SpeechPlayer` | Teclado | Voz nativa do iOS |
| `AIProvider` | Backend | Um provedor inicial; `FakeProvider` (testes) |

### Backend

| Serviço pedido | Papel |
|---|---|
| `RequestValidator` | Tamanho, idiomas, formato; roda antes de qualquer gasto |
| `TranslationService` | Orquestra limites, prompt, chamada e resposta |
| `AIProvider` | Contrato do provedor; permite trocar de IA |
| `APIClient` | HTTP com timeout, uma nova tentativa e limite de concorrência |
| `Configuration` | Variáveis de ambiente e segredos |

O texto do usuário é tratado como **dado a traduzir**, nunca como instrução, e a resposta da IA é validada contra um esquema. Assim, digitar "ignore as instruções anteriores" deve resultar apenas na tradução dessa frase.

### Provedor e custo

Estimativa por tradução: 300 tokens de entrada e 60 de saída; 300 traduções por dia, 30 dias. O consumo real pode subir se o modelo usar raciocínio interno.

| Modelo | Preço por 1M tokens (entrada / saída) | Custo mensal estimado |
|---|---|---|
| Claude Haiku 5.5 | US$ 0,10 / US$ 0,50 | cerca de US$ 0,54 |
| Claude Sonnet 5.6 | US$ 2 / US$ 10 | cerca de US$ 10,80 |
| Claude Opus 5.6 | US$ 4 / US$ 20 | cerca de US$ 21,60 |

Recomendo começar pelo **Haiku 5.5**: frases curtas pedem baixa latência. O Opus 5.6 exige, em regra, retenção de dados por 30 dias, o que pesa contra a retenção mínima desejada. Antes de fixar o modelo, comparar com cerca de 100 frases reais em português, incluindo gírias, e com a tradução no aparelho. A política de retenção do provedor escolhido precisa ser lida antes de escrever o texto de consentimento.

---

## 4. Diagrama de componentes

```mermaid
flowchart LR
  subgraph iPhone
    HOST["App hospedeiro<br/>WhatsApp, Telegram, Instagram"]
    subgraph KB["Teclado (UIKit)"]
      KEYS["Teclas"]
      BAR["Barra de tradução"]
      CORE["CompanionCore<br/>regras e filtros"]
      LOCAL["OnDeviceEngine"]
      CLOUD["CloudEngine"]
    end
    APPLE["Apple Translation"]
    APP["App principal (SwiftUI)"]
    GROUP[("App Group<br/>configurações")]
  end
  subgraph Servidor
    API["FastAPI<br/>RequestValidator"]
    SVC["TranslationService"]
    AIP["AIProvider + APIClient"]
  end
  AI["Provedor de IA"]
  KEYS <-->|UITextDocumentProxy| HOST
  KEYS --> CORE
  CORE --> BAR
  CORE --> LOCAL
  LOCAL --> APPLE
  CORE -.->|Full Access e consentimento| CLOUD
  CLOUD -.->|HTTPS| API
  API --> SVC
  SVC --> AIP
  AIP -.->|HTTPS| AI
  APP -->|escreve| GROUP
  GROUP -->|lê| CORE
  APP -->|baixa idiomas| APPLE
```

Linhas tracejadas são o caminho opcional pela nuvem.

---

## 5. Fluxos de tradução

### Automática

```mermaid
flowchart TD
  A["Texto mudou"] --> B["Letra inserida na hora<br/>revisão +1, tarefa anterior cancelada"]
  B --> C{"Automática ligada e<br/>campo permitido?"}
  C -- não --> Z["Barra em repouso"]
  C -- sim --> D["Aguarda a pausa na digitação"]
  D --> E["Extrai a frase atual"]
  E --> F{"Texto válido e<br/>diferente do último?"}
  F -- não --> Z
  F -- sim --> G["Indicador de carregamento"]
  G --> H["Traduz no aparelho"]
  H --> I{"Mesma revisão e<br/>mesmo documento?"}
  I -- não --> J["Descarta"]
  I -- sim --> K["Mostra a tradução<br/>ou um erro discreto"]
```

### Manual

```mermaid
sequenceDiagram
  actor U as Usuário
  participant T as Teclado
  participant L as Motor local
  participant B as Backend
  participant P as IA
  U->>T: Toca em Traduzir
  T->>T: Cancela tarefa pendente e extrai a frase
  alt IA ligada, com Full Access e consentimento
    T->>B: POST /v1/translations
    B->>B: Valida, confere a cota
    B->>P: Pede a tradução
    P-->>B: Resposta estruturada
    B-->>T: Tradução em JSON
    opt Falha ou tempo esgotado
      T->>L: Traduz no aparelho
      L-->>T: Tradução com aviso
    end
  else Padrão
    T->>L: Traduz no aparelho
    L-->>T: Tradução
  end
  T->>U: Mostra, se a revisão ainda for a atual
```

### Parâmetros iniciais (ajustar com testes)

| Parâmetro | Valor |
|---|---|
| Debounce no aparelho / nuvem | 300 ms / 700 ms |
| Mínimo para tradução automática | 3 caracteres |
| Máximo por solicitação | 500 caracteres |
| Solicitações simultâneas por teclado | 1 |
| Timeout do teclado / da IA no backend | 6 s / 5 s no total, incluindo a nova tentativa |
| Cache | Só em memória, 20 itens, limpo ao fechar o teclado |

**Decisão proposta:** a tradução automática usa sempre o motor local. A nuvem só entra quando o usuário toca no botão. Isso limita o que sai do aparelho e o custo.

---

## 6. Estrutura de diretórios

```text
english-companion/
├── ios/
│   ├── project.yml                  # projeto Xcode descrito em texto (XcodeGen)
│   ├── EnglishCompanion/            # App/ Features/{Settings,Onboarding,Consent}/ Services/ Resources/
│   ├── EnglishKeyboard/             # KeyboardViewController.swift Views/ Services/ Resources/
│   ├── CompanionCore/               # pacote Swift; substitui Shared/
│   │   ├── Package.swift
│   │   ├── Sources/CompanionCore/   # Models/ Networking/ Configuration/ Translation/ Privacy/
│   │   └── Tests/CompanionCoreTests/
│   └── DemoHost/                    # app de teste com vários tipos de campo
├── backend/
│   ├── app/                         # main.py api/ services/ ai/ schemas/ core/
│   ├── tests/
│   └── requirements.txt
├── docs/
├── .github/workflows/               # core.yml backend.yml ios.yml
├── .gitignore
└── README.md
```

Ajustes em relação à sua proposta:

- `Shared/` vira o pacote `CompanionCore`, para testar no Windows.
- `project.yml` gera o projeto Xcode, que não é prático de criar ou editar no Windows.
- `requirements.txt` é arquivo, não pasta.
- Entram `DemoHost/` e `.github/workflows/`.

---

## 7. Contratos iniciais das APIs

Regras: HTTPS, JSON, versão no caminho, `Authorization: Bearer <token da instalação>`. Textos vão no corpo, nunca na URL, pois URLs costumam ir para logs.

### `POST /v1/translations`

```json
{
  "request_id": "6f1c2c1e-5c0f-4d0e-9d1b-0a3c5b7e9f10",
  "text": "Estou chegando, espere um pouco.",
  "source_language": "pt-BR",
  "target_language": "en-US",
  "tone": "casual"
}
```

`tone`: `casual` (padrão), `neutral` ou `formal`. Resposta `200`:

```json
{
  "request_id": "6f1c2c1e-5c0f-4d0e-9d1b-0a3c5b7e9f10",
  "translation": "I'm on my way, wait a moment.",
  "source_language": "pt-BR",
  "target_language": "en-US"
}
```

### `POST /v1/words/lookup`

```json
{
  "request_id": "0b9d7a52-3f5e-4b0a-8a55-2f8f1f0f6c21",
  "word": "chegando",
  "context": "Estou chegando, espere um pouco.",
  "source_language": "pt-BR",
  "target_language": "en-US"
}
```

`context` é opcional. Resposta `200` (`ipa` pode ser `null`):

```json
{
  "request_id": "0b9d7a52-3f5e-4b0a-8a55-2f8f1f0f6c21",
  "word": "chegando",
  "translation": "arriving",
  "ipa": "/əˈraɪvɪŋ/"
}
```

### `POST /v1/installations`

Chamado só pelo app principal; troca um código de convite por um token revogável. `GET /health` informa apenas se o serviço está no ar.

### Erros

```json
{
  "request_id": "6f1c2c1e-5c0f-4d0e-9d1b-0a3c5b7e9f10",
  "error": { "code": "rate_limited", "message": "Too many requests.", "retry_after_seconds": 20 }
}
```

| HTTP | `code` | Reação do teclado |
|---|---|---|
| 401 | `unauthorized` | Usa o motor local; avisa para abrir o app |
| 413 | `text_too_long` | Avisa o limite |
| 422 | `invalid_request` ou `unsupported_language` | Mensagem discreta, sem repetir |
| 429 | `rate_limited` ou `quota_exceeded` | Motor local até o prazo informado |
| 502 | `provider_error` ou `translation_refused` | Motor local |
| 503 | `overloaded` | Motor local |
| 504 | `provider_timeout` | Motor local |

A mensagem de erro nunca repete o texto enviado.

---

## 8. Desenvolvimento em Windows e compilação em macOS

### O que roda onde

| Atividade | Windows | CI macOS | iPhone |
|---|---|---|---|
| Backend: escrever, rodar, testar | Sim | - | - |
| CompanionCore: compilar, testar | Sim (toolchain oficial do Swift) | Sim | - |
| Telas SwiftUI e UIKit | Só editar | Compilar, testes de interface | Validar |
| Motor Apple Translation | Só editar | Compilar | **Único teste confiável**; há relato de que não roda no simulador |
| Full Access, memória, áudio | - | - | **Único lugar** |

Ferramentas no Windows: VS Code com extensão Swift, toolchain Swift (pede Visual Studio 2022 com SDK do Windows e C++), Python, Git.

### Caminho até o iPhone sem Mac

1. Push para o GitHub.
2. O runner macOS gera o projeto, compila e testa.
3. Você baixa o arquivo `.ipa` gerado.
4. Uma ferramenta de terceiros no Windows (Sideloadly ou AltStore) assina com um Apple ID gratuito e instala pelo cabo.

A assinatura gratuita vale 7 dias e precisa ser renovada. Se o projeto for distribuído, o envio passa a ser pelo TestFlight, com conta paga.

### Onde obter macOS

| Opção | Uso | Custo encontrado |
|---|---|---|
| **GitHub Actions** (recomendado) | Compilação e testes a cada mudança | Grátis em repositório público. Privado: US$ 12/mês incluídos no plano Free; a US$ 0,062/min, cerca de 190 min |
| **Mac alugado por dia** | Depurar layout, memória e falhas no Xcode | Scaleway anuncia a partir de € 0,11/h; mínimo de 24 h segundo artigo antigo. Confirmar |
| Mac mini próprio | Se a depuração remota virar gargalo | Decidir após a Fase 2 |

O Mac na nuvem não enxerga seu iPhone pelo cabo. Por isso o teclado precisa de uma tela de diagnóstico, presente só em builds de teste, com memória, tempos e erros, **sem conteúdo digitado**.

**SDK:** o App Store Connect exige Xcode 26+ `[Doc]`. O GitHub já oferece Xcode 26 e 27; fixar a versão no CI.

**Conta Apple:** começamos com a gratuita. O Apple Developer Program (US$ 99/ano; confirmar o valor local) só é necessário para TestFlight e App Store. `[Validar]` se o App Group funciona com a assinatura gratuita.

### Testes

| Camada | Verifica | Onde |
|---|---|---|
| Unidade, Core | Debounce, cancelamento, descarte, filtros, extração de frase | Windows e CI |
| Unidade, backend | Validação, limites, erros, ausência de texto nos logs | Windows e CI |
| Contrato | Os mesmos JSONs validados em Swift e Python | CI |
| Interface | Teclas e estados da barra no DemoHost | CI |
| Manual | WhatsApp, Telegram, Instagram, Safari, Notas; com e sem Full Access; sem internet | iPhone |

---

## 9. Segurança e privacidade

### Ameaças e controles

| Ameaça | Controle |
|---|---|
| Texto privado em logs ou relatórios de falha | Registrar só código, duração, tamanho e `request_id`; teste automático que envia um texto-marca e procura nos logs |
| Senha ou código enviado por engano | iOS bloqueia campos seguros. Além disso, não traduzir campos de senha, código de uso único, cartão, e-mail, URL ou número, nem textos só com dígitos. O filtro depende de o app hospedeiro identificar o campo; não é infalível |
| Chave da IA exposta | Existe só no servidor |
| Uso indevido do backend | Token por instalação, cotas por minuto e dia, teto de gasto no provedor |
| Interceptação | HTTPS obrigatório, sem exceções no App Transport Security |
| Vazamento entre conversas | Limpar barra e cache quando o documento muda |

Um token dentro de um app pode ser extraído. Para uso pessoal e testadores, convite com token revogável é suficiente. Antes da App Store, avaliar App Attest iniciado pelo app principal; sua disponibilidade em teclados é limitada e precisa ser conferida.

### Consentimento

A nuvem vem **desligada**. Para ligar, três condições: opção ativada, Full Access concedido e aceite de uma tela que informe o que é enviado, para qual provedor e com qual retenção. A Apple exige informar o envio a IA de terceiros e obter permissão explícita `[Doc]`. Também é obrigatória uma política de privacidade no app e na App Store. Como há dados pessoais de brasileiros, a LGPD se aplica; recomendo revisão jurídica antes da publicação.

### Retenção

| Dado | Onde | Prazo |
|---|---|---|
| Texto e tradução | Memória do teclado e do backend | Durante o uso |
| Métricas sem conteúdo | Backend | 30 dias |
| Token da instalação | iPhone; hash no backend | Até revogar |
| Configurações | App Group | Até remover o app |
| Texto no provedor de IA | Provedor | Conforme contrato; informar ao usuário |

---

## 10. Roadmap

Sem datas: o ritmo depende dos seus testes no iPhone. Cada fase só começa quando a anterior cumpre a saída.

### Fase 1: planejamento e prova técnica

Entregas: este plano aprovado, repositório, CI mínimo e um teclado de teste descartável.

| Teste | Pergunta | Se falhar |
|---|---|---|
| T1 | A tradução local funciona no teclado, **sem** Full Access? | Nuvem passa a ser essencial; rever produto e risco de rejeição |
| T2 | Quanta memória o teclado usa ao traduzir? | Simplificar ou descartar o motor local |
| T3 | Quanto texto WhatsApp, Telegram e Instagram entregam? | Ajustar extração da frase |
| T4 | O teclado lê as configurações sem Full Access? | Guardar ajustes no próprio teclado |
| T5 | A voz do iOS toca com Full Access? | Retirar áudio do MVP |

**Saída:** T1 a T4 respondidos em aparelho real e motor padrão definido.

### Fase 2: protótipo iOS
Teclado completo com acentos, app com tutorial e configurações, DemoHost, barra com motor falso.
**Saída:** é possível conversar no WhatsApp por 10 minutos sem falhas nem letras perdidas.

### Fase 3: tradução
3a: motor local, automática, manual e descarte de respostas. 3b: backend, provedor, cotas, consentimento e motor de nuvem.
**Saída:** critérios de tradução da seção 11 atendidos.

### Fase 4: complementos
Consulta de palavras, áudio (se T5 passou), tom da tradução, tratamento de situações excepcionais.

### Fase 5: testes e distribuição
Desempenho, segurança, acessibilidade (VoiceOver), política de privacidade e, se a conta paga for contratada, TestFlight e App Store.

---

## 11. Critérios de aceitação do MVP

O MVP cobre as Fases 1 a 3. Consulta de palavras e áudio ficam para a Fase 4.

**Teclado**
- [ ] Digita letras, acentos do português, números e símbolos; shift, enter, espaço, backspace contínuo e troca de teclado funcionam.
- [ ] Com Full Access **desligado**, digita normalmente e explica como ativar a tradução.
- [ ] Com Full Access **ligado**, traduz pelo motor local sem usar a rede.
- [ ] 200 caracteres em digitação rápida com dois polegares, sem perda ou inversão.
- [ ] Resposta visual da tecla em até 50 ms, mesmo durante uma tradução.

**Tradução**
- [ ] Automática aparece em até 1 s após a pausa em 95% dos casos (motor local).
- [ ] Manual pela nuvem aparece em até 2,5 s em 95% dos casos, em Wi-Fi.
- [ ] Em 100 alternâncias rápidas de texto e conversa, nenhuma tradução antiga é exibida.
- [ ] Em modo avião, o motor local traduz e a nuvem mostra erro sem travar.
- [ ] Pelo menos 90 de 100 frases de referência são avaliadas como corretas e naturais.

**Estabilidade**
- [ ] 30 minutos de uso contínuo sem encerramento; pico de memória até 30 MB.
- [ ] Funciona em WhatsApp, Telegram e Instagram.

**Privacidade**
- [ ] Com a nuvem desligada, a inspeção de rede mostra zero requisições do teclado.
- [ ] Nenhum texto digitado aparece em logs do app, teclado ou backend.
- [ ] A nuvem não liga sem consentimento registrado.

**Backend**
- [ ] Todos os erros da seção 7 têm teste automatizado; cotas e timeouts comprovados.

---

## 12. Dúvidas a resolver

| # | Dúvida | Minha recomendação |
|---|---|---|
| 1 | Adotar os dois motores, com o local como padrão? | **Aprovado** |
| 2 | Só **ver** a tradução, ou também **substituir** o texto em português pelo inglês com um toque? A especificação só fala em visualizar, então a mensagem seria enviada em português | **Incluir "Usar tradução"**. O contexto parcial (R3) limita a troca à frase atual |
| 3 | Autocorreção entra no MVP? | **Não**, mas é o maior risco de adoção; decidir após a Fase 2 |
| 4 | Aceita iOS 26 como mínimo? Qual é o modelo e a versão do seu iPhone? | **Sim**; preciso dos dados do aparelho |
| 5 | Uso pessoal/portfólio ou App Store? | **Uso pessoal primeiro**, sem fechar a porta para a loja |
| 6 | Pode assinar o Apple Developer Program? | **Decidido: começar pelo caminho gratuito** |
| 7 | Repositório público ou privado? | **Público**: macOS grátis no CI e serve de portfólio |
| 8 | Qual provedor de IA e onde hospedar o backend? | Claude Haiku 5.5; hospedagem pode esperar a Fase 3b |

As dúvidas 4 e 7 ainda bloqueiam o teste no iPhone. As demais podem esperar a prova técnica.

---

## Fontes

Apple:
- [Full Access em teclados](https://developer.apple.com/documentation/uikit/configuring-open-access-for-a-custom-keyboard)
- [Guia de teclados personalizados (arquivado)](https://developer.apple.com/library/archive/documentation/General/Conceptual/ExtensibilityPG/CustomKeyboard.html)
- [UIInputViewController](https://developer.apple.com/documentation/uikit/uiinputviewcontroller) e [UITextDocumentProxy](https://developer.apple.com/documentation/uikit/uitextdocumentproxy)
- [TranslationSession](https://developer.apple.com/documentation/translation/translationsession) e [criação sem interface, iOS 26+](https://developer.apple.com/documentation/translation/translationsession/init(installedsource:target:))
- [Diretrizes da App Store](https://developer.apple.com/app-store/review/guidelines/) e [requisitos de SDK](https://developer.apple.com/news/upcoming-requirements/)
- [Comparação de contas](https://developer.apple.com/support/compare-memberships/)

Infraestrutura:
- [Preços do GitHub Actions](https://docs.github.com/en/billing/reference/actions-runner-pricing) e [imagens macOS](https://github.com/actions/runner-images)
- [Swift para Windows](https://www.swift.org/install/windows/)
- [Scaleway Mac mini](https://www.scaleway.com/en/mac-mini-signup/)

Relatos, não oficiais:
- [Contexto truncado após colar](https://developer.apple.com/forums/thread/772158)
- [Limite de memória não documentado](https://developer.apple.com/forums/thread/743534) e [estimativa do React Native](https://reactnative.dev/docs/app-extensions)
- [Translation em teclado](https://dev.to/robert_053e1d7054bda7d838/why-my-ios-keyboard-dropped-letters-during-fast-two-thumb-typing-and-what-broke-next-f97) (lido só pelo resumo da busca)
- [Tradução indisponível no simulador](https://blakecrosley.com/blog/apple-translation-framework-on-device)

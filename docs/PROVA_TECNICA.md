# Prova técnica: instalar e testar no iPhone

> Concluída com a versão 0.2.0. Os passos de instalação continuam valendo; o painel de testes foi retirado na 0.3.0.

Requisitos: iPhone com iOS 26 ou superior, cabo e PC com Windows.

## Instalar (gratuito)

1. No GitHub, abra **Actions**, a última execução com sucesso, e baixe `EnglishCompanion-ipa`. Extraia o `.ipa` do zip.
2. Instale no Windows uma ferramenta como Sideloadly ou AltStore, sempre pelo site oficial dela.
3. Conecte o iPhone, escolha o `.ipa` e entre com um Apple ID. Essas ferramentas não são da Apple: prefira uma conta secundária.
4. No iPhone, confie no desenvolvedor em **Ajustes → Geral → VPN e Gerenciamento de Dispositivo**.
5. Se o app pedir, ative **Ajustes → Privacidade e Segurança → Modo de Desenvolvedor**.

A assinatura gratuita vale 7 dias. Depois disso o app não abre até ser assinado de novo pela mesma ferramenta. Não apague o app antes de renovar, para manter os dados.

## Preparar

1. Abra o English Companion e baixe os idiomas.
2. Toque em **Gravar código** e anote o número.
3. Ative o teclado nos Ajustes. **Deixe o Acesso Total desligado.**

## Testar

Use só frases inventadas; não teste com conversas reais. O painel do teclado mostra os resultados.

| Teste | Acesso Total | O que fazer | Passa se |
|---|---|---|---|
| T1 | Desligado e depois ligado | Escrever "Estou chegando, espere um pouco." e tocar em Traduzir. Repetir em modo avião | A tradução aparece com o acesso ligado, inclusive em modo avião |
| T2 | Ligado | Traduzir 20 vezes seguidas e anotar a memória | O teclado não fecha; anotar o maior valor em uso e o menor livre |
| T3 | Desligado | Colar um texto de 5 frases no WhatsApp, Telegram e Instagram | Anotar quantos caracteres aparecem em cada app |
| T4 | Desligado | Comparar o código do teclado com o do app | Os códigos são iguais |
| T5 | Desligado e depois ligado | Traduzir e tocar em Ouvir, com o modo silencioso desligado | Você ouve a frase |

Se o T4 mostrar "grupo indisponível", a causa pode ser a instalação gratuita, não o iOS. Nesse caso o resultado é inconclusivo.

## Registrar

| Dado | Resultado |
|---|---|
| Modelo do iPhone e versão do iOS | |
| T1 com Acesso Total desligado | Falhou: `unsupportedSourceLanguage` |
| T1 com Acesso Total ligado | OK em 673 ms |
| T1 em modo avião | OK |
| T2 memória em uso | 17 a 18 MB, sem fechar |
| T3 WhatsApp | Só a última frase é informada ao teclado. Telegram e Instagram: a testar |
| T4 | Falhou: a instalação gratuita não oferece App Group |
| T5 com Acesso Total ligado | OK |

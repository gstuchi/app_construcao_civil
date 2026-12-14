<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/img/logo-escuro.svg">
  <img src="docs/img/logo.svg" width="260" alt="custta.">
</picture>

**Controle de custos e lucro por obra, na ponta do lápis.**

App de iPhone e PWA offline-first para acompanhar quanto cada obra custou, quanto o dinheiro renderia no banco no mesmo período (valor corrigido) e o lucro real na venda — bruto e acima do banco.

O site está em produção. O app de iPhone está sendo refeito em SwiftUI nativo, por etapas, e cada uma vai ao TestFlight; ele usa a mesma conta e os mesmos dados.

![Site](https://img.shields.io/badge/site-em%20produ%C3%A7%C3%A3o-2ecc71)
![PWA](https://img.shields.io/badge/PWA-offline--first-3ad17e)
![Stack](https://img.shields.io/badge/stack-vanilla%20JS-f7df1e)
![iPhone](https://img.shields.io/badge/iPhone-TestFlight-0a84ff)
![Deploy](https://img.shields.io/badge/deploy-Vercel-black)

https://github.com/user-attachments/assets/7c2f952a-e6cd-4389-88f7-c39ecff4bedb

</div>

---


## Sumário

- [Visão geral](#visão-geral)
- [Funcionalidades](#funcionalidades)
- [Arquitetura](#arquitetura)
- [Estrutura do projeto](#estrutura-do-projeto)
- [Por que a raiz tem tantos arquivos](#por-que-a-raiz-tem-tantos-arquivos)
- [Como rodar](#como-rodar)
- [Documentação](#documentação)
- [Licença](#licença)

## Visão geral

Custta é um aplicativo para construtores acompanharem o custo de suas obras no dia a dia, como site instalável (PWA) e como app de iPhone. O uso é primariamente no celular: ao pagar um fornecedor ou fechar uma compra, o gasto é lançado; a qualquer momento a pessoa confere o total gasto, o valor corrigido e a margem.

O produto é pensado para um usuário não técnico, com foco em **clareza em 5 segundos**: um número importante por vez, tipografia generosa e linguagem simples em PT-BR.

## Funcionalidades

- **Gastos por obra** organizados por tópico (terreno, fundação, acabamento…), pagos via Pix ou cartão parcelável.
- **Valor bruto × valor corrigido** — quanto o dinheiro renderia no banco no período, com taxa configurável (padrão 1% a.m.).
- **Lucro na venda** — apurado em dois eixos: bruto e acima do rendimento de banco.
- **Orçamento previsto × real** — por total ou por tópico, com o quanto já foi gasto de cada um.
- **A pagar** — parcelas e gastos futuros dos próximos 30 dias, mês a mês.
- **Afazeres** da obra e **busca** nos lançamentos, com filtro por mês.
- **Ciclo de vida da obra** em três fases: em construção → pronta (à venda) → vendida.
- **Gráficos**: distribuição por tópico (donut), evolução da obra e gasto por mês, com saída em PDF.
- **Relatório** da obra, agrupado por tópico, com a correção do período.
- **Simulador "Vale a pena?"** — margem e TIR mensal estimadas por preço e prazo de venda, comparadas ao banco.
- **Exportação** dos dados em JSON e CSV.
- **Offline-first** — dados persistidos no aparelho; sincronização em nuvem quando há rede.
- **Multiusuário** — conta por e-mail, Google ou Apple (Firebase), dados isolados por usuário.
- **Notificações** diárias de orçamento, afazeres, parcelas do mês e lembrete de lançar.

## Arquitetura

**Site (PWA).** HTML, CSS e JavaScript vanilla servidos como arquivos estáticos,
sem framework e sem build. O estado do usuário é um único documento no
Firestore, sincronizado em tempo real e offline pelo IndexedDB do SDK.
`calc.js` concentra os cálculos e não toca no DOM; `cloud.js` é o único ponto
de contato com o Firebase; `sw.js` é network-first.

**App de iPhone (SwiftUI).** Lê e grava o mesmo documento. As regras ficam em
`CusttaNucleo`, cópia em Swift do `calc.js` e do `dados.js`; os vetores de
`tests/vetores/calc.json` fazem a CI falhar se os dois lados divergem.

Fluxo de dados, globais, segurança e camada nativa: **[docs/ARQUITETURA.md](docs/ARQUITETURA.md)**.

## Estrutura do projeto

| Caminho | Responsabilidade |
| --- | --- |
| `index.html` | markup da página — sem CSS e sem JavaScript inline (exigência da CSP) |
| `styles.css` | todo o CSS do app: temas e componentes |
| `app.js` | estado e render da interface |
| `calc.js` | cálculos puros de obra (correção monetária, parcelas) — sem DOM |
| `dados.js`, `cadastro.js` | regras do documento e do cadastro — sem DOM |
| `cloud.js`, `auth.js` | Firebase (Auth + Firestore) e a tela de login |
| `nativo.js`, `push.js`, `share.js`, `ui-confirm.js` | camada nativa, notificações, exportação e diálogos |
| `gestos.js`, `teclado.js`, `tema.js`, `icons.js`, `globe.js` | gestos, teclado de valor, tema, ícones e o globo |
| `splash.js`, `splash-pre.js`, `splash/` | tela de abertura |
| `sentry.js`, `sentry-config.js` | diagnóstico remoto, sem dado de conta |
| `sw.js`, `pwa.js`, `manifest.json` | service worker, registro dele e manifesto do PWA |
| `firestore.rules` | as regras que de fato protegem os dados |
| `vendor/`, `fontes/` | SDKs do Firebase e do Sentry e a fonte, versionados em vez de vindos de CDN |
| `app-ios/` | app nativo em SwiftUI e o núcleo em Swift (`CusttaNucleo`); etapas 1–3 prontas, a 4 (análise) em andamento |
| `ios/` | app Capacitor (site embrulhado); envio à loja suspenso, só manutenção até o nativo |
| `api/`, `notificacoes/` | função de cron e o job de notificações — fora do app |
| `corte/` | função que corta o gasto do Firebase ao passar do orçamento ([README](corte/README.md)) |
| `scripts/` | vendor, vetores, capturas, simulador e guardas da CI |
| `tests/` | unidade, rules e suítes de browser |
| `docs/` | arquitetura, specs e planos |

## Por que a raiz tem tantos arquivos

Sem bundler nem build: os arquivos da raiz são o que o navegador baixa, na ordem do `index.html`, e o `sw.js` lista os mesmos no precache. `package.json` não vai ao navegador. Os apps de iPhone ficam em `app-ios/` (nativo) e `ios/` (Capacitor, a partir de `www/`, gerado e não versionado).

## Como rodar

```bash
npm ci
node tests/browser/servidor.cjs  # site em localhost:8123
npm run test:unit                # testes sem rede
npm run test:nucleo              # núcleo Swift
```

Demais testes e o que quebra produção: [AGENTS.md](AGENTS.md).

## Documentação

- **[docs/ARQUITETURA.md](docs/ARQUITETURA.md)** — fluxo de dados, globais, segurança, service worker, push e camada nativa.
- **[AGENTS.md](AGENTS.md)** — idioma, estilo de commit, como rodar os testes e o que quebra produção.
- **[PRODUCT.md](PRODUCT.md)** — usuário-alvo e princípios de design.
- **[docs/planejamento-app-store.md](docs/planejamento-app-store.md)** — as fases do caminho até a App Store.
- **[docs/specs/2026-10-06-app-nativo-design.md](docs/specs/2026-10-06-app-nativo-design.md)** — decisões e etapas do app nativo.
- **[docs/specs/](docs/specs/)** e **[docs/plans/](docs/plans/)** — o spec e o plano de cada funcionalidade, antes do código.

## Licença

Proprietária — ver [LICENSE](LICENSE). O código é público para leitura e
avaliação; uso, redistribuição e publicação em loja dependem de autorização
por escrito.

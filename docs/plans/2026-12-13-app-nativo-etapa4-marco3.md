# Análise (etapa 4 do app nativo), marco 3 — plano de implementação

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task.
>
> Neste time, o Forja implementa uma tarefa por vez e a Lupa revisa cada uma antes da próxima. Nas tarefas de tela, o Verniz confere o simulador lado a lado com o mockup aprovado. Ninguém faz commit, push ou PR sem o Orquestrador pedir.

**Goal:** Entregar o marco 3 da etapa 4, que fecha a etapa num build no TestFlight com o OK do Giovani. São cinco PRs, nesta ordem: um PR só de CI com os jobs do Relatório; o Relatório (3a); a busca dele (3a2); o Selecionar, com a barra de soma e as portas da obra (3b); e o PDF (4b).

**Architecture:**
- **O Relatório** é uma tela de `Custta/Analise/`, empurrada no caminho de Obras. É uma `List` com uma linha por bloco (o sólido, cada tópico com os seus gastos e o fim), como o cartão do mês da obra.
- **O estado** (os tópicos abertos, a busca, o Selecionar e os marcados) mora num `@Observable` da tela e zera ao sair e na troca de aba. Os números saem do núcleo (`relatorioObra`, `somaSelecao`, `filtraGastos`) e são refeitos a cada dado novo.
- **No Selecionar,** a barra de soma entra no lugar da cápsula, no `safeAreaBar` do `PrincipalView`. A mesma medida da cápsula leva o fim das listas acima dela.
- **O PDF** é gerado fora da thread principal e paginado pelo núcleo. A descrição de cada gasto é medida e desenhada pelas mesmas `CTLine` do Core Text, e as outras células, com `draw(with:)` na altura prevista. A página 1 é composta com as marcas dos gráficos: os `Shape` e, na evolução, a função `curvaSuave(_:) -> Path` *(revisto em 17/12, nota 9)*. A folha é o `UIActivityViewController`.

**Tech Stack:** SwiftUI no iOS 26 (Swift 6 estrito; Xcode 26.6 e Swift 6.3.3 na CI), Swift Testing, XCTest e XCUITest, e o pacote `CusttaNucleo`. No PDF, UIKit (`UIGraphicsPDFRenderer`, `UIActivityViewController`) e Core Text (`CTTypesetter`, `CTLine`) na descrição da tabela, `ImageRenderer` na página 1 e PDFKit nos testes. Na CI, Node (`node:test`) para o filtro de portões.

**Spec:** [`docs/specs/2026-10-29-app-nativo-etapa4-design.md`](../specs/2026-10-29-app-nativo-etapa4-design.md), seções "Relatório" e "PDF" (`:73-82` e `:92-96`), "Arquitetura" (`:225-248`), "PRs" e "Portões por superfície" (`:250-305`), "Testes e validação" (`:311-332`), o item 2 do conselho, sobre o PDF (`:401-439`), "Decisões tomadas por recomendação" (`:470-500`) e "Riscos" (`:516-530`). Mockup aprovado: `~/Documents/custta-mockups/nativo/etapa4/`, parte 2 (`parte2.html`; os prints `parte2-rel-*`, `parte2-rel-busca-*` e `parte2-pdf-*`; `LEIA-ME.md:158-248`). Plano do marco 2, para os padrões que valem aqui: [`2026-11-24-app-nativo-etapa4-marco2.md`](2026-11-24-app-nativo-etapa4-marco2.md) (#127; em rascunho quando este plano nasceu, mesclado em 15/12). Checklist do aparelho: [`2026-10-29-app-nativo-etapa4-checklist-aparelho.md`](2026-10-29-app-nativo-etapa4-checklist-aparelho.md).

## Como este plano foi feito

- **A base.** A `main` em `dbeb6d0`: o 2b (#165) e o PR só de CI de 13/12, #168 (os jobs `laudo-etapa4-c` e `auditoria-etapa4-b`), mesclado em 14/12 às 00h24, com a mesma árvore da `937de85` (o despacho pedia contá-lo como mesclado). O 2c corre em paralelo (Forja e Lupa, desde 13/12 às 21h46) e não muda nada do que este plano usa, fora o tempo dos jobs da etapa 4 (seção "Os jobs da CI"). *(Revisto em 17/12: o 2c entrou na `main` em 15/12 (#170), seguido do #173, do #175 e do #174. Esta revisão confere o plano contra a `main` em `09fc303`, sem mudar decisão de produto. As citações de código que só andaram de linha foram corrigidas no lugar, sem marca; o que mudou de fato leva a marca da data: o `auditoria-etapa4-c` sem condição (nota 2), a pendência 1, que caducou, a curva da evolução (nota 9), os achados do Croqui no Relatório sem gastos e duas pendências novas, a 5 e a 6.)* *(Em 18/12, o plano registrou o que o Giovani decidiu na conversa de 17/12, às 22h, repassado pelo Orquestrador: as pendências 1, 2, 3, 5 e 6, o PDF no marco 3, os prints depois do merge e as suposições do plano, confirmadas. Cada lugar leva a marca "decidido em 17/12, às 22h", e o resumo está em "Pendentes com o Giovani". O que é consequência tirada pelo plano, e não decisão dele, leva "do plano" ou "novo em 18/12".)*
- **O conselho de 13/12** decidiu o que muda a ordem do trabalho, a arquitetura ou a cara do app: o corte, a ordem e o nível dos PRs; onde nascem os jobs; onde mora o estado; onde fica a barra de soma; a estrutura da lista e a régua dela; e como fazer o PDF (seção "Decisões"). O texto do presidente passou por um revisor independente (Opus 5.5), que conferiu nas fontes cada número, crédito e citação. Os 16 achados dele foram conferidos e corrigidos aqui (`conselho-marco3/revisao-presidente.md`). Um 2º revisor independente conferiu as correções e as seções dos PRs, e os 21 achados dele também foram conferidos nas fontes e corrigidos (`conselho-marco3/revisao-final.md`).
- **As sondas.** A da lista do Relatório rodou no Mac (seção "A sonda da lista do Relatório"); as do PDF rodaram na CI em outubro (ramo `proto/etapa4-sondas-pdf`, hoje apagado, com o commit `cc029f7` no clone do Prumo; plano do marco 1, "Para os planos dos marcos 2 e 3").
- **As fatias com código provado** vêm por PR, a começar pelo 3a, num clone do Prumo sobre a `main` do dia (a `937de85` quando o plano nasceu; a `09fc303` em 17/12, já com o 2c), como no marco 2: cada fatia é um commit com teste, mutação e rodada no simulador antes de virar tarefa. As do 3b e do 4b entram neste plano quando as do 3a estiverem provadas.

## Decisões

**Do Giovani, que o marco cumpre** (nenhuma é reaberta aqui; as de 17/12, às 22h, estão em "Pendentes com o Giovani", com a marca da data):

| Quando | Decisão | Onde |
|---|---|---|
| 28/10, mockup, parte 2 | 1: um só "Exportar PDF", completo, no fim dos Gráficos e no fim do Relatório, sem tela de opções | `LEIA-ME.md:183`; spec `:93` |
| 28/10 | 2: o PDF é sempre o relatório inteiro; o Selecionar só soma | `LEIA-ME.md:184`; spec `:77` |
| 28/10 | 3: marcador também no tópico, com 3 estados (nenhum, parte, todos) | `LEIA-ME.md:185`; spec `:76` |
| 28/10 | 8: a lupa mora na barra, ao lado do "Selecionar", com o botão redondo da etapa 3 que vira X; fechado o teclado, o campo vira o chip | `LEIA-ME.md:190`; spec `:79` |
| 28/10 | 9: o resumo dos achados toma o lugar do sólido durante a busca, e a meta da obra some | `LEIA-ME.md:191`; spec `:81` |
| 28/10 | 10: o Selecionar vale sobre o resultado da busca, com o atalho "Marcar os N achados" e o aviso dos marcados fora da busca | `LEIA-ME.md:192`; spec `:82` |
| 29/10, confirmação 3 | Página 1 do PDF: "Total gasto", com "inclui R$ … a vencer" quando houver | spec `:108` |
| 29/10, confirmação 6 | O + da cápsula lança gasto na obra nos Gráficos e no Relatório; no Selecionar, sai junto com a cápsula | spec `:111` |
| 29/10, PRs | Corte por risco, de ~500 a 1.000 linhas de produção por PR, com a justificativa escrita no PR acima disso; TestFlight por marco; com a CI verde, a revisão aprovada e nenhum rerun no iOS 26, o Orquestrador mescla até 5 seguidos | spec `:252-264` |
| 29/10, o corte | O 3a, o 3b e o 4b, nessa ordem, com os níveis `telas`, `tudo` e `tudo`; se o 3a passar de ~1.000 linhas, a busca vira um PR entre o 3a e o 3b | spec `:277-281` |
| 29/10, as sondas | O gerador do PDF fora da thread principal e a marcação para leitor de tela, num ramo `proto/` só com o job delas. Rodaram em outubro: o gerador passou, a marcação reprovou, e o 4b sai só com o título no `documentInfo` (plano do marco 1, `:11301-11316`) | spec `:262` |
| 03/11 | A obra na `List`, com um cartão por mês numa linha; a linha por gasto foi descartada pela emenda do vidro em fatias | memória `lazyvstack-aninhada-trava-no-ios-26.md` |

**Do conselho de 13/12.** Três membros em Opus 5.5, um por lente: desempenho e bateria; acessibilidade e legibilidade; fidelidade ao mockup, à HIG e ao spec. Cada um propôs sozinho, sem ver as outras propostas. Depois, cada um criticou e ranqueou as outras duas, embaralhadas e rotuladas A, B e C. O Prumo presidiu. Propostas, críticas e conferências: `~/Developer/prumo-etapa4/relatos-13-12/conselho-marco3/` (no Mac do time). Nas notas abaixo, w2m, k4d e r7t são as críticas das lentes de fidelidade, desempenho e acessibilidade; cada crítica só leva crédito pelo que ela trouxe.

| # | Decisão | Descartado | Por quê |
|---|---|---|---|
| 1 | **O corte e a ordem:** PR só de CI → 3a, o Relatório sem a busca → 3a2, a busca → 3b, Selecionar, barra de soma e portas → 4b, PDF (fecha o marco). A busca sai do 3a por projeção, antes das fatias, pela regra do spec (`:281`) | o 3a com a busca | as três propostas partiram; pela régua do marco 2, que subestima, o 3a inteiro daria de ~890 a ~1.280 linhas ou mais (nota 1) |
| 2 | **Os jobs do Relatório nascem num PR só de CI antes do 3a,** como o #168: `app-etapa4-b` (testes de tela) e `laudo-etapa4-d` (laudo), os jobs e as classes da B; e um `auditoria-etapa4-c`, se o gatilho da auditoria disparar no 2c. Vai ao Giovani na pendência 1. *(Revisto em 17/12: o `auditoria-etapa4-c` nasce sem condição, porque o `auditoria-etapa4-b` mediu até 33,3 min depois do 2c e, com as auditorias do Relatório, chegaria ao portão de 45 ou passaria dele no pior run; a pendência 1 caducou com o merge do 2c sem os jobs. Nota 2.)* *(Decidido em 17/12, às 22h: o Giovani deu o OK ao PR só de CI fora da tabela do spec, pendência 1.)* | o `app-etapa4-b` no último push do 2c, com o `laudo-etapa4-d` só no 3b se faltar folga (A), que depende da autorização dele; começar sem job, com um gatilho (C); da B, só a conta de +30 min por job | o 2c fecha o marco 2 e está em execução; com a auditoria medida por teste na CI, e não por chamada, o arranjo da C leva o `auditoria-etapa4-b` a 36–46 min pelas contas da k4d e da r7t, contra o portão de 45; o `laudo-etapa4-c` vai a 23–29 min com o 2c (nota 2) |
| 3 | **O estado** (tópicos abertos, busca, Selecionar, marcados) mora num `@Observable` da tela e zera ao sair e na troca de aba | o estado que dura na troca de aba (A) | só a aba escolhida fica montada (`PrincipalView.swift:5-9`), e o spec pede "zeram ao sair" (`:236`); as três críticas, e a A se corrigiu (nota 3) |
| 4 | **A barra de soma entra no lugar da cápsula,** no `safeAreaBar` do `PrincipalView`, medida como ela, pelo mecanismo da B | a barra no `safeAreaBar` da tela, com a `alturaDaCapsula` trocada pela altura dela (A) ou zerada (C) | é o que o spec diz (`:244`); o fim da lista fica certo em toda letra pela medida que já existe; a posição da barra da tela sob o `.ignoresSafeArea` não está provada (r7t). A conta dupla da A e os 14 pt de ar da C se consertam (nota 4) |
| 5 | **O 3b roda `tudo` desde a tarefa da barra:** a costura vem no 2º push, e não no último | o 3b em `telas` até o último push, com a barra desenhada pela tela (A) ou escondida em `Analise/` até a troca (r7t); a costura no 1º push (k4d) | a costura mexe no `PrincipalView` e na cápsula de todas as abas, e só o `tudo` roda as suítes delas; o que depende do lugar da barra só se prova depois dela. O preço: ~655 contra ~186 min de VM por push (nota 5) |
| 6 | **A lista é uma `List` com uma linha por bloco,** provada antes da tarefa por uma sonda na CI do iOS 26, só a `List`, em 3 runs, com as cenas e o critério da w2m (S1). A régua do usuário é ~1 s por parada no iPhone dele (a de 03/11), num tópico realista de ~150 gastos, estimado *(decidido em 17/12, às 22h: ele não sabe o tamanho de um tópico real, e a medida passa a um tópico de 300 gastos; nota 6 e pendência 3)* | a pilha; a `LazyVStack`; os 11,5 s da VM como teto; fatias fixas de ~50 gastos | a pilha leva ~25 s para ler a árvore; a `LazyVStack` empata com a `List` no Mac, mas fez laço no 26.5 com um filho gigante e a busca (#99) e travou só na VM em dois casos; a obra deu 138,5 ms no iPhone (nota 6) |
| 7 | **No PDF, as mesmas `CTLine` do Core Text medem e desenham a descrição,** e o gerador desenha as linhas k..m que o núcleo pede; as outras células seguem com `draw(with:)` na altura prevista (A) | `boundingRect` por gasto (B); a descrição inteira em `ceil(h) + 1` (C) | só a A cumpre a API do núcleo (`GastoMedidoDoPDF.linhas`, `ItemDoPDF.gasto(linhas:)`), que parte a descrição maior que uma página (spec `:413-414`) (nota 7) |
| 8 | **O Negrito se prova com o ajuste de verdade,** ligado pelo `simctl` antes de o app abrir, num 2º `test-without-building` só do teste do PDF (r7t) | os `traitOverrides` da janela (A); só a guarda Node (B); a API privada dentro do processo como prova principal (C, a preferida da k4d e da w2m), que fica de reserva | o gerador roda fora da janela; o ajuste ligado antes de o processo abrir é o que a pessoa liga e não depende de API privada (nota 8) |
| 9 | **A página 1 usa os `Shape` dos gráficos como estão** e extrai para função pura, no mesmo arquivo, só a conta que estiver presa numa view; copia só se a extração mudar o laudo (as três). *(Revisto em 17/12: a linha da evolução chegou do 2c como a função `curvaSuave(_:) -> Path` (`Evolucao.swift:62`), e não como `Shape`; vale o mesmo, nota 9.)* | copiar a geometria antes de tentar extrair | o spec manda usar as marcas, não as views (`:408`); as marcas já são `Shape` soltas; duas cópias se afastariam sem teste que as ligue (nota 9) |

**Notas do presidente.**

1. **Corte.** Linhas de produção dos PRs do marco 2, pelo `git diff --numstat` do merge (`app-ios/Custta` e `CusttaNucleo/Sources`): o 4a (#126) saiu com +889, para 750–950 estimadas no spec; o 2a (#164), com +1.079, para 700–900; e o gasto por mês (#165), com +999, contra 850–1.000 do 2b inteiro do spec (`:274`), que o 2c ainda completa. A régua vai de 1,05 a mais de 1,35 vezes a estimativa e dá ao 3a com a busca (850–950) de ~890 a ~1.280 linhas, ou mais. Partido: o 3a fica com ~600–860 (mais ~15–25 do gancho do tópico gigante, nota 6) e a busca com ~300–430. A regra do spec (`:281`) é condicional ("se o 3a passar"). No marco 2, o corte do 2b veio da medida das fatias; aqui vem da projeção, antes delas, como fizeram as três propostas.
2. **O PR só de CI.**
   - **O placar.** Cada crítica votou num arranjo. A r7t votou na A: "não abre run `tudo` a mais" (r7t `:112`). A k4d votou na B, mas com a A à frente se ele autorizar: "o job nasce no 2c só com autorização já; senão, pelo PR só de CI de B" (k4d `:117`, `:127`). A w2m votou na C: ela, autora da B, tirou o próprio PR só de CI (w2m `:131-132`). A A é a 1ª escolha de duas críticas, e o PR só de CI fica com o voto da k4d enquanto a A não for autorizada.
   - **A A cai por processo, e não por custo.** O `app-etapa4-b` no último push do 2c (A `:24`; o `laudo-etapa4-d` só viria no 3b, se faltasse folga, A `:26`) mudaria o escopo do PR que fecha o marco 2, que o Forja e a Lupa executam agora. Um vermelho do job novo seguraria o TestFlight do marco 2. E ele desfaria a revisão de 13/12, que tirou os jobs do 2c e os pôs no PR só de CI que o Giovani aprovou, o #168 (plano do marco 2, `:5477`). As três críticas apontam isso, e quem pode tirar o obstáculo é ele; por isso a A segue como alternativa na pendência 1. Ela cumpre o spec `:292`, que põe os jobs da etapa 4 "num PR que já roda tudo"; o PR só de CI abre um `tudo` só para ele. *(Revisto em 17/12: a A caducou com o merge do 2c sem os jobs, pendência 1.)*
   - **A C, sem job, com um gatilho.**
     - Os ~21 s por auditoria são da CI e valem por chamada (plano do marco 2, `:5356`). A w2m os conferiu: o `testValeAPenaNoMaiorTamanho` faz 21 auditorias em 449,9 s (w2m `:17`).
     - O que faltou à C foi contar que cada posição na maior letra reabre o app (k4d `:13`; plano do marco 2, `:5399`). Por teste, a CI cobra ~3,6 min (A).
     - Com isso, o arranjo da C leva o `auditoria-etapa4-b` a 36–41 min pela conta da k4d, que soma os testes de tela, e a ~46 pela da r7t, que soma ~9 min deles. A w2m dá 32–34 (w2m `:21`), mas com os ~21 s por chamada, sem a reabertura. O portão é 45. A margem da k4d nesse job, de 4 a 9 min (de 9 a 13 no `laudo-etapa4-c`), é do tamanho da variação do mesmo job entre VMs, de 5 a 9. E o gatilho tende a disparar no meio do marco, com um PR só de CI no caminho crítico (k4d `:18`).
     - O PR só de CI troca esse gatilho provável por um custo certo, fora do caminho crítico.
   - **O preço:** um run `tudo`, ~655 min de VM por tentativa no #168. Dos 22 runs `tudo` verdes contados no contexto do conselho, 14 pediram nova tentativa (`contexto.md:44`). Do PR aberto ao merge, os precedentes levaram ~4,1 h (#163) e ~4,5 h (#168). Ele roda enquanto o Giovani testa o build do marco 2.
   - **Um job novo custa o preparo,** de ~7 a ~14 min de VM por push, conforme a VM, e não +30 (k4d e r7t).
   - **O 2º job (`laudo-etapa4-d`).** A k4d o achava cedo demais ("13 min de VM por push à toa", k4d `:18`). Com as marcas da linha do 2c, o `laudo-etapa4-c` vai a ~23–29 min (Lupa, `lupa-2c.md`, 13/12 às 23h35; a k4d contava ~24). O laudo do 3a e da busca leva de ~8 a ~12 min pelas contas da k4d e da w2m, ou de ~11 a ~20 pela régua da A (3,6 a 5,0 min por teste). Com ele, o job iria a 31–49 min e pode passar de 45 já no 3a2.
   - **As auditorias do Relatório** vão como `extension` da `OutrasAuditoriasDaAnaliseUITests`, no `auditoria-etapa4-b` (B). A Lupa projeta esse job em ~19 a ~27 min depois do 2c, e as auditorias do Relatório somam ~10 a ~15 (B): de ~29 a ~42.
     - O 2c tem um gatilho, revisto em 14/12 às 00h40 (`lupa-2c.md:277`): se o 1º push dele, com os commits 1 a 4 e a cena da legenda, medir o `auditoria-etapa4` acima de 35 min, a auditoria da evolução (3,9 a 7,0 min) vai para o `auditoria-etapa4-b`. Com ela e as do Relatório, esse job iria de ~33 a ~49 min. *(Revisto em 17/12: disparou, item seguinte.)*
     - Por isso, se o gatilho do 2c disparar, o PR só de CI leva também um `auditoria-etapa4-c`, para as auditorias do Relatório. O PR roda depois do merge do 2c, quando esse número já existe. *(Revisto em 17/12: o gatilho disparou. O rerun do 1º push do 2c mediu o `auditoria-etapa4` em 43,9 min (run `49227158865`), e as auditorias da evolução foram ao `auditoria-etapa4-b` (decisão do Giovani, 14/12; `OutrasAuditoriasDaAnaliseUITests.swift:7-12` e `app-ios.yml:1193-1197`). Ele mediu 33,2 min com elas no 2c (run `49320070163`) e de 22,7 a 33,3 min nos 5 runs de PR com o 2c (seção "Os jobs da CI"). Com as do Relatório, ~10 a ~15 min, iria a ~43–48 no pior run, no limite do portão de 45 ou acima dele. O `auditoria-etapa4-c` entra no PR só de CI sem condição, pela regra desta nota, e as auditorias do Relatório vão a ele, na `AuditoriasDoRelatorioUITests`, e não à `OutrasAuditoriasDaAnaliseUITests`.)*
   - **Com que testes os jobs nascem.**
     - O `laudo-etapa4-d` nasce com o `testLeituraDosEstadosDoValeAPena` (`LeituraDaAnaliseUITests.swift:75`), que levou 168,3 s no #168. Ele alivia o `laudo-etapa4`, que o 2c leva a ~25–38 min *(medido depois do 2c: de 27,8 a 41,1, seção "Os jobs da CI")*, sem encher o job novo, que recebe os laudos do marco inteiro: o laudo principal do "Vale a pena?" levou 341,8 s. O da maior letra (162,3 s) também serviria, mas leva seis ajudantes junto, e o de Estados, dois.
     - O `app-etapa4-b` nasce com o `testRelatorioAbreSobreAObraEVoltaParaEla` (`AnaliseUITests.swift:36`).
     - Os ajudantes privados mudam junto, como a Lupa notou para a auditoria (`lupa-2c.md:21`). O `cena` (`LeituraDaAnaliseUITests.swift:21`), que os três laudos do "Vale a pena?" usam, sai do `private` para uma `extension LaudoDeLeitura` da pasta (o protocolo tem uma em `LeituraNoVidroUITests.swift:62`), com o `escolherObra` e o `rolagemDoVeredito`. O `abrir` (`AnaliseUITests.swift:12`), que dois testes usam (o que muda para a `RelatorioUITests` e o `testGraficosAbremSobreAObraEVoltamParaEla`, `:21`), sai do `private` do mesmo jeito, para uma extensão que a `AnaliseUITests` e a `RelatorioUITests` alcancem.
     - A Lupa confirma as escolhas pelos tempos do último run do 2c *(e dos runs dos PRs seguintes, o #173, o #174 e o #175, revisto em 17/12; o `auditoria-etapa4-c` nasce com uma auditoria do `auditoria-etapa4-b` escolhida por ela, item 3 do PR só de CI)*.
   - **Quando roda.** Depois do merge do 2c, enquanto o Giovani testa o build do marco 2. O 1º push do 3a espera o merge dele.
3. **O estado.** A tela só muda o que é dela. O `@State` morre com a aba, e a rota fica. Fazer o estado durar pediria subi-lo ao `PrincipalView`, como os campos do "Vale a pena?", o que poria o 3a em `tudo` e iria contra o spec `:236`. Apontado pelas três críticas, e a k4d corrigiu a A, que é dela.
4. **A barra.**
   - **O spec já a põe aí:** no Selecionar, a barra "toma o lugar da cápsula de abas, que é um `safeAreaBar` do `PrincipalView`" (`:244`).
   - **O mecanismo é o da B** (B `:62-65`).
     - O `PrincipalView` ganha um `RodapeDasAbas`, `@Observable` e posto no ambiente, como o `Folhas` (`PrincipalView.swift:18`, `:35`).
     - No Selecionar, a tela escreve nele a soma e os marcados fora da busca; no "OK" e no `onDisappear`, escreve `nil`.
     - O `safeAreaBar` desenha a `BarraDeSoma`, que mora em `Analise/`, no lugar da cápsula, só com o Relatório no topo do `caminhoDeObras`, e a mesma `onGeometryChange` a mede.
     - Assim, a barra zera com o estado da tela (decisão 3), pelo `onDisappear` e pela condição da rota. A k4d votou nele: "fim e teclado certos por construção, sem bandeira" (k4d `:118`).
   - **O lugar da cápsula** faz o fim da lista certo em toda letra pela medida que já existe (`FimAcimaDaCapsula`, `PrincipalView.swift:436-448`), e a barra não acompanha o teclado, como a cápsula na busca da obra (k4d e r7t).
   - **Os defeitos das outras duas se consertam e não decidem** (por leitura do código, sem rodar):
     - na A, a barra no `safeAreaBar` da tela já entra na área segura da `List`, como as teclas do preço (`ValeAPenaView.swift:42-46`), e pôr a altura dela na `alturaDaCapsula` soma outra barra no `FimAcimaDaCapsula`. Zerar a medida na subárvore conserta; a k4d, autora da A, admitiu o defeito (k4d `:122`);
     - na C, a cápsula zerada deixa 48 − 34 = 14 pt de ar (w2m, pela conta do `PrincipalView.swift:443`), e a medida igual ao inferior da janela devolve os 48;
     - o que não se conserta numa linha é a posição da barra da tela sob o `.ignoresSafeArea(edges: .bottom)`, que ninguém provou (r7t).
   - **O custo:** no meio do voltar pela borda, a barra fica sobre a obra que entra até o fim do gesto, porque o Relatório só sai do caminho no fim. A condição da rota da B (B `:64`) não resolve isso no meio do gesto; a r7t e a w2m o viram. Fica com teste do gesto cancelado, e o Giovani vê no lado a lado do 3b.
   - **Com o campo em foco, a barra sai, e a cápsula fica atrás do teclado.** O mockup não desenha nenhuma das duas com o campo em foco (`parte2.js:19`, `:82`), e as duas, cobertas, seguiriam na árvore do VoiceOver. O que as separa: a barra é região viva (spec `:478`), e a soma, só dos marcados à vista, muda a cada letra da busca; coberta, ela anunciaria um número que ninguém vê. A cápsula é muda, e atrás do teclado é o comportamento aceito na busca da obra.
   - **A obra apagada com o Selecionar aberto:** a barra sai pela rota, que deixa o caminho, e não só pelo `onDisappear` (k4d e r7t).
5. **O trecho `tudo` do 3b.**
   - **O que separa os arranjos.** A costura é o risco único do PR. Ela mexe no `PrincipalView` (`:36-46`, `:88-92`) e na cápsula de todas as abas, e só o `tudo` roda as suítes delas. O que depende do lugar da barra só se prova depois dela: o fim da lista na AX e em 375 pt, o teclado, o voltar, a obra apagada, a ordem do VoiceOver e o laudo do Selecionar (w2m, k4d, r7t).
     - Na A, a barra é desenhada pela própria tela, e a cápsula do `PrincipalView` segue por cima dela até a costura (r7t `:40-41`).
     - Na r7t, a barra e as regras nascem em `Analise/` sem aparecer, com o texto da barra e o coalescedor dos avisos em teste hospedado, e a troca vem no último push, depois da sonda da costura (r7t `:43`). Sai mais barato, mas as provas que dependem do lugar só chegam no fim, e um conserto ali já é outro push `tudo`.
     - A k4d corrigiu a A, que é dela: a costura no 1º push e o 3b inteiro em `tudo`, como o spec orça (`:276`, "tudo, com a comparação"). Aqui ela vem no 2º push, porque o 1º leva só a lógica do Selecionar e os marcadores, que se provam em `telas`.
   - **O preço.** Um push `tudo` gasta ~655 min de VM (o #168) e leva ~2,3 h de relógio quando passa na 1ª tentativa; com nova tentativa, a mediana do push ao verde é 3,5 h (plano do marco 2, `:5240-5241`). Um push `telas` gasta ~186 min (os 6 jobs da etapa 4 no #168, o `unidade` do run `48718078620` e o `nucleo`) e leva ~50 min. O 3b tem um push `telas` e três `tudo`, um por ponto de controle (seção "PR 3b"). Os consertos vão juntos neles (spec `:295`), e cada push `tudo` traz a comparação do laudo inteiro (spec `:291`).
   - **A sonda da costura fica** (A `:62`): no Mac, e depois num `proto/` só com o job, com a costura do ramo, antes do 1º push `tudo` (S2). Ela vê a barra na VM do iOS 26 cedo, como pede a memória `ci-do-ios-26-cedo-no-pr-de-tela`, por ~15 a ~25 min de VM, estimados. Não roda as suítes das outras abas; por isso não troca o `tudo`.
6. **A lista.**
   - **A estrutura,** pela sonda do Mac (seção "A sonda da lista do Relatório"): só a `List` e a `LazyVStack` leem a árvore da pesada em ~0,5 a 1,8 s. Com os 566 gastos num tópico só, a `List` e a `LazyVStack` pagam a árvore inteira (26 a 28 s); a pilha não rodou nesse cenário.
   - **A `LazyVStack` sai pelo histórico, e não pela sonda.**
     - No #99, um filho gigante dela entrou em laço de layout no 26.5 ao abrir a busca, com o teclado entrando e saindo (10 em 10 no Mac).
     - Com os blocos soltos, travou no arrasto da AX5 da obra de lista curta, só na VM (3 em 4; 0 no Mac).
     - E travou em Afazeres (9 em 9 na CI; nada no Mac em 7 rodadas).
     - Na sonda de 13/12, a preguiçosa com o tópico de 566 e a busca não travou no Mac.
   - **A sonda na CI (S1)** segue a w2m (w2m `:83-85`): só a `List`, em 3 runs, com três cenas, todas com o teclado: a obra pesada com "material", o a5 na AX XXXL e o tópico de 566 na AX XXXL. Passa com laço 0 em 3/3. A maior parada da principal sai do vigia da sonda do PDF (`VigiaDaThreadPrincipal`, `app-ios/CusttaTests/SondaPDFApoio.swift:154-195` no commit `cc029f7` do clone do Prumo, cujo ramo `proto/` foi apagado), nunca do passo do XCUITest. O vigia mora no alvo de teste hospedado, e o XCUITest roda noutro processo: por isso ele vai para dentro da tela de sonda, no app, e expõe a maior parada num valor de acessibilidade, que o teste lê no fim de cada cena.
   - **A régua.** O teto de ~1 s por parada é o de 03/11 (plano da obra em `List`, `:22`, `:106`).
     - Em 09/11, a sessão do #106 mediu a obra pesada (566 lançamentos) num 14 Pro com iOS 27, na letra máxima, num build `-O`: nenhum hang em 5 min de traço, 138,5 ms de maior bloco na principal e 122,2 ms na abertura da obra (corpo do #106).
     - Só a r7t achou essa medida; a w2m e a k4d não a acharam.
     - Os 11,5 s são da VM e não servem de teto (as três).
   - **O que a régua decide.** Pela conta linear da r7t, que lê os 138,5 ms como o cartão de 38 gastos, o teto chega em ~270 gastos (r7t `:79`). Nenhuma conta real foi medida: o adendo 5 só diz que uma "Mão de obra" semanal de dois anos passa de 100 gastos e que um tópico de centenas é possível (`contexto.md:143`). O tópico realista é uma estimativa, de ~100 (r7t) a ~150 gastos (k4d `:87`): daria de ~0,36 a ~0,55 s. O de 566 daria ~2,1 s. Na S4, o portão é um tópico de ~150 gastos, e o de 566 fica registrado (pendência 2). Os dois saem de um gancho de Debug do 3a (tarefa 5), porque a obra pesada espalha os 566 gastos em 8 tópicos de ~65 (`VitrineDaObra.swift:120`, `:126`). *(Decidido em 17/12, às 22h: ele não sabe quantos gastos tem um tópico real, e o portão da S4 passa a um tópico de 300 gastos, o dobro da maior estimativa. Do plano: pela mesma conta linear, 300 gastos dão ~1,1 s, um pouco acima do teto, e a saída abaixo pode entrar. O de 566 segue registrado, e o gancho serve aos dois.)*
   - **A régua relativa:** a obra pesada roda na `List` como controle, no mesmo job da sonda (k4d).
   - **Os testes de tela não leem a árvore inteira com um tópico gigante aberto,** porque cada leitura custaria ~80 s na VM (w2m, k4d, r7t). Os quadros têm até ~65 gastos por tópico (k4d `:88`). O gigante fica nas sondas, a S1 na VM e a S4 no iPhone, e não ganha o teste só de desempenho que a k4d propôs: com ele aberto, cada consulta do XCUITest pode pagar a leitura da árvore, e a VM não serve de régua de tempo (acima). Se a pendência 3 trouxer o "Mostrar mais", o PR dele ganha o teste do gigante, que aí fica barato.
   - **As saídas, se o tópico de ~150 gastos passar do teto** *(decidido em 17/12, às 22h: o tópico é o de 300 gastos, e a 2ª saída é o "Mostrar mais", pendência 3)*:
     - primeiro, uma linha de gasto mais leve, sem mudar o desenho, medida de novo (w2m);
     - depois, a escolha dele (pendência 3): um "Mostrar mais" dentro do mesmo vidro, sem emenda, com controle e texto novos do Croqui (w2m), ou fatias do tamanho medido, só nos tópicos acima dele, com a emenda só neles (r7t: com ~50 fixos, a pesada comum, de ~65 por tópico, já teria emenda) *(decidido em 17/12, às 22h: a saída que entra é o "Mostrar mais"; com isso, as fatias, a outra escolha, ficam de fora)*;
     - a linha por gasto, que ele recusou em 03/11 pela emenda do vidro em fatias, fica fora.
7. **A linha parcial.**
   - Só a A desenha k..m (as três). A C segue a letra do spec `:409`, mas não parte a descrição maior que uma página, como pede a `:414`.
   - A reserva é o TextKit 1, com as linhas do `NSLayoutManager` e um recorte na faixa k..m (w2m e k4d).
   - Fica um desvio do texto do spec `:409` ("`NSAttributedString.draw(with:)`"), só na coluna da descrição. A intenção da `:410` e da `:413` fica: a mesma string, a mesma largura e o mesmo motor na medida e no desenho, na altura prevista. O 4b corrige a linha do spec. O contexto do conselho pôs a técnica do PDF em "O que não se reabre" (`contexto.md:15-18`), e por isso o desvio vai ao Giovani em "Para ele ver".
   - O 4b sobe ~80–120 linhas (A).
   - O risco é o que a A escreve (A `:76`): a linha medida diferente da desenhada, se um texto longo ficar fora do Core Text. O "1 em 4" da memória `graficos-e-pdf-medidos-no-simulador` (19 a 28%, spec `:354`) compara o `Text` do SwiftUI com a medida da paginação, e não pesa contra a B nem contra a C.
8. **O Negrito.**
   - Os `traitOverrides` não chegam ao `Task.detached` nem ao `UIFont.systemFont(ofSize:)`: w2m, k4d, r7t.
   - **A escolha vai contra a k4d e a w2m,** que preferem como prova na CI a da C: o ajuste global ligado dentro do processo pela API privada, com o RED por mutação (k4d `:104`, w2m `:116`). O que decide: o ajuste ligado pelo `simctl` antes de o processo abrir é o que a pessoa liga, e não depende de API privada. Que a API privada possa achar a fonte já em cache é dedução da r7t, sem prova (r7t `:98`), e não pesa.
   - **O preço:** um 2º `test-without-building` no yml, só do teste do PDF, depois da suíte do job, para o ajuste não vazar para os outros testes.
   - A ordem:
     1. no Mac, na 1ª fatia do 4b, o comando do `simctl` (o da A), para saber se a fonte fixa muda (w2m);
     2. uma sonda `proto/` na CI, porque o passo do yml só entra no último push do 4b;
     3. o passo no yml do 4b, com o 2º `test-without-building` (r7t) e o RED por mutação da C: uma fonte fixa vira `preferredFont`.
   - **A reserva é a prova da C,** com a API privada, conferido o símbolo no runtime 26.5 (k4d). Ela vira a principal se o Mac mostrar que o `simctl` não muda a fonte. As guardas Node ficam como rede barata: a da B barra `@Environment` em `Analise/PDF/` (B `:125`), e a da C barra `preferredFont`, `UIFontMetrics` e cor dinâmica (C `:114`).
9. **A página 1.** O spec fixa que o desenho usa "as marcas do item 1 (a geometria e os `Shape`), não as views da tela" (`:408`). As marcas já são `Shape` com entrada por valor: `FormaDoPedaco`, `AroDaPonta` e `TrilhoDoAnel` (`AnelDosGraficos.swift:67`, `:119`, `:137`), `FormaDasBarras` (`GastoPorMes.swift:56`) e `GradeDoGrafico` (`BaseDosGraficos.swift:257`). As três críticas as acharam, as três propõem extrair só a conta presa numa view, e as três copiam só se a extração mudar o laudo. A linha da evolução do 2c tem de chegar como `Shape`, pedido para a revisão do 2c (k4d). *(Revisto em 17/12: chegou como função, e não como `Shape`. Os pontos e a curva são funções puras, com entrada por valor: `pontosDaLinha` e `curvaSuave(_:) -> Path` (`Evolucao.swift:48`, `:62`), que a página 1 chama como estão e desenha com `stroke`, como a tela (`:113`, `:115`). Só a área sob a linha é montada dentro da view (`MarcasDaEvolucao.area`, `:140`): é a conta que a decisão 9 extrai, se a página 1 a desenhar.)*

**Também do conselho, sem disputa.**

- **A folha é o `UIActivityViewController`** (spec `:424`), apresentado por uma âncora de tamanho zero, detalhe que o spec não fixa. O foco do VoiceOver volta ao botão quando a folha fecha, pelo `@AccessibilityFocusState`, com um item no checklist, porque o XCUITest não lê o foco (r7t). As notas do `ShareLink` no `LEIA-ME.md:247` e no `parte2-quadros.js:39` são de antes do conselho de 29/10 e vão ao Croqui.

**As regras do Selecionar** (mockup, `parte2.js:23-85`; spec `:76`, `:82`, `:236-237`):

- **O marcador do tópico** conta só os gastos à vista e tem 3 estados.
- **"Marcar os N achados"** fica no resumo e marca os achados de todos os tópicos (a A o pôs no marcador do tópico: w2m, k4d, r7t).
- **A busca nunca desmarca.** A soma é só dos marcados à vista, com "e mais N marcado(s) fora da busca".
- **O tópico fechado diz "· N marcado(s)",** também no rótulo falado. Só a B tinha (w2m, k4d, r7t).
- **O "OK" encerra e limpa,** como o site. Uma seleção sem barra seria invisível ao VoiceOver (C).
- **O voltar limpa e devolve a cápsula.**
- **A mudança remota:**
  - poda pela existência, e o gasto editado segue marcado;
  - o gasto marcado que deixa de bater com a busca passa ao "fora da busca" (r7t);
  - o que troca de tópico segue marcado (B).
- **O rótulo falado diz o que está escrito:** "N itens" e a parte com 2 casas (k4d e r7t, contra "gastos" e 1 casa na C).
- **O foco:**
  - a pílula que vira "OK" fica com ele (B e C);
  - do campo, vai ao chip; removido o chip, ao sólido (C);
  - apagado o gasto em foco, vai ao vizinho (`vizinhoDepoisDeApagar`, `ObraView.swift:379`) (C).
- **Um aviso só por evento:** o do dado novo e o da barra saem juntos (r7t).

**O Relatório sem gastos.** O caso é o último gasto apagado noutro aparelho com a tela aberta. O spec não tem esse estado (`:318`, `:321-322`), e nenhuma proposta o tinha; as três críticas o acharam. O desenho é o da r7t (r7t `:60`):
- **A tela:**
  - um convite como o dos Gráficos sem gastos (`parte1.js:338-342`), com "Sem gastos ainda.", o texto do site;
  - o Selecionar sai sozinho, e a cápsula volta;
  - o "Exportar PDF" some *(decidido em 17/12, às 22h: o convite fica sozinho. Saem também o sólido "Total da obra", o bloco do fim, mesmo na vendida, a lupa e a pílula "Selecionar"; ficam o título, a cápsula da obra e a da fase, com a correção. Pendência 5)*;
  - o foco vai ao convite *(revisto em 17/12, achado do Croqui: com o convite num elemento só, a peça que ele recomenda, o foco lê as duas linhas e é o aviso. A tela não posta o "Sem gastos ainda." do dado novo, que os Gráficos postam (`TelaDosGraficos.swift:137`) e que aqui repetiria a 1ª linha logo antes. Decidido em 17/12, às 22h: a peça é o bloco do vazio dos Gráficos, um elemento só para o VoiceOver, e a alternativa do `CartaoDeEstado`, com dois elementos e o foco no título, saiu; na vendida, o foco lê só a 1ª linha. Pendência 5)*.
- **O Selecionar sai sozinho,** e não fica aberto com "Nenhum gasto marcado" na barra, como propôs a w2m (w2m `:72`): sem gastos, não há o que marcar, e no Selecionar o + sai com a cápsula (spec `:111`), justo quando lançar um gasto é o passo seguinte.
- **O texto da 2ª linha e o ícone** vão ao Croqui antes da tarefa dos estados do 3a. O anel vazio do convite dos Gráficos (`parte1.js:340`) não serve ao Relatório; o site usa o recibo (`app.js:1427`), e o mockup também, no "Nada encontrado" (`parte2.js:76`). O print vai ao Giovani no resumo do 3a, como a evolução vazia no 2c. *(Revisto em 17/12: o Croqui entregou a proposta, com a página `parte2-relatorio-sem-gastos.html`, os prints `parte2-rsg-*` e a seção "Relatório sem gastos" do `LEIA-ME.md`. Eram quatro escolhas do Giovani: a 2ª linha, a peça, o ícone e o que mais sai da tela. Decidido em 17/12, às 22h: as quatro do Croqui (pendência 5). A 2ª linha é "Lance o primeiro gasto no + e o relatório aparece aqui.", e a vendida fica só com a 1ª; a peça é o bloco do vazio dos Gráficos; o ícone é o `notas`; e o convite fica sozinho na tela. A tarefa 3 do 3a segue isso.)*
- **A prova:** uma cena com `CUSTTA_APAGAR_REMOTO` numa obra de 1 gasto (k4d).
- **Os Gráficos na vendida** *(novo em 17/12, achado do Croqui)*. O `VazioDosGraficos` (`TelaDosGraficos.swift:250-281`) mostra a dica do + (`dicaDoVazioDosGraficos`, `TextosDoAnel.swift:64`, no núcleo) em toda fase, mas na vendida o + não lança gasto nela: abre a folha para escolher outra obra, ou cria obra quando não há nenhuma aberta (`PrincipalView.swift:97-107`). O 3a tira a dica na vendida, na tarefa 3, pela regra que a obra já segue (`notaDoTotal`, `BlocosDaObra.swift:27-30`). A dica passa a ser função da fase no núcleo, com o teste de `TextosDoAnelTests.swift:76`, porque a `notaDoTotal` mora em `Telas/`, e editá-la levaria o 3a a `tudo`. É conserto pela regra que existe, e não decisão nova; o print vai ao Giovani no resumo do 3a.
- **O "Nada encontrado" do 3a2** *(novo em 17/12, achado do Croqui)* sai da mesma peça do convite, o bloco do vazio dos Gráficos *(a peça do convite foi decidida em 17/12, às 22h, pendência 5; usá-la também aqui é o achado do Croqui, e não decisão dele)*. No mockup é o bloco com o recibo (`parte2.js:76`); na busca da obra do app, o `CartaoDeEstado` com a lupa (`BuscaDaObra.swift:321`). O ícone, o Croqui propõe antes da tarefa 3 do 3a2. *Recomendação do plano* *(novo em 18/12)*: a lupa, que a busca da obra já usa e que está no catálogo; com ela, o recibo não entra no app, e o 3a2 segue em `telas`. Se o Croqui propuser um ícone fora do catálogo, como o recibo do mockup, o imageset leva o 3a2 a `tudo` (o item seguinte); o PR só de CI não espera por isso.
- **O ícone do convite é o `notas`** *(decidido em 17/12, às 22h, pendência 5; o item nasceu em 17/12, de um achado do Croqui, quando o recibo ainda era uma das duas escolhas)*. Ele já está no catálogo (lista `USADOS` do `scripts/icones-app-ios.mjs`), e nada muda fora de `Custta/Analise/`: o 3a segue em `telas`. O recibo, que o site usa (`icons.js:46`; o do mockup, `parte1.js:34`, é outro desenho), não entra no convite. Com o recibo, o imageset novo do `Custta/Assets.xcassets` levaria um PR a `tudo` (`scripts/portoes-app-ios.mjs`) e por isso iria ao PR só de CI, sem uso até o 3a: era o item 6 daquele PR, que saiu *(do plano, novo em 18/12)*.

**Do Prumo, pequenas** (sem conselho: o detalhe que o spec ou o mockup já fixam, e o que vai marcado como novo):

- **O papel do PDF por token:** `PdfVerde`, `PdfTexto`, `PdfSecundario` e `PdfCaixa`, iguais nos dois temas (`LEIA-ME.md:201-207`), entram no catálogo de cores no 3b, sem uso até o 4b. O catálogo leva o PR a `tudo` (spec `:289`), e o 3b já roda `tudo`; assim, o 4b fica em `telas` até o último push.
- **O nome do arquivo** (spec `:500`) sai de uma função do núcleo. O spec só pede tirar o que o sistema de arquivos recusa; o corte em 120 caracteres e o `Custta.pdf` quando nada sobra são novos:
  - `Custta-` e o nome da obra, com os espaços trocados por hífen;
  - sem `/ \ : * ? " < > |` nem caractere de controle, porque o arquivo vai a outros sistemas pela folha;
  - sem hífens repetidos nem nas pontas;
  - o nome cortado em 120 caracteres;
  - `Custta.pdf` quando nada sobra.
- **Os nomes das classes novas,** que a Lupa confirma na abordagem do PR só de CI, como em 13/12: `RelatorioUITests` (testes de tela) e `OutrasLeiturasDaAnaliseUITests` (laudo), este genérico de propósito, como o `OutrasAuditoriasDaAnaliseUITests`; e `AuditoriasDoRelatorioUITests` (`auditoria-etapa4-c`), sem condição desde 17/12 (nota 2).
- **A sonda da lista na CI** usa a tela de sonda do Mac (ramo local `marco3-3a`), num ramo `proto/` próprio, e nunca vai à `main`.

**Pendentes com o Giovani,** cada uma com a recomendação. *(Na conversa de 17/12, às 22h, ele decidiu a 1, a 2, a 3, a 5 e a 6, e cada uma leva a marca. Seguem abertas a 4, que depende do tamanho das fatias do 4b, e, dentro da 2, uma recomendação nova do plano, a da busca fora da sessão, a confirmar com ele antes de 22/12. O que ele decidiu fora desta lista vem logo depois dela.)*

1. **Onde nascem os jobs do Relatório.** *(Caducou em 15/12: o 2c entrou na `main` (#170) sem os jobs, e a alternativa abaixo deixou de existir. Fica o PR só de CI, como o #163 e o #168, agora com o `auditoria-etapa4-c` sem condição (nota 2). O resto do item fica como registro. O OK do Giovani ao PR só de CI, que fica fora da tabela do spec (a regra da pendência 3), veio na conversa de 17/12, às 22h, e fecha este item.)*
   - *Recomendação:* o PR só de CI, fora da tabela do spec, como o #163 e o #168: o `app-etapa4-b` e o `laudo-etapa4-d`, e um `auditoria-etapa4-c` se o gatilho da auditoria disparar no 2c (nota 2). Ele roda depois do merge do 2c, enquanto ele testa o build do marco 2, e só é mesclado depois do OK dele no build (spec `:302`); o 3a nasce empilhado sobre ele (`:305`).
   - *O preço:* um run `tudo` só para ele, ~655 min de VM e ~4 a 4,5 h do PR aberto ao merge, pelos precedentes. O spec `:292` pede os jobs da etapa 4 "num PR que já roda tudo".
   - *A alternativa:* o `app-etapa4-b` no último push do 2c, que já roda `tudo` por fechar o marco, com o `laudo-etapa4-d` só no 3b, se os laudos não couberem (A `:24`, `:26`). É a 1ª escolha de duas críticas: a r7t, e a k4d se ele autorizar já. Cumpre a `:292` e não custa run a mais, só ~13 min de VM por push no job novo. Mas muda o escopo do 2c em curso, um vermelho do job novo seguraria o TestFlight do marco 2, e desfaz a revisão de 13/12, que pôs os jobs no PR só de CI que ele aprovou.
2. **Uma sessão no iPhone antes do merge do 3b,** quando a porta leva o Relatório ao Release: Instruments e VoiceOver na lista e na busca, num build de Debug com `-O`, pelo gancho `CUSTTA_ABRIR=relatorio:<id>`, porque a porta só entra no 3b. O portão é um tópico realista de ~150 gastos, estimado, a ~1 s por parada; o de 566 fica registrado. Os dois saem do gancho `-custta.topicoGigante` do 3a, na obra pesada (nota 6). *Recomendação:* fazer a sessão do ramo do 3a2, assim que ele estiver pronto, como no #106, que teve a sessão do ramo antes do merge, por decisão dele de 03/11 (plano da obra em `List`, `:119`). Assim, uma saída, se precisar, entra antes do 3b. *(Decidida em 17/12, às 22h: a sessão é em 22/12, com o iPhone no cabo, e segura o merge do 3b. O portão passa a um tópico de 300 gastos, pendência 3.)*
   - *Para a data* *(do plano, novo em 18/12)*: com a data fixa, a recomendação acima, do ramo do 3a2, vale só se o 3a2 estiver pronto em 22/12; senão, a sessão sai do ramo do 3a. O relato de lançamento dava 22/12 no melhor caso e de 24 a 26/12 no provável (`~/Developer/prumo-etapa4/relatos-16-12/lancamento-16-12.md:113`, no Mac do time). A medida do portão é a da lista, e ela pede, até 21/12: a sonda S1 rodada, no `proto/` dela, antes da tarefa 1; e, no ramo do 3a, a tarefa 1, a 2 e, da tarefa 5, só o gancho `-custta.topicoGigante`, com o teste de unidade dele, num commit próprio logo depois da tarefa 2. O resto da tarefa 5 fica no lugar. Se em 21/12 isso não estiver pronto, a data volta ao Giovani na véspera, para a sessão não sair sem a medida.
   - *A busca* *(do plano, novo em 18/12)* entra na mesma sessão, se o 3a2 estiver pronto em 22/12. Se não estiver, a sessão mede a lista, e a busca fica sem o Instruments e o VoiceOver no aparelho antes do merge do 3b, que esta pendência pedia. *Recomendação do plano, a confirmar com ele, porque encolhe o que ele decidiu:* a busca vai ao checklist do aparelho, no build do marco 3 que ele testa no fecho, sem 2ª sessão no cabo.
   - *Na véspera* *(do plano, novo em 18/12)*, conferir o que travou a sessão de 09/11, a do #106: o IPv4 do Mac até a Apple, o iPhone desbloqueado e o contrato da Apple aceito, mais o aparelho no `devicectl`. O Xcode do Mac mudou desde então (era o 27.2; hoje, o 27.3). O traço grava com `--all-processes`, porque o `--attach` não achou o app naquela sessão.
3. **Só se o tópico de ~150 gastos passar de ~1 s por parada,** depois da linha mais leve: um "Mostrar mais" dentro do mesmo vidro, sem emenda, com controle e texto novos do Croqui (w2m), ou fatias do tamanho medido, só nos tópicos acima dele, com a emenda só neles (r7t), com prints 1:1 das duas. A saída entra num PR próprio entre o 3a2 e o 3b, que pede o OK dele, por ser um PR fora da tabela do spec. *Recomendação:* o "Mostrar mais", porque ele já recusou a emenda do vidro em fatias em 03/11. *(Decidida em 17/12, às 22h: ele não sabe quantos gastos tem um tópico real e gostou do "Mostrar mais", que entra só se a medida no 3a, com um tópico de 300 gastos, passar de ~1 s. Com isso, as fatias, a outra escolha, ficam de fora.)*
   - *Do plano* *(novo em 18/12)*: o plano lê "a medida no 3a" como a da S4, no iPhone, sobre a lista do 3a, a ~1 s por parada (pendência 2), e não como a da S1, que é da VM, e a VM não serve de régua de tempo (nota 6). A linha mais leve segue como a 1ª saída, medida de novo antes do "Mostrar mais" (nota 6). Pela conta linear da nota 6, 300 gastos dão ~1,1 s, um pouco acima do teto: o PR pode entrar, e a estimativa de 13/12, conferida no relato de lançamento de 16/12, de 5 PRs em 10 a 14 dias, não o conta (`~/Developer/prumo-etapa4/relatos-16-12/lancamento-16-12.md:77`, no Mac do time). A sessão mede também com N de 150, que custa só mais uma abertura: com três pontos, a conta linear vira medida.
   - *Recomendação do plano* *(novo em 18/12)*: levar à sessão de 22/12 um 2º build, com a linha mais leve, para as duas medidas saírem no mesmo dia, se ele couber sem atrasar a lista, que vem primeiro. Custa um preparo que pode não ser usado; sem ele, a medida de novo pede outra sessão no cabo.
   - *Se entrar* *(do plano, novo em 18/12)*: a saída já está decidida por ele, com a condição da medida. O Croqui propõe o controle e o texto antes, e eles vão ao Giovani com a medida, no pedido de OK ao PR fora da tabela do spec (a regra desta pendência): um pedido só.
4. **Só se as fatias do 4b passarem de ~1.300 linhas:** o botão e a folha num 4c, que fecha o marco. Ele fixou o corte em 29/10. *Recomendação:* partir.
5. **O Relatório sem gastos** *(nova em 17/12)*. A proposta do Croqui (`~/Documents/custta-mockups/nativo/etapa4/parte2-relatorio-sem-gastos.html`, com 19 prints do mockup e 5 do app; o relato em `~/Developer/croqui-etapa4/relatos-17-12/relatorio-sem-gastos.md`) foi à conversa dele de 17/12, às 22h, com quatro escolhas: a 2ª linha do convite, a peça, o ícone (o `notas` ou o recibo do site; o do `icons.js` não é o desenho do mockup) e o que mais sai da tela. Na página, o Croqui também fixou o que fica (o título, a cápsula da obra e a da fase, com a correção), o bloco sem cabeçalho, o campo ou o chip da busca que fecham junto (no 3a2) e o Relatório que volta inteiro, sem o Selecionar e com os tópicos fechados, quando o gasto volta; ele pode mudar qualquer um. *Recomendação:* as quatro do Croqui: "Lance o primeiro gasto no + e o relatório aparece aqui.", sem 2ª linha na vendida; o bloco do vazio dos Gráficos, um elemento só para o VoiceOver; o `notas`, que já está no catálogo; e o convite sozinho. Com elas, o 3a fica em `telas`, o foco é o aviso e o "Nada encontrado" do 3a2 sai da mesma peça. *(Decidida em 17/12, às 22h: as quatro do Croqui, como na recomendação. O que o Croqui fixou na página segue como está, porque o recado da decisão não muda nada ali. A tarefa 3 do 3a não espera mais nada.)*
6. **O endereço no rodapé do PDF** *(nova em 17/12)*. O spec tirou o endereço do site do rodapé porque não havia o oficial (`:481`); desde 14/12 (#171), a raiz do custta.com.br, que já era o domínio do app (`cloud.js:25` e `:44`), é a página de apresentação, onde chega quem digitar o endereço. *Recomendação:* "custta.com.br" em texto, no rodapé de toda página, do lado oposto ao "página N de M", no `PdfSecundario`, sem link. O PDF já leva o logo `custta.` no topo (spec `:94`), e o endereço diz a quem o recebe de onde ele veio; o link pediria uma anotação no PDF e mais uma prova no PDFKit, num 4b que já beira o corte (pendência 4). *(Decidida em 17/12, às 22h: o rodapé leva o custta.com.br. O recado traz o sim ao endereço; o jeito fica o da recomendação, em texto e sem link. Entra na tarefa 2 do 4b, com o texto no teste de ler o PDF de volta, e o 4b corrige a linha do spec `:481`, no lugar.)*

**Também decidido por ele na conversa de 17/12, às 22h** *(novo em 18/12)*:
- **O PDF fica no marco 3.** O corte do PDF, que o relato de lançamento de 16/12 listava entre os possíveis e que pouparia de 3,5 a 4,5 dias (`~/Developer/prumo-etapa4/relatos-16-12/lancamento-16-12.md:172`, no Mac do time), não entra. O 4b fecha o marco, como neste plano.
- **Os prints vêm depois do merge.** O que vai a ele em "Para ele ver" não segura o merge de nenhum PR do marco, como já diz o spec (`:303`).
- **As suposições do plano** que o Orquestrador levou a ele estão confirmadas, todas. O recado da decisão não as lista. À parte, ele disse que não sabe o tamanho de um tópico real (pendências 2 e 3).

**Para ele ver, sem bloquear** *(decidido em 17/12, às 22h: os prints vêm depois do merge)*: a barra parada sobre a obra no meio do voltar pela borda, no lado a lado do 3b (nota 4); o Relatório sem gastos como ele decidiu na pendência 5 e os Gráficos da vendida sem a dica do +, no resumo do 3a *(revisto em 17/12)*; e o desvio do spec `:409` no PDF, com a descrição em Core Text (nota 7), e o rodapé com o custta.com.br (pendência 6), no resumo do 4b.

## Os jobs da CI (medidos em 13/12)

**O run do #168** (`49175169126`, nível `tudo`, 1ª tentativa, head `937de85`): 17 jobs de macOS, 136,9 min do 1º ao último job e ~655 min de VM. Dezesseis ficaram verdes; o `laudo-etapa3-b` foi cancelado aos 62,7 min, no passo dos testes (teto de 60). Na 2ª tentativa, só com ele, passou em 45,2 min, e o #168 entrou na `main` em 14/12 às 00h24 (`dbeb6d0`). Esse job é das etapas anteriores e fica com o Orquestrador; aqui ele conta como risco de todo PR em `tudo` (o PR só de CI, o 3b e o 4b).

**Os jobs da etapa 4**, nos 7 runs do 2b com o job verde (de `48626302900` a `48718078620`) e no do #168. Os números saem de `gh api …/runs/<id>/jobs` (início e fim de cada job), por roteiro:

| Job | 2b (7 runs) | #168 | O que o 2c põe nele (plano do marco 2) | Depois do 2c (projeção; as fontes vêm abaixo da tabela) |
| --- | --- | --- | --- | --- |
| `app-etapa4` | 29,3 a 36,9 min | 33,0 | os testes da evolução e da porta | ~38 |
| `laudo-etapa4` | 24,7 a 43,0 (com as marcas das barras, que saíram no #168) | 18,8 | a leitura da evolução | ~25 a ~38 |
| `laudo-etapa4-b` | 30,7 a 40,2 | 36,5 | nada | ~31 a ~40 (a faixa do 2b) |
| `laudo-etapa4-c` | — (nasce no #168) | 18,8 | as marcas da linha | ~23 a ~29 |
| `auditoria-etapa4` | 31,7 a 40,6 (com as auditorias do "Vale a pena?", que saíram no #168) | 34,7 | a cena da legenda e a auditoria da evolução, que vai ao `auditoria-etapa4-b` se este job passar de 35 min no 1º push do 2c | ~28 a ~44 |
| `auditoria-etapa4-b` | — (nasce no #168) | 22,9 | nada, ou a auditoria da evolução, se o `auditoria-etapa4` passar de 35 min no 1º push do 2c | ~19 a ~27, ou ~23 a ~34 com a evolução |

**As fontes da última coluna:** a Lupa, em 13/12 às 23h35 (`lupa-2c.md:114-121`), para o `app-etapa4`, o `laudo-etapa4`, o `laudo-etapa4-c` e o `auditoria-etapa4`, este ainda com o gatilho antigo, de ~42 min; a faixa do 2b para o `laudo-etapa4-b`; e, para o `auditoria-etapa4-b`, os ~19 a ~27 da Lupa (`lupa-2c.md:29`), mais a evolução (3,9 a 7,0 min) pela regra de 14/12 às 00h40 (`lupa-2c.md:277`), numa soma do plano.

- **A VM varia muito no mesmo job:** o `laudo-etapa4` levou de 20 a 43 min desde 01/12 (plano do marco 2, `:5223`, e o run `48659896909`, de 10/12). O portão é de 45 min projetados por job (o tempo no Mac × 3, mais ~14 de preparo). Depois do 2c, só o `laudo-etapa4-c` (de ~16 a ~22 min livres) e o `auditoria-etapa4-b` (de ~18 a ~26 min livres, ou de ~11 a ~22 com a evolução do 2c) têm folga para o Relatório. Os outros ficam a menos de ~10 min do portão, ou dependem do sorteio da VM, como o `laudo-etapa4`. *(Revisto em 17/12, pelas medidas depois do 2c, no fim da seção: o `laudo-etapa4-c` tem de ~14 a ~20 min livres, e o `auditoria-etapa4-b`, de ~12 a ~22, menos que as auditorias do Relatório pedem no pior caso.)*
- **O preparo de cada job** (boot do simulador, build) leva de ~7 a ~14 min, conforme a VM: de 12,7 a 13,3 na `auditoria-etapa4` do 2b (marco 2), 7,2 no `laudo-etapa4` do #168 (`lupa-2c.md`) e de 10 a 14 nos comentários do `app-ios.yml`. Um job novo custa esse preparo inteiro, mais uma vaga das 5 de macOS.
- **No `telas`, 8 jobs de macOS** (o `nucleo`, o `unidade` e os 6 da etapa 4), 11 depois do PR só de CI *(revisto em 17/12, com o `auditoria-etapa4-c`)*; com 5 vagas, a Lupa projetou de ~46 a ~56 min por tentativa com 8. **No `tudo`, 17,** e 20 depois do PR só de CI. Com 14, um `tudo` levou de 118 a 135 min quando passou na 1ª tentativa; dos que pediram nova tentativa desde 01/12, o push ao verde levou de 2,9 a 18,5 h, com mediana de 3,5 h (plano do marco 2, `:5240-5241`). Um PR por vez nas vagas, e cada push cancela o run em curso.

**Medidos de novo em 17/12, depois do 2c.** Os 5 runs de PR com o 2c e os jobs da etapa 4 verdes (o `app-ios` só roda em PR e no botão, e não na `main`), pelo mesmo `gh api …/runs/<id>/jobs`: o último do próprio #170 (`49408932266`, 3ª tentativa, antes do merge), o do #173 (`49687150757`), os dois do #174 (`49708326661` e `49751997408`, 2ª tentativa nos dois) e o do #175 (`49741354388`).

| Job | Depois do 2c (5 runs) | O maior |
| --- | --- | --- |
| `app-etapa4` | 40,0 a 46,1 min | #175 |
| `laudo-etapa4` | 27,8 a 41,1 | #174 |
| `laudo-etapa4-b` | 32,1 a 41,7 | #173 |
| `laudo-etapa4-c` | 25,5 a 30,9 | #174 |
| `auditoria-etapa4` | 30,4 a 39,4 | #175 |
| `auditoria-etapa4-b` | 22,7 a 33,3 (no #170, 31,2: as 2 auditorias do "Vale a pena?" em 11,2 e as 2 da evolução em 8,5, `app-ios.yml:1197`) | #173 |

- **O `auditoria-etapa4-b`** ficou com as auditorias da evolução e, com as do Relatório, chegaria ao portão de 45 ou passaria dele no pior run: daí o `auditoria-etapa4-c` (nota 2).
- **O `app-etapa4` passou de 45 em dois runs.** Nada do marco 3 vai a ele, e o `app-etapa4-b` leva o teste do Relatório que hoje roda nele.
- **O `laudo-etapa4` chegou a 41,1,** e o `laudo-etapa4-d` nasce com o laudo dos estados do "Vale a pena?", que sai dele (nota 2).

## Global Constraints

As dos marcos 1 e 2 valem aqui, e estas o marco 3 toca:
- **Swift 6 estrito**, sem nenhum aviso de compilador novo; nada que só exista no SDK do iOS 27. O Swift da CI (6.3.3) é mais velho que o do Mac: o que compila no Mac pode não compilar lá, e a prova é o build da CI.
- **Cores só por token** (`scripts/cores-app-ios.mjs`, conferido por `tests/app-ios.test.cjs:160-164`). O papel do PDF (`PdfVerde`, `PdfTexto`, `PdfSecundario`, `PdfCaixa`, igual nos dois temas, `LEIA-ME.md:201-207`) entra no catálogo como token, e não como `UIColor(red:…)`, que a guarda barra.
- **Texto sempre em view** nas telas (`tests/app-ios.test.cjs:172-174`): nada de `Text` desenhado em `Canvas`. O PDF desenha texto num contexto de PDF (Core Text na descrição, `NSAttributedString` nas outras células), fora dessa guarda, e a página 1 é uma view passada ao `ImageRenderer`.
- **Nenhuma dependência nova.** O formato do blob, as `firestore.rules`, os arquivos do site e o `sw.js` (`CACHE`) não mudam (spec, "Fora do escopo"). Fora do app, o marco só mexe no `app-ios.yml`, nos testes Node, no `package.json` quando um teste Node novo entra no `test:unit`, e no checklist. *(E, no 4b, em duas linhas do spec, a `:409` e a `:481`, corrigidas no lugar, sem linha nova, para as citações do spec não andarem; nota 7 e pendência 6, revisto em 18/12.)*
- **Ganchos só no Debug.** Toda abertura, rolagem fixa, falso ou sonda de teste fica dentro de `#if DEBUG` e não chega ao Release (ponto de controle de cada PR, o `nm`).
- **Escondido só por ausência** (spec `:298`): a porta, o botão ou a barra entram no PR que completa o destino. Até lá, os testes abrem a tela pelo `CUSTTA_ABRIR=relatorio:<id>` de Debug.
- **Commits:** autor só `Giovani Stuchi <stuchigiovani@gmail.com>`, sem `Co-Authored-By` e sem rodapé; título conventional em português com acento, corpo em prosa, um commit por tarefa *(uma exceção, de 18/12: o gancho do tópico gigante, da tarefa 5 do 3a, num commit próprio, pela pendência 2)*.
- **Simuladores:** um por agente (`CUSTTA_SIMULADOR=<udid>`), testes de tela com `-collect-test-diagnostics never`, e nunca compilar no `DerivedData` de uma rodada em curso. Cada tarefa de tela roda no iOS 27 e no iOS 26.5; o laudo inteiro, no 18 Pro e no Pro Max, no fim de cada PR.

## Review Focus

Casos que o spec implica e que nenhum teste dele exercita, do mais provável ao menos provável. Cada um tem o teste na tarefa dona do código:
1. **O nome da obra com um caractere que o sistema de arquivos recusa** ("Casa 1/2"): o arquivo nasce com o nome limpo, e não numa pasta nova nem com erro (4b, tarefa 1).
2. **O último gasto apagado noutro aparelho com o Relatório aberto,** com e sem o Selecionar: o convite aparece, e a barra não fica presa (3a, tarefa 3; 3b, tarefa 3).
3. **A obra apagada noutro aparelho com o Selecionar aberto:** a rota sai, e a cápsula volta (3b, tarefa 3).
4. **O toque duplo no "Exportar PDF", ou sair da tela durante a geração:** uma folha só, nenhuma sobre outra tela, e o arquivo parcial apagado (4b, tarefa 4).
5. **Um gasto marcado editado noutro aparelho,** que troca de tópico ou deixa de bater com a busca: ele segue marcado e vai ao "fora da busca" (3b, tarefa 3).

## Como rodar

Na raiz do worktree, cada agente no seu simulador:

```bash
export CUSTTA_SIMULADOR=<udid do seu simulador>          # nunca o de outro agente
DESTINO=$(node scripts/simulador-ios.mjs)
XB=(-project app-ios/Custta.xcodeproj -scheme Custta -destination "$DESTINO"
    -skipMacroValidation -skipPackagePluginValidation -onlyUsePackageVersionsFromResolvedFile)
# núcleo
TZ=America/Sao_Paulo swift test --package-path app-ios/CusttaNucleo 2>&1 | tail -3
# Node (inclui o filtro de portões e as guardas do app)
npm run test:unit 2>&1 | tail -8
# app: compilar uma vez por mudança e rodar só o que a tarefa diz
xcodebuild build-for-testing "${XB[@]}" 2>&1 | grep -E "error:|warning:|TEST BUILD" | tail -5
xcodebuild test-without-building "${XB[@]}" -collect-test-diagnostics never -only-testing:<alvo> 2>&1 | tail -5
```

O `-only-testing` casa pela classe, e não pelo arquivo: uma `extension` de uma classe roda com ela.

## A sonda da lista do Relatório (13/12, no Mac, iOS 26.5)

**Onde está.** Uma tela só de Debug no worktree `~/Developer/prumo-etapa4/m3`, ramo local `marco3-3a` sobre a `937de85`: `Analise/SondaDaListaDoRelatorio.swift`, o desvio no `DestinoDaAnalise` (`Analise/TelaDaAnalise.swift`) e o teste `CusttaUITests/Analise/SondaDaListaUITests.swift`. Nunca vai à `main`. O argumento `-custta.sondaLista` escolhe a estrutura: `pilha` (`ScrollView` + `VStack`, um filho por bloco, como os Gráficos), `lista` (`List`, uma linha por bloco, como o cartão do mês da obra) ou `preguicosa` (`ScrollView` + `LazyVStack`, um filho por bloco). O `-custta.sondaTopicoUnico YES` junta todos os gastos num tópico só. A tela tem o título, o campo da busca, o sólido e um bloco de vidro por tópico, que abre com os gastos; a busca é o `filtraGastos` do núcleo, e os tópicos com achados abrem sozinhos.

**Como ler.** Os tempos são do passo do XCUITest, que inclui a espera do app parado (~1 a 2 s de base). Servem para comparar as estruturas, não como tempo de quadro. O simulador é o Prumo 26.5 (17 Pro, `65542295`); a obra é a pesada (`CUSTTA_DADOS=pesada`, 566 gastos na Casa Alphaville, ~65 por tópico).

**1. A obra pesada, 8 tópicos** (rodada `sonda-265b`; a `sonda-265` caiu inteira no login, antes do conserto do `conta: "senha"`):

| Passo | pilha padrão | pilha maior | lista padrão | lista maior | preguiçosa padrão | preguiçosa maior |
| --- | --- | --- | --- | --- | --- | --- |
| abrir o app até o campo | 3,77 | 3,71 | 4,00 | 5,24 | 4,09 | 4,11 |
| abrir o 1º tópico (~65 gastos) | 1,49 | 1,52 | 1,47 | 1,67 | 1,44 | 1,45 |
| digitar "material" (abre os 8 tópicos, 520 achados) | 1,66 | 2,74 | 1,70 | 2,20 | 1,58 | 1,35 |
| cada um dos 6 arrastos rápidos para cima | 3,45 a 3,57 | 3,48 a 4,31 | 2,72 a 2,85 | 2,72 a 2,76 | 2,73 a 2,80 | 2,70 a 3,26 |
| ler a árvore inteira (`staticTexts.count`) com os 520 achados abertos | **25,27** | **24,72** | 1,78 | 0,53 | 1,63 | 0,45 |

**2. A lista curta na maior letra, com o teclado** (o cenário do #99; `sonda-265c`): o Galpão Jundiaí (a5, 7 gastos num tópico) na AX XXXL. Abrir o tópico, 4 arrastos rápidos para cima e para baixo, digitar "a" e mais 4 arrastos lentos com o teclado aberto.

| Passo | pilha | lista | preguiçosa |
| --- | --- | --- | --- |
| abrir o app até o campo | 3,74 | 6,07 | 3,71 |
| abrir o tópico | 0,35 | 0,52 | 0,36 |
| cada arrasto sem teclado | 2,56 a 3,23 | 2,49 a 3,15 | 2,66 a 3,26 |
| digitar "a" | 1,11 | 2,17 | 1,06 |
| cada arrasto com o teclado | 2,32 a 2,67 | 2,21 a 3,04 | 2,32 a 2,97 |

**3. Os 566 gastos num tópico só** (`sonda-265d`): abrir o tópico, fechá-lo, digitar "material" (o tópico abre com os 520 achados), 6 arrastos e a árvore.

| Passo | lista padrão | lista maior | preguiçosa padrão | preguiçosa maior |
| --- | --- | --- | --- | --- |
| abrir o app até o campo | 4,15 | 6,51 | 4,18 | 3,75 |
| abrir o tópico (566 gastos) | 2,06 | 2,96 | 1,91 | 2,45 |
| fechar o tópico | 0,99 | 1,02 | 0,69 | 0,70 |
| digitar "material" | 2,11 | 4,22 | 1,63 | 2,24 |
| cada um dos 6 arrastos | 3,50 a 3,81 | 3,47 a 4,15 | 3,13 a 3,60 | 3,13 a 4,14 |
| ler a árvore com os 520 achados abertos | **27,44** | **28,21** | **25,99** | **27,19** |

**Carga no Mac durante a sonda 3.** A Lupa rodou ~45 s de CPU de 23h53m26 a 23h54m51 (`lupa-2c.md`). Isso pegou a `lista padrão` (23h53m17 a 23h54m19, `sonda-265d.log:137` e `:232`) e o começo da `preguiçosa maior`, mas não a leitura da árvore dela, que veio depois. A conclusão se apoia nas três medidas de fora dessa janela: `lista maior` 28,21 s, `preguiçosa maior` 27,19 e `preguiçosa padrão` 25,99. Não houve rodada nova, para não tomar o Mac do 2c.

**O que a sonda decide e o que não decide.**
- **A pilha sai.** Ela monta todos os gastos abertos de uma vez, e ler a árvore leva ~25 s no Mac (~3× na VM). Esse é o preço de cada cena de laudo e de auditoria com a busca aberta.
- **A `List` e a `LazyVStack` empatam no Mac** nos três cenários, e nenhuma estrutura travou em nenhum. Mas o verde do Mac não prova a CI. Das travas da `LazyVStack` no #99, a do filho gigante com a busca reproduziu no Mac (10 em 10), e a dos blocos soltos no arrasto da AX5, só na VM (3 em 4; 0 no Mac). A de Afazeres também só apareceu na CI (9 em 9; nada no Mac em 7 rodadas, com o freio a ~3× e a ~10×). Fonte: memória `lazyvstack-aninhada-trava-no-ios-26.md`.
- **O tópico gigante aberto custa a árvore inteira também na `List` e na `LazyVStack`** (26 a 28 s), porque o bloco é uma linha só e é montado inteiro. A `List` só economiza quando os gastos abertos estão espalhados por muitas linhas, e as de fora da tela não são montadas.

## Os PRs

| Ordem | PR | O que entrega | Risco único | Linhas (est.) | Portões | Escondido na `main` até o seguinte |
| --- | --- | --- | --- | --- | --- | --- |
| 0 | PR só de CI | os jobs `app-etapa4-b`, `laudo-etapa4-d` e `auditoria-etapa4-c`, cada um com um teste de verdade (o `-c` sem condição desde 17/12, nota 2) | nenhum de produção | ~150–250 (yml, guardas e testes que trocam de classe) | `tudo` | nada |
| 1 | 3a | o Relatório: sólido, cápsulas, blocos por tópico, fim e estados | a `List` com um bloco por tópico no iOS 26 da VM | ~610–885 | `telas` | a tela só abre pelo gancho de Debug |
| 2 | 3a2 | a busca do Relatório, com o resumo dos achados | o teclado sobre a lista, com os tópicos que abrem sozinhos | ~300–430 | `telas` | como no 3a |
| 3 | 3b | o Selecionar, a barra de soma no lugar da cápsula, a fileira de portas da obra e os tokens do papel do PDF, sem uso | a barra no lugar da cápsula de abas de toda tela | ~690–1.035 | `telas` na 1ª tarefa; `tudo` desde a barra, com a comparação | sem o "Exportar PDF" |
| 4 | 4b | o PDF (gerador, página 1, botões, folha e varredura) e o checklist da etapa | o arquivo e a folha do sistema | ~855–1.375, com a justificativa no PR | `telas` até o último push, que roda `tudo` e fecha o marco | — |

**A régua das linhas.** São linhas de produção, pela régua do marco 2 (nota 1 do conselho): de 1,05 a mais de 1,35 vezes a estimativa do spec (`:275-277`). O 3a e a busca repartem os ~890–1.280 do 3a do spec, 2/3 e 1/3, e o 3a leva mais ~15–25 do gancho do tópico gigante (S4) *(e, desde 18/12, ~15–30 do convite, pela pendência 5, estimados fora do roteiro)*. No 4b, entram mais ~80–120 linhas pela tabela em Core Text (decisão 7), e sai a marcação, que a sonda reprovou. Os ~10–25 dos tokens do papel passam do 4b ao 3b. As linhas de cada tarefa repartem o total do PR. As contas saem de um roteiro.

**A ordem no tempo.** Um PR por vez nas 5 vagas de Mac:
1. **O 2c fecha o marco 2,** e o TestFlight sai com o OK do Giovani. *(Feito: o 2c entrou na `main` em 15/12, #170, e o build saiu na mesma noite, run `49705129628`.)*
2. **Depois do merge do 2c, a sonda S1 na CI:** 3 jobs, ~30 min de relógio (seção "Sondas"). Ela não depende do 2c: pode rodar antes, numa janela de ~30 min com a fila livre, com o OK do Orquestrador.
3. **Em seguida, o PR só de CI,** que roda `tudo` enquanto o Giovani testa o build do marco 2. Como 1º PR do marco 3, ele só é mesclado depois do OK dele no build (spec `:302`). O 1º push dele não espera a pendência 5: ela foi decidida em 17/12, às 22h, com o `notas`, e nenhum imageset entra *(revisto em 18/12; antes, o push esperava a resposta, por causa do recibo)*.
4. **O 3a** pode ser escrito durante o teste do Giovani e nasce empilhado sobre o PR só de CI (spec `:305`, no máximo 2 esperando). O 1º push dele espera a CI do PR só de CI acabar, porque as vagas atendem um PR por vez, e o merge dele espera o do PR só de CI. Depois desse merge, a base do 3a passa à `main`: trocar a base não roda a CI, que sai de um `gh pr update-branch` ou do push seguinte do 3a.
5. **Depois, o 3a2, o 3b e o 4b,** nessa ordem. A sessão no iPhone é em 22/12 e segura o merge do 3b (pendência 2); se a medida dela passar de ~1 s, depois da linha mais leve, o PR do "Mostrar mais" entra entre o 3a2 e o 3b (pendência 3) *(a data e a condição, decididas em 17/12, às 22h)*.

**Onde os testes moram.** Assim, os pushes em `telas` não mexem no yml:
- **Os testes de tela** vão à `RelatorioUITests` (`app-etapa4-b`), em `extension`, num arquivo novo da pasta `CusttaUITests/Analise/`. Os jobs rodam classes inteiras (`tests/workflow.test.cjs:310`), cada classe que o `app` pula roda num job só (`:316-318`), e a classe pode nascer vazia, com os testes em `extension`, como a `MarcasDosGraficosUITests` (`MarcasDosGraficosUITests.swift:15`) e a `OutrasAuditoriasDaAnaliseUITests` (`OutrasAuditoriasDaAnaliseUITests.swift:18`).
- **O laudo** vai à `OutrasLeiturasDaAnaliseUITests` (`laudo-etapa4-d`).
- **As auditorias** vão à `AuditoriasDoRelatorioUITests`, do `auditoria-etapa4-c`, que o PR só de CI abre. *(Revisto em 17/12: iam à `OutrasAuditoriasDaAnaliseUITests`, do `auditoria-etapa4-b`, que mediu de 22,7 a 33,3 min depois do 2c e iria a ~43–48 com elas, nota 2.)*
- **Nada vai ao `laudo-etapa4` nem à `auditoria-etapa4`,** que o 2c enche.
- **A projeção de cada job** (o tempo no Mac × 3, mais ~14) entra no relato de cada tarefa. Se uma passar de 45:
  - no 3a ou na busca, primeiro um teste muda de classe para um job com folga, sem tocar no yml, e o PR segue em `telas`; sem folga em nenhum, o PR abre o job e roda `tudo` naquele push;
  - no 3b, que já roda `tudo`, o próprio 3b abre o job seguinte (o próximo `auditoria-etapa4-*` ou o `laudo-etapa4-e`).

### PR só de CI: os jobs do Relatório (abre o marco 3)

**Por quê:** a decisão 2 do conselho. Forja e Lupa o fazem como o #168, a partir da `origin/main` depois do merge do 2c, no ramo `ci/jobs-do-relatorio`.

**Portões:** o yml muda, e o run vai a `tudo`, com 20 jobs de macOS; o `telas` passa de 8 para 11 *(revisto em 17/12, com o `auditoria-etapa4-c`)*. **Escondido:** nada, porque só muda teste e CI *(revisto em 18/12: o imageset do recibo, que entraria aqui sem uso, saiu com a decisão de 17/12, às 22h, pelo `notas`; pendência 5)*. **Linhas (estimado):** ~150–250.

**O que leva:**
1. **O `app-etapa4-b`.**
   - É o modelo do `app-etapa4`, sem a varredura curta, com `-only-testing:CusttaUITests/RelatorioUITests`.
   - A classe nova, `RelatorioUITests` (`CusttaUITests/Analise/RelatorioUITests.swift`), nasce com o `testRelatorioAbreSobreAObraEVoltaParaEla`, que sai de `AnaliseUITests.swift:36`. O ajudante `abrir` (`AnaliseUITests.swift:12`), `private` e usado também pelo `testGraficosAbremSobreAObraEVoltamParaEla` (`:21`), sai do `private` para uma extensão que as duas classes alcançam (nota 2). A `AnaliseUITests` é `@MainActor` (`AnaliseUITests.swift:9`): a `RelatorioUITests` e a extensão do `abrir` seguem do mesmo jeito *(novo em 17/12)*.
2. **O `laudo-etapa4-d`.**
   - É o modelo do `laudo-etapa4-c`, com `TEST_RUNNER_CUSTTA_VARREDURA: curta`, com `-only-testing:CusttaUITests/OutrasLeiturasDaAnaliseUITests`.
   - A classe nova, `final class OutrasLeiturasDaAnaliseUITests: XCTestCase, LaudoDeLeitura`, nasce com o `testLeituraDosEstadosDoValeAPena` (`LeituraDaAnaliseUITests.swift:75`, 168,3 s no #168), em `extension`, num arquivo próprio.
   - O `cena` (`LeituraDaAnaliseUITests.swift:21`), que os três laudos do "Vale a pena?" usam, sai do `private` para uma `extension LaudoDeLeitura` da pasta, com o `escolherObra` e o `rolagemDoVeredito`, que o teste usa (nota 2). A Lupa confirma a escolha pelos tempos do último run do 2c *(e dos runs dos PRs seguintes, o #173, o #174 e o #175, revisto em 18/12)*.
3. **O `auditoria-etapa4-c`,** sem condição desde 17/12 (nota 2): o modelo do `auditoria-etapa4-b`, com a classe nova `AuditoriasDoRelatorioUITests`, que nasce com uma auditoria do `auditoria-etapa4-b` escolhida pela Lupa pelos tempos do último run do 2c *(e dos runs dos PRs seguintes, o #173, o #174 e o #175, revisto em 18/12)*.
4. **O `tests/workflow.test.cjs`:** o `NIVEL_DOS_JOBS` (`:388-395`, `telasETudo` nos jobs novos), a contagem dos jobs com simulador (`:518`, de 17 para 20), a lista dos jobs da etapa 4 (`:316`), o teto e as classes exclusivas, como no #168.
5. **Os comentários:** "Sem medida ainda" nos jobs novos; a linha do spec `:447`, com as contagens novas e a medida do run deste PR; os comentários do `app-etapa4` e do `laudo-etapa4` sobre o que eles rodam; e os do `auditoria-etapa4` e do `auditoria-etapa4-b` (`app-ios.yml:1140-1143` e `:1193-1197`), com as auditorias do Relatório no `auditoria-etapa4-c` *(revisto em 17/12: na base do plano, o do `auditoria-etapa4-b` trazia a projeção de 13/12, `:1177-1182` na `dbeb6d0`; o 2c o trocou pela medida dele)*.
6. *(Saiu em 18/12. Era o imageset do `recibo`, só se o Giovani o escolhesse; em 17/12, às 22h, ele decidiu pelo `notas`, que já está no catálogo. Pendência 5.)*

**Provas:**
- o `npm run test:unit` inteiro;
- até 3 mutações nas guardas novas, com o hash do arquivo conferido na volta;
- as classes novas no iOS 27 e no 26.5, pelo `-only-testing` da classe, com 1 "passed" em cada;
- a Lupa confere três coisas: que cada teste roda em exatamente um job, que o `app` pula as classes novas e o nível dos jobs novos.

**Merge:** o Orquestrador, com a CI verde.

### PR 3a: o Relatório

**Risco único:** a `List` do Relatório no iOS 26 da VM, com um bloco de vidro por tópico que abre com os gastos.

**Portões:** `telas`. O 3a só mexe em `Custta/Analise/`, nos testes dela e, se precisar, no núcleo. Nenhum arquivo de `Telas/` muda:
- **O quadro próprio das linhas** é uma cópia de 8 linhas do `QuadroProprio` (`ObraView.swift:602`, que é `private`), num arquivo de `Analise/`.
- **A `rolagemFixaDaLista()`** (`Telas/RolagemFixaDaLista.swift:126`) é usada como está.

**Escondido:** a tela só abre pelo `CUSTTA_ABRIR=relatorio:<id>` de Debug (`PrincipalView.swift:182`). A porta entra no 3b.

**Antes da tarefa 1:** a sonda S1 na CI, com o resultado no relato.

| # | Tarefa | Arquivos | Linhas (est.) |
|---|---|---|---|
| 1 | **A tela numa `List`.**<br>• O título "Relatório" em mono e a cápsula com o nome da obra.<br>• A cápsula de metadados: a pílula da fase, "começou em … · N meses" e a linha da correção do núcleo.<br>• O sólido "Total da obra": a pílula "N gastos", o bruto, "Corrigido pelo banco" ou "Corrigido até a venda", e "Correção +R$ …".<br>• Os blocos fechados e o fim, na ordem do `relatorioObra`: tópicos do maior para o menor bruto, gastos do mais antigo ao mais novo (spec `:74`).<br>• O arranjo da `List` é o da obra (`ObraView.swift:84-194`).<br>• O `DestinoDaAnalise` (`TelaDaAnalise.swift:36-46`) troca a `TelaProvisoriaDaAnalise` pela tela de verdade | `Analise/TelaDoRelatorio.swift` (novo), `Analise/TelaDaAnalise.swift`; a `CapsulaDaObra` (`TelaDosGraficos.swift:192`, hoje `private`) passa a uma peça da pasta | ~210–280 |
| 2 | **O bloco do tópico.**<br>• O cabeçalho: o ponto na cor do pedaço do tópico no anel (spec `:480`, pelo `pedacosDoAnel`: os 6 maiores comuns com as 6 cores; o "Outros" fixo e os comuns do 7º em diante, cinza. O mockup pinta pelo índice, `parte2.js:11`), o nome, o bruto, a linha "N gastos · 38,0%" (`linhaDoTopicoNoRelatorio`), "corrigido R$ …" e a seta.<br>• O bloco abre e fecha. Dentro, os gastos: a descrição com "(n/de)", a data, o valor e "corrigido R$ …".<br>• Na letra de acessibilidade, os valores vão embaixo do nome.<br>• No VoiceOver, o cabeçalho é um botão, com o estado aberto ou fechado | `Analise/BlocoDoTopicoNoRelatorio.swift` (novo) | ~175–255 |
| 3 | **O fim e os estados.**<br>• A vendida: "Venda em …", "Lucro bruto (venda − gasto)" e "Acima do banco (venda − corrigido)", com o prejuízo em âmbar.<br>• A venda estimada: "Venda estimada" e "Margem estimada (estimado − corrigido)".<br>• Sem venda, o bloco do fim não existe.<br>• Sem gastos, o convite ("O Relatório sem gastos", nas decisões), que aparece quando o último gasto é apagado noutro aparelho. O texto da 2ª linha vem do Croqui antes desta tarefa *(revisto em 17/12: a proposta chegou. Decidido em 17/12, às 22h, pendência 5: "Sem gastos ainda." e, fora da vendida, "Lance o primeiro gasto no + e o relatório aparece aqui."; o ícone `notas`; a peça do vazio dos Gráficos, sem o cabeçalho e com o ícone no lugar do trilho, um elemento só para o VoiceOver; e o convite sozinho, sem o sólido e sem o fim, com o título e as duas cápsulas. O desenho é o dos quadros `depois` e `depois-vendida` da página do Croqui)*.<br>• Os Gráficos sem gastos na vendida, sem a dica do + *(novo em 17/12, em "O Relatório sem gastos"; ~5–10 linhas, dentro da faixa)* | `Analise/BlocoDoFimDoRelatorio.swift` (novo; o nome `FimDoRelatorio` já é do núcleo, `Relatorio.swift:51`), `Analise/TelaDoRelatorio.swift`, `Analise/TelaDosGraficos.swift` e a dica no núcleo (`TextosDoAnel.swift:64`); o miolo das duas linhas do `VazioDosGraficos` (`TelaDosGraficos.swift:264-278`; a struct, hoje `private`, é a `:250-281`) passa a uma peça da pasta, que os Gráficos e o Relatório usam, e a 2ª linha do Relatório nasce no núcleo, ao lado da dica dos Gráficos, também como função da fase *(novo em 18/12, pela pendência 5; ~15–30 linhas a mais, estimadas: a faixa ao lado e a soma do PR, que saem do roteiro, não foram refeitas)* | ~80–125 |
| 4 | **O estado e o dado novo.**<br>• O `EstadoDoRelatorio` guarda os tópicos abertos.<br>• O relatório do núcleo é refeito uma vez por dado novo, e o tópico que some sai dos abertos.<br>• O VoiceOver ouve o resumo novo só sem folha por cima, como nos Gráficos (`TelaDosGraficos.swift:117-123`); sem gastos, o aviso é o foco no convite, e não o "Sem gastos ainda." dos Gráficos (`TelaDosGraficos.swift:137`; "O Relatório sem gastos", acima) *(revisto em 17/12)* | `Analise/EstadoDoRelatorio.swift` (novo) | ~60–90 |
| 5 | **Os ganchos de Debug do laudo, da auditoria e da S4.**<br>• Os tópicos abertos por argumento e a posição segurada na `List`.<br>• O tópico gigante: `-custta.topicoGigante <N>` junta N gastos da obra aberta num tópico só, no modelo da tela, como o `custta.sondaTopicoUnico` da sonda (`SondaDaListaDoRelatorio.swift:101-102`, no worktree `m3`). A S4 o usa com N de 300 e de 566 *(decidido em 17/12, às 22h: 300 no lugar de 150, pendência 3. Do plano, novo em 18/12: a sessão mede também com N de 150; e, para ela caber em 22/12, só este gancho, com o teste de unidade dele, sobe na ordem, num commit próprio logo depois da tarefa 2, uma exceção ao um commit por tarefa. Ele é uma função pura sobre o `RelatorioDaObra`, como a da sonda (`:92-106`), para o commit cedo não depender da tarefa 4. O resto da tarefa fica no lugar. Pendências 2 e 3)* | `Analise/GanchosDoRelatorio.swift` (novo) | ~85–135 |
| — | Testes de tela, laudo, auditoria e conferência visual com o Verniz | `CusttaUITests/Analise/` | teste |

Soma: ~610–885 *(sem os ~15–30 do convite, de 18/12, que a tarefa 3 explica; com eles, ~625–915)*.

**Interfaces que as tarefas seguintes usam:**
- **A tela:** `struct TelaDoRelatorio: View { let obraId: String }`, empurrada pelo `DestinoDaAnalise` em `.relatorio(id)`.
- **O estado:** `@MainActor @Observable final class EstadoDoRelatorio`.
  - No 3a, `var abertos: Set<String>` (ids de tópico) e `func podar(_ relatorio: RelatorioDaObra)`, que tira o que sumiu.
  - O 3a2 e o 3b somam a busca, o Selecionar e os marcados.
- **O núcleo,** sem mudança prevista nas funções abaixo *(revisto em 18/12: a tarefa 3 muda só os textos do vazio, em `TextosDoAnel.swift`, onde a dica dos Gráficos e a 2ª linha do convite passam a funções da fase)*:
  - `relatorioObra(_:hoje:taxa:) -> RelatorioDaObra` e `fimRelatorio(_:hoje:taxa:) -> FimDoRelatorio?`;
  - `linhaCorrecao(_:hoje:taxa:)` e `linhaDoTopicoNoRelatorio(_:de:bruto:total:)`;
  - `gastoPorTopico` e `pedacosDoAnel`, para a cor.

**Testes de tela** (`RelatorioUITests`):
- abrir e fechar um tópico;
- a vendida, com lucro e com prejuízo;
- a venda estimada;
- sem venda;
- o último gasto apagado noutro aparelho: `CUSTTA_APAGAR_REMOTO=<obra>/<gasto>@<s>` numa obra de 1 gasto, com o convite, na construção e na vendida (a `o4/j1` e a `o2/h1` do `CUSTTA_DADOS=exemplo`, `TransporteFalsoApp.swift:155-165`) *(revisto em 17/12: a vendida, pela pendência 5; o foco no convite, que é o aviso, vai a um item do checklist do aparelho, porque o XCUITest não lê o foco; risco 8. Decidido em 17/12, às 22h: o rótulo do convite é "Sem gastos ainda. Lance o primeiro gasto no + e o relatório aparece aqui." na construção e só "Sem gastos ainda." na vendida; nos dois casos, o sólido e o fim não existem, e o título e as duas cápsulas ficam)*;
- os Gráficos da vendida sem gastos (`graficos:o2`, com o `o2/h1` apagado) mostram só "Sem gastos ainda.", sem a dica do + *(novo em 17/12; nesta classe, e não na `AnaliseUITests`, para não pesar no `app-etapa4`, que passou de 45 min em dois runs)*;
- com o convite na tela, lançar um gasto pelo +: o Relatório volta inteiro, com os tópicos fechados, como a 2ª linha promete *(novo em 18/12, pela pendência 5; o + já lança na obra do Relatório, `ObrasView.swift:15-20` e `PrincipalView.swift:97-107`)*;
- um dado novo com um tópico aberto, e o tópico que some sai dos abertos;
- o ponto cinza no "Outros" fixo, mesmo quando ele é o maior tópico, e no 7º tópico comum.

**Laudo** (`OutrasLeiturasDaAnaliseUITests`): o sólido e os blocos fechados; um tópico aberto; o fim da vendida e o da estimada. Roda nas duas letras e nos dois temas. O convite do Relatório sem gastos entra à parte, na `a2` do `CUSTTA_DADOS=analise`, na letra padrão e só no escuro, como a cena "sem gastos" dos Gráficos (`LeituraDosGraficos.swift:87-95`) *(novo em 18/12, pela pendência 5: é texto sobre vidro)*. Na obra pesada, só se abrem tópicos de até ~65 gastos (decisão 6).

**Auditorias** (`AuditoriasDoRelatorioUITests`, no `auditoria-etapa4-c`) *(revisto em 17/12, nota 2)*: a letra padrão e a maior, pela receita do 2b: a posição segurada por argumento, e o app aberto de novo a cada cena. O convite do Relatório sem gastos entra como o vazio dos Gráficos (`AuditoriaDosGraficos.swift:78-87`): na maior letra, com todos os tipos, e o contraste, com superfícies sólidas, nos dois temas *(novo em 18/12, pela pendência 5)*.

**Teste de unidade** (`CusttaTests/Analise/`): com o `-custta.topicoGigante 300`, o tópico gigante tem 300 gastos, e o total da obra não muda *(300 no lugar de 150 em 18/12, pelo portão da pendência 3)*.

**Teste do núcleo** (`TextosDoAnelTests.swift`, no `swift test` do job `nucleo`): a dica do vazio dos Gráficos e a 2ª linha do convite do Relatório somem na vendida e ficam nas outras fases *(novo em 17/12; a do Relatório, em 18/12, pela pendência 5)*.

**Push e rascunho logo depois da tarefa 1** (memória `ci-do-ios-26-cedo-no-pr-de-tela`), e de novo nos pontos de controle seguintes.

### PR 3a2: a busca do Relatório

**Risco único:** o teclado sobre a lista, com os tópicos que abrem sozinhos. **Portões:** `telas` *(ou `tudo`, se o ícone do "Nada encontrado" pedir um imageset novo; ver "O Relatório sem gastos", revisto em 18/12)*. **Escondido:** como no 3a.

**O que se reusa sem editar:**
- o `CampoDaBusca` (`Telas/BuscaDaObra.swift:164`), se servir como está;
- o `ObraView.campoForaDaJanela` (estático e interno), para o teclado fechar quando o campo sai da janela.

O que pedir mudança vira peça de `Analise/`: editar `Telas/` levaria o PR a `tudo`.

| # | Tarefa | Arquivos | Linhas (est.) |
|---|---|---|---|
| 1 | **A lupa e o campo.**<br>• A lupa fica na barra, com o botão redondo da etapa 3, que vira X. Sem gastos, ela some com o convite, e o campo ou o chip fecham junto *(decidido em 17/12, às 22h, pendência 5; o fechar junto, o Croqui fixou na página)*.<br>• O campo "Buscar gasto ou tópico" fica abaixo do título.<br>• Fechado o teclado com texto, o campo vira o chip "“ceramica” ×" | `Analise/BuscaDoRelatorio.swift` (novo), `Analise/TelaDoRelatorio.swift` | ~105–145 |
| 2 | **O filtro.**<br>• É o `filtraGastos` do núcleo, sem acento e com o texto aparado.<br>• Os tópicos com achados abrem sozinhos, com "N de M gastos" e a soma só dos achados. Os sem achados somem.<br>• A cápsula de metadados e o fim saem.<br>• Um tópico fechado à mão durante a busca fica fechado até o filtro mudar | `Analise/EstadoDoRelatorio.swift`, `Analise/BlocoDoTopicoNoRelatorio.swift` | ~70–105 |
| 3 | **O resumo dos achados no lugar do sólido:** "Achados", "N de M gastos" (`contagemDeGastos(_:de:)`), o bruto, "Corrigido …" e "Parte do total", com 2 casas ou "0%", pelo `somaSelecao(_:totalBruto:)` do núcleo, o mesmo da barra. Sem achados, "Nada encontrado com esse filtro." e "Limpar a busca", na mesma peça do convite do Relatório sem gastos, o bloco do vazio dos Gráficos *(a peça do convite foi decidida em 17/12, às 22h, pendência 5; usá-la aqui é o achado do Croqui)*, com o ícone que o Croqui propõe antes desta tarefa *(revisto em 17/12; ver "O Relatório sem gastos", com a recomendação da lupa)*. O "Limpar a busca" entra num lugar para a ação, que a peça ganha aqui, fora do elemento do texto, que é um só para o VoiceOver e ignora os filhos (`TelaDosGraficos.swift:276`), como a ação do `CartaoDeEstado` (`ObrasView.swift:369`) *(do plano, novo em 18/12)* | `Analise/TelaDoRelatorio.swift` e a peça do vazio, da tarefa 3 do 3a | ~70–95 |
| 4 | **O foco e a voz.**<br>• O chip é um botão ("Busca: ceramica, remover").<br>• O resumo é uma região viva (spec `:478`): um aviso de prioridade baixa, só com o último estado, ~1 s depois da última tecla e nunca por tecla (B `:72`, C `:69`).<br>• O foco vai ao chip quando o teclado fecha, e ao sólido quando a busca é limpa.<br>• Um item do checklist do aparelho: o chip, o aviso do resumo e o foco ao fechar o teclado | `Analise/BuscaDoRelatorio.swift`; o checklist do aparelho da etapa, em `docs/`, que não muda o nível | ~55–85 |
| — | Testes de tela, laudo dos quadros `rel-busca-*` e auditoria | `CusttaUITests/Analise/` | teste |

Soma: ~300–430.

**Testes de tela:**
- com e sem acento;
- o tópico que abre sozinho;
- nada encontrado e "Limpar a busca";
- o chip e a volta ao campo;
- a maior letra com o teclado, em 375 pt;
- um dado novo com o campo em foco: o foco e o texto ficam (spec `:237`);
- o último gasto apagado com a busca aberta: o campo ou o chip fecham junto (fixado pelo Croqui na página), a lupa some, e fica só o convite *(novo em 17/12; a lupa que some e o convite sozinho, decididos em 17/12, às 22h, pendência 5)*.

### PR 3b: o Selecionar, a barra de soma e as portas

**Risco único:** a barra de soma no lugar da cápsula de abas de toda tela.

**Portões:**
- A tarefa 1 só mexe em `Analise/` e roda em `telas`.
- Da tarefa 2 em diante, o `PrincipalView` muda, e cada push roda `tudo`, com a comparação do laudo inteiro, palavra por palavra (spec `:291`).
- Os consertos vão juntos nos pontos de controle (decisão 5).

**Escondido:** a fileira de portas aparece aqui (spec `:276`), e com ela o Relatório chega ao Release, ainda sem o "Exportar PDF". O merge espera a sessão no iPhone, em 22/12 (pendência 2, decidida em 17/12, às 22h).

**Antes da tarefa 2:** a sonda S2, no Mac e depois num `proto/` só com o job.

| # | Tarefa | Arquivos | Linhas (est.) |
|---|---|---|---|
| 1 | **O Selecionar sem a barra.**<br>• A pílula alterna entre "Selecionar" e "OK". Sem gastos, ela some com o convite *(decidido em 17/12, às 22h, pendência 5)*.<br>• Os marcadores têm 44 pt: o do gasto e o do tópico, este com 3 estados sobre os gastos à vista.<br>• No Selecionar, o toque na linha marca. Com marcador, o texto do gasto começa depois dele, a única exceção à grade de 34 pt (spec `:480`).<br>• O tópico fechado diz "· N marcado(s)".<br>• O "OK" encerra e limpa.<br>• Valem "As regras do Selecionar", nas decisões | `Analise/EstadoDoRelatorio.swift`, `Analise/BlocoDoTopicoNoRelatorio.swift`, `Analise/MarcadorDoRelatorio.swift` (novo) | ~210–300 |
| 2 | **A barra no lugar da cápsula.**<br>• O desenho mora em `Analise/`: "N item/itens", o bruto, "corrigido", "do total" com 2 casas (os campos do `SomaDaSelecao`, `Relatorio.swift:75-82`) e o aviso dos marcados fora da busca. Vazia, diz "Nenhum gasto marcado" e "Toque nos gastos para somar.". O vidro é o mais denso.<br>• A costura fica no `PrincipalView`: um `@Observable` no ambiente (`RodapeDasAbas`, com a soma ou `nil`), que o Relatório escreve.<br>• A barra só aparece no `safeAreaBar` com `aba == .obras`, com o Relatório no topo do `caminhoDeObras` (`.analise(.relatorio(id))`), no Selecionar e com o campo sem foco. Senão, fica a cápsula.<br>• "Marcar os N achados" entra no resumo | `Analise/BarraDeSoma.swift` (novo), `Analise/RodapeDasAbas.swift` (novo), `Telas/PrincipalView.swift` | ~180–270 |
| 3 | **A seleção que sobrevive à mudança remota.**<br>• O gasto que some sai da soma. O editado segue marcado; se deixa de bater com a busca, vai ao "fora da busca".<br>• Com o último gasto apagado, o Selecionar sai, e a cápsula volta.<br>• Com a obra apagada no Selecionar, a rota sai, e a cápsula volta.<br>• A edição remota ganha um gancho irmão do `CUSTTA_APAGAR_REMOTO` no transporte falso (`Falsos/MontarFalso.swift:19`), só no Debug | `Analise/EstadoDoRelatorio.swift`, `Falsos/MontarFalso.swift`, `Falsos/TransporteFalsoApp.swift` | ~75–135 |
| 4 | **A voz do Selecionar.**<br>• O gasto é um botão, com `.isSelected`.<br>• O marcador do tópico tem o valor: "nenhum", "2 de 5 marcados" ou "todos".<br>• A barra é uma região viva (spec `:478`): um aviso de prioridade baixa, só com o último estado, ~0,5 s depois do último toque (B `:72`, C `:69`), como o da obra (`ObraView.swift:367-373`), e nunca com folha aberta. O aviso do dado novo sai junto, num aviso só por evento.<br>• O foco segue as regras do Selecionar.<br>• Um item do checklist do aparelho: a barra que junta os avisos e o foco no Selecionar | `Analise/`; o checklist do aparelho da etapa, em `docs/` | ~90–135 |
| 5 | **A fileira de portas da obra:** "Ver gráficos" e "Relatório", só com gastos, entre as ações da fase e os Afazeres (spec `:55`), empilhadas na letra máxima. Cada porta leva o nome no rótulo, para o "Tocar Relatório" do Controle por Voz, como a barra que o 2c liga aos Gráficos | `Telas/ObraView.swift`, ou uma peça de `Analise/` chamada dela | ~125–170 |
| 6 | **Os tokens do papel do PDF, sem uso até o 4b:** `PdfVerde`, `PdfTexto`, `PdfSecundario` e `PdfCaixa`, iguais nos dois temas. O catálogo leva o PR a `tudo` (`scripts/portoes-app-ios.mjs`; spec `:289`). Aqui ele não custa run a mais, e o 4b fica em `telas` até o último push | `scripts/cores-app-ios.mjs`, `Custta/Assets.xcassets` | ~10–25 |
| — | Testes de tela, laudo e auditoria; o laudo inteiro comparado | `CusttaUITests/` | teste |

Soma: ~690–1.035. Se as fatias passarem de ~1.000, a justificativa vai no PR: a barra e o Selecionar são um risco só. A fileira de portas é a única parte que se separa, e separá-la custaria mais um run `tudo`.

**Pontos de controle:** o 1º push depois da tarefa 1, em `telas`; depois, três pushes `tudo`: a barra com a costura (tarefa 2); a mudança remota e a voz (3 e 4); as portas, os tokens e o laudo inteiro (5 e 6).

**Testes de tela:**
- nenhum, um e vários marcados, e o marcador do tópico nos 3 estados;
- o Selecionar sobre a busca, "Marcar os N achados" e o aviso dos marcados fora da busca;
- o "OK" que limpa;
- o voltar pelo botão;
- o voltar pela borda, cancelado no meio (a barra fica) e completo (a cápsula volta);
- a obra apagada com o Selecionar aberto;
- o último gasto apagado: o Selecionar sai, a pílula some, e a cápsula volta com o convite *(a pílula, pela pendência 5, decidida em 17/12, às 22h)*;
- um gasto marcado editado noutro aparelho, pelo gancho da tarefa 3: troca de tópico e segue marcado; deixa de bater com a busca e vai ao "fora da busca";
- o campo em foco, sem a barra;
- a busca e o Selecionar abertos juntos, na letra máxima, em 375 pt (spec `:527`);
- o + que some no Selecionar (spec `:111`).

**Laudo:** a barra vazia, com um marcado e com vários; a barra na maior letra, com 4 linhas, e o fim da lista acima dela; a obra com as portas e sem gastos, sem elas (spec `:318`).

### PR 4b: o PDF (fecha o marco)

**Risco único:** o arquivo e a folha do sistema.

**Portões:**
- O que mexe só em `Analise/PDF/`, nos testes dela e no núcleo roda em `telas`. Os tokens do papel já vêm do 3b, porque o catálogo daria `tudo`.
- O último push leva a chamada da varredura no `CusttaApp`, o passo do Negrito no yml e o checklist. Ele roda `tudo` e fecha o marco (spec `:289`).

**Escondido:** nada; o botão entra completo nos dois lugares.

**Linhas:** ~855–1.375, com a justificativa no PR: é um risco só, e a marcação já saiu. Se as fatias passarem de ~1.300, vale a pendência 4.

| # | Tarefa | Arquivos | Linhas (est.) |
|---|---|---|---|
| 1 | **O retrato do PDF e o nome do arquivo.** O retrato é `Sendable`, montado na thread principal pelo núcleo, com os textos prontos. O nome do arquivo segue a decisão pequena, por uma função do núcleo com teste. O título do documento (`kCGPDFContextTitle`) entra sempre (spec `:426`) | `Analise/PDF/RelatorioDoPDF.swift` (novo); uma função nova no `CusttaNucleo` | ~120–190 |
| 2 | **A tabela.**<br>• A descrição é medida e desenhada pelas mesmas `CTLine`, e as outras células, com `draw(with:)` na altura prevista (decisão 7).<br>• A paginação e as colunas são as do núcleo (`paginarTabelaDoPDF`, `ColunasDoPDF`, `maiorValorDoPDF`); o desenho põe o cabeçalho em toda página, o "(continuação)" sem os totais e o "página N de M" (spec `:415-417`).<br>• O rodapé de toda página leva "custta.com.br" em texto, sem link, no `PdfSecundario`, do lado oposto ao "página N de M" *(o endereço no rodapé, decidido em 17/12, às 22h; o jeito, em texto e sem link, pela recomendação da pendência 6; ~5–10 linhas, dentro da faixa)*. O 4b corrige a linha do spec `:481`, no lugar.<br>• A escrita roda fora da thread principal, com uma `autoreleasepool` por página.<br>• A geração pode ser cancelada | `Analise/PDF/GeradorDoPDF.swift` (novo) | ~360–550 |
| 3 | **A página 1** pelo `ImageRenderer`, com o ambiente explícito, as fontes fixas e as marcas dos gráficos: os `Shape` e, na evolução, `pontosDaLinha` e `curvaSuave` (decisão 9 e nota 9, revistas em 17/12).<br>• Os 3 números: o "Total gasto", com "inclui R$ … a vencer" quando houver; na vendida, a venda como 3º; sem venda estimada, "—" (spec `:95`).<br>• O anel com a legenda ao lado e nada no meio; o "Gasto acumulado" sem eixo; as barras todas `PdfVerde`, com as futuras só no contorno (spec `:404-406`) | `Analise/PDF/PaginaUmDoPDF.swift` (novo) | ~160–280 |
| 4 | **O botão "Exportar PDF"** no fim dos Gráficos e do Relatório.<br>• O botão fica desabilitado no toque. Depois de 150 ms, vira "Gerando PDF…", com o aviso ao VoiceOver.<br>• O erro abre um alerta, e sair da tela cancela a geração. O fundo para durante a geração e com a folha aberta, pela `pausaOFundo(enquanto:)` que já existe (`Identidade/Movimento.swift:157`), sem mexer no `PrincipalView`.<br>• A folha é o `UIActivityViewController`, por uma âncora de tamanho zero. Ao fechar, o arquivo é apagado, e o foco volta ao botão.<br>• Ao abrir, o app varre os restos | `Analise/PDF/BotaoDoPDF.swift` (novo); `CusttaApp.swift` no último push | ~215–355 |
| 5 | **O checklist do aparelho da etapa:** VoiceOver e Controle por Voz no Relatório, no Selecionar e no PDF, e o foco depois da folha | `docs/plans/2026-10-29-app-nativo-etapa4-checklist-aparelho.md` | doc |
| — | Testes hospedados com o PDFKit, o XCUITest da folha, o laudo e a auditoria do botão, e o passo do Negrito no yml | `CusttaTests/Analise/`, `CusttaUITests/Analise/`, `app-ios.yml` | teste |

Soma: ~855–1.375.

**Testes** (spec `:430-434`):
- **Ler o PDF de volta:** as páginas, os textos, os valores inteiros, a ordem da linha e da página 1, nenhuma imagem e as fontes embutidas com `ToUnicode`; e o "custta.com.br" no rodapé de toda página, em texto e sem anotação de link *(o endereço, decidido em 17/12, às 22h; o jeito, pela recomendação da pendência 6)*.
- **Tinta em cada linha prevista,** com as descrições longas, na CI.
- **Uma descrição de 3.000 caracteres,** partida entre as páginas pelas linhas k..m.
- **O mesmo PDF com o app mudado:** no escuro, na letra máxima, com Negrito (decisão 8), Aumentar contraste, Reduzir transparência e o Fosco, igual em texto e em pixels.
- **O nome do arquivo:** "Casa Alphaville", "Casa 1/2", "Sobrado: fase 2", um nome só de símbolos e um de 200 caracteres.
- **O toque duplo:** uma geração e uma folha só.
- **Sair da tela durante a geração:** nenhuma folha aparece, e o arquivo parcial some.

## Sondas, antes das tarefas que dependem delas

| Sonda | Antes de | O que prova | Como |
|---|---|---|---|
| S1 | 3a, tarefa 1 | **A `List` do Relatório na VM do iOS 26.**<br>• As cenas são as da w2m (w2m `:84`, nota 6), com os passos da sonda do Mac: o a5 na AX XXXL, com 4 arrastos sem teclado e 4 com ele; a pesada com "material" e teclado, na letra padrão; o tópico de 566 aberto, na AX XXXL, com teclado.<br>• Passa com laço 0 em 3/3 e sem "main thread busy".<br>• Mede a maior parada pelo vigia da sonda do PDF, levado para dentro da tela de sonda e lido num valor de acessibilidade (nota 6), nunca pelo passo do XCUITest; e mede a leitura da árvore, que é o orçamento de cada cena de laudo.<br>• Controle: a obra pesada na `List`, no mesmo job | num ramo `proto/`, com a tela de sonda do `marco3-3a`, só o job, em 3 VMs (memória `run-de-sonda-so-com-o-job`); ~50 a ~70 min de VM, estimados (de ~7 a ~14 de preparo e ~9 de cenas por job) |
| S2 | 3b, tarefa 2 | **A costura, com a barra no lugar da cápsula.**<br>• O tempo até a barra mudar, num toque num marcador dentro do bloco gigante, na AX XXXL e com o teclado aberto.<br>• A barra com o teclado em 375 pt.<br>• O voltar pela borda cancelado | no Mac, no 27 e no 26.5; depois num `proto/` só com o job, com a costura do ramo, antes do 1º push `tudo` (A `:62`); ~15 a ~25 min de VM, estimados |
| S3 | 4b, 1ª fatia | **O Negrito:** se o ajuste ligado pelo `simctl` antes de o app abrir muda as fontes fixas do PDF (os nomes embutidos, o texto e os pixels) | no Mac, no 26.5 e no 27; depois num `proto/` só com o job, com o 2º `test-without-building` |
| S4 | merge do 3b | **No iPhone dele,** com Instruments e VoiceOver: no máximo ~1 s por parada num tópico de 300 gastos *(decidido em 17/12, às 22h; eram ~150, estimados como realistas, nota 6)*; o de 566 fica registrado. Os dois saem do gancho `-custta.topicoGigante` do 3a, na obra pesada | em 22/12, com o iPhone no cabo, numa sessão com ele *(decidido em 17/12, às 22h, pendência 2)*. A sessão mede a lista do 3a, também com N de 150, e, se o 3a2 estiver pronto, a busca *(do plano, novo em 18/12; pendências 2 e 3)* |

## Para o PR que fecha o marco (o 4b)

- **O workflow inteiro pelo botão** (`nivel: tudo`), se o filtro não der `tudo` sozinho.
- **O laudo inteiro comparado** com o do commit anterior, e o laudo no Pro Max.
- **Os tempos dos jobs da etapa 4** nos comentários "Sem medida ainda" do `app-ios.yml`.
- **O checklist do aparelho da etapa,** que fecha no 4b (spec `:304`).
- **A tag `etapa4-marco-3`** no merge, e o TestFlight com o OK do Giovani.

## Riscos

1. **A lista do Relatório no iOS 26 da VM:** um laço ou uma parada que o Mac não mostra. Freio: a S1 antes da tarefa 1 do 3a, e a régua no iPhone (S4), em 22/12, antes do merge do 3b *(a data e o portão de 300 gastos, decididos em 17/12, às 22h; pela conta da nota 6, o "Mostrar mais" pode entrar, pendência 3)*.
2. **A barra, o teclado e a cápsula juntos,** na letra máxima, em 375 pt (spec `:527`). Freio: o teste do 3b e a S2.
3. **O tempo dos jobs:** o `laudo-etapa4-d` e o `auditoria-etapa4-c` recebem os laudos e as auditorias do marco inteiro, e os jobs de hoje já chegam perto do portão (o `app-etapa4` passou de 45 em dois runs depois do 2c). Freio: a projeção a cada push e um job novo no 3b se passar. *(Revisto em 17/12: o `auditoria-etapa4-c` deixou de ser condicional, nota 2.)*
4. **O `laudo-etapa3-b` acima de 60 min,** que derrubou a 1ª tentativa do #168 (a 2ª passou em 45,2 min). Cada run `tudo` do marco (o PR só de CI, o 3b e o 4b) corre esse risco. O job é das etapas anteriores e fica com o Orquestrador.
5. **O Core Text:** o eixo invertido, e a métrica da linha igual à da medida. Freio: o teste de tinta em cada linha prevista, na CI.
6. **O Negrito pode não pegar pelo `simctl` no 26.5.** Freio: a S3, com a API privada de reserva.
7. **A folha do sistema lenta na VM,** logo depois do boot. Freio: o XCUITest da folha espera por condição, e não por tempo.
8. **O foco e o aviso que a CI não vê:** o foco no convite do Relatório sem gastos, o campo que vira chip, a barra que junta os avisos e o foco depois da folha. Freio: um item do checklist em cada PR que traz o caso (o 3a, o 3a2, o 3b e o 4b), e não um só no fecho *(o 3a entrou em 17/12)*.
9. **A sessão de 22/12** *(novo em 18/12)* segura o merge do 3b e pede, até 21/12, a S1 rodada, no `proto/` dela, e, no ramo do 3a, a lista, o bloco e o gancho do tópico gigante, com o Mac assinando para o aparelho. A data é a do melhor caso do relato de lançamento, que no provável dava de 24 a 26/12 (`~/Developer/prumo-etapa4/relatos-16-12/lancamento-16-12.md:113`, no Mac do time). Freio: o gancho logo depois da tarefa 2 do 3a, a conferência da véspera e, se em 21/12 a lista não estiver no ramo, a data de volta ao Giovani antes da sessão (pendência 2).

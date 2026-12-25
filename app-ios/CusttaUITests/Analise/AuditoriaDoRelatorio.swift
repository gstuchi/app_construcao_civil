import XCTest

/* As auditorias de acessibilidade do Relatório (etapa 4, PR 3a), no job delas (auditoria-etapa4-c), na máquina de bloco dos
   Gráficos (AuditoriaDosGraficos.swift): a tela parada por argumento, e o app aberto de novo a cada cena. */
extension AuditoriasDoRelatorioUITests {
    /// Na letra padrão: o alto e o tópico aberto da a5, curta e sem o bloco do fim, e o fim da v1. O tipo dinâmico só vai no tópico
    /// aberto. A auditoria aumenta a letra, e a linha que sai da tela deixa de existir na List: os textos dela saem como "partially
    /// unsupported", e com as mesmas peças numa pilha não sai nenhum (24/12). O das outras peças é cobrado nos testes da maior letra.
    @MainActor func testRelatorioNaLetraPadrao() throws {
        let fim = ["-custta.rolagemDoRelatorio", "99999"], aberto = ["-custta.topicosAbertos", "estrutura"]
        let semLetra = tiposDeAuditoria.subtracting(.dynamicType)
        for (cena, obra, posicao, pecas, tipos) in [
            ("o alto", "a5", [], ["tituloDoRelatorio", "totalDoRelatorio", "topicoDoRelatorio-estrutura"], semLetra),
            ("o tópico aberto", "a5", aberto + fim, ["topicoDoRelatorio-estrutura", "gastoDoRelatorio-t7"], tiposDeAuditoria),
            ("o fim", "v1", fim, ["topicoDoRelatorio-pintura", "fimDoRelatorio"], semLetra)] {
            try auditarOBloco("Relatório", "letra padrão, \(cena), \(obra)", posicao, tela: "relatorio", obra: obra, pecas: pecas, tipos)
        }
    }

    /// O contraste, com superfícies sólidas, nos dois temas: o alto e o tópico aberto da a5. O bloco do fim não entra: ele acaba 8 pt
    /// abaixo da faixa que o contraste cobra, e o número em âmbar, enfraquecido de propósito, passou sem achado (24/12). O âmbar é
    /// medido no laudo, sobre o vidro, e no par `AlertaNoVidro` sobre `Superficie` do `PARES_SOLIDOS` (scripts/cores-app-ios.mjs).
    @MainActor func testRelatorioNoContraste() throws {
        for tema in temas {
            let combo = ["-custta.tema", tema] + solido
            try auditarOBloco("Relatório", "contraste no \(tema), o alto", combo, tela: "relatorio", obra: "a5",
                              pecas: ["metadadosDoRelatorio", "totalDoRelatorio", "topicoDoRelatorio-estrutura"], [.contrast])
            try auditarOBloco("Relatório", "contraste no \(tema), o tópico aberto",
                              combo + ["-custta.topicosAbertos", "estrutura", "-custta.rolagemDoRelatorio", "99999"], tela: "relatorio",
                              obra: "a5", pecas: ["topicoDoRelatorio-estrutura", "gastoDoRelatorio-t7"], [.contrast])
        }
    }

    /// O Relatório fechado na maior letra: o alto e o fim, onde a lista curta não muda de lugar quando a auditoria troca a letra.
    /// No Galpão Jundiaí (a5), o título com a cápsula da obra e, no fim, o bloco do tópico. O bloco do fim é o do Sobrado Centro (a
    /// o2 do `exemplo`), vendido e com um tópico só. A v1 não serve: a auditoria não acusou nela nem a letra travada nem o texto
    /// cortado de propósito nesse bloco, que fica à vista o tempo todo, e não se sabe por quê. Na o2, acusou os três textos nos dois
    /// casos (24/12). O bloco dela é mais alto que a tela, e as peças conferidas são os dois lucros, inteiros na faixa.
    @MainActor func testRelatorioNoMaiorTamanho() throws {
        let fim = ["-custta.rolagemDoRelatorio", "99999"]
        for (cena, dados, obra, posicao, pecas) in [
            ("o alto", "analise", "a5", [], ["tituloDoRelatorio", "obraDaAnalise"]),
            ("o fim", "analise", "a5", fim, ["topicoDoRelatorio-estrutura"]),
            ("o bloco do fim", "exemplo", "o2", fim, ["Lucro bruto (venda − gasto)", "Acima do banco (venda − corrigido)"])] {
            try auditarOBloco("Relatório", "maior letra, \(cena), \(obra)", maiorLetra + posicao, tela: "relatorio", dados: dados,
                              obra: obra, pecas: pecas, tiposDeAuditoria)
        }
    }

    /// Os gastos de um tópico aberto na maior letra, no fim da a5, que não tem bloco do fim.
    @MainActor func testTopicoAbertoNoMaiorTamanho() throws {
        try auditarOBloco("Relatório", "maior letra, o tópico aberto, a5",
                          maiorLetra + ["-custta.topicosAbertos", "estrutura", "-custta.rolagemDoRelatorio", "99999"],
                          tela: "relatorio", obra: "a5", pecas: ["gastoDoRelatorio-t7"], tiposDeAuditoria)
    }

    /// A busca (PR 3a2). Na maior letra, na Casa Alphaville (a v1), que rola: o campo com o teclado, e o chip, os dois logo abaixo da barra. No
    /// iOS 26, a auditoria troca a letra da tela e a List refaz a linha a cada uma: o campo que não estivesse no lugar depois dela teria
    /// perdido o foco no meio. Na cena dele só conta o que é dele, porque ela também lê as sugestões do teclado do iOS. O contraste, com
    /// superfícies sólidas, é o do chip no Galpão Jundiaí (a a5), que cabe na tela: na que rola, ele fica sob a borda, fora da faixa do contraste.
    @MainActor func testBuscaDoRelatorio() throws {
        try auditarOBloco("Relatório", "maior letra, o campo da busca", maiorLetra, tela: "relatorio", obra: "v1", pecas: ["campoDaBusca"],
                          tiposDeAuditoria, soEm: "campoDaBusca") { app in
            let campo = self.abrirABusca(app)
            campo.typeText("ceramica")
            campo.esperarTexto("ceramica")
        }
        let chip: @MainActor (XCUIApplication) -> Void = { app in self.abrirABusca(app).typeText("ceramica\n") }
        try auditarOBloco("Relatório", "maior letra, o chip da busca", maiorLetra, tela: "relatorio", obra: "v1", pecas: ["chipDaBusca"],
                          tiposDeAuditoria, toques: chip)
        for tema in temas {
            try auditarOBloco("Relatório", "contraste no \(tema), o chip da busca", ["-custta.tema", tema] + solido, tela: "relatorio",
                              obra: "a5", pecas: ["chipDaBusca"], [.contrast], toques: chip)
        }
    }

    /// O convite da obra sem gastos (a a2): na maior letra, em que ele nasce abaixo da dobra, no fim da lista; e o contraste, com
    /// superfícies sólidas, nos dois temas.
    @MainActor func testRelatorioSemGastos() throws {
        let cenas = [("maior letra", maiorLetra + ["-custta.rolagemDoRelatorio", "99999"], tiposDeAuditoria)]
            + temas.map { ("contraste, \($0)", ["-custta.tema", $0] + solido, XCUIAccessibilityAuditType.contrast) }
        for (cena, argumentos, tipos) in cenas {
            try auditarOBloco("Relatório", "sem gastos, \(cena)", argumentos, tela: "relatorio", obra: "a2", pecas: ["vazioDoRelatorio"], tipos)
        }
    }
}

import XCTest

/* As auditorias de acessibilidade do Relatório (etapa 4, PR 3a), no job delas (auditoria-etapa4-c), na máquina de bloco dos
   Gráficos (AuditoriaDosGraficos.swift): a tela parada por argumento, e o app aberto de novo a cada cena. */
extension AuditoriasDoRelatorioUITests {
    /// O Relatório fechado na maior letra: o alto e o fim, onde a lista curta não muda de lugar quando a auditoria troca a letra.
    /// No Galpão Jundiaí (a5), o título com a cápsula da obra e, no fim, o bloco do tópico; na Casa Alphaville (v1), o bloco do
    /// fim, que a a5, sem venda estimada, não tem.
    @MainActor func testRelatorioNoMaiorTamanho() throws {
        let fim = ["-custta.rolagemDoRelatorio", "99999"]
        for (cena, obra, posicao, pecas) in [("o alto", "a5", [], ["tituloDoRelatorio", "obraDaAnalise"]),
                                             ("o fim", "a5", fim, ["topicoDoRelatorio-estrutura"]),
                                             ("o bloco do fim", "v1", fim, ["fimDoRelatorio"])] {
            try auditarOBloco("Relatório", "maior letra, \(cena), \(obra)", maiorLetra + posicao, tela: "relatorio", obra: obra,
                              pecas: pecas, tiposDeAuditoria)
        }
    }

    /// Os gastos de um tópico aberto na maior letra, no fim da a5, que não tem bloco do fim.
    @MainActor func testTopicoAbertoNoMaiorTamanho() throws {
        try auditarOBloco("Relatório", "maior letra, o tópico aberto, a5",
                          maiorLetra + ["-custta.topicosAbertos", "estrutura", "-custta.rolagemDoRelatorio", "99999"],
                          tela: "relatorio", obra: "a5", pecas: ["gastoDoRelatorio-t7"], tiposDeAuditoria)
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

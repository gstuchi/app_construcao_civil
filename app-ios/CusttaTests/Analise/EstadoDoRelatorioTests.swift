import Observation
import Testing
import CusttaNucleo
@testable import Custta

/* O que o Relatório guarda enquanto está na tela (etapa 4, PR 3a). */
@MainActor
struct EstadoDoRelatorioTests {
    /// Um gasto por par de tópico e valor, todos de 12 de setembro de 2026.
    private func relatorio(_ gastos: [(String, Double)], hoje: String = "2026-10-12") -> RelatorioDaObra {
        relatorioObra(Obra(arvore: ["id": .texto("o"), "nome": .texto("Casa"), "fase": .texto("construcao"), "dataInicio": .texto("2026-09-01"),
                                    "gastos": .lista(gastos.enumerated().map { i, g in
                                        .objeto(["id": .texto("g\(i)"), "topico": .texto(g.0), "valor": .numero(g.1), "descricao": .texto(""),
                                                 "data": .texto("2026-09-12"), "pagamento": .texto("pix")])
                                    })]), hoje: hoje, taxa: 1)
    }

    @Test func oToqueAbreEFechaSoOTopicoDele() {
        let estado = EstadoDoRelatorio(abertos: ["terreno"])
        estado.alternar("estrutura")
        #expect(estado.abertos == ["terreno", "estrutura"])
        estado.alternar("terreno")
        #expect(estado.abertos == ["estrutura"])
    }

    /// O que some sai dos abertos, e volta fechado; o que fica continua como estava. Sem gastos, nenhum.
    @Test func oTopicoQueSomeSaiDosAbertos() {
        let estado = EstadoDoRelatorio(abertos: ["terreno", "estrutura"])
        estado.podar(relatorio([("terreno", 100), ("pintura", 50)]))
        #expect(estado.abertos == ["terreno"])
        estado.podar(relatorio([("terreno", 100), ("estrutura", 10)]))
        #expect(estado.abertos == ["terreno"], "o que voltou, fechado")
        estado.podar(relatorio([]))
        #expect(estado.abertos.isEmpty, "sem gastos")
    }

    /// Sem nada a tirar, a tela não ouve mudança nenhuma.
    @Test func podarSemNadaATirarNaoRefazATela() {
        final class Marca: @unchecked Sendable { var mudou = false }
        let estado = EstadoDoRelatorio(abertos: ["terreno"]), marca = Marca()
        withObservationTracking { _ = estado.abertos } onChange: { marca.mudou = true }
        estado.podar(relatorio([("terreno", 100), ("pintura", 50)]))
        #expect(!marca.mudou)
        estado.podar(relatorio([("pintura", 50)]))
        #expect(marca.mudou, "o controle: com um a tirar, ela ouve")
    }
}

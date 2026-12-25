import Observation
import Testing
import CusttaNucleo
@testable import Custta

/* O que o Relatório guarda enquanto está na tela e o que ele faz com um dado novo (etapa 4, PR 3a). A tela só obedece à resposta: a
   rolagem tem as cenas dela, e a fala e o foco vão ao checklist do aparelho, porque o XCUITest não os lê. */
@MainActor
struct EstadoDoRelatorioTests {
    /// Um gasto por par de tópico e valor, todos de 12 de setembro de 2026.
    private func relatorio(_ gastos: [(String, Double)], hoje: String = "2026-10-12") -> RelatorioDaObra {
        relatorioObra(obra(gastos), hoje: hoje, taxa: 1)
    }
    private func topicos(_ gastos: [(String, Double)]) -> [TopicoDoRelatorio] { topicosDoRelatorio(relatorio(gastos), de: obra(gastos), proprios: []) }
    private func obra(_ gastos: [(String, Double)]) -> Obra {
        Obra(arvore: ["id": .texto("o"), "nome": .texto("Casa"), "fase": .texto("construcao"), "dataInicio": .texto("2026-09-01"),
                                    "gastos": .lista(gastos.enumerated().map { i, g in
                                        .objeto(["id": .texto("g\(i)"), "topico": .texto(g.0), "valor": .numero(g.1), "descricao": .texto(""),
                                                 "data": .texto("2026-09-12"), "pagamento": .texto("pix")])
                                    })])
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
        estado.receber(topicos([("terreno", 100), ("pintura", 50)]), total: 1)
        #expect(estado.abertos == ["terreno"])
        estado.receber(topicos([("terreno", 100), ("estrutura", 10)]), total: 1)
        #expect(estado.abertos == ["terreno"], "o que voltou, fechado")
        estado.receber(topicos([]), total: 1)
        #expect(estado.abertos.isEmpty, "sem gastos")
    }

    /// Sem nada a tirar, a tela não ouve mudança nenhuma.
    @Test func podarSemNadaATirarNaoRefazATela() {
        final class Marca: @unchecked Sendable { var mudou = false }
        let estado = EstadoDoRelatorio(abertos: ["terreno"]), marca = Marca()
        withObservationTracking { _ = estado.abertos } onChange: { marca.mudou = true }
        estado.receber(topicos([("terreno", 100), ("pintura", 50)]), total: 1)
        #expect(!marca.mudou)
        estado.receber(topicos([("pintura", 50)]), total: 1)
        #expect(marca.mudou, "o controle: com um a tirar, ela ouve")
    }

    /// O último gasto que sai leva a lista ao convite, com ou sem folha por cima, e o foco do VoiceOver, só sem folha.
    @Test func semOUltimoGastoAListaVaiAoConvite() {
        let antes = relatorio([("terreno", 100)]), vazio = relatorio([])
        #expect(respostaAoDadoNovo(antes, vazio, comFolha: false) == RespostaAoDadoNovo(rolar: true, focar: true))
        #expect(respostaAoDadoNovo(antes, vazio, comFolha: true) == RespostaAoDadoNovo(rolar: true), "com folha, sem o foco")
        #expect(respostaAoDadoNovo(vazio, relatorio([], hoje: "2026-10-13"), comFolha: false) == RespostaAoDadoNovo(), "já estava vazio")
    }

    /// Com gastos, o VoiceOver ouve o total novo, se ele mudou e se não há folha por cima. A lista fica onde está.
    @Test func comGastosOVoiceOverOuveOTotalNovo() {
        let antes = relatorio([("terreno", 300_000)])
        let depois = relatorio([("terreno", 300_000), ("terreno", 40_000), ("estrutura", 12_300.5)])
        let fala = "Total da obra, R$\u{a0}352.300,50, 3 gastos, corrigido R$\u{a0}355.772,33"
        #expect(respostaAoDadoNovo(antes, depois, comFolha: false) == RespostaAoDadoNovo(falar: fala))
        #expect(respostaAoDadoNovo(relatorio([]), depois, comFolha: false) == RespostaAoDadoNovo(falar: fala), "o primeiro gasto")
        #expect(respostaAoDadoNovo(antes, depois, comFolha: true) == RespostaAoDadoNovo(), "com folha, calado")
        let trocados = relatorio([("terreno", 12_300.5), ("estrutura", 300_000), ("estrutura", 40_000)])
        #expect(trocados != depois && respostaAoDadoNovo(depois, trocados, comFolha: false) == RespostaAoDadoNovo(), "o mesmo total")
        #expect(respostaAoDadoNovo(depois, relatorio([("terreno", 352_300.5)]), comFolha: false).falar?.contains(", 1 gasto, ") == true,
                "o mesmo valor em menos gastos")
    }
}

import Testing
import CusttaNucleo
@testable import Custta

/* As linhas de rótulo e valor do Relatório (etapa 4, PR 3a): as duas do sólido e as do fim, sobre os números do núcleo, que os
   vetores do site já conferem. O texto é o do site (app.js, renderRelatorio). */
struct LinhasDoRelatorioTests {
    @Test func oCorrigidoEACorrecaoDaObraEmAndamento() {
        #expect(linhasDoTotal(bruto: 842_317.45, corrigido: 926_847.69, ateAVenda: false) == [
            LinhaDoRelatorio(rotulo: "Corrigido pelo banco", valor: "R$\u{a0}926.847,69"),
            LinhaDoRelatorio(rotulo: "Correção", valor: "+R$\u{a0}84.530,24"),
        ])
    }

    @Test func naVendidaACorrecaoVaiAteAVenda() {
        #expect(linhasDoTotal(bruto: 100, corrigido: 110, ateAVenda: true).map(\.rotulo) == ["Corrigido até a venda", "Correção"])
    }

    /// Com a taxa em zero, ou só com gastos de hoje, a correção é zero, e não some.
    @Test func semCorrecaoOZeroAparece() {
        #expect(linhasDoTotal(bruto: 100, corrigido: 100, ateAVenda: false)[1].valor == "+R$\u{a0}0,00")
    }

    /// Cada tópico na ordem do relatório, com o nome dele (o próprio, o do catálogo e o que o app não conhece, pelo id), a cor
    /// do pedaço dele no anel e a parte da obra. O "Outros" fixo fica cinza mesmo no 1º lugar, e o 7º comum também.
    @Test func osTopicosComONomeEACorDoAnel() {
        let gastos = [("outros", 900), ("terreno", 500), ("c_gesso", 400), ("estrutura", 300), ("c_sumiu", 200), ("eletrica", 100),
                      ("hidraulica", 50), ("telhado", 40), ("terreno", 10)].enumerated().map { i, g -> ValorJSON in
            .objeto(["id": .texto("g\(i)"), "topico": .texto(g.0), "valor": .numero(Double(g.1)), "descricao": .texto(""),
                     "data": .texto("2026-10-0\(i + 1)"), "pagamento": .texto("pix")])
        }
        let estado = Estado.de(.objeto([
            "obras": .lista([.objeto(["id": .texto("o"), "nome": .texto("Casa"), "fase": .texto("construcao"),
                                     "dataInicio": .texto("2026-10-01"), "gastos": .lista(gastos)])]),
            "config": .objeto(["taxaMensal": .numero(1), "topicosCustom": .lista([
                .objeto(["id": .texto("c_gesso"), "nm": .texto("Gesso e drywall"), "ic": .texto("etiqueta")])])])]))
        let relatorio = relatorioObra(estado.obras[0], hoje: "2026-10-12", taxa: 1)
        let topicos = topicosDoRelatorio(relatorio, de: estado.obras[0], proprios: estado.config.topicosProprios)
        #expect(topicos.map(\.id) == relatorio.grupos.map(\.topico) && topicos.map(\.gastos) == relatorio.grupos.map(\.itens), "a ordem do relatório")
        #expect(topicos.map(\.nome) == ["Outros", "Terreno", "Gesso e drywall", "Estrutura", "c_sumiu", "Elétrica", "Encanamento", "Telhado"])
        #expect(topicos.map(\.cor) == [.graficoOutros, .grafico1, .grafico2, .grafico3, .grafico4, .grafico5, .grafico6, .graficoOutros])
        #expect(topicos.prefix(2).map(\.linha) == ["1 gasto · 36,0%", "2 gastos · 20,4%"])
    }

    @Test func oFimDaVendida() {
        #expect(linhasDoFim(.venda(valor: 1_380_000, data: "2026-05-20", lucroBruto: 537_682.55, acimaDoBanco: 453_152.31)) == [
            LinhaDoRelatorio(rotulo: "Venda em 20/05/26", valor: "R$\u{a0}1.380.000,00"),
            LinhaDoRelatorio(rotulo: "Lucro bruto (venda − gasto)", valor: "R$\u{a0}537.682,55", cor: .positivoNoVidro),
            LinhaDoRelatorio(rotulo: "Acima do banco (venda − corrigido)", valor: "R$\u{a0}453.152,31", cor: .positivoNoVidro),
        ])
    }

    /// O prejuízo em âmbar, nunca em vermelho, com o menos do app, que o número mono sabe partir. Cada valor tem o sinal dele:
    /// a venda pode dar lucro e perder do banco.
    @Test func oPrejuizoEmAmbarComOMenos() {
        #expect(linhasDoFim(.venda(valor: 100_000, data: "2026-05-20", lucroBruto: 0, acimaDoBanco: -9_300)).dropFirst() == [
            LinhaDoRelatorio(rotulo: "Lucro bruto (venda − gasto)", valor: "R$\u{a0}0,00", cor: .positivoNoVidro),
            LinhaDoRelatorio(rotulo: "Acima do banco (venda − corrigido)", valor: "\u{2212}R$\u{a0}9.300,00", cor: .alertaNoVidro),
        ])
        #expect(linhasDoFim(.estimada(valor: 900_000, margem: -1_250.5)) == [
            LinhaDoRelatorio(rotulo: "Venda estimada", valor: "R$\u{a0}900.000,00"),
            LinhaDoRelatorio(rotulo: "Margem estimada (estimado − corrigido)", valor: "\u{2212}R$\u{a0}1.250,50", cor: .alertaNoVidro),
        ])
    }
}

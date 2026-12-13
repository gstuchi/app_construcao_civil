import Accessibility
import SwiftUI
import Testing
@testable import Custta
import CusttaNucleo

/// O descritor que a tela monta com os dados do núcleo, sem a view: o do gasto por mês (1 série, de barras) e o da
/// evolução (2 séries, de linha), que só entra na tela no 2c.
@MainActor
struct DescritorDoGraficoTests {
    private func gasto(_ data: String, _ valor: Double) -> ValorJSON {
        .objeto(["id": .texto("g\(data)"), "valor": .numero(valor), "topico": .texto("mao_obra"), "descricao": .texto(""),
                 "data": .texto(data), "pagamento": .texto("pix")])
    }

    private func obra(_ gastos: [ValorJSON]) -> Obra {
        Obra(arvore: ["id": .texto("o1"), "nome": .texto("Casa"), "fase": .texto("construcao"),
                      "dataInicio": .texto("2026-01-10"), "gastos": .lista(gastos)])
    }

    /// O mês e o valor de cada ponto (o ponto sem valor fica de fora). O Swift esconde as duas leituras do
    /// `AXDataPointValue` atrás de `__`: a API dele só monta o ponto.
    private func meses(_ serie: AXDataSeriesDescriptor) -> [String] { serie.dataPoints.map { $0.xValue.__category } }
    private func valores(_ serie: AXDataSeriesDescriptor) -> [Double] { serie.dataPoints.compactMap { $0.yValue?.__number } }

    /// As marcas dos 4 meses: março e abril são a vencer.
    private let marcasDoMes: [String?] = [nil, nil, "a vencer", "a vencer"]

    /// Janeiro a abril de 2026: o mês de referência é fevereiro, março é zerado, e março e abril são a vencer.
    private var dadosDoMes: DadosDoDescritor {
        let o = obra([gasto("2026-01-15", 1000), gasto("2026-02-10", 2500.5), gasto("2026-04-05", 400)])
        let serie = serieMensal(o.gastos)
        return descritorDoGastoPorMes(serie, resumo: resumoDosMeses(o, hoje: "2026-02-20"), referencia: "2026-02",
                                      vendida: false, escala: escalaRedonda(2500.5, divisoes: 4))
    }

    @Test func gastoPorMesTemUmaSerieDeBarras() throws {
        let dados = dadosDoMes
        let d = DescritorDoGrafico(dados: dados).makeChartDescriptor()
        #expect(d.title == "Gasto por mês")
        #expect(d.summary == dados.resumo)
        #expect(d.summary?.hasPrefix("Gasto por mês, de janeiro de 2026 a abril de 2026: média de ") == true)
        let x = try #require(d.xAxis as? AXCategoricalDataAxisDescriptor)
        #expect(x.title == "Mês")
        #expect(x.categoryOrder == ["janeiro de 2026", "fevereiro de 2026", "março de 2026", "abril de 2026"])
        let y = try #require(d.yAxis)
        #expect(y.title == "Valor")
        #expect(y.range == 0...dados.escala.topo)
        #expect(y.gridlinePositions == dados.escala.linhas)
        #expect(y.valueDescriptionProvider(2500.5) == moeda(2500.5), "o valor inteiro, com centavos")
        #expect(moeda(2500.5) != moedaCurta(2500.5))
        #expect(d.additionalAxes.isEmpty)
        #expect(d.series.count == 1)
        let serie = try #require(d.series.first)
        #expect(serie.name == "Gasto por mês")
        #expect(serie.isContinuous == false)
        #expect(meses(serie) == x.categoryOrder)
        #expect(valores(serie) == [1000, 2500.5, 0, 400])
        #expect(serie.dataPoints.map(\.label) == marcasDoMes)
    }

    @Test func evolucaoTemDuasSeriesDeLinha() throws {
        // A 1% ao mês, o corrigido passa do gasto: as duas séries não se confundem.
        let serie = serieEvolucao(obra([gasto("2026-01-15", 1000), gasto("2026-02-10", 2500.5)]), taxa: 1,
                                  hoje: "2026-03-20")
        #expect(serie.map(\.mes) == ["2026-01", "2026-02", "2026-03"])
        #expect(serie.allSatisfy { $0.corrigido > $0.bruto })
        let dados = descritorDaEvolucao(serie, vendida: false, escala: escalaRedonda(serie.last?.corrigido ?? 0, divisoes: 4))
        let d = DescritorDoGrafico(dados: dados).makeChartDescriptor()
        #expect(d.title == "Evolução da obra")
        #expect(d.summary == dados.resumo)
        let tresMeses = ["janeiro de 2026", "fevereiro de 2026", "março de 2026"]
        #expect((d.xAxis as? AXCategoricalDataAxisDescriptor)?.categoryOrder == tresMeses)
        let nomes: [String?] = ["Gasto", "Corrigido pelo banco"]
        #expect(d.series.map(\.name) == nomes)
        #expect(d.series.map(\.isContinuous) == [true, true])
        #expect(d.series.map(valores) == [serie.map(\.bruto), serie.map(\.corrigido)])
        #expect(d.series.map(meses) == [tresMeses, tresMeses])
        #expect(d.series.flatMap { $0.dataPoints.map(\.label) } == [String?](repeating: nil, count: 6))
    }

    /// Com dado novo, o SwiftUI atualiza o descritor que já guardava: tudo nele passa a ser o do dado novo.
    @Test func descritorGuardadoRecebeODadoNovo() throws {
        let antes = serieEvolucao(obra([gasto("2026-01-15", 9)]), taxa: 1, hoje: "2026-01-20")
        let velho = descritorDaEvolucao(antes, vendida: true, escala: escalaRedonda(9, divisoes: 2))
        let d = DescritorDoGrafico(dados: velho).makeChartDescriptor()
        let dados = dadosDoMes
        DescritorDoGrafico(dados: dados).updateChartDescriptor(d)
        #expect(d.title == "Gasto por mês")
        #expect(d.summary == dados.resumo)
        #expect((d.xAxis as? AXCategoricalDataAxisDescriptor)?.categoryOrder.count == 4)
        #expect(d.yAxis?.range == 0...dados.escala.topo)
        #expect(d.yAxis?.gridlinePositions == dados.escala.linhas)
        #expect(d.series.count == 1)
        #expect(d.series.first.map(valores) == [1000, 2500.5, 0, 400])
        #expect(d.series.first?.dataPoints.map(\.label) == marcasDoMes)
    }

    @Test func passoDoAjustavelSegueADirecao() {
        #expect(passoDoAjustavel(.increment) == 1)
        #expect(passoDoAjustavel(.decrement) == -1)
    }
}

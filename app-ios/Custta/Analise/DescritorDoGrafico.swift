import Accessibility
import SwiftUI
import CusttaNucleo

/* O que o VoiceOver lê de um gráfico de mês além do valor (spec da etapa 4, "VoiceOver"): o descritor do gráfico, com o
   título, o resumo, os meses no eixo X, a escala do eixo Y e as séries. Os dados vêm prontos do núcleo
   (`DadosDoDescritor`), que não conhece o framework de acessibilidade. É genérico em séries: 1 no gasto por mês, 2 na
   evolução, que o liga no 2c. O passo do ajustável também fica aqui, para o teste não depender da view. */

/// O passo do ajustável: deslizar para cima no VoiceOver é o mês seguinte (+1), e para baixo, o anterior (−1). O mês
/// depois do passo é do núcleo (`mesDepoisDoPasso`), que o prende às pontas.
func passoDoAjustavel(_ direcao: AccessibilityAdjustmentDirection) -> Int? {
    switch direcao {
    case .increment: 1
    case .decrement: -1
    @unknown default: nil
    }
}

struct DescritorDoGrafico: AXChartDescriptorRepresentable {
    let dados: DadosDoDescritor

    func makeChartDescriptor() -> AXChartDescriptor {
        AXChartDescriptor(title: dados.titulo, summary: dados.resumo, xAxis: eixoDosMeses, yAxis: eixoDoValor,
                          additionalAxes: [], series: series)
    }

    /// O SwiftUI guarda o descritor e chama isto quando a view muda. Sem a cópia, o gráfico seguiria lendo os meses e os
    /// valores de antes do dado novo.
    func updateChartDescriptor(_ descriptor: AXChartDescriptor) {
        descriptor.title = dados.titulo
        descriptor.summary = dados.resumo
        descriptor.xAxis = eixoDosMeses
        descriptor.yAxis = eixoDoValor
        descriptor.series = series
    }

    /// Os meses por extenso, na ordem da série.
    private var eixoDosMeses: AXCategoricalDataAxisDescriptor {
        AXCategoricalDataAxisDescriptor(title: DadosDoDescritor.eixoX, categoryOrder: dados.meses)
    }

    /// A escala da grade, de zero ao topo, com o valor dito inteiro, com centavos.
    private var eixoDoValor: AXNumericDataAxisDescriptor {
        AXNumericDataAxisDescriptor(title: DadosDoDescritor.eixoY, range: 0...dados.escala.topo,
                                    gridlinePositions: dados.escala.linhas) { moeda($0) }
    }

    /// Um ponto por mês em cada série; a marca do mês ("a vencer") vai no rótulo do ponto.
    private var series: [AXDataSeriesDescriptor] {
        dados.series.map { serie in
            AXDataSeriesDescriptor(name: serie.nome, isContinuous: serie.continua, dataPoints: dados.meses.indices.map { i in
                AXDataPoint(x: dados.meses[i], y: serie.valores[i], additionalValues: [], label: serie.marcas[i])
            })
        }
    }
}

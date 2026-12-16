import Accessibility
import SwiftUI
import Testing
import UIKit
@testable import Custta
import CusttaNucleo

/* O teste de fumaça da voz da evolução, dentro do processo, como o do gasto por mês (VozDoGastoPorMesTests; a árvore se lê
   por ArvoreDeAcessibilidade.swift). O bloco de verdade entra numa janela: o gráfico é um elemento ajustável, com o título
   no nome, a leitura do mês aceso no valor e o descritor das duas linhas, o gasto e o corrigido pelo banco (spec `:391`); o
   passo troca o mês e para nas pontas da série. */
@MainActor
struct VozDaEvolucaoTests {
    /// O bloco com o mês escolhido guardado fora dele, como na tela, na letra padrão: a escala da grade, e a do descritor,
    /// depende da letra.
    private struct Peca: View {
        let obra: Obra
        @State private var escolhido: String?

        var body: some View {
            BlocoDaEvolucao(obra: obra, taxa: 1, hoje: "2026-04-20", escolhido: $escolhido).environment(\.paleta, Paleta())
                .dynamicTypeSize(.large)
        }
    }

    private func gasto(_ data: String, _ valor: Double) -> ValorJSON {
        .objeto(["id": .texto("g\(data)"), "valor": .numero(valor), "topico": .texto("mao_obra"), "descricao": .texto(""),
                 "data": .texto(data), "pagamento": .texto("pix")])
    }

    @Test func graficoAjustavelComODescritorDasDuasLinhas() async throws {
        let desligar = try ligarAAutomacao()
        defer { desligar() }

        // Janeiro a abril de 2026, até hoje, 20 de abril: 4 pontos, com março sem gasto. Sem escolha, o aceso é o último.
        let obra = Obra(arvore: ["id": .texto("o1"), "nome": .texto("Casa"), "fase": .texto("construcao"),
                                 "dataInicio": .texto("2026-01-10"),
                                 "gastos": .lista([gasto("2026-01-15", 1000), gasto("2026-02-10", 2500.5),
                                                   gasto("2026-04-05", 400)])])
        let serie = serieEvolucao(obra, taxa: 1, hoje: "2026-04-20")
        #expect(serie.map(\.mes) == ["2026-01", "2026-02", "2026-03", "2026-04"])
        let falado = serie.indices.map { leituraDaEvolucao(serie, indice: $0, vendida: false).falado }
        #expect(falado.count == 4 && Set(falado).count == 4)
        #expect(falado[3].hasPrefix("abril de 2026, até hoje, gasto R$"))

        let janela = try janelaCom(Peca(obra: obra))
        defer { janela.isHidden = true }
        let raiz = try #require(janela.rootViewController?.view)

        var no = try await noComValor(raiz, "evolucao", falado[3])
        #expect(no.isAccessibilityElement)
        #expect(no.accessibilityTraits.contains(.adjustable))
        #expect(no.accessibilityLabel == "Evolução da obra")
        let d = try #require(descritorDoNo(no), "o descritor do gráfico")
        // O resumo e a escala que o bloco passa ao descritor: os da série até hoje e os da grade, na letra da peça.
        let escala = escalaDosGraficos(serie.map { max($0.bruto, $0.corrigido) }.max() ?? 0, letra: .large)
        let resumo = descritorDaEvolucao(serie, vendida: false, escala: escala).resumo
        #expect(resumo.hasPrefix("Evolução da obra, de janeiro de 2026 a abril de 2026, até hoje: gasto R$"))
        #expect(d.title == "Evolução da obra")
        #expect(d.summary == resumo)
        #expect(d.yAxis?.range == 0...escala.topo)
        #expect(d.yAxis?.gridlinePositions == escala.linhas)
        #expect((d.xAxis as? AXCategoricalDataAxisDescriptor)?.categoryOrder
                == ["janeiro de 2026", "fevereiro de 2026", "março de 2026", "abril de 2026"])
        // As duas linhas, contínuas, com o nome da legenda e um valor por mês. O número do ponto, no Swift, só aparece
        // como `__number` (o `number` do Objective-C é NS_REFINED_FOR_SWIFT, e a extensão do Swift só sabe criar o ponto).
        #expect(d.series.map(\.name) == ["Gasto", "Corrigido pelo banco"])
        #expect(d.series.map(\.isContinuous) == [true, true])
        #expect(d.series.map { $0.dataPoints.map { $0.yValue?.__number } }
                == [serie.map { Optional($0.bruto) }, serie.map { Optional($0.corrigido) }])
        #expect(serie[3].corrigido > serie[3].bruto, "com a taxa, a linha do banco fica acima da do gasto")

        // Para baixo, o mês anterior, até o primeiro; para cima, o seguinte, até o último.
        var mes = 3
        for (sobe, esperado) in [(false, 2), (false, 1), (false, 0), (false, 0), (true, 1), (true, 2), (true, 3), (true, 3)] {
            if sobe { no.accessibilityIncrement() } else { no.accessibilityDecrement() }
            // Na ponta o mês não anda: a leitura espera a tela assentar, para não passar por ler cedo demais.
            if esperado == mes { try await Task.sleep(for: .milliseconds(300)) }
            no = try await noComValor(raiz, "evolucao", falado[esperado])
            mes = esperado
        }
    }
}

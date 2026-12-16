import Accessibility
import SwiftUI
import Testing
import UIKit
@testable import Custta
import CusttaNucleo

/* O teste de fumaça da voz do gasto por mês, dentro do processo (spec da etapa 4, "VoiceOver"): o `increment()` do XCUITest
   só existe no macOS. O bloco de verdade entra numa janela, e o teste lê a árvore de acessibilidade que o SwiftUI monta: o
   gráfico é um elemento ajustável, com o título no nome, o mês escolhido no valor e o descritor; o passo troca o mês e para
   nas pontas da série. A automação que monta a árvore e a leitura dela ficam em ArvoreDeAcessibilidade.swift. */
@MainActor
struct VozDoGastoPorMesTests {
    /// O bloco com o mês escolhido guardado fora dele, como na tela, na letra padrão: a escala da grade, e a do descritor,
    /// depende da letra.
    private struct Peca: View {
        let obra: Obra
        @State private var escolhido: String?

        var body: some View {
            BlocoDoGastoPorMes(obra: obra, hoje: "2026-02-20", escolhido: $escolhido).environment(\.paleta, Paleta())
                .dynamicTypeSize(.large)
        }
    }

    private func gasto(_ data: String, _ valor: Double) -> ValorJSON {
        .objeto(["id": .texto("g\(data)"), "valor": .numero(valor), "topico": .texto("mao_obra"), "descricao": .texto(""),
                 "data": .texto(data), "pagamento": .texto("pix")])
    }

    @Test func graficoAjustavelComODescritor() async throws {
        let desligar = try ligarAAutomacao()
        defer { desligar() }

        // Janeiro a abril de 2026: o mês de referência é fevereiro, março é zerado, e março e abril são a vencer.
        let obra = Obra(arvore: ["id": .texto("o1"), "nome": .texto("Casa"), "fase": .texto("construcao"),
                                 "dataInicio": .texto("2026-01-10"),
                                 "gastos": .lista([gasto("2026-01-15", 1000), gasto("2026-02-10", 2500.5),
                                                   gasto("2026-04-05", 400)])])
        let serie = serieMensal(obra.gastos)
        let falado = serie.map { leituraDoGastoPorMes($0, referencia: "2026-02", vendida: false).falado }
        #expect(falado.count == 4 && Set(falado).count == 4)
        #expect(falado[1].hasPrefix("fevereiro de 2026, ") && falado[1].hasSuffix(", este mês"))

        let janela = try janelaCom(Peca(obra: obra))
        defer { janela.isHidden = true }
        let raiz = try #require(janela.rootViewController?.view)

        var no = try await noComValor(raiz, "gastoPorMes", falado[1])
        #expect(no.isAccessibilityElement)
        #expect(no.accessibilityTraits.contains(.adjustable))
        #expect(no.accessibilityLabel == "Gasto por mês")
        let d = try #require(descritorDoNo(no), "o descritor do gráfico")
        #expect(d.title == "Gasto por mês")
        // O resumo e a escala que o bloco passa ao descritor: os da obra, com a média e o maior até este mês, e os da
        // grade, na letra da peça.
        let escala = escalaDosGraficos(2500.5, letra: .large)
        let resumo = descritorDoGastoPorMes(serie, resumo: resumoDosMeses(obra, hoje: "2026-02-20"), referencia: "2026-02",
                                            vendida: false, escala: escala).resumo
        #expect(resumo.hasPrefix("Gasto por mês, de janeiro de 2026 a abril de 2026: média de "))
        #expect(d.summary == resumo)
        #expect(d.yAxis?.range == 0...escala.topo)
        #expect(d.yAxis?.gridlinePositions == escala.linhas)
        #expect((d.xAxis as? AXCategoricalDataAxisDescriptor)?.categoryOrder
                == ["janeiro de 2026", "fevereiro de 2026", "março de 2026", "abril de 2026"])
        #expect(d.series.count == 1)
        let marcas: [String?] = [nil, nil, "a vencer", "a vencer"]
        #expect(d.series.first?.dataPoints.map(\.label) == marcas)

        // Cada número embaixo das barras fala o rótulo e o valor num elemento só, e o maior diz o mês por extenso e com o
        // ano, que a tela abrevia ("Maior · fev").
        let numeros = resumoDosMeses(obra, hoje: "2026-02-20").numeros
        #expect(numeros[1].falado.hasPrefix("Maior, fevereiro de 2026, R$ "))
        let rotulos = nosDaArvore(raiz).compactMap(\.accessibilityLabel)
        for numero in numeros {
            #expect(rotulos.contains(numero.falado), "\(numero.falado): \(rotulos.filter { $0.hasPrefix(numero.falado.prefix(5)) })")
        }

        // Para cima, o mês seguinte, até o último; para baixo, o anterior, até o primeiro.
        var mes = 1
        for (sobe, esperado) in [(true, 2), (true, 3), (true, 3), (false, 2), (false, 1), (false, 0), (false, 0)] {
            if sobe { no.accessibilityIncrement() } else { no.accessibilityDecrement() }
            // Na ponta o mês não anda: a leitura espera a tela assentar, para não passar por ler cedo demais.
            if esperado == mes { try await Task.sleep(for: .milliseconds(300)) }
            no = try await noComValor(raiz, "gastoPorMes", falado[esperado])
            mes = esperado
        }
    }
}

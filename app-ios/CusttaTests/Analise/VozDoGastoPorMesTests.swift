import Accessibility
import SwiftUI
import Testing
import UIKit
@testable import Custta
import CusttaNucleo

/* O teste de fumaça da voz do gasto por mês, dentro do processo (spec da etapa 4, "VoiceOver"): o `increment()` do XCUITest
   só existe no macOS. O bloco de verdade entra numa janela, e o teste lê a árvore de acessibilidade que o SwiftUI monta: o
   gráfico é um elemento ajustável, com o título no nome, o mês escolhido no valor e o descritor; o passo troca o mês e para
   nas pontas da série.
   O SwiftUI só monta a árvore com um cliente de acessibilidade ligado, e num teste hospedado não há nenhum: sem isto, a
   janela só tem a view do SwiftUI, sem elementos. O teste liga a automação pela libAccessibility
   (`_AXSSetAutomationEnabled`) e a devolve como estava. É API privada, só do teste; se ela sumir, o teste cai e diz por
   quê. */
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

    /// Todo nó da árvore de acessibilidade a partir de `no`: os elementos que ele lista ou, sem lista, as subviews.
    private func nos(_ no: NSObject) -> [NSObject] {
        if let filhos = no.accessibilityElements { return [no] + filhos.compactMap { $0 as? NSObject }.flatMap(nos) }
        return [no] + ((no as? UIView)?.subviews.flatMap(nos) ?? [])
    }

    /// O nó do SwiftUI responde ao seletor sem adotar o protocolo.
    private func texto(_ no: NSObject, _ seletor: String) -> String? {
        let s = NSSelectorFromString(seletor)
        return no.responds(to: s) ? no.perform(s)?.takeUnretainedValue() as? String : nil
    }

    private func descritor(_ no: NSObject) -> AXChartDescriptor? {
        let s = NSSelectorFromString("accessibilityChartDescriptor")
        return no.responds(to: s) ? no.perform(s)?.takeUnretainedValue() as? AXChartDescriptor : nil
    }

    @Test func graficoAjustavelComODescritor() async throws {
        let lib = try #require(dlopen("/usr/lib/libAccessibility.dylib", RTLD_NOW), "a libAccessibility")
        let ler = unsafeBitCast(try #require(dlsym(lib, "_AXSAutomationEnabled")), to: (@convention(c) () -> Int32).self)
        let ligar = unsafeBitCast(try #require(dlsym(lib, "_AXSSetAutomationEnabled")),
                                  to: (@convention(c) (Int32) -> Void).self)
        let estava = ler()
        ligar(1)
        defer { ligar(estava) }

        // Janeiro a abril de 2026: o mês de referência é fevereiro, março é zerado, e março e abril são a vencer.
        let obra = Obra(arvore: ["id": .texto("o1"), "nome": .texto("Casa"), "fase": .texto("construcao"),
                                 "dataInicio": .texto("2026-01-10"),
                                 "gastos": .lista([gasto("2026-01-15", 1000), gasto("2026-02-10", 2500.5),
                                                   gasto("2026-04-05", 400)])])
        let serie = serieMensal(obra.gastos)
        let falado = serie.map { leituraDoGastoPorMes($0, referencia: "2026-02", vendida: false).falado }
        #expect(falado.count == 4 && Set(falado).count == 4)
        #expect(falado[1].hasPrefix("fevereiro de 2026, ") && falado[1].hasSuffix(", este mês"))

        let cena = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let janela = UIWindow(windowScene: cena)
        janela.frame = CGRect(x: 0, y: 0, width: 402, height: 874)
        let tela = UIHostingController(rootView: Peca(obra: obra))
        janela.rootViewController = tela
        janela.isHidden = false
        defer { janela.isHidden = true }
        tela.view.layoutIfNeeded()

        // A árvore chega depois do layout, e o valor novo, depois do passo: espera até 10 s por um nó com o valor pedido
        // (o teto é para a VM da CI; no Mac, chega em menos de 0,1 s).
        func grafico(_ valor: String) async throws -> NSObject {
            var achado: NSObject?
            for _ in 0..<100 {
                achado = nos(tela.view).first { texto($0, "accessibilityIdentifier") == "gastoPorMes" }
                if achado?.accessibilityValue == valor { break }
                try await Task.sleep(for: .milliseconds(100))
            }
            let no = try #require(achado, "o gráfico na árvore de acessibilidade")
            #expect(no.accessibilityValue == valor)
            return no
        }

        var no = try await grafico(falado[1])
        #expect(no.isAccessibilityElement)
        #expect(no.accessibilityTraits.contains(.adjustable))
        #expect(no.accessibilityLabel == "Gasto por mês")
        let d = try #require(descritor(no), "o descritor do gráfico")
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
        let rotulos = nos(tela.view).compactMap(\.accessibilityLabel)
        for numero in numeros {
            #expect(rotulos.contains(numero.falado), "\(numero.falado): \(rotulos.filter { $0.hasPrefix(numero.falado.prefix(5)) })")
        }

        // Para cima, o mês seguinte, até o último; para baixo, o anterior, até o primeiro.
        var mes = 1
        for (sobe, esperado) in [(true, 2), (true, 3), (true, 3), (false, 2), (false, 1), (false, 0), (false, 0)] {
            if sobe { no.accessibilityIncrement() } else { no.accessibilityDecrement() }
            // Na ponta o mês não anda: a leitura espera a tela assentar, para não passar por ler cedo demais.
            if esperado == mes { try await Task.sleep(for: .milliseconds(300)) }
            no = try await grafico(falado[esperado])
            mes = esperado
        }
    }
}

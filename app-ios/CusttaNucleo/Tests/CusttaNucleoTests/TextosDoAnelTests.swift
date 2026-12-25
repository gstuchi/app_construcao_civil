import Testing
@testable import CusttaNucleo

/* Os textos do anel dos Gráficos (spec da etapa 4, "VoiceOver"; mockup, parte1.js:384-389 e parte1.html:167-182): o valor
   sem centavos, o meio do anel com e sem pedaço escolhido, o resumo do contêiner, cada item e o meio para o VoiceOver, e o
   vazio. */
struct TextosDoAnelTests {
    let total = 842_317.45
    let terreno = PedacoDoAnel(topicos: [GastoDoTopico(id: "terreno", bruto: 319_847.85, pct: 38)], bruto: 319_847.85,
                               cor: 0, outros: false)
    /// O cinza que junta 8 tópicos pequenos.
    let outros = PedacoDoAnel(topicos: (1...8).map { GastoDoTopico(id: "t\($0)", bruto: 100, pct: 0) }, bruto: 800,
                              cor: nil, outros: true)
    /// O fixo "Outros" sozinho no cinza: um tópico só, com o nome dele.
    let sozinho = PedacoDoAnel(topicos: [GastoDoTopico(id: "outros", bruto: 50_000, pct: 0)], bruto: 50_000, cor: nil,
                               outros: false)

    @Test func valorSemCentavosEOMoedaSemAVirgulaEOsCentavos() {
        #expect(moedaSemCentavos(319_847.85) == "R$\u{00A0}319.847")
        #expect(moedaSemCentavos(12) == "R$\u{00A0}12")
        // Os centavos caem depois do arredondamento do moeda: 999,995 é "R$ 1.000,00".
        #expect(moedaSemCentavos(999.995) == "R$\u{00A0}1.000")
        #expect(moedaSemCentavos(-1_234.5) == "-R$\u{00A0}1.234")
        #expect(moedaSemCentavos(0) == "R$\u{00A0}0")
        #expect(moedaSemCentavos(nil) == "R$\u{00A0}0")
    }

    /// Sem escolha, a voz do meio diz o total inteiro, com centavos (spec `:496`), como o resumo do contêiner, e não o curto
    /// da tela.
    @Test func meioSemPedacoEscolhidoTemOTotalCurtoEOsTopicos() {
        #expect(meioDoAnel(total: total, topicos: 14)
                == MeioDoAnel(rotulo: "total gasto", valor: "R$ 842 mil", detalhe: "14 tópicos", verGastos: false,
                              falado: "total gasto, R$\u{00A0}842.317,45, 14 tópicos"))
        #expect(meioDoAnel(total: 1_380_000, topicos: 2).valor == "R$ 1,38 mi")
        // O moneyCurto do site tira o ",00" de "R$ 2,00 mi".
        #expect(meioDoAnel(total: 2_000_000, topicos: 2).valor == "R$ 2 mi")
        #expect(meioDoAnel(total: 500, topicos: 1)
                == MeioDoAnel(rotulo: "total gasto", valor: "R$\u{00A0}500,00", detalhe: "1 tópico", verGastos: false,
                              falado: "total gasto, R$\u{00A0}500,00, 1 tópico"))
    }

    /// Falado, o valor inteiro, com centavos, e o "<1%" por extenso, como a linha da lista e o item do anel (spec `:496`).
    @Test func meioComPedacoEscolhidoTemONomeOValorSemCentavosEAParteDaObra() {
        #expect(meioDoAnel(pedaco: terreno, nome: "Terreno", total: total)
                == MeioDoAnel(rotulo: "Terreno", valor: "R$\u{00A0}319.847", detalhe: "38% da obra", verGastos: true,
                              falado: "Terreno, R$\u{00A0}319.847,85, 38% da obra"))
        // O "Outros" se nomeia pelos tópicos que junta e não tem "Ver gastos ›".
        #expect(meioDoAnel(pedaco: outros, nome: "Outros", total: total)
                == MeioDoAnel(rotulo: "Outros · 8 tópicos", valor: "R$\u{00A0}800", detalhe: "<1% da obra", verGastos: false,
                              falado: "Outros · 8 tópicos, R$\u{00A0}800,00, menos de 1% da obra"))
        // O tópico sozinho no cinza é um tópico: o nome dele e o "Ver gastos ›".
        #expect(meioDoAnel(pedaco: sozinho, nome: "Outros", total: 100_000)
                == MeioDoAnel(rotulo: "Outros", valor: "R$\u{00A0}50.000", detalhe: "50% da obra", verGastos: true,
                              falado: "Outros, R$\u{00A0}50.000,00, 50% da obra"))
    }

    @Test func resumoDoContainerDizOTotalInteiroOsTopicosEOMaior() {
        #expect(resumoFaladoDoAnel(total: total, topicos: 14, maior: "Terreno", brutoDoMaior: 319_847.85)
                == "Gasto por tópico: R$\u{00A0}842.317,45 em 14 tópicos; o maior é Terreno, 38%")
        #expect(resumoFaladoDoAnel(total: 500, topicos: 1, maior: "Terreno", brutoDoMaior: 500)
                == "Gasto por tópico: R$\u{00A0}500,00 em 1 tópico, Terreno")
        // Com mais de 100 tópicos parecidos, o maior fica abaixo de 1%, falado "menos de 1%".
        #expect(resumoFaladoDoAnel(total: 100_000, topicos: 120, maior: "Pintura", brutoDoMaior: 900)
                == "Gasto por tópico: R$\u{00A0}100.000,00 em 120 tópicos; o maior é Pintura, menos de 1%")
    }

    @Test func itemFaladoTemONomeOPorcentoFaladoEOValorInteiro() {
        #expect(itemFaladoDoAnel(pedaco: terreno, nome: "Terreno", total: total) == "Terreno, 38%, R$\u{00A0}319.847,85")
        #expect(itemFaladoDoAnel(pedaco: outros, nome: "Outros", total: total)
                == "Outros · 8 tópicos, menos de 1%, R$\u{00A0}800,00")
        #expect(itemFaladoDoAnel(pedaco: sozinho, nome: "Outros", total: 100_000) == "Outros, 50%, R$\u{00A0}50.000,00")
    }

    /// A frase é a do site; a dica, só do app, sai na vendida, em que o + não lança gasto nela.
    @Test func vazioTemAFraseDoSiteEADicaDoAppMenosNaVendida() {
        #expect(gastoVazioDosGraficos == "Sem gastos ainda.")
        for fase in Fase.allCases {
            let vendida = fase == .vendida
            #expect(dicaDoVazioDosGraficos(fase) == (vendida ? nil : "Lance o primeiro gasto no + e os gráficos aparecem aqui."), "\(fase)")
            #expect(dicaDoVazioDoRelatorio(fase) == (vendida ? nil : "Lance o primeiro gasto no + e o relatório aparece aqui."), "\(fase)")
        }
    }
}

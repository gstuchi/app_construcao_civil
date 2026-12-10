import Testing
@testable import CusttaNucleo

/* Os textos dos gráficos de mês (spec da etapa 4, "Toque e arrasto nos meses", "VoiceOver" e "Textos novos"; mockup,
   parte1.js:150-235 e 354-355): o mês por extenso, os títulos e as legendas, a leitura e a voz do mês escolhido nos dois
   gráficos, o passo do ajustável e os dados do descritor. */
struct TextosDosMesesTests {
    /// Três meses da evolução, o último com centavos no corrigido.
    let evolucao = [PontoEvolucao(mes: "2026-08", bruto: 700_000, corrigido: 720_000.5),
                    PontoEvolucao(mes: "2026-09", bruto: 740_000.99, corrigido: 765_432.1),
                    PontoEvolucao(mes: "2026-10", bruto: 777_000, corrigido: 812_345.67)]
    /// Quatro meses do gasto por mês: um zerado no meio e um a vencer depois de dezembro.
    let mensal = [PontoMensal(mes: "2026-10", total: 29_905.4), PontoMensal(mes: "2026-11", total: 0),
                  PontoMensal(mes: "2026-12", total: 50_000), PontoMensal(mes: "2027-01", total: 12_000)]

    @Test func mesPorExtensoEmMinusculasComOAno() {
        #expect(mesPorExtenso("2026-10") == "outubro de 2026")
        #expect(mesPorExtenso("2027-01") == "janeiro de 2027")
        #expect(mesPorExtenso("2026-03") == "março de 2026")
        #expect(mesPorExtenso("2026-12") == "dezembro de 2026")
        #expect(mesPorExtenso("2026-13") == "2026-13")
        #expect(mesPorExtenso("2026-00") == "2026-00")
    }

    @Test func titulosELegendasDosBlocos() {
        #expect(tituloDaEvolucao == "Evolução da obra")
        #expect(tituloDoGastoPorMes == "Gasto por mês")
        #expect(legendaDaEvolucao == ["Gasto", "Corrigido pelo banco"])
        #expect(legendaDoGastoPorMes(vendida: false) == ["Pago", "A vencer"])
        #expect(legendaDoGastoPorMes(vendida: true) == ["Pago", "Depois da venda"])
    }

    /// Na tela e na voz, o valor com centavos, como o mockup (parte1.js:227) e o exemplo do spec (`:391`).
    @Test func leituraDoGastoPorMesNumMesQueJaPassou() {
        #expect(leituraDoGastoPorMes(mensal[0], referencia: "2026-12", vendida: false)
                == LeituraDoMes(rotulo: "outubro de 2026", valor: "R$\u{00A0}29.905,40", noBanco: nil,
                                falado: "outubro de 2026, R$\u{00A0}29.905,40"))
        #expect(leituraDoGastoPorMes(mensal[1], referencia: "2026-12", vendida: false)
                == LeituraDoMes(rotulo: "novembro de 2026", valor: "R$\u{00A0}0,00", noBanco: nil,
                                falado: "novembro de 2026, R$\u{00A0}0,00"))
        // Os centavos como estão, sem arredondar ao real: R$ 29.905,60.
        let comCentavos = PontoMensal(mes: "2026-10", total: 29_905.6)
        #expect(leituraDoGastoPorMes(comCentavos, referencia: "2026-12", vendida: false).valor == "R$\u{00A0}29.905,60")
    }

    @Test func leituraDoGastoPorMesNesteMesEDepoisDele() {
        #expect(leituraDoGastoPorMes(mensal[2], referencia: "2026-12", vendida: false)
                == LeituraDoMes(rotulo: "dezembro de 2026 · este mês", valor: "R$\u{00A0}50.000,00", noBanco: nil,
                                falado: "dezembro de 2026, R$\u{00A0}50.000,00, este mês"))
        #expect(leituraDoGastoPorMes(mensal[3], referencia: "2026-12", vendida: false)
                == LeituraDoMes(rotulo: "janeiro de 2027 · a vencer", valor: "R$\u{00A0}12.000,00", noBanco: nil,
                                falado: "janeiro de 2027, R$\u{00A0}12.000,00, a vencer"))
    }

    /// Na vendida, o mês de referência é o da venda (`mesDeReferencia`).
    @Test func leituraDoGastoPorMesNaVendida() {
        #expect(leituraDoGastoPorMes(mensal[2], referencia: "2026-12", vendida: true).rotulo == "dezembro de 2026 · mês da venda")
        #expect(leituraDoGastoPorMes(mensal[3], referencia: "2026-12", vendida: true)
                == LeituraDoMes(rotulo: "janeiro de 2027 · depois da venda", valor: "R$\u{00A0}12.000,00", noBanco: nil,
                                falado: "janeiro de 2027, R$\u{00A0}12.000,00, depois da venda"))
    }

    /// O número grande e o "no banco já seria" com centavos: 740.000,99 fica "R$ 740.000,99".
    @Test func leituraDaEvolucaoNoMeioENoUltimoPonto() {
        #expect(leituraDaEvolucao(evolucao, indice: 1, vendida: false)
                == LeituraDoMes(rotulo: "setembro de 2026", valor: "R$\u{00A0}740.000,99", noBanco: "R$\u{00A0}765.432,10",
                                falado: "setembro de 2026, gasto R$\u{00A0}740.000,99, no banco já seria R$\u{00A0}765.432,10"))
        #expect(leituraDaEvolucao(evolucao, indice: 2, vendida: false)
                == LeituraDoMes(rotulo: "outubro de 2026 · até hoje", valor: "R$\u{00A0}777.000,00", noBanco: "R$\u{00A0}812.345,67",
                                falado: "outubro de 2026, até hoje, gasto R$\u{00A0}777.000,00, no banco já seria R$\u{00A0}812.345,67"))
        #expect(leituraDaEvolucao(evolucao, indice: 2, vendida: true).rotulo == "outubro de 2026 · até a venda")
        #expect(leituraDaEvolucao(evolucao, indice: 0, vendida: true).rotulo == "agosto de 2026")
        // Com um mês só, ele é o último.
        #expect(leituraDaEvolucao([evolucao[0]], indice: 0, vendida: false).rotulo == "agosto de 2026 · até hoje")
        // O índice velho (a série encurtou com um dado novo) lê o último mês, sem derrubar o app.
        #expect(leituraDaEvolucao(evolucao, indice: 7, vendida: false).rotulo == "outubro de 2026 · até hoje")
        // Abaixo de 0, o 1º mês.
        #expect(leituraDaEvolucao(evolucao, indice: -1, vendida: false).rotulo == "agosto de 2026")
    }

    @Test func passoDoAjustavelTrocaUmMesEParaNasPontas() {
        #expect(mesDepoisDoPasso(5, passo: 1, meses: 10) == 6)
        #expect(mesDepoisDoPasso(3, passo: -1, meses: 10) == 2)
        #expect(mesDepoisDoPasso(9, passo: 1, meses: 10) == 9)
        #expect(mesDepoisDoPasso(0, passo: -1, meses: 10) == 0)
        #expect(mesDepoisDoPasso(0, passo: 1, meses: 1) == 0)
        #expect(mesDepoisDoPasso(0, passo: 1, meses: 0) == 0)
    }

    /// Uma série de barras, com a marca nos meses a vencer; a média e o maior são os de embaixo do gráfico.
    @Test func descritorDoGastoPorMesComMediaEMaior() {
        let escala = escalaRedonda(50_000, divisoes: 2)
        let resumo = ResumoDosMeses(media: 26_635.13, maior: mensal[2], meses: 3)
        let dados = descritorDoGastoPorMes(mensal, resumo: resumo, referencia: "2026-12", vendida: false, escala: escala)
        #expect(dados == DadosDoDescritor(
            titulo: "Gasto por mês",
            resumo: "Gasto por mês, de outubro de 2026 a janeiro de 2027: média de R$\u{00A0}26.635,13 por mês; o maior é "
                + "dezembro de 2026, R$\u{00A0}50.000,00.",
            meses: ["outubro de 2026", "novembro de 2026", "dezembro de 2026", "janeiro de 2027"], escala: escala,
            series: [SerieDoDescritor(nome: "Gasto por mês", continua: false, valores: [29_905.4, 0, 50_000, 12_000],
                                      marcas: [nil, nil, nil, "a vencer"])]))
        let vendida = descritorDoGastoPorMes(mensal, resumo: resumo, referencia: "2026-12", vendida: true, escala: escala)
        #expect(vendida.series.map(\.marcas) == [[nil, nil, nil, "depois da venda"]])
        #expect(DadosDoDescritor.eixoX == "Mês")
        #expect(DadosDoDescritor.eixoY == "Valor")
    }

    /// Só mês a vencer: o resumo dos meses não tem maior, e o resumo falado para no período.
    @Test func descritorDoGastoPorMesSoComMesAVencer() {
        let fevereiro = [PontoMensal(mes: "2027-02", total: 1_000)]
        let dados = descritorDoGastoPorMes(fevereiro, resumo: ResumoDosMeses(media: 0, maior: nil, meses: 0),
                                           referencia: "2026-12", vendida: false, escala: escalaRedonda(1_000, divisoes: 4))
        #expect(dados.resumo == "Gasto por mês, em fevereiro de 2027.")
        #expect(dados.series.map(\.marcas) == [["a vencer"]])
    }

    /// Duas linhas, o gasto e o corrigido, sem marca; o resumo diz o último ponto.
    @Test func descritorDaEvolucaoComAsDuasLinhas() {
        let escala = escalaRedonda(812_345.67, divisoes: 2)
        #expect(descritorDaEvolucao(evolucao, vendida: false, escala: escala) == DadosDoDescritor(
            titulo: "Evolução da obra",
            resumo: "Evolução da obra, de agosto de 2026 a outubro de 2026, até hoje: gasto R$\u{00A0}777.000,00; no banco já "
                + "seria R$\u{00A0}812.345,67.",
            meses: ["agosto de 2026", "setembro de 2026", "outubro de 2026"], escala: escala,
            series: [SerieDoDescritor(nome: "Gasto", continua: true, valores: [700_000, 740_000.99, 777_000],
                                      marcas: [nil, nil, nil]),
                     SerieDoDescritor(nome: "Corrigido pelo banco", continua: true, valores: [720_000.5, 765_432.1, 812_345.67],
                                      marcas: [nil, nil, nil])]))
        #expect(descritorDaEvolucao([evolucao[2]], vendida: true, escala: escala).resumo
                == "Evolução da obra, em outubro de 2026, até a venda: gasto R$\u{00A0}777.000,00; no banco já seria "
                + "R$\u{00A0}812.345,67.")
        #expect(descritorDaEvolucao([], vendida: false, escala: escala).resumo == "Evolução da obra.")
    }
}

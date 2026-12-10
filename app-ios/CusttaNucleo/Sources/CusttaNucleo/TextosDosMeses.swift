import Foundation

/* Os textos dos gráficos de mês (evolução e gasto por mês) que faltavam no núcleo. Fontes: o spec da etapa 4 ("Toque e
   arrasto nos meses", "VoiceOver" e "Textos novos") e o mockup (parte1.js:150-235 e 354-355). O arquivo traz os títulos e
   as legendas dos blocos, a leitura acima de cada gráfico, o que o VoiceOver diz do mês escolhido, o passo do ajustável e os
   dados do descritor. A tela monta o `AXChartDescriptor` com esses dados: o núcleo não conhece o framework de
   acessibilidade. As frases de baixo (o que ficou fora, os 24 meses, a média) estão em MesesDosGraficos.swift. */

/// "outubro de 2026", do mês AAAA-MM: a leitura e a voz dos gráficos de mês (o `MESES_NOME` do mockup, em minúsculas).
public func mesPorExtenso(_ mes: String) -> String {
    let (ano, m) = anoMes(mes)
    guard (1...12).contains(m) else { return mes }
    return "\(nomesDosMeses[m - 1]) de \(ano)"
}

public let tituloDaEvolucao = "Evolução da obra"
public let tituloDoGastoPorMes = "Gasto por mês"

/// A legenda da evolução: a linha cheia do gasto e a tracejada do banco (parte1.js:169).
public let legendaDaEvolucao = ["Gasto", "Corrigido pelo banco"]

/// A legenda do gasto por mês, que só aparece com mês a vencer na série: a barra cheia e a hachurada, que na vendida é
/// "Depois da venda" (parte1.js:199).
public func legendaDoGastoPorMes(vendida: Bool) -> [String] { ["Pago", vendida ? "Depois da venda" : "A vencer"] }

/// A leitura acima de um gráfico de mês, de cima para baixo, e o que o VoiceOver diz do mês escolhido (o valor do
/// ajustável). O número grande vai com centavos, como o mockup (`din` com os centavos, parte1.js:216 e 227), e não
/// cortado como a lista e o meio do anel (spec `:496`, que vale só para eles); a voz diz o mesmo valor.
public struct LeituraDoMes: Equatable, Sendable {
    /// "outubro de 2026", com o que o mês é: "… · este mês", "… · a vencer", "… · até hoje".
    public let rotulo: String
    /// O número grande: "R$ 29.905,40".
    public let valor: String
    /// Só na evolução: o corrigido com centavos, depois de "no banco já seria".
    public let noBanco: String?
    /// O valor do ajustável: "outubro de 2026, R$ 29.905,40, a vencer".
    public let falado: String
}

/// A leitura do gasto por mês (parte1.js:226-227). O rótulo é o mês por extenso, com " · este mês" no mês de referência
/// (" · mês da venda", na vendida) e " · a vencer" depois dele (" · depois da venda"). O número é o bruto do mês. A voz
/// diz o mês, o valor e os mesmos acréscimos, como o exemplo do spec (`:391`): "outubro de 2026, R$ 29.905,40, a vencer".
public func leituraDoGastoPorMes(_ ponto: PontoMensal, referencia: String, vendida: Bool) -> LeituraDoMes {
    var acrescimos: [String] = []
    if ponto.mes == referencia { acrescimos.append(vendida ? "mês da venda" : "este mês") }
    if mesAVencer(ponto.mes, referencia: referencia) { acrescimos.append(vendida ? "depois da venda" : "a vencer") }
    let nome = mesPorExtenso(ponto.mes)
    return LeituraDoMes(rotulo: ([nome] + acrescimos).joined(separator: " · "), valor: moeda(ponto.total),
                        noBanco: nil, falado: ([nome, moeda(ponto.total)] + acrescimos).joined(separator: ", "))
}

/// A leitura da evolução (parte1.js:216-218; spec `:484`). O rótulo é o mês por extenso, com " · até hoje" no último ponto
/// (" · até a venda", na vendida). O número é o gasto até o fim do mês, e embaixo vem o "no banco já seria", com centavos.
/// A voz diz as duas séries pelo nome: "outubro de 2026, até hoje, gasto R$ 777.000,00, no banco já seria R$ 812.345,67".
/// O índice fica preso às pontas, como no passo: um índice de antes de a série encurtar lê o último mês.
public func leituraDaEvolucao(_ serie: [PontoEvolucao], indice: Int, vendida: Bool) -> LeituraDoMes {
    let i = max(0, min(serie.count - 1, indice)), ponto = serie[i], nome = mesPorExtenso(ponto.mes)
    let ate = i == serie.count - 1 ? [vendida ? "até a venda" : "até hoje"] : []
    let falado = [nome] + ate + ["gasto " + moeda(ponto.bruto), "no banco já seria " + moeda(ponto.corrigido)]
    return LeituraDoMes(rotulo: ([nome] + ate).joined(separator: " · "), valor: moeda(ponto.bruto),
                        noBanco: moeda(ponto.corrigido), falado: falado.joined(separator: ", "))
}

/// O mês depois de um passo do ajustável: deslizar para cima (+1) dá o mês seguinte, e para baixo (−1), o anterior. O mês
/// fica preso às pontas: no último, o passo para cima não muda nada.
public func mesDepoisDoPasso(_ indice: Int, passo: Int, meses: Int) -> Int {
    guard meses > 0 else { return 0 }
    return max(0, min(meses - 1, indice + passo))
}

/// Uma série do descritor: o nome, se é linha (contínua) ou barras, e um valor por mês, com a marca falada de cada um.
public struct SerieDoDescritor: Equatable, Sendable {
    public let nome: String
    public let continua: Bool
    public let valores: [Double]
    /// "a vencer" (ou "depois da venda") nos meses a vencer do gasto por mês; nil nos outros e na evolução.
    public let marcas: [String?]
}

/// O que o VoiceOver precisa para o descritor do gráfico (o `AXChartDescriptor` da tela): o título, o resumo, os meses por
/// extenso no eixo X, a escala do eixo Y (a mesma da grade) e as séries: 1 no gasto por mês, 2 na evolução (spec `:391`).
public struct DadosDoDescritor: Equatable, Sendable {
    public static let eixoX = "Mês"
    public static let eixoY = "Valor"
    public let titulo: String
    public let resumo: String
    public let meses: [String]
    public let escala: EscalaDoEixo
    public let series: [SerieDoDescritor]
}

/// O descritor do gasto por mês. O resumo traz o período, a média e o maior de embaixo do gráfico (`resumoDosMeses`, sem os
/// meses a vencer): "Gasto por mês, de março de 2025 a abril de 2027: média de R$ 35.000,00 por mês; o maior é maio de 2026,
/// R$ 98.000,00." Sem mês até o de referência (só mês a vencer), o resumo para no período.
public func descritorDoGastoPorMes(_ serie: [PontoMensal], resumo: ResumoDosMeses, referencia: String, vendida: Bool,
                                   escala: EscalaDoEixo) -> DadosDoDescritor {
    var texto = tituloDoGastoPorMes + periodo(serie.map(\.mes))
    if let maior = resumo.maior {
        texto += ": média de \(moeda(resumo.media)) por mês; o maior é \(mesPorExtenso(maior.mes)), \(moeda(maior.total))"
    }
    let marca = vendida ? "depois da venda" : "a vencer"
    let serieDoDescritor = SerieDoDescritor(nome: tituloDoGastoPorMes, continua: false, valores: serie.map(\.total),
                                            marcas: serie.map { mesAVencer($0.mes, referencia: referencia) ? marca : nil })
    return DadosDoDescritor(titulo: tituloDoGastoPorMes, resumo: texto + ".", meses: serie.map { mesPorExtenso($0.mes) },
                            escala: escala, series: [serieDoDescritor])
}

/// O descritor da evolução, com o gasto e o corrigido pelo banco. O resumo traz o período e o último ponto: "Evolução da
/// obra, de março de 2025 a outubro de 2026, até hoje: gasto R$ 777.000,00; no banco já seria R$ 812.345,67."
public func descritorDaEvolucao(_ serie: [PontoEvolucao], vendida: Bool, escala: EscalaDoEixo) -> DadosDoDescritor {
    var texto = tituloDaEvolucao + periodo(serie.map(\.mes))
    if let ultimo = serie.last {
        texto += ", \(vendida ? "até a venda" : "até hoje"): gasto \(moeda(ultimo.bruto)); no banco já seria "
            + moeda(ultimo.corrigido)
    }
    let vazias = [String?](repeating: nil, count: serie.count)
    return DadosDoDescritor(titulo: tituloDaEvolucao, resumo: texto + ".", meses: serie.map { mesPorExtenso($0.mes) },
                            escala: escala,
                            series: [SerieDoDescritor(nome: legendaDaEvolucao[0], continua: true, valores: serie.map(\.bruto),
                                                      marcas: vazias),
                                     SerieDoDescritor(nome: legendaDaEvolucao[1], continua: true,
                                                      valores: serie.map(\.corrigido), marcas: vazias)])
}

/// ", de março de 2025 a abril de 2027", ou ", em março de 2025" com um mês só; vazio sem meses.
func periodo(_ meses: [String]) -> String {
    guard let primeiro = meses.first, let ultimo = meses.last else { return "" }
    if primeiro == ultimo { return ", em " + mesPorExtenso(primeiro) }
    return ", de \(mesPorExtenso(primeiro)) a \(mesPorExtenso(ultimo))"
}

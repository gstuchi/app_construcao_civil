import Foundation

/* Os textos do anel dos Gráficos que faltavam no núcleo (spec da etapa 4, "VoiceOver"; mockup, parte1.js:384-389 e a
   tabela "Textos que não são do site", parte1.html:167-182): o valor sem centavos da lista e do meio, o meio do anel, o que
   o VoiceOver diz do anel (o resumo do contêiner, cada item e o meio) e o vazio. O nome do tópico de cada pedaço vem da
   tela (o `nomeDoPedaco`), que conhece os tópicos da pessoa; o "Outros · N tópicos" é daqui. */

/// O valor sem os centavos, da lista do anel e do meio com um pedaço escolhido: o `moeda` sem a vírgula e os centavos
/// ("R$ 319.847,85" → "R$ 319.847"), como a lista do site (`dinheiroHtml` sem o `.cent`) e o mockup (`din` com
/// `cent: false`). Os centavos caem depois do arredondamento do `moeda`, e o número fica o começo do que o VoiceOver lê.
public func moedaSemCentavos(_ valor: Double?) -> String {
    let texto = moeda(valor)
    guard let virgula = texto.lastIndex(of: ",") else { return texto }
    return String(texto[..<virgula])
}

/// O que o meio do anel mostra, de cima para baixo, se o "Ver gastos ›" aparece embaixo, e o que o VoiceOver diz dele: o
/// rótulo, o valor inteiro, com centavos (spec `:496`), e o detalhe, com o "<1%" falado "menos de 1%", como a linha da
/// lista e o item do anel. Com um pedaço escolhido, o número da tela é o começo do falado; sem escolha, a tela mostra o
/// total curto ("R$ 842 mil"), e a voz diz o total inteiro, como o resumo do contêiner.
public struct MeioDoAnel: Equatable, Sendable {
    public let rotulo: String
    public let valor: String
    public let detalhe: String
    public let verGastos: Bool
    public let falado: String
}

/// O meio sem pedaço escolhido: "total gasto", o total curto do site ("R$ 842 mil", o `moneyCurto` do `anelCentro`) e
/// quantos tópicos ("14 tópicos"); falado, o total inteiro ("total gasto, R$ 842.317,45, 14 tópicos").
public func meioDoAnel(total: Double, topicos: Int) -> MeioDoAnel {
    let detalhe = contagemDeTopicos(topicos)
    return MeioDoAnel(rotulo: "total gasto", valor: moedaCurtaSemZero(total), detalhe: detalhe, verGastos: false,
                      falado: "total gasto, \(moeda(total)), \(detalhe)")
}

/// O meio com um pedaço escolhido (o toque C): o nome dele (o do tópico, ou "Outros · N tópicos"), o valor sem centavos e a
/// parte da obra ("38% da obra", "<1% da obra"); falado, o valor inteiro ("Terreno, R$ 319.847,85, 38% da obra"). O "Ver
/// gastos ›" aparece em todos menos no "Outros", que junta tópicos: o caminho para eles são as linhas da lista.
public func meioDoAnel(pedaco: PedacoDoAnel, nome: String, total: Double) -> MeioDoAnel {
    let rotulo = pedaco.outros ? rotuloDoOutros(pedaco) : nome, detalhe = textoDaParteDaObra(pedaco.bruto, total: total)
    return MeioDoAnel(rotulo: rotulo, valor: moedaSemCentavos(pedaco.bruto), detalhe: detalhe, verGastos: !pedaco.outros,
                      falado: "\(rotulo), \(moeda(pedaco.bruto)), \(porcentoFalado(detalhe))")
}

/// O rótulo do contêiner do anel para o VoiceOver (spec da etapa 4, `:392`): "Gasto por tópico: R$ 842.317,45 em 14
/// tópicos; o maior é Terreno, 38%", com o valor inteiro e o "<1%" falado "menos de 1%". Com um tópico só, sem o "maior":
/// "Gasto por tópico: R$ 500,00 em 1 tópico, Terreno".
public func resumoFaladoDoAnel(total: Double, topicos: Int, maior: String, brutoDoMaior: Double) -> String {
    let comeco = "Gasto por tópico: \(moeda(total)) em \(contagemDeTopicos(topicos))"
    if topicos == 1 { return comeco + ", " + maior }
    return comeco + "; o maior é \(maior), " + porcentoFalado(porcentoDoTopico(brutoDoMaior, total: total))
}

/// O rótulo de um item do anel para o VoiceOver (spec `:477`): "Terreno, 38%, R$ 319.847,85", com o valor inteiro e o
/// "<1%" falado "menos de 1%". O "Outros" diz quantos tópicos junta: "Outros · 8 tópicos, 12%, R$ 98.000,00".
public func itemFaladoDoAnel(pedaco: PedacoDoAnel, nome: String, total: Double) -> String {
    let rotulo = pedaco.outros ? rotuloDoOutros(pedaco) : nome
    return "\(rotulo), \(porcentoFalado(porcentoDoTopico(pedaco.bruto, total: total))), \(moeda(pedaco.bruto))"
}

/// O vazio dos Gráficos, embaixo do trilho vazio, e o do Relatório: a frase do site e a dica que só o app tem (mockup,
/// parte1.html:180 e parte2-relatorio-sem-gastos.html).
public let gastoVazioDosGraficos = "Sem gastos ainda."

/// Na vendida, sem a dica: ela não recebe gasto novo, e o + de lá é o de outra obra (a mesma regra da `notaDoTotal`).
public func dicaDoVazioDosGraficos(_ fase: Fase) -> String? {
    fase == .vendida ? nil : "Lance o primeiro gasto no + e os gráficos aparecem aqui."
}

public func dicaDoVazioDoRelatorio(_ fase: Fase) -> String? {
    fase == .vendida ? nil : "Lance o primeiro gasto no + e o relatório aparece aqui."
}

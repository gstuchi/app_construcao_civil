import Testing
import SwiftUI
@testable import Custta
import CusttaNucleo

/* A lista "Gastos por tópico" dos Gráficos (2a, tarefa 6; parte1.js:347-348 e parte1.css:271-285): uma linha por tópico, na
   ordem do `gastoPorTopico` (do maior para o menor), com a cor do pedaço do anel em que ele está (o cinza nos que o "Outros"
   junta e no fixo "Outros", que nunca ganha cor), o "% da obra" ("<1%" abaixo de 1%) e o valor sem centavos; o VoiceOver
   diz o valor inteiro. A linha do pedaço escolhido no anel acende (o fundo do ícone do mockup, `--icone-bg`); a lista
   inteira, no "Outros". Na letra de acessibilidade, três linhas por tópico: o nome, o % e o valor. */
@MainActor
struct ListaDoAnelTests {
    /// Os tópicos de uma obra com um gasto por tópico, nos ids e valores dados, e os pedaços do anel deles.
    private func dados(_ topicos: [(String, Double)]) -> (gastos: [GastoDoTopico], pedacos: [PedacoDoAnel]) {
        let gastos: [ValorJSON] = topicos.enumerated().map { i, t in
            .objeto(["id": .texto("g\(i)"), "valor": .numero(t.1), "topico": .texto(t.0), "descricao": .texto(""),
                     "data": .texto("2026-02-01"), "pagamento": .texto("pix")])
        }
        let estado = Estado.de(.objeto(["obras": .lista([.objeto([
            "id": .texto("o"), "nome": .texto("Casa"), "fase": .texto("construcao"), "dataInicio": .texto("2026-01-01"),
            "gastos": .lista(gastos)])])]))
        let porTopico = gastoPorTopico(estado.obras[0])
        return (porTopico, pedacosDoAnel(porTopico))
    }

    /// 9 tópicos: o fixo "Outros" é o 3º maior e vai para o cinza, com os 2 menores; os 6 maiores dos outros ganham as cores.
    private var nove: (gastos: [GastoDoTopico], pedacos: [PedacoDoAnel]) {
        dados([("t0", 400), ("t1", 200), ("outros", 150), ("t3", 100), ("t4", 90), ("t5", 80), ("t6", 70), ("t7", 30),
               ("t8", 0.4)])
    }

    @Test func umaLinhaPorTopicoNaOrdemDoGastoPorTopicoComOPedacoDeCada() {
        let (gastos, pedacos) = nove
        let linhas = linhasDaListaDoAnel(gastos, pedacos: pedacos, topicos: mapaDeTopicos([]))
        #expect(linhas.map(\.id) == ["t0", "t1", "outros", "t3", "t4", "t5", "t6", "t7", "t8"])
        #expect(linhas.map(\.pedaco) == [0, 1, 6, 2, 3, 4, 5, 6, 6])
        #expect(linhas.map(\.cor) == [.grafico1, .grafico2, .graficoOutros, .grafico3, .grafico4, .grafico5, .grafico6,
                                      .graficoOutros, .graficoOutros])
        // O nome do tópico (o fixo pelo catálogo; o que o app não conhece, pelo id, como na linha do gasto).
        #expect(linhas.map(\.nome) == ["t0", "t1", "Outros", "t3", "t4", "t5", "t6", "t7", "t8"])
        #expect(linhas.map(\.porcento) == ["36%", "18%", "13%", "9%", "8%", "7%", "6%", "3%", "<1%"])
        // Sem os centavos, cortados (a decisão do Orquestrador para o spec :495): R$ 0,40 fica "R$ 0".
        #expect(linhas.map(\.valor) == ["400", "200", "150", "100", "90", "80", "70", "30", "0"].map { "R$\u{00A0}" + $0 })
    }

    /// O VoiceOver diz o nome, o % ("menos de 1%") e o valor com centavos (spec :477 e :495).
    @Test func cadaLinhaFalaONomeOPorcentoEOValorInteiro() throws {
        let (gastos, pedacos) = nove
        let linhas = linhasDaListaDoAnel(gastos, pedacos: pedacos, topicos: mapaDeTopicos([]))
        try #require(linhas.count == 9)
        #expect(linhas[0].falado == "t0, 36%, R$\u{00A0}400,00")
        #expect(linhas[2].falado == "Outros, 13%, R$\u{00A0}150,00")
        #expect(linhas[8].falado == "t8, menos de 1%, R$\u{00A0}0,40")
    }

    /// Os pixels RGBA (pré-multiplicados) da lista no bloco de 402 pt, no escuro, a 1x, com o pedaço `escolhido`, ou sem: ela
    /// recebe os 338 do miolo do bloco e sangra 8 de cada lado, até os 354 do desenho.
    private func lista(_ escolhido: Int?, letra: DynamicTypeSize = .large, tema: ColorScheme = .dark)
        -> (rgba: [UInt8], largura: Int, altura: Int) {
        let (gastos, pedacos) = nove
        let conteudo = ListaDoAnel(linhas: linhasDaListaDoAnel(gastos, pedacos: pedacos, topicos: mapaDeTopicos([])),
                                   escolhido: escolhido, abrir: { _ in })
            .padding(.horizontal, 8).frame(width: 354).environment(\.dynamicTypeSize, letra)
        let r = ImageRenderer(content: conteudo.environment(\.paleta, Paleta()).environment(\.colorScheme, tema))
        r.scale = 1
        let imagem = r.cgImage!, largura = imagem.width, altura = imagem.height
        var rgba = [UInt8](repeating: 0, count: largura * altura * 4)
        let contexto = CGContext(data: &rgba, width: largura, height: altura, bitsPerComponent: 8, bytesPerRow: largura * 4,
                                 space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        contexto.draw(imagem, in: CGRect(x: 0, y: 0, width: largura, height: altura))
        return (rgba, largura, altura)
    }

    /// O alfa do fundo da linha `n` (de 48 pt na letra padrão), num ponto do recuo de 8 pt à esquerda, longe da bolinha.
    private func fundo(_ l: (rgba: [UInt8], largura: Int, altura: Int), linha n: Int) -> UInt8 {
        l.rgba[((n * 48 + 24) * l.largura + 4) * 4 + 3]
    }

    /// Sem escolha, nenhuma linha acesa; com a t1 escolhida, só a linha dela, no texto a 10% (o `--icone-bg` do escuro na
    /// folha dos Gráficos, parte1.css:63; a 7% no claro, :89); com o cinza, as três linhas dele (o fixo "Outros", a t7 e a t8).
    @Test func aLinhaDoPedacoEscolhidoAcende() throws {
        let solta = lista(nil), t1 = lista(1), cinza = lista(6), claro = lista(1, tema: .light)
        for l in [solta, t1, cinza, claro] { try #require(l.altura >= 9 * 48, "as 9 linhas de 48 pt") }
        #expect((0..<9).map { fundo(claro, linha: $0) } == [0, 18, 0, 0, 0, 0, 0, 0, 0])
        #expect((0..<9).map { fundo(solta, linha: $0) } == Array(repeating: 0, count: 9))
        #expect((0..<9).map { fundo(t1, linha: $0) } == [0, 25, 0, 0, 0, 0, 0, 0, 0])
        #expect((0..<9).map { fundo(cinza, linha: $0) } == [0, 0, 25, 0, 0, 0, 0, 25, 25])
    }

    /// Na letra padrão, cada linha tem 48 pt (parte1.css:272); na de acessibilidade, o nome, o % e o valor em três linhas
    /// (:280-285): a linha passa de 3 × 36 pt.
    @Test func linhaDe48PtETresLinhasNaLetraDeAcessibilidade() {
        #expect(lista(nil).altura == 9 * 48)
        let grande = lista(nil, letra: .accessibility5)
        #expect(grande.altura > 9 * (14 + 62 + 2 + 36 + 2 + 36 + 14))
    }
}

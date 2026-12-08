import Testing
import SwiftUI
@testable import Custta
import CusttaNucleo

/* O anel dos Gráficos em Shape (etapa 4, PR 2a, tarefa 2): os traços dos pedaços na conta do mockup (parte1.js:77-80), as
   pontas redondas que montam no pedaço anterior, o aro atrás da ponta, o trilho no entalhe do topo, o último pedaço que
   fecha no topo sem passar dele, o pedaço sozinho como anel inteiro, e o modo de marcas apagadas do laudo: o trilho furado
   pela forma dos pedaços, com o aro nos dois prints (conselho de 08/12). Por pixel, no escuro, a 3x, na caixa de 240 pt. */
@MainActor
struct AnelDosGraficosTests {
    /// Os pedaços de uma obra com um gasto por tópico ("t0", "t1"…), nos valores dados.
    private func pedacos(_ brutos: [Double]) -> [PedacoDoAnel] {
        let gastos: [ValorJSON] = brutos.enumerated().map { i, valor in
            .objeto(["id": .texto("g\(i)"), "valor": .numero(valor), "topico": .texto("t\(i)"), "descricao": .texto(""),
                     "data": .texto("2026-02-01"), "pagamento": .texto("pix")])
        }
        let estado = Estado.de(.objeto(["obras": .lista([.objeto([
            "id": .texto("o"), "nome": .texto("Casa"), "fase": .texto("construcao"), "dataInicio": .texto("2026-01-01"),
            "gastos": .lista(gastos)])])]))
        return pedacosDoAnel(gastoPorTopico(estado.obras[0]))
    }

    /// Os pixels RGBA (pré-multiplicados) do anel numa caixa de 240 pt, no escuro, a 3x, pelo ponto do anel: a fração da
    /// volta (a partir do topo, no sentido do relógio) e o raio, em pontos.
    private func anel(_ brutos: [Double], apagadas: Bool = false) throws -> (Double, Double) -> [Int] {
        let conteudo = AnelDePedacos(pedacos: pedacos(brutos)).frame(width: 240, height: 240)
            .environment(\.marcasApagadas, apagadas)
        let r = ImageRenderer(content: conteudo.environment(\.paleta, Paleta()).environment(\.colorScheme, .dark))
        r.scale = 3
        let imagem = try #require(r.cgImage)
        let (w, h) = (imagem.width, imagem.height)
        #expect(w == 720 && h == 720)
        var rgba = [UInt8](repeating: 0, count: w * h * 4)
        rgba.withUnsafeMutableBytes { bytes in
            CGContext(data: bytes.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)?
                .draw(imagem, in: CGRect(x: 0, y: 0, width: w, height: h))
        }
        let copia = rgba
        return { fracao, raio in
            let angulo = -Double.pi / 2 + 2 * Double.pi * fracao
            let x = Int(((120 + raio * cos(angulo)) * 3).rounded(.down)), y = Int(((120 + raio * sin(angulo)) * 3).rounded(.down))
            return (0..<4).map { Int(copia[(y * w + x) * 4 + $0]) }
        }
    }

    /// A circunferência do meio do traço, para dar as amostras em pontos ao longo do anel.
    private let c = 2 * Double.pi * 100
    /// As cores do anel no escuro (o catálogo) e o pixel esperado de cada camada.
    private let g1 = [0x19, 0x9E, 0x70, 255], g2 = [0x39, 0x87, 0xE5, 255], g3 = [0xD5, 0x51, 0x81, 255]
    /// O aro (#04100C a 54,9%) sobre o g1, e sozinho sobre o vazio (pré-multiplicado).
    private let aroSobreG1 = [13, 80, 57, 255], aroSozinho = [2, 9, 7, 140]
    /// O trilho: o texto do escuro (#EAFFF6) a 14%, sobre o vazio (pré-multiplicado).
    private let trilho = [33, 36, 34, 36]

    private func perto(_ pixel: [Int], _ esperado: [Int]) -> Bool {
        zip(pixel, esperado).allSatisfy { abs($0 - $1) <= 2 }
    }

    @Test func tracosNaContaDoMockup() throws {
        let ponta = 14 / c
        // A ponta de trás de cada pedaço fica meia espessura depois do começo do arco dele, e a da frente, meia espessura
        // depois do fim, embaixo da ponta do seguinte; a do último fecha no topo.
        let tres = tracosDoAnel(arcosDoAnel(pedacos([600, 300, 100]), circunferencia: c))
        #expect(tres.map(\.pedaco) == [0, 1, 2] && tres.allSatisfy { !$0.inteiro })
        let esperados = [(ponta, 0.6), (0.6 + ponta, 0.3), (0.9 + ponta, 0.1 - 2 * ponta)]
        for (traco, (inicio, comprimento)) in zip(tres, esperados) {
            #expect(abs(traco.inicio - inicio) < 1e-12 && abs(traco.comprimento - comprimento) < 1e-12, "\(traco)")
        }
        // O pedaço sozinho é o anel inteiro.
        #expect(tracosDoAnel(arcosDoAnel(pedacos([500]), circunferencia: c))
                == [TracoDoPedaco(pedaco: 0, inicio: 0, comprimento: 1, inteiro: true)])
        // Com um tópico de bruto zero ao lado, o pedaço que sobra ainda é o anel inteiro, sem emenda (spec, "Estados").
        #expect(tracosDoAnel(arcosDoAnel(pedacos([500, 0]), circunferencia: c))
                == [TracoDoPedaco(pedaco: 0, inicio: 0, comprimento: 1, inteiro: true)])
        // O tópico de bruto zero fica sem traço, e o último com arco é quem fecha no topo.
        let zero = tracosDoAnel(arcosDoAnel(pedacos([7, 2, 1, 0]), circunferencia: c))
        try #require(zero.map(\.pedaco) == [0, 1, 2])
        #expect(abs(zero[2].inicio + zero[2].comprimento - (1 - ponta)) < 1e-12)
        // O último no piso (a espessura do traço) é um disco que fecha no topo.
        let pequeno = tracosDoAnel(arcosDoAnel(pedacos([990, 5, 5]), circunferencia: c))
        try #require(pequeno.count == 3)
        #expect(abs(pequeno[2].comprimento) < 1e-12 && abs(pequeno[2].inicio - (1 - ponta)) < 1e-12)
    }

    @Test func pontasQueMontamComOAroAtrasEOTrilhoNoTopo() throws {
        let p = try anel([600, 300, 100])
        // Cada pedaço na cor dele, no meio do traço.
        #expect(perto(p(0.3, 100), g1) && perto(p(0.75, 100), g2) && perto(p(0.95, 100), g3),
                "\(p(0.3, 100)) \(p(0.75, 100)) \(p(0.95, 100))")
        // A ponta redonda do g2 monta no g1: no meio do traço, ela chega 3 pt depois do começo do arco; na borda, ao lado,
        // ainda é o g1, que passa por baixo dela.
        #expect(perto(p(0.6 + 3 / c, 100), g2), "\(p(0.6 + 3 / c, 100))")
        #expect(perto(p(0.6 + 1 / c, 112), g1), "\(p(0.6 + 1 / c, 112))")
        // Atrás da ponta, o aro escurece o g1.
        #expect(perto(p(0.6 - 1.25 / c, 100), aroSobreG1), "\(p(0.6 - 1.25 / c, 100))")
        // No topo, entre a ponta do último e a do primeiro, o entalhe mostra o trilho, nas duas bordas.
        #expect(perto(p(0, 112), trilho) && perto(p(0, 88), trilho), "\(p(0, 112)) \(p(0, 88))")
    }

    @Test func ultimoPedacoNoPisoFechaNoTopoSemPassar() throws {
        // O último no piso é um disco que fecha no topo: 4 pt antes dele, a cor do último; 4 pt depois, a ponta do g1 (no
        // mockup, o disco passaria do topo e cobriria a ponta do g1, parte1.js:80).
        let p = try anel([990, 5, 5])
        #expect(perto(p(1 - 4 / c, 100), g3), "\(p(1 - 4 / c, 100))")
        #expect(perto(p(4 / c, 100), g1), "\(p(4 / c, 100))")
        // O tópico de bruto zero no fim não vira disco no topo: a ponta do g1 fica livre.
        let z = try anel([7, 2, 1, 0])
        #expect(perto(z(14 / c, 100), g1) && perto(z(1 - 4 / c, 100), g3), "\(z(14 / c, 100)) \(z(1 - 4 / c, 100))")
    }

    @Test func pedacoSozinhoEOAnelInteiro() throws {
        // Sem ponta, sem aro e sem entalhe: o anel todo na cor dele, também no topo.
        let p = try anel([500])
        #expect(perto(p(0, 112), g1) && perto(p(0.5, 100), g1) && perto(p(0.25, 88), g1),
                "\(p(0, 112)) \(p(0.5, 100)) \(p(0.25, 88))")
        // E nada fora da espessura do traço (28 pt, de 86 a 114 do centro).
        #expect(p(0.5, 116)[3] == 0 && p(0.5, 84)[3] == 0, "\(p(0.5, 116)) \(p(0.5, 84))")
    }

    @Test func marcasApagadasFuramOTrilhoEDeixamOAro() throws {
        // Sem a tinta dos pedaços, o trilho embaixo deles some (o fundo de cada pedaço é a placa, conselho de 08/12); o aro
        // fica, inteiro; e o entalhe do topo, fora dos pedaços, continua com o trilho, igual ao print normal.
        let p = try anel([600, 300, 100], apagadas: true)
        #expect(p(0.3, 100)[3] == 0 && p(0.96, 100)[3] == 0, "\(p(0.3, 100)) \(p(0.96, 100))")
        #expect(perto(p(0.6 + 14 / c, 100), aroSozinho), "\(p(0.6 + 14 / c, 100))")
        #expect(perto(p(0, 112), trilho), "\(p(0, 112))")
    }
}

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

    /// Os pixels RGBA (pré-multiplicados) do anel numa caixa de 240 pt, no escuro, a 3x; no instante `instante` da entrada,
    /// ou parado.
    private func rgbaDoAnel(_ brutos: [Double], apagadas: Bool = false, instante: Double? = nil) throws -> [UInt8] {
        let conteudo = AnelDePedacos(pedacos: pedacos(brutos), instante: instante).frame(width: 240, height: 240)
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
        return rgba
    }

    /// Os pixels do anel (como o `rgbaDoAnel`) pelo ponto do anel: a fração da volta (a partir do topo, no sentido do
    /// relógio) e o raio, em pontos.
    private func anel(_ brutos: [Double], apagadas: Bool = false, instante: Double? = nil) throws -> (Double, Double) -> [Int] {
        let copia = try rgbaDoAnel(brutos, apagadas: apagadas, instante: instante), w = 720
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

    // MARK: O anel parado (tarefa 3)

    /// Os pixels RGBA (pré-multiplicados) de uma vista, no escuro, a 1x: a largura, a altura e o pixel em (x, y).
    private func pixels(_ conteudo: some View) throws -> (w: Int, h: Int, em: (Int, Int) -> [Int]) {
        let r = ImageRenderer(content: conteudo.environment(\.paleta, Paleta()).environment(\.colorScheme, .dark))
        r.scale = 1
        let imagem = try #require(r.cgImage)
        let (w, h) = (imagem.width, imagem.height)
        var rgba = [UInt8](repeating: 0, count: w * h * 4)
        rgba.withUnsafeMutableBytes { bytes in
            CGContext(data: bytes.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)?
                .draw(imagem, in: CGRect(x: 0, y: 0, width: w, height: h))
        }
        let copia = rgba
        return (w, h, { x, y in (0..<4).map { Int(copia[(y * w + x) * 4 + $0]) } })
    }

    /// A placa do escuro (#04100C a 58%) sobre o vazio, pré-multiplicada.
    private let placa = [2, 9, 7, 148]

    /// O anel parado [600, 300, 100] no miolo de um bloco de `largura` pt, alinhado à esquerda como no `BlocoDeVidro`.
    private func anelParado(_ letra: DynamicTypeSize, largura: Int) throws -> (w: Int, h: Int, em: (Int, Int) -> [Int]) {
        try pixels(AnelParado(pedacos: pedacos([600, 300, 100])).frame(width: CGFloat(largura), alignment: .leading)
            .dynamicTypeSize(letra))
    }

    /// O anel parado tem 240 pt e a placa, 8 pt a mais de cada lado; na letra de acessibilidade, 300. Onde não cabe com 6 pt
    /// de folga de cada lado da placa (375 pt de tela na letra máxima, 307 de miolo no bloco), o maior que cabe: 279, perto
    /// dos 280 do mockup. Fica centrado no bloco (334 pt de miolo no 18 Pro).
    @Test(arguments: [(DynamicTypeSize.large, 334, 256), (.accessibility1, 334, 316), (.accessibility5, 334, 316),
                      (.accessibility5, 307, 295)])
    func anelParadoNoTamanhoDoMockup(_ letra: DynamicTypeSize, _ largura: Int, _ lado: Int) throws {
        let p = try anelParado(letra, largura: largura)
        #expect(p.w == largura && p.h == lado, "\(p.w)×\(p.h)")
        let (cx, cy) = (largura / 2, lado / 2)
        // A placa, um disco centrado no bloco: 2 pt para dentro da borda de cima, ela; no canto da caixa dela, o vazio.
        #expect(perto(p.em(cx, 2), placa), "\(p.em(cx, 2))")
        #expect(p.em(cx - lado / 2 + 3, 3)[3] == 0, "\(p.em(cx - lado / 2 + 3, 3))")
        // O anel na escala da caixa (o lado sem a placa, de 240): o g1 no meio do traço, à direita (raio 100), e a placa
        // 4 pt além da borda de fora do traço (raio 114), na folga de 8 pt entre o anel e a borda dela.
        let escala = Double(lado - 16) / 240
        let traco = Int((100 * escala).rounded()), fora = Int((114 * escala + 4).rounded())
        #expect(perto(p.em(cx + traco, cy), g1), "\(p.em(cx + traco, cy))")
        #expect(perto(p.em(cx + fora, cy), placa), "\(p.em(cx + fora, cy))")
    }

    /// O meio só na letra fora da de acessibilidade: no furo do anel, o texto muda pixels da placa; na de acessibilidade, o
    /// furo é só placa (a leitura vem embaixo, na tarefa 5).
    @Test(arguments: [(DynamicTypeSize.large, true), (.xxxLarge, true), (.accessibility1, false), (.accessibility5, false)])
    func meioSoForaDaLetraDeAcessibilidade(_ letra: DynamicTypeSize, _ comMeio: Bool) throws {
        let p = try anelParado(letra, largura: 334)
        let (cx, cy) = (p.w / 2, p.h / 2), furo = (p.h - 16) * 80 / 240
        var tinta = 0
        for y in (cy - furo)...(cy + furo) {
            for x in (cx - furo)...(cx + furo) where (x - cx) * (x - cx) + (y - cy) * (y - cy) <= furo * furo {
                if !perto(p.em(x, y), placa) { tinta += 1 }
            }
        }
        #expect(comMeio ? tinta > 200 : tinta == 0, "\(tinta) pixels fora da placa no furo")
    }

    /// O total curto do meio não parte na vírgula: no "R$ 1,38 mi", ela é a decimal do "mi", e não a dos centavos; abaixo de
    /// mil, os centavos ficam no tamanho do número, como no mockup (parte1.js:386).
    @Test func totalCurtoNaoTomaAVirgulaPorCentavos() throws {
        for (texto, sinal, resto) in [("R$ 842 mil", "", "842 mil"), ("R$ 1,38 mi", "", "1,38 mi"), ("R$\u{00A0}500,00", "", "500,00"),
                                      ("-R$ 2 mi", "-", "2 mi")] {
            let partes = try #require(partesDoTotalCurto(texto))
            #expect(partes.sinal == sinal && partes.resto == resto, "\(texto): \(partes)")
        }
        #expect(partesDoTotalCurto(meioDoAnel(total: 1_380_000, topicos: 2).valor)?.resto == "1,38 mi")
        #expect(partesDoTotalCurto("—") == nil)
    }

    // MARK: A entrada (tarefa 4)

    /// A tira da entrada no mockup (parte1.html, quadro "graf-tira"), lida no Chromium com a animação parada em cada
    /// instante (em segundos): o giro de cada um dos 7 pedaços (0 no topo, 1 no lugar, pelo ângulo do grupo entre -90° e o
    /// `--rot` dele) e a opacidade.
    private let tiraDoMockup: [(t: Double, giro: [Double], opacidade: [Double])] = [
        (0.00, [0.0000, 0.0000, 0.0000, 0.0000, 0.0000, 0.0000, 0.0000],
               [0.0000, 0.0000, 0.0000, 0.0000, 0.0000, 0.0000, 0.0000]),
        (0.25, [0.3202, 0.1986, 0.0689, 0.0000, 0.0000, 0.0000, 0.0000],
               [0.9555, 0.6846, 0.2603, 0.0000, 0.0000, 0.0000, 0.0000]),
        (0.50, [0.5907, 0.4883, 0.3781, 0.2603, 0.1348, 0.0000, 0.0000],
               [1.0000, 1.0000, 1.0000, 0.8438, 0.4883, 0.0000, 0.0000]),
        (0.75, [0.8080, 0.7282, 0.6388, 0.5405, 0.4342, 0.3202, 0.1986],
               [1.0000, 1.0000, 1.0000, 1.0000, 1.0000, 0.9555, 0.6846]),
        (1.00, [0.9555, 0.9065, 0.8438, 0.7694, 0.6846, 0.5907, 0.4883],
               [1.0000, 1.0000, 1.0000, 1.0000, 1.0000, 1.0000, 1.0000]),
        (1.30, [1.0000, 1.0000, 0.9880, 0.9555, 0.9065, 0.8438, 0.7694],
               [1.0000, 1.0000, 1.0000, 1.0000, 1.0000, 1.0000, 1.0000]),
        (1.60, [1.0000, 1.0000, 1.0000, 1.0000, 1.0000, 0.9880, 0.9555],
               [1.0000, 1.0000, 1.0000, 1.0000, 1.0000, 1.0000, 1.0000]),
        (2.00, [1.0000, 1.0000, 1.0000, 1.0000, 1.0000, 1.0000, 1.0000],
               [1.0000, 1.0000, 1.0000, 1.0000, 1.0000, 1.0000, 1.0000]),
        (2.60, [1.0000, 1.0000, 1.0000, 1.0000, 1.0000, 1.0000, 1.0000],
               [1.0000, 1.0000, 1.0000, 1.0000, 1.0000, 1.0000, 1.0000]),
    ]

    /// Cada pedaço gira e aparece como na tira do mockup, nos 9 instantes: 1,2 s na curva (0, 0, .58, 1), 0,1 s depois do
    /// anterior, com a opacidade só no 1º quarto; antes da vez dele, no topo e apagado. Com 7 pedaços, acaba em 1,8 s.
    @Test func entradaGiraComoATiraDoMockup() {
        for quadro in tiraDoMockup {
            for i in 0..<7 {
                #expect(abs(EntradaDoAnel.giro(i, em: quadro.t) - quadro.giro[i]) < 1e-3, "giro do pedaço \(i) em \(quadro.t) s")
                #expect(abs(EntradaDoAnel.opacidade(i, em: quadro.t) - quadro.opacidade[i]) < 1e-3,
                        "opacidade do pedaço \(i) em \(quadro.t) s")
            }
        }
        #expect(abs(EntradaDoAnel.fim(7) - 1.8) < 1e-9)
    }

    /// Quantos bytes diferem entre dois desenhos.
    private func diferentes(_ a: [UInt8], _ b: [UInt8]) -> Int { zip(a, b).filter { $0 != $1 }.count + abs(a.count - b.count) }

    /// A entrada começa só com o trilho (todo pedaço apagado no topo) e acaba no anel parado, pixel a pixel. O anel inteiro
    /// (um pedaço só) aparece pronto, como no mockup, que não gira o círculo.
    @Test func entradaComecaNoTrilhoEAcabaNoAnelParado() throws {
        let brutos = [600.0, 300, 100]
        #expect(try diferentes(rgbaDoAnel(brutos, instante: EntradaDoAnel.fim(3)), rgbaDoAnel(brutos)) == 0)
        #expect(try diferentes(rgbaDoAnel(brutos, instante: 0), rgbaDoAnel([])) == 0)
        #expect(try diferentes(rgbaDoAnel([1000], instante: 0), rgbaDoAnel([1000])) == 0)
    }

    /// O pedaço sai do topo e gira no sentido do relógio até o lugar dele, por cima do anterior. Com [500, 500], em 0,7 s
    /// o 2º pedaço (que começou 0,1 s depois) fez 68,5% do giro: o meio dele está a 68,5% do começo dele no anel parado,
    /// mais meio comprimento; em 90% da volta, onde ele assenta, ainda só há trilho.
    @Test func pedacoGiraDoTopoNoSentidoDoRelogio() throws {
        let ponta = 14 / c, comprimento = 0.5 - 2 * ponta
        let giro = EntradaDoAnel.giro(1, em: 0.7)
        #expect(abs(giro - 0.6846) < 1e-3)
        let emEntrada = try anel([500, 500], instante: 0.7), parado = try anel([500, 500])
        #expect(perto(emEntrada((0.5 + ponta) * giro + comprimento / 2, 100), g2))
        #expect(perto(emEntrada(0.9, 100), trilho))
        #expect(perto(parado(0.9, 100), g2))
    }

    /// Na subida da opacidade, o pedaço aparece inteiro, com o aro escondido atrás da ponta como no anel parado (o grupo do
    /// mockup, com a opacidade no conjunto): em 0,09 s, o 1º pedaço está a ~45% e o 2º ainda não apareceu, e o pixel no
    /// centro da ponta de trás, em cima do aro, é o do meio do pedaço.
    @Test func pedacoSobeAOpacidadeInteiro() throws {
        let t = 0.09, inicio = 14 / c * EntradaDoAnel.giro(0, em: t)
        let emEntrada = try anel([500, 500], instante: t)
        let meio = emEntrada(inicio + 0.25, 100), ponta = emEntrada(inicio, 100)
        #expect(!perto(meio, trilho) && !perto(meio, g1), "o pedaço a meia opacidade: \(meio)")
        #expect(perto(ponta, meio), "a ponta \(ponta) e o meio \(meio)")
    }

    /// O anel parado roda a entrada pelo instante em que ela começou: logo no começo, no meio do 1º pedaço, só o trilho na
    /// placa. Sem a entrada, ou com Reduzir movimento, Pouca Energia ou calor, o anel aparece pronto (o `animaFundo`).
    @Test(arguments: [(OpcoesDoAparelho(), true), (OpcoesDoAparelho(reduzirMovimento: true), false),
                      (OpcoesDoAparelho(poucaEnergia: true), false), (OpcoesDoAparelho(calor: true), false)])
    func anelParadoRodaAEntradaComOFundoAndando(_ opcoes: OpcoesDoAparelho, _ roda: Bool) throws {
        func g1Em30PorCento(_ entrada: Date?) throws -> Bool {
            let quadro = try pixels(AnelParado(pedacos: pedacos([600, 300, 100]), entrada: .constant(entrada))
                .frame(width: 334, alignment: .leading).environment(\.opcoes, opcoes))
            let angulo = 2 * Double.pi * 0.3
            return perto(quadro.em(Int(167 + 100 * sin(angulo)), Int(128 - 100 * cos(angulo))), g1)
        }
        #expect(try g1Em30PorCento(.now) == !roda)
        #expect(try g1Em30PorCento(nil))
    }
}

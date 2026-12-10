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

    /// Os pixels RGBA (pré-multiplicados) do anel numa caixa de 240 pt, no escuro (ou no `tema`), a 3x; no instante
    /// `instante` da entrada, ou parado; com o pedaço `escolhido` pelo toque, ou sem.
    private func rgbaDoAnel(_ brutos: [Double], apagadas: Bool = false, instante: Double? = nil, escolhido: Int? = nil,
                            tema: ColorScheme = .dark) throws -> [UInt8] {
        let conteudo = AnelDePedacos(pedacos: pedacos(brutos), instante: instante, escolhido: escolhido)
            .frame(width: 240, height: 240).environment(\.marcasApagadas, apagadas)
        let r = ImageRenderer(content: conteudo.environment(\.paleta, Paleta()).environment(\.colorScheme, tema))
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
    private func anel(_ brutos: [Double], apagadas: Bool = false, instante: Double? = nil, escolhido: Int? = nil,
                      tema: ColorScheme = .dark) throws -> (Double, Double) -> [Int] {
        let copia = try rgbaDoAnel(brutos, apagadas: apagadas, instante: instante, escolhido: escolhido, tema: tema), w = 720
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

    /// O anel parado de oito pedaços com o 2º escolhido, a 3x, no escuro, na letra dada: os bytes RGBA (pré-multiplicados),
    /// a largura e a altura.
    private func meioComEscolhido(_ nome: String, _ letra: DynamicTypeSize) throws -> (rgba: [UInt8], w: Int, h: Int) {
        let p = pedacos([400_000, 200_000, 100_000, 90_000, 80_000, 70_000, 30_000, 30_000])
        let conteudo = AnelParado(pedacos: p, topicos: ["t1": Topico(id: "t1", nome: nome, icone: "caixa")], escolhido: .constant(1))
            .frame(width: 334, alignment: .leading).environment(\.dynamicTypeSize, letra)
        let r = ImageRenderer(content: conteudo.environment(\.paleta, Paleta()).environment(\.colorScheme, .dark))
        r.scale = 3
        let imagem = try #require(r.cgImage)
        let (w, h) = (imagem.width, imagem.height)
        var rgba = [UInt8](repeating: 0, count: w * h * 4)
        rgba.withUnsafeMutableBytes { bytes in
            CGContext(data: bytes.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)?
                .draw(imagem, in: CGRect(x: 0, y: 0, width: w, height: h))
        }
        return (rgba, w, h)
    }

    /// O nome do pedaço escolhido fica no furo, de L a xxxL, até o de 80 letras (o limite do nome próprio) e o "Aluguel de
    /// máquina" (tópico padrão): numa linha, com reticências, como o `.cr` do mockup (parte1.css:247). Contra o mesmo anel com
    /// o nome "Ab", nenhum pixel muda (mais de 24 num canal) a 83 pt ou mais do centro, onde começa o traço do escolhido (34
    /// pt). O que muda é o próprio nome e o que ele empurra; com o "Ver gastos", a pilha mais alta põe o nome mais longe do
    /// centro.
    @Test(arguments: [DynamicTypeSize.large, .xLarge, .xxLarge, .xxxLarge])
    func nomeDoEscolhidoFicaNoFuro(_ letra: DynamicTypeSize) throws {
        let longo = "Instalações elétricas e hidráulicas do térreo, do primeiro andar, da edícula e da área gourmet"
        let base = try meioComEscolhido("Ab", letra)
        for nome in ["Estrutura", "Aluguel de máquina", "Instalações elétricas e hidráulicas", String(longo.prefix(80))] {
            let d = try meioComEscolhido(nome, letra)
            try #require(d.w == base.w && d.h == base.h, "\(nome.count) letras: \(d.w)×\(d.h), com \"Ab\" \(base.w)×\(base.h)")
            let (cx, cy) = (Double(d.w) / 2, Double(d.h) / 2)
            var foraDoFuro = 0
            for y in 0..<d.h {
                for x in 0..<d.w {
                    let k = (y * d.w + x) * 4
                    let muda = max(abs(Int(d.rgba[k]) - Int(base.rgba[k])), abs(Int(d.rgba[k + 1]) - Int(base.rgba[k + 1])),
                                   abs(Int(d.rgba[k + 2]) - Int(base.rgba[k + 2])))
                    guard muda > 24 else { continue }
                    let dx = Double(x) + 0.5 - cx, dy = Double(y) + 0.5 - cy
                    if (dx * dx + dy * dy).squareRoot() / 3 >= 83 { foraDoFuro += 1 }
                }
            }
            #expect(foraDoFuro == 0, "\(nome.count) letras: \(foraDoFuro) pixels do meio a 83 pt ou mais do centro")
        }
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

    /// Na entrada, o aro gira com o pedaço, como o grupo do mockup: com [500, 500], em 0,7 s, a ponta de trás do 2º pedaço
    /// está em 68,5% do lugar dela, e 15,25 pt atrás do centro dela (entre os 14 da ponta e os 16,5 do aro) fica o crescente
    /// do aro sobre o g1. Com o aro parado no lugar final, ali fica o g1.
    @Test func aroGiraComOPedacoNaEntrada() throws {
        let ponta = 14 / c, emEntrada = try anel([500, 500], instante: 0.7)
        let tras = (0.5 + ponta) * EntradaDoAnel.giro(1, em: 0.7) - 15.25 / c
        #expect(perto(emEntrada(tras, 100), aroSobreG1), "o aro atrás da ponta do 2º pedaço: \(emEntrada(tras, 100))")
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

    // MARK: O toque C (tarefa 5)

    /// Uma obra de 8 tópicos: 6 pedaços com cor e o "Outros" com os 2 menores, como a Casa Alphaville (14 tópicos).
    private let oito: [Double] = [400, 200, 100, 90, 80, 70, 30, 30]

    /// O meio do arco de cada pedaço, em fração da volta.
    private func meios(_ brutos: [Double]) -> [Double] {
        arcosDoAnel(pedacos(brutos), circunferencia: c).map { ($0.inicio + $0.fim) / 2 }
    }

    /// As cores dos 7 pedaços no catálogo (os `--cor` do mockup), no escuro e no claro.
    private let cheios: [ColorScheme: [[Int]]] = [
        .dark: [[0x19, 0x9E, 0x70], [0x39, 0x87, 0xE5], [0xD5, 0x51, 0x81], [0x90, 0x85, 0xE9], [0xD9, 0x59, 0x26], [0x14, 0xA3, 0xC7],
                [0x8F, 0xA8, 0x9C]],
        .light: [[0x10, 0x97, 0x6A], [0x2A, 0x78, 0xD6], [0xD1, 0x4F, 0x86], [0x62, 0x50, 0xD6], [0xDC, 0x5A, 0x1E], [0x0C, 0x86, 0xA4],
                 [0x5E, 0x7A, 0x6E]],
    ]

    /// Os pedaços com o 2º escolhido no mockup (parte1.html, quadro "graf-anel-toque", a Estrutura escolhida), lidos no
    /// Chromium: o `stroke` computado de cada `.seg`, no escuro e, depois da transição de 0,2 s, no claro. Os outros apagam
    /// pela cor: 26% da cor deles e 74% do `AnelApagado` (`color-mix(in srgb, …)`, parte1.css:268). Nil no escolhido.
    private let apagadosDoMockup: [ColorScheme: [[Int]?]] = [
        .dark: [[20, 77, 59], nil, [69, 57, 63], [51, 71, 90], [70, 59, 39], [19, 79, 81], [50, 80, 70]],
        .light: [[167, 212, 196], nil, [217, 194, 203], [188, 194, 224], [220, 197, 176], [166, 208, 211], [187, 205, 197]],
    ]

    /// Com um pedaço escolhido, ele fica na cor dele e os outros apagam pela cor, como no mockup; sem escolha, todos na cor.
    @Test(arguments: [ColorScheme.dark, .light])
    func escolhidoNaCorEOsOutrosApagadosPelaCor(_ tema: ColorScheme) throws {
        let meio = meios(oito), escolhido = try anel(oito, escolhido: 1, tema: tema), solto = try anel(oito, tema: tema)
        for (i, apagado) in try #require(apagadosDoMockup[tema]).enumerated() {
            let cheio = try #require(cheios[tema])[i]
            #expect(perto(escolhido(meio[i], 100), (apagado ?? cheio) + [255]), "pedaço \(i): \(escolhido(meio[i], 100))")
            #expect(perto(solto(meio[i], 100), cheio + [255]), "pedaço \(i), solto: \(solto(meio[i], 100))")
        }
    }

    /// O escolhido engrossa 3 pt de cada lado (34 pt, parte1.js:82), com o aro (19,5 pt, parte1.css:269), e vem à frente
    /// dos outros com o aro: a ponta da frente dele cobre a de trás do seguinte.
    @Test func escolhidoEngrossaComOAroEVemAFrente() throws {
        let arcos = arcosDoAnel(pedacos(oito), circunferencia: c), meio = meios(oito)
        let escolhido = try anel(oito, escolhido: 1), solto = try anel(oito)
        // A 1,5 pt além das bordas do traço de 28 (de 86 a 114 do centro): o escolhido; fora dele, o vazio.
        for raio in [115.5, 84.5] {
            #expect(perto(escolhido(meio[1], raio), g2), "escolhido a \(raio): \(escolhido(meio[1], raio))")
            #expect(solto(meio[1], raio)[3] == 0, "solto a \(raio): \(solto(meio[1], raio))")
            #expect(escolhido(meio[0], raio)[3] == 0, "o apagado segue com 28, a \(raio): \(escolhido(meio[0], raio))")
        }
        // A 10 pt do fim do arco dele, a ponta da frente: sem vir à frente, a ponta de trás do seguinte a cobriria.
        let frente = arcos[1].fim + 10 / c
        #expect(perto(escolhido(frente, 100), g2), "à frente do seguinte: \(escolhido(frente, 100))")
        #expect(!perto(solto(frente, 100), g2), "solto, o seguinte por cima: \(solto(frente, 100))")
        // A 4 pt antes do começo do arco dele, o aro maior: o crescente sobre o g1 apagado. Solto, o aro de 16,5 não chega.
        let tras = arcos[1].inicio - 4 / c, aroSobreG1Apagado = [11, 44, 33, 255]
        #expect(perto(escolhido(tras, 100), aroSobreG1Apagado), "o aro de 19,5: \(escolhido(tras, 100))")
        #expect(perto(solto(tras, 100), g1), "solto: \(solto(tras, 100))")
    }

    /// A faixa de toque tem 44 pt no raio em volta do meio do traço (spec, "Anel"; de 78 a 122 do centro na caixa de 240, com
    /// o traço de 86 a 114), na escala da caixa, e não só a espessura do traço; o pedaço é o do ângulo (o núcleo). Fora da
    /// faixa (o furo, onde fica o "Ver gastos", e a borda da placa), nenhum.
    @Test(arguments: [(256.0, 1.0), (316.0, 1.25)])
    func faixaDeToqueDe44PtNoRaio(_ lado: Double, _ escala: Double) {
        let arcos = arcosDoAnel(pedacos(oito), circunferencia: c), meio = meios(oito)
        func toque(_ fracao: Double, _ raio: Double) -> Int? {
            let angulo = 2 * Double.pi * fracao
            return pedacoSobODedo(CGPoint(x: lado / 2 + raio * escala * sin(angulo), y: lado / 2 - raio * escala * cos(angulo)),
                                  lado: lado, arcos: arcos)
        }
        for raio in [78.5, 86, 100, 114, 121.5] {
            #expect(toque(meio[1], raio) == 1, "a \(raio)")
            #expect(toque(meio[6], raio) == 6, "o Outros a \(raio)")
        }
        for raio in [0.0, 60, 77, 123] { #expect(toque(meio[1], raio) == nil, "a \(raio)") }
    }

    /// Na placa menor que a do mockup (o anel abaixo dos 240 pt), a faixa não encolhe com ele: continua com 44 pt no raio, 22
    /// de cada lado do meio do traço.
    @Test func faixaDeToqueNaoEncolheNaPlacaMenor() {
        let lado = 216.0, escala = (lado - 16) / 240, arcos = arcosDoAnel(pedacos(oito), circunferencia: c)
        let angulo = 2 * Double.pi * meios(oito)[1]
        func toque(_ distancia: Double) -> Int? {
            let raio = 100 * escala + distancia
            return pedacoSobODedo(CGPoint(x: lado / 2 + raio * sin(angulo), y: lado / 2 - raio * cos(angulo)), lado: lado,
                                  arcos: arcos)
        }
        for d in [-21.5, 21.5] { #expect(toque(d) == 1, "a \(d) pt do meio do traço") }
        for d in [-22.5, 22.5] { #expect(toque(d) == nil, "a \(d) pt do meio do traço") }
    }

    /// O toque anima como o mockup (0,2 s, ease-out, parte1.css:262); com Reduzir movimento, só engrossa e apaga, sem animar
    /// (spec, "Reduzir movimento"). A Pouca Energia e o calor não param o toque: são 0,2 s de cor e espessura, não o fundo.
    @Test func toqueAnimaComoOMockupSalvoComReduzirMovimento() {
        #expect(animacaoDoToque(OpcoesDoAparelho()) == .easeOut(duration: 0.2))
        #expect(animacaoDoToque(OpcoesDoAparelho(poucaEnergia: true)) == .easeOut(duration: 0.2))
        #expect(animacaoDoToque(OpcoesDoAparelho(calor: true)) == .easeOut(duration: 0.2))
        #expect(animacaoDoToque(OpcoesDoAparelho(reduzirMovimento: true)) == nil)
    }

    /// O meio do anel na tela: sem escolha, o total; com um pedaço escolhido, o dele (nome, valor sem centavos, "% da obra" e
    /// "Ver gastos"), o "Outros" sem o "Ver gastos"; um escolhido que não existe mais (dado novo), o total.
    @Test func meioDoAnelComEsemEscolha() {
        let p = pedacos(oito), total = meioDoAnel(total: 1000, topicos: 8)
        #expect(meioDoAnelNaTela(p, topicos: [:], escolhido: nil) == total)
        #expect(meioDoAnelNaTela(p, topicos: [:], escolhido: 1) == meioDoAnel(pedaco: p[1], nome: "t1", total: 1000))
        #expect(meioDoAnelNaTela(p, topicos: [:], escolhido: 1).verGastos)
        let outros = meioDoAnelNaTela(p, topicos: [:], escolhido: 6)
        #expect(outros.rotulo == "Outros · 2 tópicos" && !outros.verGastos, "\(outros)")
        #expect(meioDoAnelNaTela(p, topicos: [:], escolhido: 7) == total)
        // O tópico de R$ 0 fica sem pedaço no anel (núcleo, `temPedaco`): escolhido, conta como nenhum.
        let comZero = pedacos([500, 0])
        #expect(meioDoAnelNaTela(comZero, topicos: [:], escolhido: 1) == meioDoAnel(total: 500, topicos: 2))
    }

    /// No modo de marcas apagadas, o trilho fura na forma de cada pedaço como ele está, também a do escolhido, mais grossa.
    /// Com o último escolhido, a ponta da frente dele entra no entalhe das 12 h: a 15,5 pt do centro dela (entre os 14 da
    /// ponta e os 17 do escolhido) e a 19,6 do centro da ponta do primeiro (fora do aro dele, de 16,5), sem marcas, o vazio;
    /// solto, o trilho.
    @Test func marcasApagadasFuramNaEspessuraDoEscolhido() throws {
        let (fracao, raio) = (0.996218, 109.61)
        #expect(try anel(oito, apagadas: true, escolhido: 6)(fracao, raio)[3] == 0)
        #expect(perto(try anel(oito, apagadas: true)(fracao, raio), trilho))
    }

    /// O escolhido sem traço (o tópico de R$ 0, ou o que sumiu com dado novo) não apaga os outros: o anel fica como solto.
    @Test func escolhidoSemTracoNaoApagaOsOutros() throws {
        #expect(diferentes(try rgbaDoAnel([500, 0], escolhido: 1), try rgbaDoAnel([500, 0])) == 0)
        #expect(diferentes(try rgbaDoAnel(oito, escolhido: 7), try rgbaDoAnel(oito)) == 0)
    }
}

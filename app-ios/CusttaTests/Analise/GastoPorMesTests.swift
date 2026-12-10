import Testing
import SwiftUI
@testable import Custta
import CusttaNucleo

/* O gasto por mês (etapa 4, PR 2b, tarefa 3): a conta das barras do mockup (parte1.js:179-189), a forma de topo redondo, o
   estado de cada barra e o desenho por camada, medido por pixel, no escuro, a 1x; e os números curtos de baixo, numa linha
   na coluna deles. Também o que o mockup fixa e a tela não mede: o contorno tracejado, o passo da hachura, a linha da base
   sob as barras, o número curto no mono e na cor do texto, as três colunas dos números com o fio em cima, e as amostras e
   a largura da legenda. */
@MainActor
struct GastoPorMesTests {
    /// 12 meses no miolo de 254 × 153 pt (o 18 Pro na letra padrão), com o topo de R$ 120 mil: a coluna tem 254/12 pt e a
    /// barra 62% dela, centrada; a de R$ 60 mil tem metade da altura; a zerada é o traço de 2 pt na base; a que passa do
    /// topo para no alto do miolo.
    @Test func colunasNaContaDoMockup() {
        let c = ColunasDoMes(largura: 254, altura: 153, meses: 12, topo: 120_000)
        #expect(abs(c.coluna - 254.0 / 12) < 1e-9 && abs(c.barra - 254.0 / 12 * 0.62) < 1e-9)
        let r = c.retangulo(0, valor: 60_000)
        #expect(abs(r.midX - 254.0 / 24) < 1e-9 && abs(r.height - 76.5) < 1e-9 && abs(r.maxY - 153) < 1e-9)
        let zero = c.retangulo(3, valor: 0)
        #expect(abs(zero.midX - c.coluna * 3.5) < 1e-9 && zero.minY == 151 && zero.height == 2 && zero.width == c.barra)
        #expect(c.retangulo(4, valor: 999_999).minY == 0)
    }

    /// Com poucos meses, a barra para em 26 pt (parte1.js:179).
    @Test func barraParaEm26() {
        #expect(ColunasDoMes(largura: 254, altura: 153, meses: 3, topo: 1).barra == 26)
    }

    /// O canto de cima é uma curva de até 4 pt, que nunca passa da metade da barra nem da altura dela: a forma fica no
    /// retângulo da barra, e o canto de cima à esquerda fica de fora. A curva do canto de raio r passa onde √x + √y = √r, a
    /// contar do canto: o ponto a 0,9 pt dos dois lados fica de fora com 4 pt (e dentro com 3), e o a 1,21 pt fica dentro
    /// (e de fora com 6).
    @Test func formaComCantoDeAte4() {
        let alta = FormaDasBarras(barras: [CGRect(x: 0, y: 0, width: 20, height: 40)]).path(in: .zero)
        #expect(alta.boundingRect == CGRect(x: 0, y: 0, width: 20, height: 40))
        #expect(!alta.contains(CGPoint(x: 0.5, y: 0.5)) && alta.contains(CGPoint(x: 10, y: 0.5))
                && alta.contains(CGPoint(x: 0.5, y: 4.5)))
        #expect(!alta.contains(CGPoint(x: 0.9, y: 0.9)) && alta.contains(CGPoint(x: 1.21, y: 1.21)), "o canto de 4 pt")
        // O espelho, no canto de cima à direita.
        #expect(!alta.contains(CGPoint(x: 19.1, y: 0.9)) && alta.contains(CGPoint(x: 18.79, y: 1.21)), "o canto da direita")
        let baixa = FormaDasBarras(barras: [CGRect(x: 0, y: 37, width: 20, height: 3)]).path(in: .zero)
        #expect(baixa.boundingRect == CGRect(x: 0, y: 37, width: 20, height: 3))
        // A barra de 6 pt (24 meses numa tela estreita): o canto para nos 3 pt, a metade dela, e o ponto a 0,9 pt fica dentro.
        let estreita = FormaDasBarras(barras: [CGRect(x: 0, y: 0, width: 6, height: 40)]).path(in: .zero)
        #expect(estreita.boundingRect == CGRect(x: 0, y: 0, width: 6, height: 40))
        #expect(estreita.contains(CGPoint(x: 0.9, y: 0.9)) && !estreita.contains(CGPoint(x: 0.5, y: 0.5)), "o canto na barra estreita")
    }

    /// De janeiro a junho de 2026, com o mês de referência em março: o mês zerado é o traço, mesmo a vencer; depois de março,
    /// a vencer; março é pago (spec `:218`).
    @Test func estadoDeCadaBarra() {
        #expect(serie.map { estadoDaBarra($0, referencia: "2026-03") } == [.paga, .zerada, .paga, .aVencer, .zerada, .aVencer])
    }

    /// O desenho por camada, no escuro, numa caixa de 240 × 100 pt (6 colunas de 40, barras de 24,8): a paga na cor da
    /// barra; a acesa (março) no verde do destaque; a zerada, só o traço de 2 pt na base; a a vencer hachurada, com pixels da
    /// barra e vazios na mesma linha; a linha da base, na cor do eixo, entre as barras.
    @Test func barrasPorCamada() throws {
        let p = try pixels(BarrasDoMes(serie: serie, referencia: "2026-03", topo: 100, aceso: 2).frame(width: 240, height: 100))
        let barra = [94, 102, 98, 102], destaque = [58, 209, 126, 255]
        #expect(perto(p.em(20, 50), barra), "a paga: \(p.em(20, 50))")
        #expect(perto(p.em(100, 50), destaque), "a acesa: \(p.em(100, 50))")
        for x in [60, 180] {
            #expect(p.em(x, 50)[3] == 0 && p.em(x, 99)[3] > 60, "a zerada em \(x): \(p.em(x, 50)), \(p.em(x, 99))")
        }
        let linha = (130...150).map { p.em($0, 50)[3] }
        #expect(linha.contains { $0 > 40 } && linha.contains { $0 <= 20 }, "a hachura: \(linha)")
        #expect((40...90).contains(p.em(2, 99)[3]), "a linha da base: \(p.em(2, 99))")
        // O aceso zerado (fevereiro) fica no traço cinza, como no mockup (parte1.js:197), e março volta ao cinza.
        let zerado = try pixels(BarrasDoMes(serie: serie, referencia: "2026-03", topo: 100, aceso: 1).frame(width: 240, height: 100))
        #expect(perto(zerado.em(60, 98), barra), "o aceso zerado: \(zerado.em(60, 98))")
        #expect(perto(zerado.em(100, 50), barra), "março sem o aceso: \(zerado.em(100, 50))")
        // O aceso a vencer (abril, de 127,6 a 152,4 pt) guarda a hachura e ganha o contorno tracejado no verde (parte1.js:197):
        // na coluna do contorno da esquerda há pixels do destaque, e no miolo, só a hachura. Sem ele aceso, o contorno é cinza.
        let aVencer = try pixels(BarrasDoMes(serie: serie, referencia: "2026-03", topo: 100, aceso: 3).frame(width: 240, height: 100))
        let noContorno = { (em: (Int, Int) -> [Int]) in (10...90).contains { self.perto(em(127, $0), destaque) } }
        #expect(noContorno(aVencer.em) && !noContorno(p.em), "o contorno verde só no aceso a vencer")
        let miolo = (131...149).map { aVencer.em($0, 50) }
        #expect(!miolo.contains { perto($0, destaque) } && miolo.contains { $0[3] > 40 } && miolo.contains { $0[3] <= 20 },
                "a hachura do aceso a vencer: \(miolo)")
        #expect(perto(aVencer.em(100, 50), barra), "março sem o aceso: \(aVencer.em(100, 50))")
    }

    /// Os números curtos do resumo, na coluna de um terço do bloco, em toda letra fora das de acessibilidade (nelas, vão um
    /// embaixo do outro, na largura toda), num iPhone de 402 e num de 375 pt: o bloco tem a tela menos os 16 pt da borda e
    /// o recuo da grade de cada lado, e as três colunas, 8 pt entre elas. O que não cabe encolhe por inteiro, sem cortar nem
    /// partir: fica na coluna, com a altura do tamanho natural vezes o que encolheu, e sem chegar ao piso de 11 pt. Do
    /// "R$ 777 mil" ao de 11 letras.
    @Test(arguments: [402.0, 375.0]) func numeroCurtoNumaLinhaNaColuna(tela: Double) {
        let coluna: CGFloat = (CGFloat(tela) - 32 - 2 * Grade.recuo - 16) / 3
        var encolhidos = 0
        for letra in DynamicTypeSize.allCases where !letra.isAccessibilitySize {
            let tamanho = TamanhoDoNumero.linha.medidas(corpo: corpoDoTexto(letra)).numero
            for texto in ["R$ 777 mil", "R$ 1,38 mi", "R$ 123,5 mi"] {
                let numero = NumeroCurto(texto: texto).dynamicTypeSize(letra)
                let natural = UIHostingController(rootView: numero.fixedSize()).sizeThatFits(in: CGSize(width: 10_000, height: 10_000))
                let naColuna = UIHostingController(rootView: numero).sizeThatFits(in: CGSize(width: coluna, height: 10_000))
                let fator = min(1, coluna / natural.width)
                let onde = "\(texto), \(letra), tela de \(Int(tela)): \(naColuna) na coluna de \(coluna), \(natural) ao natural"
                let cabe = naColuna.width <= coluna + 0.5 && fator >= 11 / tamanho
                #expect(cabe, "cabe sem chegar ao piso: \(onde)")
                let encolhe = abs(naColuna.height - natural.height * fator) <= 1.5
                #expect(encolhe, "encolhe por inteiro, sem cortar nem partir: \(onde)")
                if fator < 0.9 { encolhidos += 1 }
            }
        }
        #expect(encolhidos > 0, "ao menos um número encolhe mais de 10%: sem isso, o teste não prova o encolher")
    }

    /// Sem largura para o número, ele para nos 11 pt do `.cabe` do mockup (parte1.js:399-404): fica com a altura do mesmo
    /// texto em 11 pt, e não menos.
    @Test func numeroCurtoParaEm11Pt() {
        let texto = "R$ 123,5 mi"
        let apertado = UIHostingController(rootView: NumeroCurto(texto: texto)).sizeThatFits(in: CGSize(width: 30, height: 10_000))
        let em11 = UIHostingController(rootView: Text(texto).font(.system(size: 11, weight: .semibold, design: .monospaced)).fixedSize())
            .sizeThatFits(in: CGSize(width: 10_000, height: 10_000))
        let noPiso = abs(apertado.height - em11.height) < 1
        #expect(noPiso, "\(apertado) contra \(em11)")
    }

    /// O contorno do a vencer vai tracejado, 3 pt de traço e 2 de vão (o `stroke-dasharray` do mockup, parte1.js:197): na
    /// coluna do contorno da esquerda de abril (127), a tinta cheia volta a cada 5 pt, e não numa faixa só. A hachura tem uma
    /// listra a cada 5 pt de través (parte1.js:196), 7,07 na horizontal: 3 ou mais por linha nos 22 pt de dentro da
    /// barra. A linha da base fica sob as barras (no mockup, vem antes delas, parte1.js:198): embaixo da acesa, opaca, só o
    /// verde.
    @Test func contornoTracejadoHachuraELinhaSobAsBarras() throws {
        let p = try pixels(BarrasDoMes(serie: serie, referencia: "2026-03", topo: 100, aceso: 2).frame(width: 240, height: 100))
        let contorno = (10...90).map { p.em(127, $0)[3] }
        #expect(faixas(contorno.map { $0 >= 90 }) >= 8, "o contorno de abril: \(contorno)")
        for y in [30, 50, 70] {
            let linha = (129...150).map { p.em($0, y)[3] }
            #expect(faixas(linha.map { $0 > 40 }) >= 3, "a hachura de abril na linha \(y): \(linha)")
        }
        #expect(perto(p.em(100, 99), [58, 209, 126, 255]), "a linha da base sob a acesa: \(p.em(100, 99))")
    }

    /// A listra da hachura do a vencer tem 1 pt de través, na cor da barra, como no print aprovado
    /// (parte1-graf-mes-futuro.png, a 2x: cada listra soma 2,8 px de tinta na horizontal; a da amostra da legenda, de 1,5 pt,
    /// 4). O `pattern` do mockup traça uma linha de 2 pt no x 0 do ladrilho de 5 (parte1.js:196), e o ladrilho corta a
    /// metade de fora. A 4x, em cinco linhas do miolo de abril (de 130 a 150 pt, longe do contorno), cada listra inteira
    /// soma √2 pt de tinta na horizontal, e a tinta mais forte dela é a da barra. De uma listra inteira à seguinte, o
    /// centro anda 5 pt de través, 7,07 na horizontal: as 3 listras por linha do teste de cima só barram o passo largo.
    @Test func hachuraComListraDeUmPonto() throws {
        let p = try pixels(BarrasDoMes(serie: serie, referencia: "2026-03", topo: 100, aceso: 2).frame(width: 240, height: 100),
                           escala: 4)
        let (x0, x1) = (520, 600), linhas = Array(stride(from: 80, through: 320, by: 60))
        let forte = try #require(linhas.flatMap { y in (x0..<x1).map { p.em($0, y) } }.max { $0[3] < $1[3] })
        #expect(perto(forte, [94, 102, 98, 102]), "a tinta mais forte da hachura: \(forte)")
        var larguras: [Double] = [], passos: [Double] = []
        for y in linhas {
            var comeco: Int?, soma = 0.0, momento = 0.0, centroAnterior: Double?
            for x in x0...x1 {
                let a = x < x1 ? Double(p.em(x, y)[3]) : 0
                if a > 8 {
                    comeco = comeco ?? x
                    soma += a
                    momento += a * Double(x)
                } else if let c = comeco {
                    // A listra cortada pela borda da janela fica de fora.
                    if c > x0 && x < x1 {
                        larguras.append(soma / Double(forte[3]) / 4)
                        let centro = momento / soma / 4
                        if let anterior = centroAnterior { passos.append(centro - anterior) }
                        centroAnterior = centro
                    }
                    comeco = nil
                    soma = 0
                    momento = 0
                }
            }
        }
        try #require(larguras.count >= 3 && passos.count >= 3, "as listras inteiras: \(larguras); os passos: \(passos)")
        for l in larguras {
            #expect(abs(l - 2.squareRoot()) < 0.35, "uma listra com \(l) pt de tinta na horizontal: \(larguras)")
        }
        for d in passos {
            #expect(abs(d - 5 * 2.squareRoot()) < 0.25, "de uma listra à seguinte, \(d) pt na horizontal: \(passos)")
        }
    }

    /// O número curto vai no mono semibold da linha e na cor do texto, como o `.num` do mockup (parte1.css:150 e :303): no
    /// mono, "iiiiii" e "MMMMMM" têm a mesma largura; no escuro, a tinta mais clara é a do texto (#EAFFF6, 735 na soma de R,
    /// G e B), e não a do secundário do vidro (#D6E8E0, 670).
    @Test func numeroCurtoNoMonoNaCorDoTexto() throws {
        let largura = { (texto: String) in
            UIHostingController(rootView: NumeroCurto(texto: texto).fixedSize())
                .sizeThatFits(in: CGSize(width: 10_000, height: 10_000)).width
        }
        #expect(abs(largura("iiiiii") - largura("MMMMMM")) < 0.5, "\(largura("iiiiii")) e \(largura("MMMMMM"))")
        let p = try pixels(NumeroCurto(texto: "R$ 52 mil").fixedSize())
        let forte = (0..<p.w).flatMap { x in (0..<p.h).map { p.em(x, $0)[0...2].reduce(0, +) } }.max() ?? 0
        #expect(forte >= 705, "a tinta mais clara: \(forte)")
    }

    /// Os números (.stats, parte1.css:301-304), numa largura de 1.500 pt: o fio da grade em cima, de ponta a ponta; fora da
    /// letra de acessibilidade, três colunas iguais com 8 pt entre elas, cada uma com a tinta desde o começo dela (0, 502,7
    /// e 1.005,3 pt); na de acessibilidade, um embaixo do outro, e nada passa do primeiro terço.
    @Test(arguments: DynamicTypeSize.allCases) func numerosEmTresColunasOuUmEmbaixoDoOutro(_ letra: DynamicTypeSize) throws {
        let p = try pixels(NumerosDoGastoPorMes(numeros: resumoDosMeses(obra, hoje: "2026-06-15").numeros)
            .frame(width: 1_500).dynamicTypeSize(letra))
        #expect((0..<p.w).allSatisfy { perto(p.em($0, 0), [33, 36, 35, 36]) }, "o fio: \(p.em(0, 0)), \(p.em(1_499, 0))")
        let coluna = (1_500.0 - 16) / 3, comecos = [0, coluna + 8, 2 * (coluna + 8)]
        let tinta = comecos.map { c in
            (Int(c)..<min(p.w, Int(c) + 490)).first { x in (2..<p.h).contains { p.em(x, $0)[3] > 40 } }
        }
        if letra.isAccessibilitySize {
            #expect(tinta[0] != nil && tinta[1] == nil && tinta[2] == nil, "um embaixo do outro: \(tinta)")
        } else {
            for (c, x) in zip(comecos, tinta) {
                #expect(x.map { abs(Double($0) - c) <= 3 } == true, "a coluna de \(c), com tinta desde \(x ?? -1)")
            }
        }
    }

    /// A legenda (.leg-graf, parte1.css:299-300): o quadrado do pago, cheio, e o do a vencer, hachurado, cada um ao lado do
    /// nome. Lidos nas três linhas do meio, com o que fica a menos de 5 pt junto: o quadrado, o nome, o quadrado e o nome.
    @Test func legendaComOPagoCheioEOAVencerHachurado() throws {
        let p = try pixels(LegendaDoGastoPorMes(vendida: false).fixedSize())
        let meio = p.h / 2
        var grupos: [ClosedRange<Int>] = []
        for x in 0..<p.w where ((meio - 1)...(meio + 1)).contains(where: { p.em(x, $0)[3] > 40 }) {
            if let u = grupos.last, x - u.upperBound < 5 {
                grupos[grupos.count - 1] = u.lowerBound...x
            } else {
                grupos.append(x...x)
            }
        }
        try #require(grupos.count >= 4, "o quadrado, o nome, o quadrado e o nome: \(grupos)")
        let dentro = { (g: ClosedRange<Int>) in
            ((g.lowerBound + 2)...(g.upperBound - 2)).flatMap { x in ((meio - 3)...(meio + 3)).map { p.em(x, $0)[3] } }
        }
        #expect((11...13).contains(grupos[0].count) && dentro(grupos[0]).allSatisfy { $0 >= 90 }, "o pago: \(grupos[0])")
        let aVencer = dentro(grupos[2])
        #expect((11...13).contains(grupos[2].count) && aVencer.contains { $0 <= 20 } && aVencer.contains { $0 >= 60 },
                "o a vencer: \(grupos[2]), \(aVencer)")
    }

    /// Lado a lado só se a legenda cabe numa linha; senão, um embaixo do outro, e não lado a lado com os nomes
    /// quebrados (o `flex-wrap` do mockup, parte1.css:295). Em toda letra, em 402 e 375 pt, nas duas fases: na coluna
    /// dos quadrados (x de 2 a 9), um quadrado só, ou os dois, um embaixo do outro, quando a largura ideal passa da do
    /// bloco. O caso a menos de 1 pt da borda fica de fora.
    @Test(arguments: DynamicTypeSize.allCases, [402.0, 375.0])
    func legendaUmEmbaixoDoOutroQuandoNaoCabe(_ letra: DynamicTypeSize, _ tela: Double) throws {
        let largura = CGFloat(tela) - 32 - 2 * Grade.recuo
        for vendida in [false, true] {
            let legenda = LegendaDoGastoPorMes(vendida: vendida).dynamicTypeSize(letra)
            let ideal = UIHostingController(rootView: legenda)
                .sizeThatFits(in: CGSize(width: 10_000, height: 10_000)).width
            guard abs(ideal - largura) >= 1 else { continue }
            let p = try pixels(legenda.frame(width: largura, alignment: .leading))
            let coluna = (0..<p.h).map { y in (2...9).contains { p.em($0, y)[3] > 40 } }
            #expect(faixas(coluna) == (ideal > largura ? 2 : 1),
                    "\(vendida ? "vendida" : "em obra"), \(letra), tela de \(Int(tela)): ideal \(ideal) em \(largura)")
        }
    }

    /// Em toda letra, num iPhone de 402 e num de 375 pt, nas duas fases: a legenda cabe na largura do bloco (a tela menos a
    /// borda de 16 e o recuo da grade de cada lado). Lado a lado, se couber; senão, um embaixo do outro, com o nome quebrando
    /// em linhas, como o `flex-wrap` do mockup (parte1.css:295).
    @Test(arguments: DynamicTypeSize.allCases, [402.0, 375.0])
    func legendaCabeNoBloco(_ letra: DynamicTypeSize, _ tela: Double) {
        let largura = CGFloat(tela) - 32 - 2 * Grade.recuo
        for vendida in [false, true] {
            let tamanho = UIHostingController(rootView: LegendaDoGastoPorMes(vendida: vendida).dynamicTypeSize(letra))
                .sizeThatFits(in: CGSize(width: largura, height: 10_000))
            #expect(tamanho.width <= largura + 0.5,
                    "\(vendida ? "vendida" : "em obra"), \(letra), tela de \(Int(tela)): \(tamanho) em \(largura)")
        }
    }

    // MARK: Auxiliares

    /// A obra com gastos de 100 em janeiro, março, abril e junho de 2026.
    private var obra: Obra {
        let gastos = ["2026-01-05", "2026-03-05", "2026-04-05", "2026-06-05"].enumerated().map { i, data in
            ValorJSON.objeto(["id": .texto("g\(i)"), "valor": .numero(100), "topico": .texto("t"), "descricao": .texto(""),
                              "data": .texto(data), "pagamento": .texto("pix")])
        }
        return Obra(arvore: ["id": .texto("o"), "nome": .texto("Casa"), "fase": .texto("construcao"),
                             "dataInicio": .texto("2026-01-01"), "gastos": .lista(gastos)])
    }

    /// A série da obra vai de janeiro a junho, com fevereiro e maio zerados.
    private var serie: [PontoMensal] { serieMensal(obra.gastos) }

    /// Quantas faixas de verdadeiros seguidos há na lista.
    private func faixas(_ marcas: [Bool]) -> Int { zip([false] + marcas, marcas).filter { !$0 && $1 }.count }

    private func perto(_ pixel: [Int], _ esperado: [Int]) -> Bool { zip(pixel, esperado).allSatisfy { abs($0 - $1) <= 3 } }

    /// Os pixels RGBA (pré-multiplicados) de uma vista, no escuro, a 1x (ou na escala pedida): a largura, a altura e o
    /// pixel em (x, y).
    private func pixels(_ conteudo: some View, escala: CGFloat = 1) throws -> (w: Int, h: Int, em: (Int, Int) -> [Int]) {
        let r = ImageRenderer(content: conteudo.environment(\.paleta, Paleta()).environment(\.colorScheme, .dark))
        r.scale = escala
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
}

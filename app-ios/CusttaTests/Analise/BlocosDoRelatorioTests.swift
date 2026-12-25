import Testing
import SwiftUI
import UIKit
import CusttaNucleo
@testable import Custta

/* Os blocos do Relatório (etapa 4, PR 3a) no layout e nos pixels, em escala 1, no escuro. O número nunca sai cortado nem
   quebrado: quem cede a largura é o texto ao lado dele. A linha de rótulo e valor do sólido e do fim e a do gasto são medidas sem
   o vidro, nas larguras de dentro do bloco: 334 pt num iPhone de 402, 307 num de 375 e 252 num de 320 (o SE e os mini com o Zoom
   de tela). O alto do bloco de um tópico tem 24 a menos, da seta e do vão dela. */
@MainActor
struct BlocosDoRelatorioTests {
    private func altoDoTopico(_ bruto: Double = 319_847.85, _ corrigido: Double = 366_186.16, nome: String = "Terreno") -> some View {
        AltoDoTopicoNoRelatorio(nome: nome, linha: "2 gastos · 38,0%", cor: .grafico1, bruto: bruto, corrigido: corrigido)
    }

    private func linha(_ valor: String, alturaMinima: CGFloat? = nil) -> some View {
        LinhaDeValorNoRelatorio(linha: LinhaDoRelatorio(rotulo: "Corrigido pelo banco", valor: valor), alturaMinima: alturaMinima)
    }

    /// O Terreno da vitrine, fechado, na largura dos blocos de um iPhone de 402 pt: as duas linhas inteiras ao lado da seta, 72 pt.
    /// Num de 393 ou menos, "2 gastos · 38,0%" e "corrigido R$ 366.186,16" não cabem lado a lado, e o corrigido desce para a 3ª,
    /// à direita, como no print de 375 do mockup.
    @Test func a402OTerrenoCabeEmDuasLinhasEA393OCorrigidoDesce() throws {
        #expect(altura(blocoDoTerreno(), 370) == 72)
        for largura in [361.0, 343, 288] { #expect(altura(blocoDoTerreno(), largura) > 82, "a \(largura + 32) pt") }
        let gastos = 2 * (Double(altura(umGasto("Entrada do terreno", 199_847.85), 334)) + 1 / 3)
        let aberto = Double(altura(blocoDoTerreno(aberto: true), 370))
        #expect(abs(aberto - 72 - gastos - 12) < 0.1, "aberto, a linha fina e o gasto, duas vezes, e 12 pt embaixo: \(aberto)")
        let ultima = try #require(try linhasDeTinta(altoDoTopico(), 228).last)
        #expect(ultima.esquerda > 36 && ultima.direita >= 225, "o corrigido à direita: \(ultima)")
    }

    private func blocoDoTerreno(aberto: Bool = false) -> BlocoDoTopicoNoRelatorio {
        let estado = Estado.de(DadosDeExemplo.vitrine())
        let relatorio = relatorioObra(estado.obras[0], hoje: dataLocalISO(.now, fuso: .current), taxa: 1)
        let topico = topicosDoRelatorio(relatorio, de: estado.obras[0], proprios: [])[0]
        return BlocoDoTopicoNoRelatorio(topico: topico, estado: EstadoDoRelatorio(abertos: aberto ? [topico.id] : []))
    }

    /// Cada gasto em duas linhas, a descrição e o valor, a data e o corrigido, também a 320 pt com R$ 1 milhão, e com os números
    /// inteiros. Com uma descrição comprida, quem quebra é ela.
    @Test func aLinhaDoGastoComOsNumerosInteiros() throws {
        func linhas(_ descricao: String, _ largura: CGFloat) throws -> [LinhaDeTinta] {
            try linhasDeTinta(umGasto(descricao, 1_926_847.69), largura)
        }
        let (largo, estreito) = (try linhas("Porcelanato", 334), try linhas("Porcelanato", 252))
        try #require(largo.count == 2 && estreito.count == 2, "\(largo) e \(estreito)")
        #expect(largo.allSatisfy { $0.esquerda <= 3 && $0.direita >= 331 }, "das duas bordas: \(largo)")
        #expect(largo[0].ponta > 110 && abs(largo[0].ponta - estreito[0].ponta) <= 1, "o valor: \(largo[0]) e \(estreito[0])")
        #expect(largo[1].ponta > 160 && abs(largo[1].ponta - estreito[1].ponta) <= 1, "o corrigido: \(largo[1]) e \(estreito[1])")
        let alto = altura(umGasto("Porcelanato", 6_150), 334)
        #expect(abs(alto - 68.5) < 0.5, "com a linha fina, os 69 pt do mockup: \(alto)")
        let comprida = try linhas("Porcelanato polido 60×60 da sala e da cozinha", 334)
        #expect(comprida.count > 2 && abs(comprida[0].ponta - largo[0].ponta) <= 1, "a descrição quebra, e o valor não: \(comprida)")
    }

    /// O gasto sem descrição mostra o nome do tópico, como na obra.
    @Test func oGastoSemDescricaoMostraONomeDoTopico() throws {
        func pixelsDoGasto(_ descricao: String) throws -> [UInt8] {
            try pixels(umGasto(descricao, 6_150).frame(width: 334), escala: 1).rgba
        }
        #expect(try pixelsDoGasto("") == pixelsDoGasto("Cerâmica"))
        #expect(try pixelsDoGasto("") != pixelsDoGasto("Outra"))
    }

    /// Um gasto da Cerâmica.
    private func umGasto(_ descricao: String, _ valor: Double) -> GastoNoRelatorio {
        let gasto: ValorJSON = .objeto(["id": .texto("g"), "topico": .texto("revest"), "valor": .numero(valor), "descricao": .texto(descricao),
                                        "data": .texto("2026-10-10"), "pagamento": .texto("pix")])
        let obra: ValorJSON = .objeto(["id": .texto("o"), "nome": .texto("Casa"), "fase": .texto("construcao"),
                                       "dataInicio": .texto("2026-10-01"), "gastos": .lista([gasto])])
        let relatorio = relatorioObra(Estado.de(.objeto(["obras": .lista([obra])])).obras[0], hoje: "2026-10-12", taxa: 1)
        return GastoNoRelatorio(item: relatorio.grupos[0].itens[0], topico: Topico(id: "revest", nome: "Cerâmica", icone: ""))
    }

    /// O bruto e o corrigido, encostados na seta, têm a mesma largura a 402 e a 320 pt: nem reticências, nem letra menor. Com um
    /// nome comprido, quem quebra é o nome.
    @Test func osDoisNumerosDoTopicoFicamInteiros() throws {
        let (largo, estreito) = (try linhasDeTinta(altoDoTopico(), 310), try linhasDeTinta(altoDoTopico(), 228))
        try #require(largo.count == 2 && estreito.count == 3, "\(largo) e \(estreito)")
        #expect(largo.allSatisfy { $0.direita >= 307 }, "na direita: \(largo)")
        #expect(largo[0].ponta > 90 && abs(largo[0].ponta - estreito[0].ponta) <= 1, "o bruto: \(largo[0]) e \(estreito[0])")
        #expect(largo[1].ponta > 140 && abs(largo[1].ponta - estreito[2].ponta) <= 1, "o corrigido: \(largo[1]) e \(estreito[2])")
        func comprido(_ largura: CGFloat) throws -> [LinhaDeTinta] {
            try linhasDeTinta(altoDoTopico(1_926_847.69, nome: "Esquadrias de alumínio e vidros"), largura)
        }
        let (folgado, apertado) = (try comprido(310), try comprido(228))
        #expect(apertado.count > folgado.count && abs(folgado[0].ponta - apertado[0].ponta) <= 1, "o bruto: \(folgado) e \(apertado)")
    }

    /// Na maior letra, o corrigido vai no tamanho da frase e encolhe até caber numa linha: o de R$ 1 milhão, a 320 pt, não quebra
    /// no meio dos dígitos, não acaba em reticências nem deixa o bloco mais alto que o de R$ 1.
    @Test func naMaiorLetraOCorrigidoEncolheEmVezDeQuebrar() throws {
        func alto(_ valor: Double, _ largura: CGFloat) -> CGFloat { altura(altoDoTopico(1, valor), largura, .accessibility5) }
        #expect(alto(1, 224) > 200)
        #expect(alto(1_234_567.89, 224) <= alto(1, 224))
        #expect(alto(1_234_567.89, 306) <= alto(1, 306))
        func numero(_ valor: Double) throws -> Int {
            let linhas = try linhasDeTinta(altoDoTopico(1, valor).dynamicTypeSize(.accessibility5), 224)
            return try #require(linhas.last).altura
        }
        let (cheio, encolhido) = (try numero(1), try numero(1_234_567.89))
        #expect(encolhido < cheio - 8, "o número com reticências, na letra cheia: \(encolhido) e \(cheio)")
    }

    /// Só a largura encolhe o número. A pilha do bloco reparte a altura da linha da List por igual, e, na maior letra, os números
    /// do sólido iam ao menor tamanho (19 pt no lugar de 34).
    @Test(arguments: [DynamicTypeSize.large, .accessibility5]) func aAlturaNaoEncolheONumero(_ letra: DynamicTypeSize) {
        for (nome, peca) in [("o tópico", AnyView(altoDoTopico())), ("o gasto", AnyView(umGasto("Porcelanato", 926_847.69))),
                             ("a linha", AnyView(linha("R$\u{a0}926.847,69"))),
                             ("a linha do fim", AnyView(linha("R$\u{a0}926.847,69", alturaMinima: 56)))] {
            #expect(altura(peca, 200, letra, em: 10) == altura(peca, 200, letra), "\(nome)")
        }
    }

    /// Na linha do sólido e na do fim, o número de R$ 1 milhão a 320 pt fica inteiro, e o rótulo quebra.
    @Test func naLinhaDeValorQuemQuebraEORotulo() throws {
        let valor = "R$\u{a0}1.926.847,69"
        #expect(altura(linha(valor), 252) - altura(linha(valor), 334) > 10, "o rótulo em duas linhas")
        let (largo, estreito) = (try linhasDeTinta(linha(valor), 334), try linhasDeTinta(linha(valor), 252))
        let (a, b) = (try #require(largo.first), try #require(estreito.first))
        #expect(a.ponta > 110 && abs(a.ponta - b.ponta) <= 1, "o número: \(a) e \(b)")
    }

    /// O número na cor da linha (o verde do que sobra, o âmbar do que falta) e, dentro do sólido, na tinta dele.
    @Test(arguments: [Token.positivoNoVidro, .alertaNoVidro, .texto]) func oNumeroNaCorDaLinha(_ cor: Token) throws {
        let linha = LinhaDeValorNoRelatorio(linha: LinhaDoRelatorio(rotulo: "", valor: "R$\u{a0}926.847,69", cor: cor))
        #expect(try corMaisComum(linha) == corMaisComum(Paleta().cor(cor)))
        #expect(try corMaisComum(linha.environment(\.tintaDoBloco, .tintaSobreDestaque)) == corMaisComum(Paleta().cor(.tintaSobreDestaque)))
    }

    /// O ponto na cor do tópico, à esquerda do "2 gastos": 12 pt, no meio da altura do texto; na letra de acessibilidade, 20, na
    /// altura da 1ª linha dele, que ali quebra em duas.
    @Test(arguments: [(DynamicTypeSize.large, 12.0), (.accessibility5, 20)])
    func oPontoNaCorDoTopico(_ letra: DynamicTypeSize, _ lado: Double) throws {
        for cor in [Token.grafico2, .graficoOutros] {
            let alto = AltoDoTopicoNoRelatorio(nome: "Terreno", linha: "2 gastos · 38,0%", cor: cor, bruto: 1, corrigido: 1)
            let p = try pixels(alto.frame(width: 306).dynamicTypeSize(letra), escala: 3), daCor = try corMaisComum(Paleta().cor(cor))
            let doPonto = (0..<(p.w * p.h)).filter { p.cor($0) == daCor }
            #expect(abs(Double(doPonto.count) / (9 * .pi * lado * lado / 4) - 1) < 0.1, "\(cor): \(doPonto.count) pixels da cor dele")
            let (y, direita) = (doPonto.map { $0 / p.w }, doPonto.map { $0 % p.w }.max() ?? 0)
            let meio = Double((y.min() ?? 0) + (y.max() ?? 0)) / 6
            #expect(abs(Double(direita) / 3 - lado) < 1, "encostado na esquerda: vai até \(direita / 3)")
            let texto = p.faixas(aPartirDe: direita + 6).map { Double($0.lowerBound + $0.upperBound) / 6 }
            #expect(texto.contains { abs($0 - meio) < 8 }, "o meio do ponto em \(meio), e os das linhas de texto em \(texto)")
        }
    }

    /// Na maior letra, "2 gastos · 38,0%" quebra depois do "·", como no mockup, e não antes dele.
    @Test func naMaiorLetraOPontoDoMeioFicaNoFimDaLinha() throws {
        let linhas = try linhasDeTinta(altoDoTopico().dynamicTypeSize(.accessibility5), 306)
        try #require(linhas.count == 6, "o nome, o bruto, a contagem, a parte, a palavra e o corrigido: \(linhas)")
        #expect(linhas[2].direita > linhas[3].direita + 40, "a contagem com o ponto, e a parte sozinha: \(linhas[2]) e \(linhas[3])")
    }

    /// Quando "(venda − gasto)" quebra, o "−" fica no fim da linha, como o "·", e nunca começa a de baixo. O começo de toda linha tem
    /// uma letra ou um parêntese, com 1/4 da altura da letra ou mais; o "−" tem um décimo.
    @Test func oSinalDeMenosDaContaNaoComecaALinha() throws {
        let rotulos = ["Lucro bruto (venda − gasto)", "Acima do banco (venda − corrigido)", "Margem estimada (estimado − corrigido)"]
        var soltos: [String] = [], quebradas = 0
        for letra in [DynamicTypeSize.large, .xxxLarge, .accessibility5] {
            let daLetra = Double(altura(Text("(").font(.body), 100, letra))
            for rotulo in rotulos {
                for largura in [252.0, 307, 325, 334, 352, 372] {
                    let linha = LinhaDeValorNoRelatorio(linha: LinhaDoRelatorio(rotulo: rotulo, valor: "R$\u{a0}537.682,55"), fonte: .body)
                    let p = try pixels(linha.dynamicTypeSize(letra).frame(width: largura, alignment: .leading), escala: 1), faixas = p.faixas()
                    if faixas.count > 1 { quebradas += 1 }
                    for faixa in faixas {
                        guard let x = (0..<p.w / 4).first(where: { x in faixa.contains { p.tinta(x, $0) } }) else { continue }
                        let ys = faixa.filter { y in (x..<x + 6).contains { p.tinta($0, y) } }
                        if Double(ys[ys.count - 1] - ys[0] + 1) < 0.2 * daLetra { soltos.append("\(rotulo), \(letra), \(Int(largura))") }
                    }
                }
            }
        }
        #expect(quebradas > 30, "os rótulos têm de quebrar para o teste valer: \(quebradas)")
        // A exceção: num iPhone de 320 pt, na maior letra, "(estimado −" é mais largo que a linha, e o sinal fica sozinho em outra.
        #expect(soltos == ["Margem estimada (estimado − corrigido), accessibility5, 252"], "as linhas que começam pelo sinal: \(soltos)")
    }

    /// A cor mais comum entre os pixels opacos, no escuro.
    private func corMaisComum(_ conteudo: some View) throws -> [UInt8] {
        let p = try pixels(conteudo.frame(width: 334, height: 60), escala: 3)
        var contagem: [[UInt8]: Int] = [:]
        for i in 0..<(p.w * p.h) { if let cor = p.cor(i) { contagem[cor, default: 0] += 1 } }
        return try #require(contagem.max { a, b in a.value < b.value }?.key)
    }

    /// A peça em pixels, no escuro.
    private struct Pixels {
        let w: Int, h: Int, rgba: [UInt8]
        /// A cor do pixel opaco.
        func cor(_ i: Int) -> [UInt8]? { rgba[i * 4 + 3] == 255 ? Array(rgba[(i * 4)..<(i * 4 + 3)]) : nil }
        func tinta(_ x: Int, _ y: Int) -> Bool { rgba[(y * w + x) * 4 + 3] > 90 }
        /// As linhas de texto, de cima para baixo, da coluna dada em diante.
        func faixas(aPartirDe x0: Int = 0) -> [Range<Int>] {
            var faixas: [Range<Int>] = [], comeco: Int?
            for y in 0...h {
                let cheia = y < h && (x0..<w).contains { tinta($0, y) }
                if cheia, comeco == nil { comeco = y }
                if !cheia, let c = comeco { faixas.append(c..<y); comeco = nil }
            }
            return faixas
        }
    }

    private func pixels(_ conteudo: some View, escala: CGFloat) throws -> Pixels {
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
        return Pixels(w: w, h: h, rgba: rgba)
    }

    /// Em cima e embaixo do tópico, 12 pt; na letra de acessibilidade, o recuo da grade, como o resto dos blocos.
    @Test(arguments: [(DynamicTypeSize.large, 12.0), (.accessibility5, 22)])
    func oRecuoDoTopicoAcompanhaALetra(_ letra: DynamicTypeSize, _ recuo: Double) {
        let bloco = blocoDoTerreno()
        let alto = altoDoTopico(bloco.topico.bruto, bloco.topico.corrigido)
        let sobra = Double(altura(bloco, 370, letra) - altura(alto, letra.isAccessibilitySize ? 306 : 310, letra))
        #expect(abs(sobra - 2 * recuo) < 0.1, "em cima e embaixo, \(sobra) pt")
    }

    /// A cápsula de metadados vai até a largura dos blocos nos iPhones de 375, 402 e 440 pt, com a frase da correção em duas
    /// linhas. O teste de tela não vê a diferença: na List, o quadro de acessibilidade dela é o da linha inteira.
    @Test(arguments: [343.0, 370, 408]) func aCapsulaDeMetadadosNaLarguraDosBlocos(_ largura: Double) {
        let obra = Estado.de(DadosDeExemplo.vitrine()).obras[0]
        let capsula = Double(tamanho(MetadadosDoRelatorio(obra: obra, hoje: "2026-10-12", taxa: 1), largura).width)
        #expect(abs(capsula - largura) < 0.5, "a cápsula com \(capsula) pt")
    }

    /// Nenhum bloco passa da largura da lista, seja qual for o valor: o rótulo que quebra ao lado do número arredondava a largura
    /// para cima, e o vidro do bloco saía 1 pixel maior de cada lado que o dos vizinhos.
    @Test(arguments: [DynamicTypeSize.large, .xxxLarge]) func osBlocosNaoPassamDaLargura(_ letra: DynamicTypeSize) {
        var passaram: [String] = []
        for i in 0..<60 {
            let valor = Double(i * i * 713 + i * 1013) + 0.31, sobra = (i % 2 == 0 ? 1 : -1) * Double(i * i * 137 + i * 977) + 0.66
            let fim = FimDoRelatorio.venda(valor: valor, data: "2026-10-24", lucroBruto: sobra, acimaDoBanco: sobra - 1234.5)
            let topico = Topico(id: "revest", nome: "Portas, janelas e vidros da fachada", icone: "")
            let alto = AltoDoTopicoNoRelatorio(nome: topico.nome, linha: "\(i + 1) gastos · \(i),4%", cor: .graficoOutros, bruto: valor,
                                               corrigido: valor * 1.09)
            let pecas: [(String, AnyView)] = [("o fim", AnyView(BlocoDoFimDoRelatorio(fim: fim))), ("o alto do tópico", AnyView(alto)),
                                              ("o gasto", AnyView(umGasto("Porcelanato 90x90 da sala e da cozinha", valor)))]
            for largura in [334.0, 343, 370] {
                passaram += pecas.filter { tamanho($0.1, largura, letra).width > largura + 0.01 }.map { "\($0.0), \(moeda(valor)) em \(largura)" }
            }
        }
        #expect(passaram.isEmpty, "\(passaram.count) passaram da largura: \(passaram.prefix(6))")
    }

    /// O vazio: na letra padrão, o ícone de 34 pt e os 8 até a frase, no meio do bloco; na de acessibilidade, só o texto. A dica
    /// que não vem não deixa vão.
    @Test func oVazioComOIconeSoNaLetraPadrao() throws {
        func alto(_ icone: String?, _ dica: String?, _ letra: DynamicTypeSize = .large) -> Double {
            Double(altura(LinhasDoVazio(icone: icone, dica: dica), 334, letra))
        }
        let dica = dicaDoVazioDoRelatorio(.construcao), notas = "Icones/notas"
        #expect(abs(alto(notas, dica) - alto(nil, dica) - 42) < 0.1, "o ícone e o vão: \(alto(notas, dica) - alto(nil, dica))")
        #expect(alto(notas, dica, .accessibility1) == alto(nil, dica, .accessibility1), "na letra de acessibilidade, sem o ícone")
        #expect(abs(alto(nil, nil) - 40.3) < 1, "só a frase, com 14 em cima e 6 embaixo: \(alto(nil, nil))")
        let noRelatorio = Double(altura(ConviteDoRelatorio(fase: .construcao), 370) - altura(BlocoDeVidro { LinhasDoVazio(dica: dica) }, 370))
        #expect(abs(noRelatorio - 42) < 0.1, "o convite do Relatório, com o ícone: \(noRelatorio)")
        #expect(ConviteDoRelatorio(fase: .construcao).linhas.icone == notas, "e o ícone é o notas")
        let icone = try #require(try linhasDeTinta(LinhasDoVazio(icone: notas, dica: nil), 334).first)
        #expect((28...34).contains(icone.direita - icone.esquerda) && abs(icone.esquerda + icone.direita - 333) <= 2, "o notas no meio: \(icone)")
    }

    /// O tamanho que a peça pede, com a largura dada e a altura livre (ou com a proposta em `em`).
    private func tamanho(_ conteudo: some View, _ largura: CGFloat, _ letra: DynamicTypeSize = .large, em proposta: CGFloat = .infinity) -> CGSize {
        UIHostingController(rootView: conteudo.dynamicTypeSize(letra)).sizeThatFits(in: CGSize(width: largura, height: proposta))
    }

    private func altura(_ conteudo: some View, _ largura: CGFloat, _ letra: DynamicTypeSize = .large, em proposta: CGFloat = .infinity) -> CGFloat {
        tamanho(conteudo, largura, letra, em: proposta).height
    }

    /// Uma linha de texto nos pixels: a 1ª e a última coluna com tinta, a altura, e a largura da ponta, o trecho encostado na
    /// direita (o número, com o "corrigido" colado nele), que termina no 1º vão de 12 px.
    private struct LinhaDeTinta { let esquerda: Int, direita: Int, altura: Int, ponta: Int }

    private func linhasDeTinta(_ conteudo: some View, _ largura: CGFloat) throws -> [LinhaDeTinta] {
        let p = try pixels(conteudo.frame(width: largura), escala: 1)
        return p.faixas().compactMap { faixa in
            let colunas = (0..<p.w).filter { x in faixa.contains { p.tinta(x, $0) } }
            guard let esquerda = colunas.first, let direita = colunas.last else { return nil }
            var ponta = direita
            for x in colunas.reversed() { if ponta - x >= 12 { break }; ponta = x }
            return LinhaDeTinta(esquerda: esquerda, direita: direita, altura: faixa.count, ponta: direita - ponta + 1)
        }
    }
}

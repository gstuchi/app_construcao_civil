import Testing
import SwiftUI
@testable import Custta
import CusttaNucleo

/* A evolução da obra (etapa 4, PR 2c, tarefa 4):
   - o mês aceso, que cai no último ponto quando a série nova não tem o mês escolhido (a closure velha do gesto, aceita
     pela Lupa com essa condição; #170, "Decisão técnica");
   - os pontos de ponta a ponta, com o mês único no meio e a linha reta (parte1.js:148 e :211);
   - a curva suave do mockup com a tangente monótona de Steffen: a série acumulada só sobe, e a curva também, sem dobrar
     nos meses e igual à do mockup quando os meses vizinhos sobem parecido;
   - o desenho por camada, medido por pixel, a 4x (o traço fino some a 1x): a linha do gasto e a área com o degradê do
     destaque, a linha tracejada do banco, a cruz, o halo e os dois pontos do mês aceso. */
@MainActor
struct EvolucaoTests {
    // MARK: O mês aceso e os pontos

    @Test func mesAcesoCaiNoUltimoForaDaSerie() {
        let serie = serieEvolucao(obra([gasto("2026-08-15", 1000), gasto("2026-09-10", 2000)]), taxa: 1, hoje: "2026-10-20")
        #expect(serie.map(\.mes) == ["2026-08", "2026-09", "2026-10"])
        #expect(mesAcesoDaEvolucao(serie, escolhido: nil) == 2, "sem escolha, o último ponto: o de hoje")
        #expect(mesAcesoDaEvolucao(serie, escolhido: "2026-09") == 1)
        // O arrasto que começou na série velha devolve um mês que a nova não tem (o 1º gasto apagado, a obra trocada): o
        // último ponto, e não o índice de antes, que agora seria outro mês.
        #expect(mesAcesoDaEvolucao(serie, escolhido: "2026-07") == 2)
        #expect(mesAcesoDaEvolucao(serie, escolhido: "2026-11") == 2)
        #expect(mesAcesoDaEvolucao([], escolhido: "2026-09") == nil)
    }

    @Test func pontosDePontaAPontaEOMesUnicoNoMeio() {
        #expect(xDoPonto(0, pontos: 5, largura: 300) == 0 && xDoPonto(4, pontos: 5, largura: 300) == 300)
        #expect(xDoPonto(2, pontos: 5, largura: 300) == 150)
        #expect(xDoPonto(0, pontos: 1, largura: 300) == 150, "o mês único no meio, como o rótulo dele")
        #expect(yDoValor(0, altura: 150, topo: 100) == 150 && yDoValor(100, altura: 150, topo: 100) == 0)
        #expect(yDoValor(50, altura: 150, topo: 100) == 75)
        #expect(yDoValor(250, altura: 150, topo: 100) == 0 && yDoValor(-5, altura: 150, topo: 100) == 150, "o miolo segura o y")
        // Com um mês só, a linha vai reta de ponta a ponta, na altura dele.
        #expect(pontosDaLinha([50], largura: 300, altura: 150, topo: 100) == [CGPoint(x: 0, y: 75), CGPoint(x: 300, y: 75)])
        #expect(pontosDaLinha([], largura: 300, altura: 150, topo: 100).isEmpty)
    }

    // MARK: A curva

    /// A curva passa por todos os pontos e não sai de cada trecho: a série acumulada, que só sobe, dá uma curva que só sobe.
    /// As duas séries da Lupa (#170, "Decisão técnica"): a que estaciona em R$ 130 mil, que o `suave` do mockup levava a
    /// R$ 138,9 mil e trazia de volta, e a que começa zerada, que ele levava abaixo de zero. Com um mês só, a linha reta.
    @Test(arguments: [[10_000.0, 130_000, 130_000, 130_000, 135_000], [0.0, 0, 0, 120_000], [5_000.0],
                      [1_000.0, 2_000, 40_000, 41_000, 90_000, 90_000, 150_000]])
    func curvaQueSoSobeNaoDesce(valores: [Double]) {
        let (altura, topo) = (150.0, 150_000.0)
        let valor = { (y: CGFloat) in (1 - Double(y) / altura) * topo }
        let pontos = pontosDaLinha(valores, largura: 300, altura: altura, topo: topo)
        let partes = trechos(curvaSuave(pontos))
        #expect(partes.count == pontos.count - 1, "um trecho entre cada dois meses")
        for (i, trecho) in partes.enumerated() {
            // O Path guarda os pontos em Float: a ponta volta arredondada (o y 19,999999999999996 volta 20).
            let junto = { (a: CGPoint, b: CGPoint) in abs(a.x - b.x) < 1e-3 && abs(a.y - b.y) < 1e-3 }
            #expect(junto(trecho[0], pontos[i]) && junto(trecho[3], pontos[i + 1]), "o trecho \(i) liga os meses \(i) e \(i + 1)")
            let amostras = (0...200).map { bezier(trecho, Double($0) / 200) }
            let (alto, baixo) = (min(trecho[0].y, trecho[3].y) - 1e-9, max(trecho[0].y, trecho[3].y) + 1e-9)
            let fora = amostras.map(\.y).filter { $0 < alto || $0 > baixo }
            #expect(fora.isEmpty, """
                o trecho \(i) sai das pontas (de R$ \(Int(valor(trecho[0].y))) a R$ \(Int(valor(trecho[3].y)))): vai de \
                R$ \(Int(valor(fora.max() ?? 0))) a R$ \(Int(valor(fora.min() ?? 0)))
                """)
            let volta = zip(amostras, amostras.dropFirst()).filter { $1.y > $0.y + 1e-9 || $1.x < $0.x - 1e-9 }
            #expect(volta.isEmpty, "o trecho \(i) desce ou volta em \(volta.count) dos 200 passos")
        }
    }

    /// A curva não dobra nos meses do meio: a alça de chegada, o mês e a alça de saída ficam na mesma reta, porque a
    /// tangente de Steffen é a mesma dos dois lados do mês. A 1ª versão, com a trava das alças, dobrava a linha de 31° a 39°
    /// onde a obra parava depois de um mês grande (revisão da Lupa; #170, "Decisão técnica").
    @Test(arguments: [[10_000.0, 130_000, 130_000, 130_000, 135_000], [0.0, 0, 0, 120_000],
                      [1_000.0, 2_000, 40_000, 41_000, 90_000, 90_000, 150_000]])
    func curvaSemQuina(valores: [Double]) {
        let pontos = pontosDaLinha(valores, largura: 300, altura: 150, topo: 150_000)
        let partes = trechos(curvaSuave(pontos))
        let direcao = { (de: CGPoint, ate: CGPoint) in atan2(Double(ate.y - de.y), Double(ate.x - de.x)) * 180 / .pi }
        for i in 1..<(pontos.count - 1) {
            let quina = abs(direcao(pontos[i], partes[i][1]) - direcao(partes[i - 1][2], pontos[i]))
            #expect(quina < 0.5, "a curva dobra \(quina)° no mês \(i)")
        }
    }

    /// Quando os meses vizinhos sobem parecido (até 3 vezes um do outro), a tangente é a do mockup: as alças do mês do meio
    /// ficam a 1/6 da diferença entre os vizinhos, como no `suave` (parte1.js:102-109). Nas pontas, a alça do mockup, a 1/6
    /// da reta do trecho.
    @Test func curvaDoMockupComVizinhosParecidos() {
        let p = pontosDaLinha([20_000, 40_000, 70_000, 75_000], largura: 300, altura: 150, topo: 150_000)
        let partes = trechos(curvaSuave(p))
        let junto = { (a: CGPoint, b: CGPoint) in abs(a.x - b.x) < 1e-3 && abs(a.y - b.y) < 1e-3 }
        let mockup = { (a: CGPoint, b: CGPoint, c: CGPoint) in CGPoint(x: b.x + (c.x - a.x) / 6, y: b.y + (c.y - a.y) / 6) }
        #expect(junto(partes[0][1], mockup(p[0], p[0], p[1])), "a alça da 1ª ponta: \(partes[0][1])")
        #expect(junto(partes[1][1], mockup(p[0], p[1], p[2])), "a saída do mês 1 (subidas de 20 e 30 mil): \(partes[1][1])")
        #expect(junto(partes[0][2], CGPoint(x: 2 * p[1].x - partes[1][1].x, y: 2 * p[1].y - partes[1][1].y)), "a chegada ao mês 1")
        #expect(junto(partes[2][2], CGPoint(x: p[3].x - (p[3].x - p[2].x) / 6, y: p[3].y - (p[3].y - p[2].y) / 6)),
                "a alça da última ponta: \(partes[2][2])")
    }

    // MARK: O desenho

    /// O desenho por camada, no escuro, numa caixa de 240 × 100 pt com o topo em 100, a 4x: o gasto sobe de 20 a 50 (os
    /// pontos em y 80, 60 e 50) e o banco fica em 60 (a linha reta em y 40), com o mês do meio aceso (x 120).
    @Test func marcasPorCamada() throws {
        let p = try pixels(marcas(aceso: 1))
        let destaque = [58, 209, 126, 255], fundo = [4, 16, 12, 255], banco = [214, 232, 224, 255]
        // A linha do gasto, de 3 pt, no destaque, entre os dois primeiros pontos (em x 60, perto de y 70).
        #expect((55...85).contains { perto(p.em(60, Double($0)), destaque) }, "a linha do gasto em x 60")
        // A linha do banco, tracejada de 5 e 6 com a ponta redonda: na reta de y 40, a tinta cheia volta a cada 11 pt.
        let tracejado = stride(from: 10.0, through: 100, by: 0.25).map { perto(p.em($0, 40), banco) }
        #expect(faixas(tracejado) >= 7, "o tracejado do banco: \(faixas(tracejado)) traços em 90 pt")
        #expect(tracejado.contains(false), "o vão do tracejado")
        // A área fica sob a linha do gasto: entre ela e a do banco, nada.
        #expect(p.em(60, 52)[3] == 0, "acima da linha do gasto, sem área: \(p.em(60, 52))")
        // O degradê, do alto da área (y 50) à base (y 100): 38% do destaque no alto, que cai até 0 na base. Em y 80, 15%;
        // em y 98, menos de 2%.
        let a80 = p.em(60, 80), a98 = p.em(60, 98)
        #expect(perto(a80, destaque.map { Int((Double($0) * 0.38 * 0.4).rounded()) }, folga: 4), "a área em y 80: \(a80)")
        #expect(a98[3] <= 6, "a área perto da base: \(a98)")
        // A cruz, do alto à base, na cor do eixo (EixoGrafico, 30%), acima das linhas.
        #expect(perto(p.em(120, 5), [71, 77, 74, 77]), "a cruz em y 5: \(p.em(120, 5))")
        // O ponto do gasto (y 60): o miolo no destaque e o aro de 2 pt no fundo; o do banco (y 40): o miolo no fundo e o
        // aro na cor do banco.
        #expect(perto(p.em(120, 60), destaque), "o miolo do ponto do gasto: \(p.em(120, 60))")
        #expect(perto(p.em(125, 60), fundo), "o aro do ponto do gasto: \(p.em(125, 60))")
        #expect(perto(p.em(120, 40), fundo), "o miolo do ponto do banco: \(p.em(120, 40))")
        #expect(perto(p.em(120, 44), banco), "o aro do ponto do banco: \(p.em(120, 44))")
        // O halo, de 9 pt de raio, a 22% do destaque: a 7 pt do ponto, sobre a área, soma tinta ao desenho sem o mês aceso.
        let semAceso = try pixels(marcas(aceso: nil))
        #expect(p.em(115, 65)[3] >= semAceso.em(115, 65)[3] + 30, "o halo: \(p.em(115, 65)) contra \(semAceso.em(115, 65))")
        // Sem o mês aceso, nem cruz nem pontos: onde ficava o aro do ponto do gasto, só a linha.
        #expect(semAceso.em(120, 5)[3] == 0, "sem a cruz: \(semAceso.em(120, 5))")
        #expect(!perto(semAceso.em(125, 60), fundo) && perto(semAceso.em(125, 60), destaque), "sem o aro: \(semAceso.em(125, 60))")
    }

    /// A legenda numa linha, com 16 pt entre os itens, ou, sem caber na largura, um embaixo do outro, com 6 pt (.leg-graf,
    /// parte1.css:295-298), sem trocar de vista (`LinhaOuPilha`): com o `ViewThatFits`, a auditoria de tipo dinâmico
    /// reprovava a legenda na letra padrão. Na justa, ainda numa linha. Na linha, cada item no meio da altura dela; na
    /// pilha, à esquerda.
    @Test func legendaEmLinhaOuEmPilha() throws {
        let (vermelho, azul) = (Color(red: 1, green: 0, blue: 0), Color(red: 0, green: 0, blue: 1))
        let itens = LinhaOuPilha(espaco: 16, entreLinhas: 6) {
            vermelho.frame(width: 50, height: 10)
            azul.frame(width: 70, height: 20)
        }
        let tela = UIHostingController(rootView: itens)
        let medida = { (largura: CGFloat) in tela.sizeThatFits(in: CGSize(width: largura, height: 1000)) }
        let junto = { (a: CGSize, b: CGSize) in abs(a.width - b.width) < 0.5 && abs(a.height - b.height) < 0.5 }
        #expect(junto(medida(400), CGSize(width: 136, height: 20)), "numa linha: \(medida(400))")
        #expect(junto(medida(136), CGSize(width: 136, height: 20)), "na justa: \(medida(136))")
        #expect(junto(medida(135), CGSize(width: 70, height: 36)), "em pilha: \(medida(135))")
        let (r, a, nada) = ([255, 0, 0, 255], [0, 0, 255, 255], [0, 0, 0, 0])
        // Na linha: o vermelho de 0 a 50, no meio dos 20 de altura (de 5 a 15); o vão de 16; o azul de 66 a 136.
        let linha = try pixels(itens.frame(width: 400, alignment: .leading))
        #expect(perto(linha.em(25, 10), r) && perto(linha.em(25, 2), nada), "o vermelho no meio da linha")
        #expect(perto(linha.em(58, 10), nada) && perto(linha.em(100, 2), a), "o vão de 16 e o azul")
        // Na pilha: o vermelho de 0 a 10; o vão de 6; o azul de 16 a 36, os dois à esquerda.
        let pilha = try pixels(itens.frame(width: 135, alignment: .leading))
        #expect(perto(pilha.em(25, 5), r) && perto(pilha.em(60, 5), nada), "o vermelho em cima, à esquerda")
        #expect(perto(pilha.em(25, 13), nada) && perto(pilha.em(25, 26), a) && perto(pilha.em(60, 26), a), "o vão de 6 e o azul")
    }

    /// Com `separar` (o cabeçalho dos gastos por tópico da obra, o space-between do .cab-bloco, parte1.css:170), a linha
    /// ocupa a largura proposta, com o primeiro item na borda esquerda e o último na direita; sem caber, a mesma pilha de
    /// sempre, à esquerda.
    @Test func linhaSeparadaNasPontas() throws {
        let (vermelho, azul) = (Color(red: 1, green: 0, blue: 0), Color(red: 0, green: 0, blue: 1))
        let itens = LinhaOuPilha(espaco: 10, entreLinhas: 8, separar: true) {
            vermelho.frame(width: 50, height: 10)
            azul.frame(width: 70, height: 20)
        }
        let tela = UIHostingController(rootView: itens)
        let medida = { (largura: CGFloat) in tela.sizeThatFits(in: CGSize(width: largura, height: 1000)) }
        let junto = { (a: CGSize, b: CGSize) in abs(a.width - b.width) < 0.5 && abs(a.height - b.height) < 0.5 }
        #expect(junto(medida(400), CGSize(width: 400, height: 20)), "a linha na largura toda: \(medida(400))")
        #expect(junto(medida(130), CGSize(width: 130, height: 20)), "na justa: \(medida(130))")
        #expect(junto(medida(129), CGSize(width: 70, height: 38)), "em pilha: \(medida(129))")
        let (r, a, nada) = ([255, 0, 0, 255], [0, 0, 255, 255], [0, 0, 0, 0])
        // Na linha: o vermelho de 0 a 50, no meio dos 20 de altura; a sobra no meio; o azul de 330 a 400.
        let linha = try pixels(itens.frame(width: 400))
        #expect(perto(linha.em(25, 10), r) && perto(linha.em(55, 10), nada), "o vermelho na borda esquerda")
        #expect(perto(linha.em(325, 10), nada) && perto(linha.em(335, 10), a) && perto(linha.em(398, 10), a),
                "o azul na borda direita")
        // Na pilha: o vermelho de 0 a 10; o vão de 8; o azul de 18 a 38, os dois à esquerda.
        let pilha = try pixels(itens.frame(width: 129, alignment: .leading))
        #expect(perto(pilha.em(25, 5), r) && perto(pilha.em(25, 14), nada), "o vermelho em cima, à esquerda")
        #expect(perto(pilha.em(25, 28), a) && perto(pilha.em(100, 28), nada), "o vão de 8 e o azul à esquerda")
    }

    /// No claro, a área sai mais fraca, 22% do destaque no alto (o `--area-a` do mockup).
    @Test func areaMaisFracaNoClaro() throws {
        let p = try pixels(marcas(aceso: nil), esquema: .light)
        let destaqueClaro = [23, 122, 74]
        let a80 = p.em(60, 80)
        #expect(perto(a80, (destaqueClaro + [255]).map { Int((Double($0) * 0.22 * 0.4).rounded()) }, folga: 4), "a área em y 80: \(a80)")
    }

    /// Com um mês só, a linha do gasto vai reta de ponta a ponta, e a cruz e os pontos ficam no meio.
    @Test func umMesSoNoMeio() throws {
        let p = try pixels(MarcasDaEvolucao(gasto: [50], banco: [60], topo: 100, aceso: 0).frame(width: 240, height: 100))
        let destaque = [58, 209, 126, 255]
        #expect(perto(p.em(20, 50), destaque) && perto(p.em(220, 50), destaque), "a linha reta em y 50")
        #expect(perto(p.em(120, 50), destaque) && perto(p.em(125, 50), [4, 16, 12, 255]), "o ponto no meio")
        #expect(perto(p.em(120, 5), [71, 77, 74, 77]), "a cruz no meio: \(p.em(120, 5))")
    }

    // MARK: Auxiliares

    private func gasto(_ data: String, _ valor: Double) -> ValorJSON {
        .objeto(["id": .texto("g\(data)"), "valor": .numero(valor), "topico": .texto("mao_obra"), "descricao": .texto(""),
                 "data": .texto(data), "pagamento": .texto("pix")])
    }

    private func obra(_ gastos: [ValorJSON]) -> Obra {
        Obra(arvore: ["id": .texto("o1"), "nome": .texto("Casa"), "fase": .texto("construcao"),
                      "dataInicio": .texto("2026-01-10"), "gastos": .lista(gastos)])
    }

    private func marcas(aceso: Int?) -> some View {
        MarcasDaEvolucao(gasto: [20, 40, 50], banco: [60, 60, 60], topo: 100, aceso: aceso).frame(width: 240, height: 100)
    }

    /// Os trechos de uma curva: as duas pontas e as duas alças de cada um.
    private func trechos(_ caminho: Path) -> [[CGPoint]] {
        var partes: [[CGPoint]] = [], atual = CGPoint.zero
        caminho.forEach { elemento in
            switch elemento {
            case .move(let ponto): atual = ponto
            case .curve(let ate, let alca1, let alca2):
                partes.append([atual, alca1, alca2, ate])
                atual = ate
            default: break
            }
        }
        return partes
    }

    /// O ponto da cúbica de Bézier em t.
    private func bezier(_ p: [CGPoint], _ t: Double) -> CGPoint {
        let u = 1 - t
        let (a, b, c, d) = (u * u * u, 3 * u * u * t, 3 * u * t * t, t * t * t)
        return CGPoint(x: a * p[0].x + b * p[1].x + c * p[2].x + d * p[3].x, y: a * p[0].y + b * p[1].y + c * p[2].y + d * p[3].y)
    }

    /// Quantas faixas de verdadeiros seguidos há na lista.
    private func faixas(_ marcas: [Bool]) -> Int { zip([false] + marcas, marcas).filter { !$0 && $1 }.count }

    private func perto(_ pixel: [Int], _ esperado: [Int], folga: Int = 3) -> Bool {
        zip(pixel, esperado).allSatisfy { abs($0 - $1) <= folga }
    }

    /// Os pixels RGBA (pré-multiplicados) de uma vista, no esquema pedido (o escuro, sem ele), a 4x: o pixel no meio do
    /// ponto (x, y), em pontos.
    private func pixels(_ conteudo: some View, esquema: ColorScheme = .dark) throws -> (w: Int, h: Int, em: (Double, Double) -> [Int]) {
        let r = ImageRenderer(content: conteudo.environment(\.paleta, Paleta()).environment(\.colorScheme, esquema))
        r.scale = 4
        let imagem = try #require(r.cgImage)
        let (w, h) = (imagem.width, imagem.height)
        var rgba = [UInt8](repeating: 0, count: w * h * 4)
        rgba.withUnsafeMutableBytes { bytes in
            CGContext(data: bytes.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)?
                .draw(imagem, in: CGRect(x: 0, y: 0, width: w, height: h))
        }
        let copia = rgba
        return (w, h, { x, y in
            let (px, py) = (min(w - 1, Int(x * 4) + 2), min(h - 1, Int(y * 4) + 2))
            return (0..<4).map { Int(copia[(py * w + px) * 4 + $0]) }
        })
    }
}

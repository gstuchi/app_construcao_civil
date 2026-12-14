import XCTest

/* O laudo dos Gráficos (etapa 4, marco 2), num job só dele, o laudo-etapa4-b. Na fatia 3 do 2a, as cenas de texto e os
   testes de tela dos Gráficos levavam o app-etapa4 a 45,7 min projetados, acima dos ~45 do spec, e as marcas do anel
   levavam o laudo-etapa4 a ~41. O laudo dos Gráficos chega aqui como `extension` desta classe, nos arquivos dele da pasta.
   A classe nasce com as marcas da faixa do "Vale a pena?", que saíram do LeituraDaAnaliseUITests: vazia, ela passaria verde
   com 0 teste. As marcas dos Gráficos rodam à parte, no MarcasDosGraficosUITests (laudo-etapa4-c). A máquina é a do
   LeituraNoVidroUITests (`LaudoDeLeitura`). */
final class LeituraDosGraficosUITests: XCTestCase, LaudoDeLeitura {
    /// O laudo das marcas da faixa "Onde a sua venda cai" (spec da etapa 4, "Laudo das marcas"): o custo, o empate e a venda a
    /// 3:1 com o que fica atrás deles, nos dois temas e nos vidros Transparente e Fosco. Cada cena sai em dois prints, um
    /// normal e um com as marcas apagadas (`-custta.marcasApagadas`, só Debug); a zona, com o recorte em volta das marcas, é
    /// fundo e fica nos dois. Duas cenas na Casa Alphaville: com a venda estimada, a venda cai dentro da zona (a fenda está
    /// no print); com o preço de R$ 800.000,00 (`-custta.simPreco`, só Debug), abaixo do banco, sobre o trilho, fora da zona.
    @MainActor func testMarcasDaFaixaDoValeAPena() {
        var falhas: [String] = []
        let cenas: [(nome: String, pilula: String, argumentos: [String])] = [
            ("venda na zona", "acima do banco", []),
            ("venda abaixo do banco", "abaixo do banco", ["-custta.simPreco", "800000"]),
        ]
        for cena in cenas {
            for tema in temas {
                for vidro in ["transparente", "fosco"] {
                    let nome = "marcas, faixa do vale a pena, \(cena.nome), \(tema), \(vidro)"
                    let argumentos = ["-custta.tema", tema, "-custta.vidro", vidro, "-custta.rolagem", "\(LeituraDaAnaliseUITests.rolagemDaFaixa)"]
                        + piorMomento + cena.argumentos
                    func fotografar(apagadas: Bool) -> (XCUIScreenshot, CGRect, CGFloat) {
                        let app = abrirApp(conta: "senha", dados: "analise", abrir: "aba:valeAPena",
                                           argumentos: argumentos + (apagadas ? ["-custta.marcasApagadas", "YES"] : []))
                        let faixa = app.elemento("simFaixa")
                        XCTAssertTrue(faixa.waitForExistence(timeout: 30), "\(nome): a aba não abriu")
                        XCTAssertEqual(app.elemento("simPilula").label, cena.pilula, "\(nome): a cena")
                        Thread.sleep(forTimeInterval: 2)                   // o vidro e a rolagem assentam
                        let foto = XCUIScreen.main.screenshot()
                        // As marcas passam da faixa: 8 pt em cima e embaixo, e o ponto da venda, 15 em cima.
                        let quadro = faixa.frame.insetBy(dx: -4, dy: -18), largura = app.frame.width
                        app.terminate()
                        return (foto, quadro, largura)
                    }
                    let (normal, quadro, largura) = fotografar(apagadas: false)
                    let (semMarcas, _, _) = fotografar(apagadas: true)
                    let imagem = normal.image.cgImage!
                    let escala = CGFloat(imagem.width) / largura
                    let marcas: [LaudoDeContraste.Palavra]
                    do {
                        marcas = try LaudoDeContraste.medirMarcas(normal: Retrato(imagem), semMarcas: Retrato(semMarcas.image.cgImage!),
                                                                  escala: escala, em: [quadro])
                    } catch {
                        XCTFail("\(nome): \(error)")
                        continue
                    }
                    // As três marcas, cada uma pela forma (caixas em pontos; a faixa tem 46 de altura): a venda é a barra com o
                    // ponto de 12 pt, 69 de altura; o custo, a barra fina de 58; o empate, os traços de 5 pt. Só contar manchas
                    // não basta: os traços do empate sozinhos já dão sete, e a venda sumida passaria.
                    let formas = marcas.map { "\(Int($0.caixa.width))×\(Int($0.caixa.height))" }
                    XCTAssertEqual(marcas.filter { $0.caixa.width >= 10 && $0.caixa.height >= 60 }.count, 1, "\(nome): a venda, em \(formas)")
                    XCTAssertEqual(marcas.filter { $0.caixa.width <= 5 && (50..<60).contains($0.caixa.height) }.count, 1,
                                   "\(nome): o custo, em \(formas)")
                    XCTAssertGreaterThanOrEqual(marcas.filter { $0.caixa.width <= 5 && $0.caixa.height <= 6 }.count, 5,
                                                "\(nome): os traços do empate, em \(formas)")
                    anexar(nome, normal.image, marcas, escala, portao: Self.portaoDasMarcas, tipo: "marcas")
                    Swift.print(String(format: "marcas | %@ | %d marcas | pior nota %.2f", nome, marcas.count, marcas.map(\.nota).min() ?? 0))
                    falhas += marcas.filter { $0.nota < Self.portaoDasMarcas }.map { m in
                        "\(nome): marca \(m.corHex) em \(Int(m.caixa.minX)),\(Int(m.caixa.minY)) fica em "
                            + String(format: "%.2f:1 (pior pixel %.2f:1)", m.nota, m.minimo)
                    }
                }
            }
        }
        XCTAssertTrue(falhas.isEmpty, "Abaixo de \(Self.portaoDasMarcas):1:\n" + falhas.joined(separator: "\n"))
    }
}

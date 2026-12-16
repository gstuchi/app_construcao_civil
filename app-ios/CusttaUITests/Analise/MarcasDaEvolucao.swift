import XCTest

/* O laudo das marcas da evolução (2c; spec da etapa 4, "Laudo das marcas", `:397`): as duas linhas a 3:1 com o fundo
   delas, nos dois temas e nos vidros Transparente e Fosco, na Casa Morumbi (a7) e na Casa Alphaville (v1). A 397 pede a
   3:1 os pedaços, as linhas, as barras e a barra empilhada, e não cita a área nem os pontos do mês aceso. No modo das
   marcas (`-custta.marcasApagadas YES`, só Debug), saem só as duas linhas e os pontos: a área, a cruz e o halo ficam nos
   dois prints, como fundo, e a grade sai dos dois (`-custta.gradeApagada YES`), como no gasto por mês. O fundo da linha do
   gasto é a placa em cima e o alto da área embaixo; o da linha do banco, a placa.
   As linhas se medem numa região sem o mês aceso: do quadro até 10 pt antes do centro dele, os 9 pt do halo e 1 de
   folga. Sem mês escolhido, o aceso é o último ponto (`mesAcesoDaEvolucao`), na borda direita do miolo, 8 pt antes da do
   quadro (`GeometriaDaBase.direita`, BaseDosGraficos.swift). O centro sai da última coluna que muda entre os prints, menos
   os 6 pt do aro do ponto do gasto, e tem de cair a até 1 pt da borda do miolo. Sem o recorte, o aro liga o ponto à
   linha, e a marca do gasto mede o miolo do ponto contra a cruz, que fica embaixo dele no print sem marcas: 2,07 a
   2,24:1, na sonda de 14/12.
   A linha do gasto é a marca larga, de ponta a ponta da região; as do banco são os traços, de até 7,2 pt (o traço de 5 e
   as pontas redondas). A separação vai pelo tamanho, e não pela cor, para valer também quando uma cor muda.
   Ficam fora do portão e vão relatados no PR: o trecho da linha do gasto sob o halo (o halo de 22% sobre o alto da área),
   que na sonda deu de 2,44 a 2,75:1 no escuro e de 2,79 a 2,96 no claro, nos dois iOS, achado para o Verniz e o Giovani; e
   os pontos, com o miolo do ponto do gasto contra o aro a 9,77 e 4,83:1 e o aro do ponto do banco contra o miolo a 15,19
   e 9,27:1 (no escuro e no claro). */

extension MarcasDosGraficosUITests {
    /// O laudo das marcas da evolução: a linha do gasto e os traços da linha do banco, cada um a 3:1 com o fundo.
    @MainActor func testMarcasDaEvolucao() {
        var falhas: [String] = []
        for obra in ["a7", "v1"] {
            for tema in temas {
                for vidro in ["transparente", "fosco"] {
                    let nome = "marcas, evolução, \(obra), \(tema), \(vidro)"
                    guard let marcas = marcasDaEvolucao(nome, obra: obra, tema: tema, vidro: vidro) else { continue }
                    let doGasto = marcas.filter { $0.caixa.width >= 20 }
                    let doBanco = marcas.filter { $0.caixa.width < 20 }
                    XCTAssertEqual(doGasto.count, 1, "\(nome): a linha do gasto, numa marca só")
                    XCTAssertGreaterThanOrEqual(doBanco.count, 5, "\(nome): os traços da linha do banco")
                    for (linha, lista) in [("gasto", doGasto), ("banco", doBanco)] where !lista.isEmpty {
                        let notas = lista.map(\.nota)
                        Swift.print(String(format: "marcas | %@ | %@ × %d | nota %.2f a %.2f", nome, linha, lista.count,
                                           notas.min()!, notas.max()!))
                        falhas += lista.filter { $0.nota < Self.portaoDasMarcas }.map { m in
                            String(format: "%@: %@ %@ em %.0f,%.0f fica em %.2f:1 (pior pixel %.2f:1)", nome, linha, m.corHex,
                                   m.caixa.minX, m.caixa.minY, m.nota, m.minimo)
                        }
                    }
                }
            }
        }
        XCTAssertTrue(falhas.isEmpty, "Abaixo de \(Self.portaoDasMarcas):1:\n" + falhas.joined(separator: "\n"))
    }

    /// Abre a evolução pelo gancho do bloco duas vezes, com e sem as marcas, sempre sem a grade, acha o centro do mês aceso
    /// e mede as marcas no quadro do gráfico até 10 pt antes dele. Registra o quadro, o centro e quantas marcas; anexa o
    /// print normal com elas.
    @MainActor func marcasDaEvolucao(_ nome: String, obra: String, tema: String,
                                     vidro: String) -> [LaudoDeContraste.Palavra]? {
        let argumentos = ["-custta.tema", tema, "-custta.vidro", vidro, "-custta.blocoNoAlto", "evolucao",
                          "-custta.gradeApagada", "YES"] + piorMomento
        func fotografar(apagadas: Bool) -> (foto: XCUIScreenshot, quadro: CGRect, largura: CGFloat)? {
            let app = abrirApp(conta: "senha", dados: "analise", abrir: "graficos:\(obra)",
                               argumentos: argumentos + (apagadas ? ["-custta.marcasApagadas", "YES"] : []))
            defer { app.terminate() }
            let grafico = app.elemento("evolucao")
            guard grafico.waitForExistence(timeout: 30) else {
                XCTFail("\(nome): a evolução não apareceu")
                return nil
            }
            Thread.sleep(forTimeInterval: 3)                               // o vidro e o gancho assentam
            return (XCUIScreen.main.screenshot(), grafico.frame, app.frame.width)
        }
        guard let normal = fotografar(apagadas: false), let semMarcas = fotografar(apagadas: true) else { return nil }
        guard normal.quadro == semMarcas.quadro else {
            XCTFail("\(nome): o gráfico mudou de lugar entre os prints (\(normal.quadro) e \(semMarcas.quadro))")
            return nil
        }
        let imagem = normal.foto.image.cgImage!
        let escala = CGFloat(imagem.width) / normal.largura
        let (a, b) = (Retrato(imagem), Retrato(semMarcas.foto.image.cgImage!))
        let quadro = normal.quadro
        guard let ponta = Self.ultimaColunaQueMuda(a, b, em: quadro, escala: escala) else {
            XCTFail("\(nome): nada muda entre os prints")
            return nil
        }
        let centro = ponta - 6, borda = quadro.maxX - 8
        guard abs(centro - borda) <= 1 else {
            XCTFail(String(format: "%@: o mês aceso tem de ser o último ponto, na borda do miolo (%.1f pt), e o centro"
                           + " dele ficou em %.1f pt", nome, borda, centro))
            return nil
        }
        let linhas = CGRect(x: quadro.minX, y: quadro.minY, width: centro - 10 - quadro.minX, height: quadro.height)
        let marcas: [LaudoDeContraste.Palavra]
        do {
            marcas = try LaudoDeContraste.medirMarcas(normal: a, semMarcas: b, escala: escala, em: [linhas])
        } catch {
            XCTFail("\(nome): \(error)")
            return nil
        }
        anexar(nome, normal.foto.image, marcas, escala, portao: Self.portaoDasMarcas, tipo: "marcas")
        Swift.print(String(format: "marcas | %@ | quadro %.0f,%.0f %.0f×%.0f | mês aceso em %.1f pt, linhas até %.1f | %d marcas",
                           nome, quadro.minX, quadro.minY, quadro.width, quadro.height, centro, linhas.maxX, marcas.count))
        return marcas
    }

    /// A borda direita, em pt, da última coluna de pixels do quadro em que algum pixel muda entre os prints mais que o
    /// limiar da letra.
    static func ultimaColunaQueMuda(_ a: Retrato, _ b: Retrato, em quadro: CGRect, escala: CGFloat) -> CGFloat? {
        let x0 = max(0, Int((quadro.minX * escala).rounded(.down))), x1 = min(a.largura, Int((quadro.maxX * escala).rounded(.up)))
        let y0 = max(0, Int((quadro.minY * escala).rounded(.down))), y1 = min(a.altura, Int((quadro.maxY * escala).rounded(.up)))
        for x in stride(from: x1 - 1, through: x0, by: -1) {
            for y in y0..<y1 {
                let k = (y * a.largura + x) * 4
                let d = max(abs(Int(a.rgba[k]) - Int(b.rgba[k])), abs(Int(a.rgba[k + 1]) - Int(b.rgba[k + 1])),
                            abs(Int(a.rgba[k + 2]) - Int(b.rgba[k + 2])))
                if d > LaudoDeContraste.limiarDaLetra { return CGFloat(x + 1) / escala }
            }
        }
        return nil
    }
}

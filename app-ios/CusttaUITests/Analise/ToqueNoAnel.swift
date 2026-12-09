import XCTest

/* O toque C no anel dos Gráficos (2a, tarefa 5), com Reduzir movimento: o anel aparece pronto, e o toque só engrossa e apaga,
   sem animar (o print logo depois do toque já é o fim). O toque na faixa do traço escolhe o pedaço, que fica na cor dele com
   os outros apagados; o meio mostra o nome, o valor e o "% da obra", com o "Ver gastos ›" de 44 pt, que abre a folha do
   tópico; num outro pedaço, troca; o 2º toque no mesmo, solta; o "Outros" fica sem o botão. A faixa passa do traço: um
   toque 5 pt além da borda de fora ainda escolhe. Na letra de acessibilidade, o meio some e a leitura vem embaixo do anel,
   com o "Ver gastos ›" de 72 pt, também sem ele no "Outros". Nos dois, a voz diz o valor inteiro, com centavos. */
extension AnaliseUITests {
    @MainActor func testToqueEscolheTrocaESoltaOPedacoDoAnel() {
        // Cada passo parte do anterior: sem o efeito de um toque, o resto não tem o que conferir.
        continueAfterFailure = false
        let app = abrirApp(conta: "senha", dados: "analise", abrir: "graficos:v1", argumentos: ["-custta.reduzirMovimento", "YES"])
        defer { app.terminate() }
        let anel = app.elemento("anelDosGraficos")
        XCTAssertTrue(anel.waitForExistence(timeout: 30), "o anel")
        let cores = coresAoLongoDoAnel(anel, app: app)
        XCTAssertEqual(trechos(cores), Array(0...6), "o anel pronto, com as 7 cores")
        let estrutura = meioDaCor(1, cores), ceramica = meioDaCor(2, cores), outros = meioDaCor(6, cores)

        tocar(app, pontoDoAnel(anel, grau: estrutura, raio: 100), ate: anel.staticTexts["Estrutura"], "o toque escolhe a Estrutura",
              cena: "toque C")
        XCTAssertTrue(anel.staticTexts["11% da obra"].exists, "o % da obra no meio")
        let ver = anel.buttons["verGastos"]
        XCTAssertTrue(ver.exists, "o Ver gastos no meio")
        XCTAssertGreaterThanOrEqual(ver.frame.height, 44, "o Ver gastos com 44 pt de toque: \(ver.frame)")
        XCTAssertEqual(trechos(coresAoLongoDoAnel(anel, app: app)), [1], "só a Estrutura na cor dela; os outros apagados")

        // A faixa de toque passa do traço: 5 pt além da borda de fora (119 do centro, com o traço até 114), na Cerâmica.
        tocar(app, pontoDoAnel(anel, grau: ceramica, raio: 119), ate: anel.staticTexts["Cerâmica"],
              "o toque além da borda do traço troca para a Cerâmica", cena: "toque C")
        XCTAssertEqual(trechos(coresAoLongoDoAnel(anel, app: app)), [2], "só a Cerâmica na cor dela")

        tocar(app, pontoDoAnel(anel, grau: ceramica, raio: 100), ate: anel.staticTexts["total gasto"],
              "o 2º toque na Cerâmica solta", cena: "toque C")
        XCTAssertFalse(anel.buttons["verGastos"].exists, "solto, sem o Ver gastos")
        XCTAssertEqual(trechos(coresAoLongoDoAnel(anel, app: app)), Array(0...6), "solto, as 7 cores de novo")

        tocar(app, pontoDoAnel(anel, grau: outros, raio: 100), ate: anel.staticTexts["Outros · 8 tópicos"], "o toque no Outros",
              cena: "toque C")
        XCTAssertFalse(anel.buttons["verGastos"].exists, "o Outros fica sem o Ver gastos")
    }

    @MainActor func testVerGastosDoAnelAbreAFolhaDoTopicoTambemNaLetraMaxima() {
        continueAfterFailure = false
        for (letra, altura) in [("UICTContentSizeCategoryL", 44.0), ("UICTContentSizeCategoryAccessibilityXXXL", 72)] {
            let app = abrirApp(conta: "senha", dados: "analise", abrir: "graficos:v1",
                               argumentos: ["-custta.reduzirMovimento", "YES", "-UIPreferredContentSizeCategoryName", letra])
            let anel = app.elemento("anelDosGraficos")
            XCTAssertTrue(anel.waitForExistence(timeout: 30), "o anel (\(letra))")
            let cores = coresAoLongoDoAnel(anel, app: app)
            let estrutura = meioDaCor(1, cores), outros = meioDaCor(6, cores)
            // Na letra de acessibilidade, a leitura vem embaixo do anel, fora dele; o "Outros" fica sem o botão nela também.
            tocar(app, pontoDoAnel(anel, grau: outros, raio: 100), ate: app.staticTexts["Outros · 8 tópicos"],
                  "o toque no Outros (\(letra))", cena: "Ver gastos")
            XCTAssertFalse(app.buttons["verGastos"].exists, "o Outros fica sem o Ver gastos (\(letra))")
            // A voz do meio, e da leitura embaixo do anel, diz o valor inteiro, com centavos (spec `:496`): os 8 tópicos do
            // Outros somam R$ 175.499,30 dos R$ 842.317,45 da obra.
            let voz = "Outros · 8 tópicos, R$\u{00A0}175.499,30, 21% da obra"
            let falado = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", voz)).firstMatch
            XCTAssertTrue(falado.exists || falado.waitForExistence(timeout: 5),
                          "o valor inteiro na voz (\(letra)): \(rotulosDoOutros(app))")
            let ver = app.buttons["verGastos"]
            tocar(app, pontoDoAnel(anel, grau: estrutura, raio: 100), ate: ver, "o toque escolhe a Estrutura (\(letra))",
                  cena: "Ver gastos")
            XCTAssertGreaterThanOrEqual(ver.frame.height, altura, "o Ver gastos com \(altura) pt (\(letra)): \(ver.frame)")
            ver.tap()
            XCTAssertTrue(app.elemento("resumoDoTopico").waitForExistence(timeout: 10), "o Ver gastos abre a folha (\(letra))")
            XCTAssertTrue(app.elemento("tituloDaFolha").label.hasPrefix("Estrutura"), app.elemento("tituloDaFolha").label)
            app.terminate()
        }
    }
}

/// Os rótulos que começam por "Outros", para a mensagem de quando a voz do meio não é a esperada.
@MainActor private func rotulosDoOutros(_ app: XCUIApplication) -> [String] {
    app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Outros'")).allElementsBoundByIndex
        .map(\.label)
}

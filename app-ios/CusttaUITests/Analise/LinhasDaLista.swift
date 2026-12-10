import XCTest

/* A lista "Gastos por tópico" dos Gráficos (2a, tarefa 6): uma linha por tópico, do maior para o menor, que abre a folha do
   tópico; a linha do pedaço escolhido no anel acende, e a vizinha não; embaixo, "Inclui R$ … a vencer."; na letra de
   acessibilidade, três linhas por tópico. Com a entrada lenta, a lista aceita toque já no começo dela (spec :382). */
extension AnaliseUITests {
    /// O brilho do fundo da linha (a média dos três canais), 4 pt para dentro da borda esquerda, a meia altura, no print.
    @MainActor private func fundoDaLinha(_ linha: XCUIElement, app: XCUIApplication) -> Double {
        let imagem = XCUIScreen.main.screenshot().image.cgImage!
        let retrato = Retrato(imagem), escala = Double(imagem.width) / Double(app.frame.width)
        let x = Int((Double(linha.frame.minX) + 4) * escala), y = Int(Double(linha.frame.midY) * escala)
        let k = (y * retrato.largura + x) * 4
        return (Double(retrato.rgba[k]) + Double(retrato.rgba[k + 1]) + Double(retrato.rgba[k + 2])) / 3
    }

    /// Abre a folha pela linha e confere o título; fecha no ×.
    @MainActor private func abrirPelaLinhaDoAnel(_ app: XCUIApplication, _ linha: XCUIElement, nome: String) {
        linha.tap()
        XCTAssertTrue(app.elemento("resumoDoTopico").waitForExistence(timeout: 10), "a linha \(nome) abre a folha")
        XCTAssertTrue(app.elemento("tituloDaFolha").label.hasPrefix(nome), app.elemento("tituloDaFolha").label)
        app.buttons["fecharFolha"].tap()
        XCTAssertTrue(app.elemento("resumoDoTopico").waitForNonExistence(timeout: 5), "o × fecha")
    }

    @MainActor func testListaDoAnelAbreAFolhaDoTopicoEAcendeComOToque() {
        continueAfterFailure = false
        let app = abrirApp(conta: "senha", dados: "analise", abrir: "graficos:v1", argumentos: ["-custta.reduzirMovimento", "YES"])
        defer { app.terminate() }
        let anel = app.elemento("anelDosGraficos")
        XCTAssertTrue(anel.waitForExistence(timeout: 30), "o anel")
        let linhas = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'linhaDoAnel-'"))
        XCTAssertEqual(linhas.count, 14, "uma linha por tópico")
        let terreno = linhas.element(boundBy: 0), estrutura = linhas.element(boundBy: 1)
        XCTAssertTrue(terreno.label.hasPrefix("Terreno, 38%, R$\u{00A0}319.847,"), "a 1ª, a do maior, com o valor inteiro: \(terreno.label)")
        XCTAssertEqual(estrutura.identifier, "linhaDoAnel-estrutura")
        XCTAssertEqual(terreno.frame.height, 48, accuracy: 0.5, "a linha de 48 pt")
        let aVencer = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Inclui R$' AND label ENDSWITH ' a vencer.'"))
        XCTAssertEqual(aVencer.count, 1, "o a vencer embaixo da lista")
        XCTAssertEqual(aVencer.firstMatch.frame.minY - linhas.element(boundBy: 13).frame.maxY, 12, accuracy: 1,
                       "o a vencer 12 pt abaixo da última linha (parte1.js:349)")

        // A linha do pedaço escolhido acende (o texto a 10% sobre o vidro no escuro, a 7% no claro); a vizinha, não.
        let antes = (fundoDaLinha(estrutura, app: app), fundoDaLinha(terreno, app: app))
        tocar(app, pontoDoAnel(anel, grau: meioDaCor(1, coresAoLongoDoAnel(anel, app: app)), raio: 100),
              ate: anel.staticTexts["Estrutura"], "o toque escolhe a Estrutura", cena: "lista")
        let depois = (fundoDaLinha(estrutura, app: app), fundoDaLinha(terreno, app: app))
        XCTAssertGreaterThan(depois.0 - antes.0, 8, "a linha da Estrutura acende: \(antes.0) → \(depois.0)")
        XCTAssertLessThan(abs(depois.1 - antes.1), 3, "a do Terreno, não: \(antes.1) → \(depois.1)")

        // A linha abre a folha do tópico: a da Cerâmica, e a do menor, que o "Outros" junta.
        abrirPelaLinhaDoAnel(app, app.buttons["linhaDoAnel-revest"], nome: "Cerâmica")
        let menor = linhas.element(boundBy: 13)
        abrirPelaLinhaDoAnel(app, menor, nome: menor.label.components(separatedBy: ",")[0])
    }

    /// Na letra de acessibilidade, o nome, o % e o valor em três linhas: a linha passa de 3 × 36 pt (parte1.css:280-285). Com
    /// um pedaço escolhido, a leitura vem entre o anel e a lista, a 14 pt dela (o `margin: -2px 0 14px`, parte1.css:333).
    @MainActor func testListaDoAnelEmTresLinhasNaLetraMaxima() {
        continueAfterFailure = false
        let app = abrirApp(conta: "senha", dados: "analise", abrir: "graficos:v1",
                           argumentos: ["-custta.reduzirMovimento", "YES",
                                        "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        defer { app.terminate() }
        let anel = app.elemento("anelDosGraficos"), terreno = app.buttons["linhaDoAnel-terreno"]
        XCTAssertTrue(anel.waitForExistence(timeout: 30), "o anel")
        // Numa linha só, seriam ~91 pt: o nome de 63 e o recuo de 14 em cima e embaixo; em três, ~167.
        XCTAssertGreaterThan(terreno.frame.height, 140, "três linhas: \(terreno.frame)")
        // O nome cresce com a letra e quebra linha: o "Terreno" com os 63 pt de uma linha (~20 numa letra fixa) e o "Materiais
        // básicos" em duas. A auditoria não vê o texto de dentro do botão da linha, que tem rótulo próprio: a letra fixa e o
        // nome cortado em uma linha passaram nela (2a, tarefa 8).
        let nome = terreno.staticTexts["Terreno"], longo = app.buttons["linhaDoAnel-matbasicos"].staticTexts["Materiais básicos"]
        XCTAssertGreaterThan(nome.frame.height, 50, "o nome cresce com a letra: \(nome.frame)")
        XCTAssertGreaterThan(longo.frame.height, 100, "o nome longo em duas linhas: \(longo.frame)")
        let ver = app.buttons["verGastos"]
        tocar(app, pontoDoAnel(anel, grau: meioDaCor(1, coresAoLongoDoAnel(anel, app: app)), raio: 100), ate: ver,
              "o toque escolhe a Estrutura", cena: "lista na letra máxima")
        XCTAssertEqual(terreno.frame.minY - ver.frame.maxY, 14, accuracy: 1, "a lista 14 pt abaixo da leitura")
    }

    /// Com a entrada 60 vezes mais lenta (108 s), a linha abre a folha logo no começo dela: a entrada só põe toque no disco do
    /// anel. O toque vai pelo `tocar` (na VM lenta do iOS 26, o toque sintético já chegou 17 s atrasado ou se perdeu), e a
    /// folha tem de abrir até 90 s depois de o anel aparecer, com a entrada ainda andando: um toque que a entrada comesse não
    /// passaria na repetição.
    @MainActor func testListaDoAnelAceitaToqueDuranteAEntrada() {
        let app = abrirApp(conta: "senha", dados: "analise", abrir: "graficos:v1", argumentos: ["-custta.entradaLenta", "60"])
        defer { app.terminate() }
        let anel = app.elemento("anelDosGraficos")
        XCTAssertTrue(anel.waitForExistence(timeout: 30), "o anel")
        let aparece = Date.now
        let antes = coresAoLongoDoAnel(anel, app: app)
        XCTAssertFalse(antes.contains(6), "no começo da entrada, o último pedaço ainda não chegou: \(trechos(antes))")
        tocar(app, app.buttons["linhaDoAnel-revest"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)),
              ate: app.elemento("resumoDoTopico"), "a linha abre a folha durante a entrada", cena: "linha durante a entrada")
        XCTAssertLessThan(Date.now.timeIntervalSince(aparece), 90, "a folha abriu antes de a entrada de 108 s acabar")
    }
}

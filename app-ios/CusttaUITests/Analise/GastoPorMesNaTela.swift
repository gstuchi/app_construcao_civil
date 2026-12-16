import XCTest

/* O gasto por mês na tela dos Gráficos (2b, tarefa 3; mockup, parte1.js:175-205 e :355): o bloco 12 pt abaixo da evolução, com
   o título, a leitura do mês aceso com centavos, o gráfico como um elemento só (os rótulos dos eixos fora da árvore), a
   legenda das parcelas a vencer e os números. A Casa Alphaville (v1) tem parcelas a vencer e 21 meses; a Casa Morumbi
   (a7), 30 meses de gastos; a Casa Alphaville vendida (a1), parcelas depois da venda. */
extension AnaliseUITests {
    /// "outubro de 2026", na leitura e no valor do gráfico.
    private static let mesPorExtenso =
        "(janeiro|fevereiro|março|abril|maio|junho|julho|agosto|setembro|outubro|novembro|dezembro) de 20[0-9]{2}"

    /// Abre os Gráficos da obra e desliza até os números do gasto por mês à vista: o bloco fica embaixo da lista do anel.
    @MainActor func abrirOGastoPorMes(_ obra: String) -> XCUIApplication {
        let app = abrirApp(conta: "senha", dados: "analise", abrir: "graficos:\(obra)", argumentos: ["-custta.reduzirMovimento", "YES"])
        XCTAssertTrue(app.elemento("anelDosGraficos").waitForExistence(timeout: 30), "\(obra): o anel")
        let numeros = app.elemento("numerosDoGastoPorMes")
        for _ in 0..<12 {
            guard !(numeros.exists && numeros.isHittable) else { break }
            app.swipeUp(velocity: .slow)
            Thread.sleep(forTimeInterval: 0.5)
        }
        XCTAssertTrue(numeros.isHittable, "\(obra): os números à vista")
        return app
    }

    @MainActor func testGastoPorMesEmbaixoDoAnel() throws {
        continueAfterFailure = false
        let app = abrirOGastoPorMes("v1")
        defer { app.terminate() }
        let cabecalho = app.elemento("cabecalhoDoGastoPorMes"), leitura = app.elemento("leituraDoGastoPorMes")
        let grafico = app.elemento("gastoPorMes"), numeros = app.elemento("numerosDoGastoPorMes")
        XCTAssertEqual(cabecalho.label, "Gasto por mês")
        // A leitura e o valor do gráfico dizem o mesmo: o mês por extenso, o valor com centavos (parte1.js:227) e, no mês
        // de referência, "este mês" (o "·" da tela fica fora da voz).
        let falado = "^\(Self.mesPorExtenso), R\\$\\s[0-9.]+,[0-9]{2}(, este mês)?$"
        XCTAssertNotNil(leitura.label.range(of: falado, options: .regularExpression), "a leitura: \(leitura.label)")
        // O número grande à vista, com centavos: o rótulo do número mono é o texto dele, e o XCUITest o vê dentro da leitura.
        let numero = leitura.staticTexts.matching(NSPredicate(format: "label MATCHES %@", "^R\\$\\s[0-9.]+,[0-9]{2}$"))
        XCTAssertEqual(numero.count, 1, "o número com centavos: \(leitura.staticTexts.allElementsBoundByIndex.map(\.label))")
        XCTAssertEqual(grafico.label, "Gasto por mês")
        XCTAssertEqual(grafico.value as? String, leitura.label, "o valor do gráfico")
        // O gráfico é um elemento só: nenhum rótulo de eixo chega à árvore (decisão 2 do conselho de 09/12), nem por baixo
        // dele nem solto na tela, dentro do quadro dele.
        XCTAssertEqual(grafico.descendants(matching: .any).count, 0, "o gráfico sem filhos")
        let retrato = try app.scrollViews.firstMatch.snapshot()
        let dentro = arvore(retrato).filter { $0.identifier != "gastoPorMes" && $0.frame.intersects(grafico.frame.insetBy(dx: 1, dy: 1))
                                              && !$0.label.isEmpty }
        XCTAssertEqual(dentro.map(\.label), [], "nada da árvore no quadro do gráfico")
        let legenda = app.elemento("legendaDoGastoPorMes")
        XCTAssertEqual(legenda.label, "Pago, A vencer")
        // O ritmo do bloco, o do mockup: a leitura 10 pt acima do gráfico (.leitura, parte1.css:286), a legenda 8 abaixo dele
        // (.leg-graf, :295) e o fio dos números 14 abaixo dela (.stats, :301).
        XCTAssertEqual(grafico.frame.minY - leitura.frame.maxY, 10, accuracy: 1, "a leitura 10 pt acima do gráfico")
        XCTAssertEqual(legenda.frame.minY - grafico.frame.maxY, 8, accuracy: 1, "a legenda 8 pt abaixo do gráfico")
        XCTAssertEqual(numeros.frame.minY - legenda.frame.maxY, 14, accuracy: 1, "o fio dos números 14 pt abaixo da legenda")
        XCTAssertFalse(app.elemento("avisoDos24MesesDoGastoPorMes").exists, "21 meses: sem o aviso dos 24")
        let rotulos = numeros.descendants(matching: .any).allElementsBoundByIndex.map(\.label).filter { !$0.isEmpty }
        XCTAssertTrue(rotulos.contains { $0.hasPrefix("Média por mês") } && rotulos.contains { $0.hasPrefix("Maior · ") }
                      && rotulos.contains { $0.hasPrefix("Meses") }, "os números: \(rotulos)")
        // O maior, dentro da janela do gráfico, sem o ano na tela; a voz diz o mês por extenso e com o ano, e o valor junto.
        XCTAssertTrue(rotulos.contains { $0.range(of: "^Maior · [a-z]{3}$", options: .regularExpression) != nil },
                      "o maior sem o ano: \(rotulos)")
        XCTAssertTrue(rotulos.contains { $0.range(of: "^Maior, \(Self.mesPorExtenso), R\\$\\s.+$", options: .regularExpression) != nil },
                      "a voz do maior: \(rotulos)")
        // O bloco 12 pt abaixo do da evolução, que termina na frase do a vencer: o recuo de baixo de um (16), a margem e o
        // recuo de cima do outro (16).
        XCTAssertEqual(cabecalho.frame.minY - app.elemento("foraDaEvolucao").frame.maxY, 44, accuracy: 1.5,
                       "o bloco do gasto por mês 12 pt abaixo do da evolução")
    }

    /// O que a Casa Alphaville não mostra. A Casa Morumbi (a7) tem 30 meses de gastos, o último no mês passado: o aviso
    /// dos 24 meses entre o gráfico e os números, sem legenda (nenhum mês a vencer), o mês aceso é o último com gasto
    /// (R$ 16.400,00, sem o "este mês") e os meses contam do 1º gasto a este mês, 31. O maior é o terreno, de 30 meses
    /// atrás, fora da janela do gráfico: o mês leva o ano ("Maior · jun/24"). A Casa Alphaville vendida (a1): o mês da
    /// venda aceso, e a legenda com "Depois da venda" (parte1.js:199).
    @MainActor func testGastoPorMesCortadoEVendido() {
        continueAfterFailure = false
        let mes = Self.mesPorExtenso
        let cenas: [(obra: String, leitura: String, aviso: Bool, legenda: String?, meses: String?)] = [
            ("a7", "^\(mes), R\\$\\s16\\.400,00$", true, nil, "31"),
            ("a1", "^\(mes), R\\$\\s[0-9.]+,[0-9]{2}, mês da venda$", false, "Pago, Depois da venda", nil),
        ]
        for cena in cenas {
            let app = abrirOGastoPorMes(cena.obra)
            defer { app.terminate() }
            let leitura = app.elemento("leituraDoGastoPorMes"), grafico = app.elemento("gastoPorMes")
            let numeros = app.elemento("numerosDoGastoPorMes"), aviso = app.elemento("avisoDos24MesesDoGastoPorMes")
            let legenda = app.elemento("legendaDoGastoPorMes")
            XCTAssertNotNil(leitura.label.range(of: cena.leitura, options: .regularExpression), "\(cena.obra): a leitura: \(leitura.label)")
            XCTAssertEqual(grafico.value as? String, leitura.label, "\(cena.obra): o valor do gráfico")
            XCTAssertEqual(aviso.exists, cena.aviso, "\(cena.obra): o aviso dos 24 meses")
            if cena.aviso {
                XCTAssertEqual(aviso.label, "Mostrando os últimos 24 meses.")
                // O aviso 10 pt abaixo do gráfico (.nota-fora, parte1.css:305) e o fio dos números 14 abaixo dele (.stats,
                // :301).
                XCTAssertEqual(aviso.frame.minY - grafico.frame.maxY, 10, accuracy: 1, "\(cena.obra): o aviso 10 abaixo do gráfico")
                XCTAssertEqual(numeros.frame.minY - aviso.frame.maxY, 14, accuracy: 1, "\(cena.obra): os números 14 abaixo do aviso")
            }
            XCTAssertEqual(legenda.exists ? legenda.label : nil, cena.legenda, "\(cena.obra): a legenda")
            if let meses = cena.meses {
                let rotulos = numeros.descendants(matching: .any).allElementsBoundByIndex.map(\.label)
                XCTAssertTrue(rotulos.contains { $0.hasPrefix("Meses") && $0.hasSuffix(meses) }, "\(cena.obra): os meses: \(rotulos)")
                // O terreno, fora da janela: o ano na tela, e a voz com o mês por extenso e o valor.
                XCTAssertTrue(rotulos.contains { $0.range(of: "^Maior · [a-z]{3}/[0-9]{2}$", options: .regularExpression) != nil },
                              "\(cena.obra): o maior com o ano: \(rotulos)")
                XCTAssertTrue(rotulos.contains { $0.range(of: "^Maior, \(mes), R\\$\\s250 mil$", options: .regularExpression) != nil },
                              "\(cena.obra): a voz do maior: \(rotulos)")
            }
        }
    }
}

@MainActor private func arvore(_ no: XCUIElementSnapshot) -> [XCUIElementSnapshot] { [no] + no.children.flatMap(arvore) }

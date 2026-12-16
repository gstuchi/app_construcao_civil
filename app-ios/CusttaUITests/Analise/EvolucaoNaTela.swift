import XCTest

/* A evolução na tela dos Gráficos (2c, tarefa 4; mockup, parte1.js:146-173 e :354): o bloco 12 pt abaixo do anel e acima do
   gasto por mês, com o título, a leitura do último ponto (" · até hoje", ou " · até a venda"), o gráfico como um elemento
   só (os rótulos dos eixos fora da árvore), a legenda das duas linhas e, embaixo, em âmbar, o que ficou fora do gráfico (as
   parcelas a vencer, ou o gasto com data depois da venda) e o aviso dos 24 meses. A Casa Alphaville (v1) tem parcelas a
   vencer; a vendida (a1), gastos depois da venda; a Casa Morumbi (a7), 30 meses de gastos; o Terreno Granja (a3), um
   gasto só, no dia 5 deste mês sem passar de hoje (`desteMes`, VitrineDaAnalise.swift): a série dele tem um ponto em todo
   dia do mês. A Casa Atibaia (a10) só tem gastos depois de hoje: a evolução vazia, com o que ficou fora. As marcas do mês
   único ficam no teste hospedado (EvolucaoTests). */
extension AnaliseUITests {
    /// "outubro de 2026", na leitura e no valor do gráfico.
    private static let mesDaEvolucao =
        "(janeiro|fevereiro|março|abril|maio|junho|julho|agosto|setembro|outubro|novembro|dezembro) de 20[0-9]{2}"

    /// O valor com centavos ("R$ 776.817,45"), como a leitura o fala.
    private static let valorDaEvolucao = "R\\$\\s[0-9.]+,[0-9]{2}"

    /// Abre os Gráficos da obra e desliza até a legenda da evolução à vista: o bloco fica embaixo da lista do anel.
    @MainActor func abrirAEvolucao(_ obra: String) -> XCUIApplication {
        let app = abrirApp(conta: "senha", dados: "analise", abrir: "graficos:\(obra)", argumentos: ["-custta.reduzirMovimento", "YES"])
        XCTAssertTrue(app.elemento("anelDosGraficos").waitForExistence(timeout: 30), "\(obra): o anel")
        let legenda = app.elemento("legendaDaEvolucao")
        for _ in 0..<12 {
            guard !(legenda.exists && legenda.isHittable) else { break }
            app.swipeUp(velocity: .slow)
            Thread.sleep(forTimeInterval: 0.5)
        }
        XCTAssertTrue(legenda.isHittable, "\(obra): a legenda à vista")
        return app
    }

    @MainActor func testEvolucaoEntreOAnelEOGastoPorMes() throws {
        continueAfterFailure = false
        let app = abrirAEvolucao("v1")
        defer { app.terminate() }
        let cabecalho = app.elemento("cabecalhoDaEvolucao"), leitura = app.elemento("leituraDaEvolucao")
        let grafico = app.elemento("evolucao"), legenda = app.elemento("legendaDaEvolucao"), fora = app.elemento("foraDaEvolucao")
        XCTAssertEqual(cabecalho.label, "Evolução da obra")
        // A leitura do último ponto, o de hoje, fala as duas séries pelo nome, com centavos, e sem o "·" da tela (spec
        // `:484`).
        let (mes, valor) = (Self.mesDaEvolucao, Self.valorDaEvolucao)
        let falado = "^\(mes), até hoje, gasto \(valor), no banco já seria \(valor)$"
        XCTAssertNotNil(leitura.label.range(of: falado, options: .regularExpression), "a leitura: \(leitura.label)")
        // Os dois números à vista, com centavos: o gasto, no número grande, e o corrigido, na frase do banco.
        let numeros = leitura.staticTexts.matching(NSPredicate(format: "label MATCHES %@", "^R\\$\\s[0-9.]+,[0-9]{2}$"))
        XCTAssertEqual(numeros.count, 1, "o gasto com centavos: \(leitura.staticTexts.allElementsBoundByIndex.map(\.label))")
        let banco = leitura.staticTexts.matching(NSPredicate(format: "label MATCHES %@", "^no banco já seria R\\$\\s?[0-9.]+,[0-9]{2}$"))
        XCTAssertEqual(banco.count, 1, "o corrigido na frase: \(leitura.staticTexts.allElementsBoundByIndex.map(\.label))")
        XCTAssertEqual(grafico.label, "Evolução da obra")
        XCTAssertEqual(grafico.value as? String, leitura.label, "o valor do gráfico")
        // O gráfico é um elemento só: nenhum rótulo de eixo chega à árvore, nem por baixo dele nem solto na tela, dentro
        // do quadro dele.
        XCTAssertEqual(grafico.descendants(matching: .any).count, 0, "o gráfico sem filhos")
        let retrato = try app.scrollViews.firstMatch.snapshot()
        let dentro = arvore(retrato).filter { $0.identifier != "evolucao" && $0.frame.intersects(grafico.frame.insetBy(dx: 1, dy: 1))
                                              && !$0.label.isEmpty }
        XCTAssertEqual(dentro.map(\.label), [], "nada da árvore no quadro do gráfico")
        XCTAssertEqual(legenda.label, "Gasto, Corrigido pelo banco")
        XCTAssertNotNil(fora.label.range(of: "^Fora do gráfico: \(valor) a vencer \\(depois de hoje\\)\\.$", options: .regularExpression),
                        "a frase do que ficou fora: \(fora.label)")
        XCTAssertFalse(app.elemento("avisoDos24MesesDaEvolucao").exists, "21 meses: sem o aviso dos 24")
        // O ritmo do bloco, o do mockup: a leitura 10 pt acima do gráfico (.leitura, parte1.css:286), a legenda 8 abaixo
        // dele (.leg-graf, :295) e a frase 10 abaixo dela (.nota-fora, :305).
        XCTAssertEqual(grafico.frame.minY - leitura.frame.maxY, 10, accuracy: 1, "a leitura 10 pt acima do gráfico")
        XCTAssertEqual(legenda.frame.minY - grafico.frame.maxY, 8, accuracy: 1, "a legenda 8 pt abaixo do gráfico")
        XCTAssertEqual(fora.frame.minY - legenda.frame.maxY, 10, accuracy: 1, "a frase 10 pt abaixo da legenda")
        // O bloco 12 pt abaixo do do anel: o recuo de baixo de um (16), a margem e o recuo de cima do outro (16).
        XCTAssertEqual(cabecalho.frame.minY - app.elemento("aVencerDoAnel").frame.maxY, 44, accuracy: 1.5,
                       "o bloco da evolução 12 pt abaixo do do anel")
    }

    /// O que a Casa Alphaville não mostra. A Casa Morumbi (a7) tem 30 meses de gastos, o último no mês passado: a série vai
    /// até hoje, passa de 24 meses e mostra os últimos 24, com o aviso 10 pt abaixo da legenda, sem frase (nada a vencer).
    /// A Casa Alphaville vendida (a1) para na venda: " · até a venda" na leitura, e a frase do gasto com data depois dela. O
    /// Terreno Granja (a3) tem um ponto só: a leitura dele, sem aviso e sem frase.
    /// Só com gastos depois de hoje (a a10), a evolução fica vazia: o "Sem gastos ainda." no lugar da leitura, do gráfico
    /// e da legenda (o vazio do mockup, parte1.js:354) e, embaixo, em âmbar, o que ficou fora, como na obra com gráfico.
    @MainActor func testEvolucaoVaziaComOFora() {
        continueAfterFailure = false
        let app = abrirApp(conta: "senha", dados: "analise", abrir: "graficos:a10",
                           argumentos: ["-custta.reduzirMovimento", "YES", "-custta.blocoNoAlto", "evolucao"])
        defer { app.terminate() }
        let vazio = app.elemento("vazioDaEvolucao")
        XCTAssertTrue(vazio.waitForExistence(timeout: 30), "o vazio da evolução")
        XCTAssertEqual(app.elemento("cabecalhoDaEvolucao").label, "Evolução da obra")
        XCTAssertEqual(vazio.label, "Sem gastos ainda.")
        let fora = app.elemento("foraDaEvolucao")
        XCTAssertEqual(fora.label, "Fora do gráfico: R$\u{a0}64.500,00 a vencer (depois de hoje).")
        XCTAssertGreaterThan(fora.frame.minY, vazio.frame.maxY, "o fora embaixo do vazio")
        for peca in ["leituraDaEvolucao", "evolucao", "legendaDaEvolucao"] {
            XCTAssertFalse(app.elemento(peca).exists, "sem \(peca) na evolução vazia")
        }
    }

    /// A reserva de altura na tela, na maior letra: a conferência da montagem. O portão é o ReservaDaLeituraTests, com
    /// a obra e o hoje fixos. O mês aceso vem do gancho (`-custta.mesAceso`), um lançamento por mês, sem arrasto. Com
    /// os dois meses antes do de hoje, o alto de cada gráfico fica no mesmo lugar, e nenhum texto da árvore começa com
    /// o nome de um mês que não é o aceso: as leituras escondidas dos outros meses ficam fora da voz. Na Casa
    /// Alphaville de 14/12/2026, os dois meses são novembro e outubro, com 52 pt de salto nos dois gráficos antes da
    /// reserva; a força do teste depende dos nomes dos meses do dia.
    @MainActor func testReservaDaLeituraNaMaiorLetra() throws {
        continueAfterFailure = false
        let nomes = ["janeiro", "fevereiro", "março", "abril", "maio", "junho", "julho", "agosto", "setembro",
                     "outubro", "novembro", "dezembro"]
        let hoje = Calendar(identifier: .gregorian).dateComponents([.year, .month], from: .now)
        let atual = try XCTUnwrap(hoje.year) * 12 + (try XCTUnwrap(hoje.month)) - 1
        let outroMes = try NSRegularExpression(pattern: "^\(Self.mesDaEvolucao)")
        var altos: [[CGFloat]] = []
        for atras in [1, 2] {
            let (ano, mes) = ((atual - atras) / 12, (atual - atras) % 12 + 1)
            let aceso = String(format: "%04d-%02d", ano, mes), nome = "\(nomes[mes - 1]) de \(ano)"
            let maiorLetra = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
            let app = abrirApp(conta: "senha", dados: "analise", abrir: "graficos:v1",
                               argumentos: ["-custta.reduzirMovimento", "YES", "-custta.mesAceso", aceso] + maiorLetra)
            for grafico in ["evolucao", "gastoPorMes"] {
                let elemento = app.elemento(grafico)
                XCTAssertTrue(elemento.waitForExistence(timeout: 30), "\(aceso): o gráfico \(grafico)")
                // O mês do gancho chega depois de a tela abrir: espera o valor do gráfico com ele.
                let comOMes = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                    (elemento.value as? String)?.hasPrefix(nome) == true
                }, object: nil)
                XCTAssertEqual(XCTWaiter().wait(for: [comOMes], timeout: 10), .completed,
                               "\(aceso): \(grafico) com \(nome)")
            }
            // A reserva mede as leituras escondidas depois do layout e pede outro: o alto dos gráficos vale com a tela
            // assentada, quando duas leituras seguidas, a 0,3 s uma da outra, dão o mesmo.
            var alto = ["evolucao", "gastoPorMes"].map { app.elemento($0).frame.minY }
            for _ in 0..<10 {
                Thread.sleep(forTimeInterval: 0.3)
                let agora = ["evolucao", "gastoPorMes"].map { app.elemento($0).frame.minY }
                if agora == alto { break }
                alto = agora
            }
            altos.append(alto)
            let textos = arvore(try app.snapshot()).flatMap { [$0.label, $0.value as? String ?? ""] }
            let vazados = textos.filter { texto in
                !texto.hasPrefix(nome)
                    && outroMes.firstMatch(in: texto, range: NSRange(texto.startIndex..., in: texto)) != nil
            }
            XCTAssertEqual(vazados, [], "\(aceso): a voz tem a leitura de outro mês")
            app.terminate()
        }
        print("reserva da leitura na tela | o alto da evolução e do gasto por mês, no mês passado e no anterior:"
              + " \(altos)")
        XCTAssertEqual(altos[0][0], altos[1][0], accuracy: 0.5, "a evolução andou: \(altos)")
        XCTAssertEqual(altos[0][1], altos[1][1], accuracy: 0.5, "o gasto por mês andou: \(altos)")
    }

    @MainActor func testEvolucaoCortadaEVendida() {
        continueAfterFailure = false
        let (mes, valor) = (Self.mesDaEvolucao, Self.valorDaEvolucao)
        let cenas: [(obra: String, leitura: String, aviso: Bool, fora: String?)] = [
            ("a7", "^\(mes), até hoje, gasto \(valor), no banco já seria \(valor)$", true, nil),
            ("a1", "^\(mes), até a venda, gasto \(valor), no banco já seria \(valor)$", false,
             "^Fora do gráfico: \(valor) com data depois da venda\\.$"),
            ("a3", "^\(mes), até hoje, gasto R\\$\\s120\\.000,00, no banco já seria \(valor)$", false, nil),
        ]
        for cena in cenas {
            let app = abrirAEvolucao(cena.obra)
            defer { app.terminate() }
            let leitura = app.elemento("leituraDaEvolucao"), grafico = app.elemento("evolucao")
            let legenda = app.elemento("legendaDaEvolucao"), aviso = app.elemento("avisoDos24MesesDaEvolucao")
            let fora = app.elemento("foraDaEvolucao")
            XCTAssertNotNil(leitura.label.range(of: cena.leitura, options: .regularExpression), "\(cena.obra): a leitura: \(leitura.label)")
            XCTAssertEqual(grafico.value as? String, leitura.label, "\(cena.obra): o valor do gráfico")
            XCTAssertEqual(aviso.exists, cena.aviso, "\(cena.obra): o aviso dos 24 meses")
            if cena.aviso {
                XCTAssertEqual(aviso.label, "Mostrando os últimos 24 meses.")
                XCTAssertEqual(aviso.frame.minY - legenda.frame.maxY, 10, accuracy: 1, "\(cena.obra): o aviso 10 abaixo da legenda")
            }
            XCTAssertEqual(fora.exists, cena.fora != nil, "\(cena.obra): a frase do que ficou fora")
            if let frase = cena.fora {
                XCTAssertNotNil(fora.label.range(of: frase, options: .regularExpression), "\(cena.obra): a frase: \(fora.label)")
                XCTAssertEqual(fora.frame.minY - legenda.frame.maxY, 10, accuracy: 1, "\(cena.obra): a frase 10 abaixo da legenda")
            }
        }
    }
}

@MainActor private func arvore(_ no: XCUIElementSnapshot) -> [XCUIElementSnapshot] { [no] + no.children.flatMap(arvore) }

import XCTest

/* O Relatório de verdade (etapa 4, PR 3a), numa List como a da obra: o alto na grade, os blocos na ordem do relatorioObra, o
   tópico que abre com os gastos dele e o fim. O corrigido muda com o dia, e os rótulos são conferidos pelo que não muda. Os testes
   sem toque vêm antes dos outros na ordem alfabética: a VM do iOS 26 pode perder os primeiros toques do job. */
extension RelatorioUITests {
    /// O título solto 4 pt abaixo da barra, a cápsula da obra 4 pt abaixo dele, a cápsula de metadados e o sólido a 16 pt, e
    /// os blocos a 12, todos a 16 pt da borda e, do sólido para baixo, na largura da coluna.
    @MainActor func testAltoDoRelatorioNaGrade() {
        continueAfterFailure = false
        let app = abrirORelatorio("v1", dados: "vitrine")
        let total = app.elemento("totalDoRelatorio")
        XCTAssertTrue(total.waitForExistence(timeout: 30), "o sólido")
        continueAfterFailure = true
        let titulo = app.elemento("tituloDoRelatorio"), obra = app.elemento("obraDaAnalise"), meta = app.elemento("metadadosDoRelatorio")
        XCTAssertEqual(titulo.label, "Relatório")
        XCTAssertEqual(obra.label, "Casa Alphaville")
        XCTAssertTrue(meta.label.hasPrefix("Em construção, começou em ")
                      && meta.label.contains(", Correção de 1% ao mês, da data de cada gasto até hoje ("), meta.label)
        XCTAssertTrue(total.label.hasPrefix("Total da obra, 46 gastos, R$\u{a0}842.317,45, Corrigido pelo banco, R$\u{a0}")
                      && total.label.contains(", Correção, +R$\u{a0}"), total.label)

        let largura = app.windows.firstMatch.frame.width
        let blocos = ["terreno", "estrutura", "revest"].map { app.elemento("topicoDoRelatorio-\($0)").frame }
        XCTAssertEqual(titulo.frame.minY - app.navigationBars["Relatório"].frame.maxY, 4, accuracy: 1.5, "o título 4 pt abaixo da barra")
        XCTAssertEqual(obra.frame.minY - titulo.frame.maxY, 4, accuracy: 1.5, "a cápsula da obra 4 pt abaixo do título")
        XCTAssertEqual(meta.frame.minY - obra.frame.maxY, 16, accuracy: 0.5, "a cápsula de metadados 16 pt abaixo da obra")
        XCTAssertEqual(total.frame.minY - meta.frame.maxY, 16, accuracy: 0.5, "o sólido 16 pt abaixo da cápsula")
        XCTAssertEqual(titulo.frame.minX, 16, accuracy: 0.5, "o título na borda de 16 pt")
        XCTAssertEqual(obra.frame.minX, 16, accuracy: 0.5, "a cápsula da obra na borda de 16 pt")
        for (nome, quadro) in [("o sólido", total.frame)] + zip(["Terreno", "Estrutura", "Cerâmica"], blocos) {
            XCTAssertEqual(quadro.minX, 16, accuracy: 0.5, "\(nome) na borda de 16 pt")
            XCTAssertEqual(quadro.width, largura - 32, accuracy: 0.5, "\(nome) na largura da coluna")
        }
        for (acima, bloco) in zip([total.frame] + blocos, blocos) {
            XCTAssertEqual(bloco.minY - acima.maxY, 12, accuracy: 0.5, "12 pt entre os blocos")
        }
        // O anel do VoiceOver abraça a peça, e não a linha da List.
        XCTAssertLessThan(titulo.frame.width, largura - 32 - 40, "o anel do título: \(titulo.frame)")
        XCTAssertLessThan(obra.frame.width, largura - 32 - 40, "o anel da cápsula da obra: \(obra.frame)")
    }

    /// Os 5 tópicos da Casa Granja Viana, do maior bruto para o menor, com o "Outros" no lugar dele e não no fim, e a venda
    /// estimada embaixo. O fim para 48 pt acima da cápsula de abas.
    @MainActor func testBlocosNaOrdemEOFimAcimaDaCapsula() {
        continueAfterFailure = false
        let app = abrirORelatorio("a6", dados: "analise")
        let fim = app.elemento("fimDoRelatorio")
        XCTAssertTrue(app.elemento("totalDoRelatorio").waitForExistence(timeout: 30), "o sólido")
        app.rolarAte(fim)
        // Os botões das abas ficam 4 pt para dentro do vidro da cápsula (FolgaDaCapsulaUITests).
        let ar = { app.buttons["aba-obras"].frame.minY - 4 - fim.frame.maxY }
        for _ in 0..<4 where ar() < 44 { app.swipeUp() }          // um arrasto pode se perder na VM
        continueAfterFailure = true
        XCTAssertEqual(ar(), 48, accuracy: 4, "o ar entre o fim e a cápsula de abas")
        XCTAssertTrue(app.elemento("tituloPequenoDaBarra").waitForExistence(timeout: 5), "rolada a tela, o título passa para a barra")
        let textos = [("terreno", "Terreno, R$\u{a0}300.000,00, 1 gasto, 78,2%, corrigido R$\u{a0}"),
                      ("fundacao", "Fundação, R$\u{a0}64.200,00, 1 gasto, 16,7%, corrigido R$\u{a0}"),
                      ("projeto", "Documentação, R$\u{a0}18.500,00, 1 gasto, 4,8%, corrigido R$\u{a0}"),
                      ("outros", "Outros, R$\u{a0}950,00, 1 gasto, 0,2%, corrigido R$\u{a0}"),
                      ("extras", "Extras, R$\u{a0}180,00, 1 gasto, menos de 0,1%, corrigido R$\u{a0}")]
        var acima: CGRect?
        for (id, texto) in textos {
            let bloco = app.elemento("topicoDoRelatorio-\(id)")
            XCTAssertTrue(bloco.label.hasPrefix(texto), "\(id): \(bloco.label)")
            if let acima { XCTAssertEqual(bloco.frame.minY - acima.maxY, 12, accuracy: 0.5, "\(id) logo abaixo do anterior") }
            acima = bloco.frame
        }
        XCTAssertEqual(fim.frame.minY - (acima?.maxY ?? 0), 12, accuracy: 0.5, "o fim logo abaixo do último tópico")
        XCTAssertTrue(fim.label.hasPrefix("Venda estimada, R$\u{a0}900.000,00, Margem estimada (estimado − corrigido), R$\u{a0}"), fim.label)
    }

    /// A vendida: a correção para na venda, no texto e no sólido, e o fim mostra a venda e os dois lucros.
    @MainActor func testCorrecaoAteAVendaEOFimDaVendida() {
        continueAfterFailure = false
        let app = abrirORelatorio("v3", dados: "vitrine")
        let total = app.elemento("totalDoRelatorio")
        XCTAssertTrue(total.waitForExistence(timeout: 30), "o sólido")
        continueAfterFailure = true
        let meta = app.elemento("metadadosDoRelatorio")
        XCTAssertTrue(meta.label.hasPrefix("Vendida, começou em ") && meta.label.contains("da data de cada gasto até a venda ("), meta.label)
        XCTAssertTrue(total.label.contains(", Corrigido até a venda, R$\u{a0}"), total.label)
        let doTotal = valores(total.label)
        let fim = app.elemento("fimDoRelatorio")
        app.rolarAte(fim)
        XCTAssertTrue(fim.label.hasPrefix("Venda em ") && fim.label.contains(", Lucro bruto (venda − gasto), ")
                      && fim.label.contains(", Acima do banco (venda − corrigido), "), fim.label)
        // Os números mudam com o dia, e a conta entre eles, não: o corrigido passa do bruto, o único tópico tem o corrigido do
        // total, e o "Acima do banco" é a venda menos ele.
        let doTopico = valores(app.elemento("topicoDoRelatorio-outros").label), doFim = valores(fim.label)
        guard doTotal.count == 3, doTopico.count == 2, doFim.count == 3 else { return XCTFail("\(doTotal), \(doTopico) e \(doFim)") }
        XCTAssertGreaterThan(doTotal[1], doTotal[0], "a correção, com a taxa da conta")
        XCTAssertEqual(doTotal[2], doTotal[1] - doTotal[0], accuracy: 0.011, "a linha da correção")
        XCTAssertEqual(doTopico[1], doTotal[1], accuracy: 0.001, "o corrigido do tópico")
        XCTAssertEqual(doFim[2], doFim[0] - doTotal[1], accuracy: 0.011, "o acima do banco")
    }

    /// Os valores em dinheiro de um rótulo, na ordem: "R$ 976.000,00, Correção, +R$ 147.266,66" dá 976000 e 147266,66.
    private func valores(_ rotulo: String) -> [Double] {
        rotulo.components(separatedBy: "R$\u{a0}").dropFirst().compactMap { (pedaco: String) -> Double? in
            let numero = pedaco.prefix { c in c.isNumber || c == "." || c == "," }
            let limpo = numero.replacingOccurrences(of: ".", with: "").split(separator: ",").joined(separator: ".")
            return Double(limpo)
        }
    }

    /// Sem gastos (a Casa Cotia): o título e as duas cápsulas, sem o sólido de R$ 0,00, sem bloco e sem fim.
    @MainActor func testSemGastosFicamOTituloEAsCapsulas() {
        let app = abrirORelatorio("a2", dados: "analise")
        XCTAssertTrue(app.elemento("metadadosDoRelatorio").waitForExistence(timeout: 30), "a cápsula de metadados")
        XCTAssertEqual(app.elemento("tituloDoRelatorio").label, "Relatório")
        XCTAssertEqual(app.elemento("obraDaAnalise").label, "Casa Cotia")
        XCTAssertFalse(app.elemento("totalDoRelatorio").exists, "sem o sólido")
        XCTAssertFalse(app.elemento("fimDoRelatorio").exists, "sem o fim")
    }

    /// O tópico abre no toque do cabeçalho, com os gastos dele do mais antigo para o mais novo, entre o cabeçalho, que fica onde
    /// estava, e o bloco de baixo, que desce; e fecha no mesmo lugar. Tocar num gasto não fecha, abrir um não mexe no outro, e o
    /// que saiu da tela aberto volta aberto.
    @MainActor func testTopicoAbreEFechaNoCabecalho() {
        continueAfterFailure = false
        let app = abrirORelatorio("v1", dados: "vitrine")
        let terreno = app.elemento("topicoDoRelatorio-terreno"), estrutura = app.elemento("topicoDoRelatorio-estrutura")
        XCTAssertTrue(app.cabecalho("terreno", "fechado").waitForExistence(timeout: 30), "o Terreno fechado: \(terreno.value ?? "")")
        let antes = terreno.frame
        alternar(app, "terreno", para: "aberto")
        continueAfterFailure = true
        let gastos = ["g001", "g004"].map { app.elemento("gastoDoRelatorio-\($0)") }
        let textos = [("Entrada do terreno", "R$\u{a0}199.847,85, corrigido R$\u{a0}"),
                      ("Parcela final do terreno", "R$\u{a0}120.000,00, corrigido R$\u{a0}")]
        var corrigidos = 0.0
        for (gasto, (descricao, valor)) in zip(gastos, textos) {
            XCTAssertTrue(gasto.waitForExistence(timeout: 10), descricao)
            // Só a descrição e a data: o Relatório não mostra o pagamento.
            XCTAssertNotNil(gasto.label.range(of: "^\(descricao)\\. \\d+º? de \\p{L}+ de \\d{4}$", options: .regularExpression), gasto.label)
            let falado = gasto.value as? String ?? ""
            XCTAssertTrue(falado.hasPrefix(valor), falado)
            corrigidos += valores(falado).last ?? 0
            // O que se vê é o que se ouve: a descrição, o valor, a data curta e o corrigido.
            let vistos = gasto.staticTexts.allElementsBoundByIndex.map(\.label), daFala = falado.components(separatedBy: ", corrigido ")
            XCTAssertEqual(vistos, [descricao, daFala[0], dataCurta(gasto.label), "corrigido", daFala.last ?? ""])
            XCTAssertEqual(gasto.elementType, .staticText, "o gasto não é botão: tocar nele não faz nada")
            XCTAssertEqual(gasto.frame.minX, antes.minX + 18, accuracy: 0.5, "na grade do cabeçalho")
            XCTAssertEqual(gasto.frame.maxX, antes.maxX - 18, accuracy: 0.5, "o número também")
        }
        XCTAssertEqual(corrigidos, valores(terreno.label).last ?? 0, accuracy: 0.011, "os corrigidos dos gastos somam o do tópico")
        XCTAssertEqual(terreno.frame, antes, "o cabeçalho no lugar, só com a altura dele")
        XCTAssertGreaterThanOrEqual(gastos[0].frame.minY, antes.maxY, "o mais antigo embaixo do cabeçalho")
        XCTAssertGreaterThanOrEqual(gastos[1].frame.minY, gastos[0].frame.maxY, "o mais novo embaixo dele")
        XCTAssertEqual(estrutura.frame.minY - gastos[1].frame.maxY, 36.5, accuracy: 1, "do texto à borda, 12,5 da linha e 12 do bloco; e 12 até o de baixo")
        XCTAssertEqual(estrutura.value as? String, "fechado", "o outro tópico fica como estava")

        gastos[0].tap()
        alternar(app, "estrutura", para: "aberto")
        XCTAssertEqual(terreno.value as? String, "aberto", "tocar no gasto ou abrir outro tópico não fecha este")
        alternar(app, "terreno", para: "fechado")
        XCTAssertFalse(gastos[0].exists || gastos[1].exists, "fechado, sem os gastos")
        XCTAssertEqual(estrutura.frame.minY - terreno.frame.maxY, 12, accuracy: 0.5, "o bloco de baixo logo depois do cabeçalho")
        XCTAssertEqual(estrutura.value as? String, "aberto", "e ainda aberto")
        // A List desfaz a célula que sai da tela: o que está aberto mora na tela, e não nela.
        for _ in 0..<6 where estrutura.exists { app.swipeUp(velocity: .fast) }
        XCTAssertFalse(estrutura.exists, "o tópico não saiu da tela")
        for _ in 0..<8 where !(estrutura.exists && estrutura.isHittable) { app.swipeDown(velocity: .fast) }
        XCTAssertEqual(estrutura.value as? String, "aberto", "de volta à tela, ainda aberto")
    }

    /// "26 de outubro de 2025", na fala, é "26/10/25" na tela.
    private func dataCurta(_ falado: String) -> String {
        let formato = DateFormatter()
        formato.locale = Locale(identifier: "pt_BR")
        formato.dateFormat = "d 'de' MMMM 'de' yyyy"
        let porExtenso = (falado.components(separatedBy: ". ").last ?? "").replacingOccurrences(of: "º", with: "")
        guard let dia = formato.date(from: porExtenso) else { return "data que não leio: \(falado)" }
        formato.dateFormat = "dd/MM/yy"
        return formato.string(from: dia)
    }

    /// Toca no cabeçalho do tópico, acima da cápsula de abas, até ele dizer o estado pedido. O toque vai a 4 pt da borda:
    /// o cabeçalho responde inteiro, e não só em cima dos textos.
    @MainActor func alternar(_ app: XCUIApplication, _ id: String, para estado: String) {
        let cabecalho = app.elemento("topicoDoRelatorio-\(id)")
        app.rolarAte(cabecalho)
        tocar(app, cabecalho.coordinate(withNormalizedOffset: CGVector(dx: 0.99, dy: 0.5)), ate: app.cabecalho(id, estado), "\(id) \(estado)",
              cena: "o tópico do Relatório")
    }

    @MainActor func abrirORelatorio(_ id: String, dados: String, argumentos: [String] = [], movimento: Bool = false) -> XCUIApplication {
        abrirApp(conta: "senha", dados: dados, abrir: "relatorio:\(id)",
                 argumentos: (movimento ? [] : ["-custta.reduzirMovimento", "YES"]) + argumentos)
    }
}

extension XCUIApplication {
    /// O cabeçalho de um tópico do Relatório no estado dado, "aberto" ou "fechado".
    @MainActor func cabecalho(_ id: String, _ estado: String) -> XCUIElement {
        descendants(matching: .any).matching(NSPredicate(format: "identifier == %@ AND value == %@", "topicoDoRelatorio-\(id)", estado)).firstMatch
    }
}

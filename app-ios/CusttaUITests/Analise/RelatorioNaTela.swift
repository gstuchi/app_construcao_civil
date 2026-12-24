import XCTest

/* O Relatório de verdade (etapa 4, PR 3a, tarefa 1), numa List como a da obra: o alto na grade, os blocos fechados na ordem do
   relatorioObra e o fim. O corrigido muda com o dia, e os rótulos são conferidos pelo que não muda. Os testes sem toque vêm antes
   dos outros na ordem alfabética: a VM do iOS 26 pode perder os primeiros toques do job. */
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
        let textos = [("terreno", "Terreno, R$\u{a0}300.000,00, 1 gasto · 78,2%, corrigido, R$\u{a0}"),
                      ("fundacao", "Fundação, R$\u{a0}64.200,00, 1 gasto · 16,7%, corrigido, R$\u{a0}"),
                      ("projeto", "Documentação, R$\u{a0}18.500,00, 1 gasto · 4,8%, corrigido, R$\u{a0}"),
                      ("outros", "Outros, R$\u{a0}950,00, 1 gasto · 0,2%, corrigido, R$\u{a0}"),
                      ("extras", "Extras, R$\u{a0}180,00, 1 gasto · <0,1%, corrigido, R$\u{a0}")]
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

    @MainActor func abrirORelatorio(_ id: String, dados: String, argumentos: [String] = []) -> XCUIApplication {
        abrirApp(conta: "senha", dados: dados, abrir: "relatorio:\(id)", argumentos: ["-custta.reduzirMovimento", "YES"] + argumentos)
    }
}

import XCTest

/* As auditorias de acessibilidade das telas da análise (etapa 4, marco 2), no arquivo delas: o PR que só mexe na análise
   as roda nos jobs da etapa 4, sem as auditorias do resto do app (spec, "Portões por superfície"). A máquina é a do
   AuditoriaUITests (`AuditoriaDeTela`): o que fica de fora e por quê está lá. */
final class AuditoriaDaAnaliseUITests: XCTestCase, AuditoriaDeTela {
    /// O "Vale a pena?" na maior letra, com a conta inteira (a Casa Alphaville tem venda estimada): os campos um embaixo do
    /// outro, o veredito, a faixa com a lista e a tabela com um valor por linha, rolada até o fim; também com "Aumentar
    /// contraste" e com "Reduzir transparência". Antes de rolar, as teclas do preço abertas no lugar da cápsula.
    @MainActor func testValeAPenaNoMaiorTamanho() throws {
        for opcao in [[], ["-custta.aumentarContraste", "YES"], solido] {
            let app = abrirApp(conta: "senha", dados: "analise", abrir: "aba:valeAPena", argumentos: maiorLetra + parado + opcao)
            XCTAssertTrue(app.elemento("tituloValeAPena").waitForExistence(timeout: 10))
            try auditar(app, tiposDeAuditoria)
            try auditarComAsTeclasDoPreco(app, tiposDeAuditoria)
            for _ in 0..<6 {
                rolar(app)
                try auditar(app, tiposDeAuditoria)
            }
            app.terminate()
        }
    }

    /// O "Vale a pena?" com superfícies sólidas, no escuro e no claro: os campos, as teclas do preço, o veredito no sólido,
    /// a faixa e a tabela.
    @MainActor func testContrasteDoValeAPenaNosDoisTemas() throws {
        for tema in temas {
            let app = abrirApp(conta: "senha", dados: "analise", abrir: "aba:valeAPena",
                               argumentos: ["-custta.tema", tema] + solido + parado)
            XCTAssertTrue(app.elemento("tituloValeAPena").waitForExistence(timeout: 10))
            try auditar(app, [.contrast])
            try auditarComAsTeclasDoPreco(app, [.contrast])
            for _ in 0..<2 {
                rolar(app)
                try auditar(app, [.contrast])
            }
            app.terminate()
        }
    }

    /// Abre as teclas do preço, audita com elas à vista e fecha pelo "OK". Na maior letra, a linha do preço fica abaixo da
    /// dobra: a tela rola até ela antes do toque.
    @MainActor private func auditarComAsTeclasDoPreco(_ app: XCUIApplication, _ tipos: XCUIAccessibilityAuditType) throws {
        let preco = app.elemento("simPreco"), ok = app.buttons["teclasDoPreco-ok"]
        app.rolarAte(preco)
        guard tocar(app, preco, ate: ok, "as teclas do preço") else { return }
        // A rolagem que põe a linha do preço à vista vem depois das teclas: a auditoria espera a linha parar acima delas. O
        // teto é o da VM do iOS 26: na CI, os 5 s venceram com a linha já acima das teclas (run 45494341107).
        let teclas = app.elemento("teclasDoPreco")
        let aVista = NSPredicate { _, _ in preco.frame.maxY <= teclas.frame.minY }
        XCTAssertEqual(XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: aVista, object: nil)], timeout: 20), .completed,
                       "a linha do preço acima das teclas: \(preco.frame), \(teclas.frame)")
        try auditar(app, tipos)
        tocar(app, ok, ate: app.buttons["aba-valeAPena"], "o OK devolve a cápsula")
    }

    /// Toca e espera o que o toque faz aparecer; sem isso, toca de novo, até 4 toques. Na CI do iOS 26, o toque sintético
    /// desta cena chegou tarde ou se perdeu no backboardd do simulador, sem erro do XCTest. O levantar do OK chegou ao app
    /// 17 s depois do toque, com a espera de 5 s vencida (run 46086465727). O digitalizador virtual do toque entrou por duas
    /// threads ("unknown digitizer"; ou "ignoring digitizer event", que joga fora o toque para baixo), o resto do toque foi
    /// descartado e o botão não disparou: no preço (run 46081455800) e nos dois primeiros toques do job, os dois no preço,
    /// 41 s um do outro (run 46450063647). A corrida pega os primeiros toques depois do boot do simulador: em 8 jobs da CI,
    /// as 6 corridas em 314 toques vieram entre os 8 primeiros, no máximo duas seguidas; esta cena é a do 1º teste do job. A
    /// espera de 30 s cobre o atraso; os 4 toques, duas corridas seguidas com folga. Os dois toques daqui só abrem e fecham
    /// as teclas: um a mais não muda nada. Cada toque repetido vai para o log, com um print da tela.
    @discardableResult
    @MainActor private func tocar(_ app: XCUIApplication, _ alvo: XCUIElement, ate efeito: XCUIElement, _ oQue: String) -> Bool {
        for vez in 1...4 {
            guard alvo.exists, !efeito.exists else { break }
            if vez > 1 {
                let tentativa = "teclas do preço | \(vez)ª tentativa: \(oQue)"
                let foto = XCTAttachment(screenshot: app.screenshot())
                foto.name = tentativa
                foto.lifetime = .keepAlways
                XCTContext.runActivity(named: tentativa) { $0.add(foto) }
                Swift.print(tentativa)
            }
            alvo.tap()
            if efeito.waitForExistence(timeout: 30) { break }
        }
        let veio = efeito.exists
        XCTAssertTrue(veio, oQue)
        return veio
    }
}

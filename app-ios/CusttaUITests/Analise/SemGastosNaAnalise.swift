import XCTest
import notify

/* Os Gráficos e o Relatório sem gastos (etapa 4, PR 3a), na obra que ainda não tem gasto e na que perde o último noutro aparelho, com
   a tela aberta. No Relatório, o convite toma o lugar do total, dos tópicos e do fim. Na vendida, sem a dica: o + de lá não lança
   gasto nela. A cena com a lista no fim, na maior letra, mora com as da rolagem (RolagemDoRelatorio.swift). */
extension RelatorioUITests {
    private static let frase = "Sem gastos ainda.", dica = "Lance o primeiro gasto no + e o relatório aparece aqui."

    /// A Casa Cotia aberta já sem gastos: o convite, um elemento do tamanho do bloco, a 16 pt da cápsula de metadados e na largura dela.
    @MainActor func testSemGastosFicamOTituloAsCapsulasEOConvite() {
        let app = abrirORelatorio("a2", dados: "analise")
        guard conferirOConvite(app, obra: "Casa Cotia", fase: "Em construção", voz: "\(Self.frase) \(Self.dica)") else { return }
        let convite = app.elemento("vazioDoRelatorio"), meta = app.elemento("metadadosDoRelatorio").frame
        XCTAssertEqual(convite.frame.minY - meta.maxY, 16, accuracy: 0.5, "o convite 16 pt abaixo da cápsula")
        XCTAssertEqual(convite.frame.minX, meta.minX, accuracy: 0.5, "o convite na borda da cápsula")
        XCTAssertEqual(convite.frame.maxX, meta.maxX, accuracy: 0.5, "e na largura dela")
    }

    @MainActor func testUltimoGastoApagadoNoutroAparelhoDeixaOConvite() {
        apagarOUltimo("o4", gasto: "j1", topico: "estrutura", obra: "Residencial Jardim das Acácias, Bloco B, Casa 12",
                      fase: "Em construção", voz: "\(Self.frase) \(Self.dica)")
    }

    @MainActor func testUltimoGastoDaVendidaDeixaSoAFrase() {
        apagarOUltimo("o2", gasto: "h1", topico: "alvenaria", obra: "Sobrado Centro", fase: "Vendida", voz: Self.frase)
    }

    /// Os Gráficos da vendida, com o último gasto apagado noutro aparelho: só a frase, sem pedir o +. Nas outras fases a dica fica, e
    /// quem confere são os testes deles; este mora aqui porque o job deles já está cheio.
    @MainActor func testGraficosDaVendidaSemGastosNaoPedemOMais() {
        let app = abrirApp(conta: "senha", dados: "exemplo", abrir: "graficos:o2", argumentos: ["-custta.reduzirMovimento", "YES"],
                           extra: ["CUSTTA_APAGAR_REMOTO": "o2/h1@0"])
        XCTAssertTrue(app.elemento("anelDosGraficos").waitForExistence(timeout: 30), "o anel")
        notify_post("br.com.custta.falso.apagarRemoto")
        let vazio = app.elemento("vazioDosGraficos")
        XCTAssertTrue(vazio.waitForExistence(timeout: 30), "o vazio no lugar do anel")
        XCTAssertEqual(vazio.label, "Sem gastos ainda.")
    }

    /// O que a dica promete: com o convite na tela, o + lança na obra dele, e o Relatório volta com o valor da folha.
    @MainActor func testLancarPeloMaisTrazORelatorioDeVolta() {
        continueAfterFailure = false
        let app = abrirORelatorio("a2", dados: "analise")
        let convite = app.elemento("vazioDoRelatorio"), total = app.elemento("totalDoRelatorio")
        XCTAssertTrue(convite.waitForExistence(timeout: 30), "o convite")
        let lancado = lancarPeloMais(app)
        XCTAssertTrue(total.waitForExistence(timeout: 30), "o sólido de volta")
        continueAfterFailure = true
        XCTAssertTrue(app.navigationBars["Relatório"].exists, "no Relatório, e não na obra")
        XCTAssertTrue(total.label.hasPrefix("Total da obra, 1 gasto, \(lancado), Corrigido pelo banco, "), "\(total.label), e a folha disse \(lancado)")
        XCTAssertEqual(topicos(app).count, 1, "o tópico do gasto")
        XCTAssertEqual(topicos(app).firstMatch.value as? String, "fechado")
        XCTAssertTrue(convite.waitForNonExistence(timeout: 30), "sem o convite")
    }

    /// Abre com o tópico do gasto aberto, por argumento, e só avisa o outro aparelho depois de o gasto estar na tela.
    @MainActor private func apagarOUltimo(_ id: String, gasto: String, topico: String, obra: String, fase: String, voz: String) {
        let app = abrirORelatorio(id, dados: "exemplo", argumentos: ["-custta.topicosAbertos", topico],
                                  extra: ["CUSTTA_APAGAR_REMOTO": "\(id)/\(gasto)@0"])
        let linha = app.elemento("gastoDoRelatorio-\(gasto)")
        XCTAssertTrue(linha.waitForExistence(timeout: 30), "o gasto do tópico aberto")
        XCTAssertTrue(app.elemento("totalDoRelatorio").exists, "o sólido, antes")
        notify_post("br.com.custta.falso.apagarRemoto")
        guard conferirOConvite(app, obra: obra, fase: fase, voz: voz) else { return }
        XCTAssertTrue(linha.waitForNonExistence(timeout: 30), "sem o gasto")
    }

    /// O convite com a voz inteira, o título e as duas cápsulas, e nada que fale de gasto ou de venda.
    @MainActor private func conferirOConvite(_ app: XCUIApplication, obra: String, fase: String, voz: String) -> Bool {
        let convite = app.elemento("vazioDoRelatorio")
        guard convite.waitForExistence(timeout: 30) else { XCTFail("o convite não apareceu"); return false }
        XCTAssertEqual(convite.label, voz)
        XCTAssertEqual(app.elemento("tituloDoRelatorio").label, "Relatório")
        XCTAssertEqual(app.elemento("obraDaAnalise").label, obra)
        XCTAssertTrue(app.elemento("metadadosDoRelatorio").label.hasPrefix("\(fase), começou em "), app.elemento("metadadosDoRelatorio").label)
        XCTAssertTrue(app.elemento("totalDoRelatorio").waitForNonExistence(timeout: 30), "sem o sólido")
        XCTAssertTrue(topicos(app).firstMatch.waitForNonExistence(timeout: 30), "sem os tópicos")
        XCTAssertTrue(app.elemento("fimDoRelatorio").waitForNonExistence(timeout: 30), "sem o fim")
        return true
    }

    @MainActor private func topicos(_ app: XCUIApplication) -> XCUIElementQuery {
        app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'topicoDoRelatorio-'"))
    }

    /// Lança um gasto pelo + e devolve o valor que a folha mostrou antes do Salvar: uma tecla perdida na VM muda o número, e não o
    /// teste. O + e o "Avançar" vão uma vez só, com espera longa, como no GastoUITests: repetidos, cairiam dentro da folha. Com um
    /// `topico`, que a obra ainda não usa, o gasto vai para ele; sem, para o que a folha traz.
    @MainActor func lancarPeloMais(_ app: XCUIApplication, no topico: String? = nil) -> String {
        app.buttons["botaoMais"].tap()
        XCTAssertTrue(app.elemento("visorDoValor").waitForExistence(timeout: 30), "a folha do gasto")
        for tecla in 1...5 { app.buttons["tecla-\(tecla)"].tap() }
        app.buttons["confirmarValor"].tap()
        let linha = app.elemento("linhaValor")
        XCTAssertTrue(linha.waitForExistence(timeout: 30), "a linha do valor")
        let valor = linha.value as? String ?? ""
        if let topico {
            app.elemento("linhaTopico").tap()
            let opcao = app.buttons["topico-\(topico)"]
            XCTAssertTrue(opcao.waitForExistence(timeout: 30), "a lista dos tópicos")
            opcao.tap()
            XCTAssertTrue(linha.waitForExistence(timeout: 30), "de volta à folha")
        }
        app.buttons["salvarGasto"].tap()
        XCTAssertTrue(linha.waitForNonExistence(timeout: 30), "a folha desce")
        return valor
    }
}

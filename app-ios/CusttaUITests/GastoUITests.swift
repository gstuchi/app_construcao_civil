import XCTest
import notify

/* O gasto (etapa 2, PR 2), na obra da vitrine (46 lançamentos): lançar no Pix (com e sem rede) e no cartão parcelado,
   editar (a descrição e o valor no teclado), apagar arrastando e pela folha, a parcela (só esta ou a compra toda),
   descartar pelo × e puxando a folha, o voltar pela borda dentro da folha, o repetido, o `nao-carregado` e a folha que
   fecha quando outro aparelho apaga o gasto. */
@MainActor
final class GastoUITests: XCTestCase {
    private func abrirObra(_ argumentos: [String] = []) -> XCUIApplication {
        let app = abrirApp(conta: "senha", dados: "vitrine", abrir: "obra:v1", argumentos: argumentos)
        XCTAssertTrue(app.elemento("tituloDaObra").waitForExistence(timeout: 10))
        return app
    }

    /// + → o valor no teclado, conferido no visor → "Avançar", conferido na linha do valor. Na VM o toque chega até 17 s
    /// atrasado, e as esperas depois do + e do "Avançar" são de 30 s, sem repetir esses toques: um + repetido cairia na folha.
    /// Elas não conferem antes na hora: a 1ª olhada do waitForExistence, ~1 s depois, deixa a folha acabar de trocar de passo.
    /// Com a conferência na hora, o × do testFecharDepoisDoValorPerguntaAntes foi tocado no meio da troca e achou dois.
    private func lancarValor(_ app: XCUIApplication, _ teclas: String) {
        app.buttons["botaoMais"].tap()
        let visor = app.elemento("visorDoValor"), topico = app.elemento("linhaTopico")
        XCTAssertTrue(visor.waitForExistence(timeout: 30))
        digitarValor(app, teclas)
        app.buttons["confirmarValor"].tap()
        XCTAssertTrue(topico.waitForExistence(timeout: 30))
        conferirLinhaDoValor(app, teclas)
    }

    /// Apaga o visor e digita as teclas (só dígitos) até o visor ter os dígitos delas; sem isso, apaga e digita de novo, até
    /// 3 vezes. Na CI do iOS 26, uma tecla se perdeu no backboardd do simulador sem erro do XCTest (o toque 321 do job no run
    /// 46689461310: "unknown digitizer", toque cancelado), e o gasto saiu com R$ 10,00 em vez de R$ 100,00: o teste do
    /// repetido caiu longe dali, no aviso que não veio (#141). Na VM lenta o toque também chega atrasado (até 17 s): o visor
    /// errado espera 30 s antes de apagar. O apagar no zero não faz nada, e ele vai com folga (os dígitos e mais 2), com o zero
    /// conferido depois. A espera e cada repetição vão para o log, a repetição com um print da tela. Sem o valor certo, o
    /// teste para aqui: seguir com outro valor só derruba o teste longe da causa.
    private func digitarValor(_ app: XCUIApplication, _ teclas: String) {
        let visor = app.elemento("visorDoValor"), alvo = Int(teclas)
        let zerou = NSPredicate { _, _ in self.digitos(visor) == 0 }, certo = NSPredicate { _, _ in self.digitos(visor) == alvo }
        for vez in 1...3 {
            if vez > 1 {
                let tentativa = "valor | \(vez)ª tentativa: o visor dizia \(visor.value as? String ?? "nada"), e não os dígitos \(teclas)"
                let foto = XCTAttachment(screenshot: app.screenshot())
                foto.name = tentativa
                foto.lifetime = .keepAlways
                XCTContext.runActivity(named: tentativa) { $0.add(foto) }
                print(tentativa)
            }
            if let antes = digitos(visor), antes != 0 {
                for _ in 0..<(String(antes).count + 2) { app.buttons["tecla-del"].tap() }
                guard digitos(visor) == 0 || esperar(zerou) else { continue }
            }
            for t in teclas { app.buttons["tecla-\(t)"].tap() }
            // Confere na hora antes de esperar: a espera só olha a 1ª vez ~1 s depois.
            if digitos(visor) == alvo { return }
            print("valor | o visor diz \(visor.value as? String ?? "nada"), e não os dígitos \(teclas): espera um toque atrasado")
            if esperar(certo) { return }
        }
        continueAfterFailure = false
        XCTFail("o visor diz \(visor.value as? String ?? "nada"), e não os dígitos \(teclas), depois de 3 tentativas")
    }

    /// Depois do "Avançar" ou do "Pronto", a linha do valor tem os dígitos das teclas. Fecha a janela entre a última leitura
    /// do visor e o toque: um toque atrasado que entrasse ali gravaria outro valor.
    private func conferirLinhaDoValor(_ app: XCUIApplication, _ teclas: String) {
        let linha = app.elemento("linhaValor"), alvo = Int(teclas)
        if digitos(linha) == alvo || esperar(NSPredicate { _, _ in self.digitos(linha) == alvo }) { return }
        continueAfterFailure = false
        XCTFail("a linha do valor diz \(linha.value as? String ?? "nada"), e não os dígitos \(teclas)")
    }

    /// Os dígitos do valor ("R$ 1.380,00" e "R$\u{a0}1.380,00" dão 138000), comparados aos das teclas: sem copiar a
    /// formatação do app, que os testes de tela não importam.
    private func digitos(_ elemento: XCUIElement) -> Int? { Int((elemento.value as? String ?? "").filter(\.isNumber)) }

    private func esperar(_ condicao: NSPredicate) -> Bool {
        XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: condicao, object: nil)], timeout: 30) == .completed
    }

    private func escrever(_ app: XCUIApplication, _ texto: String, apagando: Int = 0) {
        let campo = app.textFields["descricao"]
        for _ in 0..<5 where !app.keyboards.firstMatch.exists { campo.tap(); sleep(1) }
        if apagando > 0 { campo.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: apagando)) }
        campo.typeText(texto)
    }

    private func comRotulo(_ app: XCUIApplication, comecando texto: String) -> XCUIElementQuery {
        app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", texto))
    }

    private func puxarFolha(_ app: XCUIApplication) {
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1))
            .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.92)),
                   withVelocity: .fast, thenHoldForDuration: 0)
    }

    func testLancarNoPixAcendeALinhaNova() {
        let app = abrirObra()
        lancarValor(app, "138000")
        XCTAssertEqual(app.elemento("linhaValor").value as? String, "R$\u{a0}1.380,00")
        escrever(app, "Areia média, 6 m³")
        app.buttons["salvarGasto"].tap()
        XCTAssertTrue(app.elemento("linhaTopico").waitForNonExistence(timeout: 5), "a folha desce")
        XCTAssertTrue(comRotulo(app, comecando: "Areia média, 6 m³").firstMatch.waitForExistence(timeout: 5), "a linha nova aparece")
        XCTAssertTrue(app.elemento("lancamentos").label.contains("47"), app.elemento("lancamentos").label)
    }

    /// Na maior letra, depois de salvar, a lista rola até o gasto e ele acende à vista, entre a barra e a cápsula de abas: o
    /// cartão do mês é uma linha da List, e a ponte do UIKit leva o gasto ao meio da parte à vista.
    func testNaMaiorLetraAListaRolaAteOGastoSalvo() {
        let app = abrirObra(["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        lancarValor(app, "777777")
        app.buttons["salvarGasto"].tap()
        XCTAssertTrue(app.elemento("linhaTopico").waitForNonExistence(timeout: 5), "a folha desce")
        let linha = app.descendants(matching: .any).matching(NSPredicate(format: "value == %@", "R$\u{a0}7.777,77")).firstMatch
        XCTAssertTrue(linha.waitForExistence(timeout: 5), "a lista rolou até o cartão do mês")
        let barra = app.navigationBars.firstMatch.frame, abas = app.buttons["aba-obras"].frame
        XCTAssertGreaterThanOrEqual(linha.frame.minY, barra.maxY, "e a linha acesa está inteira à vista, abaixo da barra: \(linha.frame)")
        XCTAssertLessThanOrEqual(linha.frame.maxY, abas.minY, "e acima da cápsula de abas: \(linha.frame)")
    }

    /// Na maior letra, a compra no cartão vai para o "A vencer": a lista rola até ele, que abre, e a 1ª parcela acende à vista,
    /// entre a barra e a cápsula de abas (o primeiro vencimento é daqui a um mês).
    func testNaMaiorLetraAListaRolaAteOAVencer() {
        let app = abrirApp(conta: "senha", dados: "vitrine", abrir: "obra:v1", argumentos: [
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL", "-custta.folha", "cartao"])
        XCTAssertTrue(app.elemento("resumoDoCartao").waitForExistence(timeout: 10), "R$ 4.980,00 em 10x no cartão")
        app.buttons["salvarGasto"].tap()
        XCTAssertTrue(app.elemento("linhaTopico").waitForNonExistence(timeout: 5), "a folha desce")
        let aVencer = app.elemento("aVencer")
        XCTAssertTrue(aVencer.waitForExistence(timeout: 5), "a lista rolou até o A vencer")
        XCTAssertEqual(aVencer.value as? String, "aberto")
        let parcela = app.descendants(matching: .any).matching(NSPredicate(format: "value == %@", "R$\u{a0}498,00")).firstMatch
        XCTAssertTrue(parcela.waitForExistence(timeout: 5))
        let barra = app.navigationBars.firstMatch.frame, abas = app.buttons["aba-obras"].frame
        XCTAssertGreaterThanOrEqual(parcela.frame.minY, barra.maxY, "e a 1ª parcela está inteira à vista, abaixo da barra: \(parcela.frame)")
        XCTAssertLessThanOrEqual(parcela.frame.maxY, abas.minY, "e acima da cápsula de abas: \(parcela.frame)")
    }

    /// Na maior letra, editar um gasto do fim de um mês longo e salvar: a linha fica inteira à vista, entre a barra e a cápsula
    /// de abas. O cartão do mês passa da tela, e o scrollTo da List só acha o cartão: quem leva a rolagem até a linha é a ponte
    /// do UIKit (PonteDaRolagem.swift), e este teste cai quando ela não acha a linha. Com a linha à vista, a ponte vai direto
    /// ao gasto, sem passar pelo topo do cartão (o salto que o conselho de 03/11 descartou): o aviso do caminho diz "direto".
    func testNaMaiorLetraEditarUmGastoDoFimDoMesDeixaALinhaAVista() {
        let app = abrirObra(["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        let linha = app.elemento("gasto-g024")
        app.rolarAte(linha, tentativas: 30)
        linha.tap()
        XCTAssertTrue(app.elemento("linhaValor").waitForExistence(timeout: 5))
        app.elemento("linhaValor").tap()
        XCTAssertTrue(app.elemento("visorDoValor").waitForExistence(timeout: 5))
        digitarValor(app, "12345")
        app.buttons["confirmarValor"].tap()
        XCTAssertTrue(app.buttons["salvarGasto"].waitForExistence(timeout: 5))
        conferirLinhaDoValor(app, "12345")
        let avisos = AvisosDaPonte()
        app.buttons["salvarGasto"].tap()
        XCTAssertTrue(app.elemento("linhaTopico").waitForNonExistence(timeout: 5), "a folha desce")
        sleep(2)
        XCTAssertEqual(avisos.caminhos(), ["direto"], "a ponte vai direto ao gasto à vista, sem passar pelo topo do cartão")
        let barra = app.navigationBars.firstMatch.frame, capsula = app.buttons["aba-obras"].frame
        XCTAssertTrue(linha.exists, "a linha editada está na árvore")
        XCTAssertGreaterThanOrEqual(linha.frame.minY, barra.maxY, "a linha não fica sob a barra: \(linha.frame)")
        XCTAssertLessThanOrEqual(linha.frame.maxY, capsula.minY, "nem sob a cápsula de abas: \(linha.frame)")
    }

    /// Na maior letra, a folha nas medidas do mockup (AX5): o nome da obra sai da barra e fica para o VoiceOver, no valor
    /// do título; as teclas param em 72 pt, para as quatro fileiras caberem com o visor; o "Avançar" tem 72 pt no mínimo.
    func testNaMaiorLetraTituloTeclasEBotaoComoNoMockup() {
        let app = abrirObra(["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        app.buttons["botaoMais"].tap()
        XCTAssertTrue(app.elemento("visorDoValor").waitForExistence(timeout: 5))
        let titulo = app.elemento("tituloDaFolha")
        XCTAssertEqual(titulo.label, "Valor do gasto")
        XCTAssertEqual(titulo.value as? String, "Casa Alphaville")
        XCTAssertEqual(app.buttons["tecla-1"].frame.height, 72, accuracy: 0.5)
        XCTAssertGreaterThanOrEqual(app.buttons["confirmarValor"].frame.height, 72)
    }

    func testLancarSemRedeEntraNaLista() {
        let app = abrirApp(conta: "senha", dados: "vitrine", rede: "offline", abrir: "obra:v1")
        XCTAssertTrue(app.elemento("tituloDaObra").waitForExistence(timeout: 10))
        lancarValor(app, "100")
        escrever(app, "Areia sem rede")
        app.buttons["salvarGasto"].tap()
        XCTAssertTrue(app.elemento("linhaTopico").waitForNonExistence(timeout: 5))
        XCTAssertTrue(comRotulo(app, comecando: "Areia sem rede").firstMatch.waitForExistence(timeout: 5), "sem rede, o gasto entra na lista")
        XCTAssertEqual(app.elemento("indicadorSincronizacao").label, "Sem conexão", "e espera a rede na fila")
    }

    func testLancarNoCartaoEm10xVaiParaOAVencer() {
        let app = abrirObra()
        lancarValor(app, "498000")
        app.buttons["pagamento-Cartão"].tap()
        app.buttons["parcelas"].tap()
        app.buttons["10x"].tap()
        let resumo = app.elemento("resumoDoCartao")
        XCTAssertTrue(resumo.waitForExistence(timeout: 3))
        XCTAssertEqual(resumo.label, "10x de R$\u{a0}498,00 · Juros do cartão: R$\u{a0}0,00 · Total: R$\u{a0}4.980,00")
        escrever(app, "Revestimento da varanda")
        app.buttons["salvarGasto"].tap()
        XCTAssertTrue(app.elemento("linhaTopico").waitForNonExistence(timeout: 5))
        // O A vencer abre 80 ms depois de a lista chegar nele; na List, na VM da CI, ele abriu 2,5 s depois, e a leitura na
        // hora pegava "fechado" (run 41873791727). O teste espera até 5 s: sem a abertura, cai.
        let aVencer = app.elemento("aVencer")
        let aberto = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", "aberto"), object: aVencer)
        XCTAssertEqual(XCTWaiter.wait(for: [aberto], timeout: 5), .completed,
                       "o primeiro vencimento é daqui a um mês: o A vencer abre")
        XCTAssertTrue(comRotulo(app, comecando: "Revestimento da varanda (1/10)").firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(app.elemento("lancamentos").label.contains("56"), "10 parcelas entraram")
    }

    func testEditarGastoTrocaADescricao() {
        let app = abrirObra()
        let linha = app.elemento("gasto-g027")
        app.rolarAte(linha)
        linha.tap()
        XCTAssertTrue(app.elemento("tituloDaFolha").waitForExistence(timeout: 5))
        XCTAssertTrue(app.elemento("tituloDaFolha").label.hasPrefix("Editar gasto"))
        XCTAssertEqual(app.elemento("linhaValor").value as? String, "R$\u{a0}4.980,00")
        escrever(app, "Cimento CP-V, 120 sacos", apagando: 30)
        app.buttons["salvarGasto"].tap()
        XCTAssertTrue(app.elemento("linhaTopico").waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.elemento("gasto-g027").label.hasPrefix("Cimento CP-V, 120 sacos"), app.elemento("gasto-g027").label)
        XCTAssertTrue(app.elemento("lancamentos").label.contains("46"))
    }

    func testEditarOValorPeloTeclado() {
        let app = abrirObra()
        let linha = app.elemento("gasto-g027")
        app.rolarAte(linha)
        linha.tap()
        XCTAssertTrue(app.elemento("linhaValor").waitForExistence(timeout: 5))
        app.elemento("linhaValor").tap()
        XCTAssertTrue(app.elemento("visorDoValor").waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons["confirmarValor"].label, "Pronto")
        digitarValor(app, "12345")
        app.buttons["confirmarValor"].tap()
        conferirLinhaDoValor(app, "12345")
        XCTAssertEqual(app.elemento("linhaValor").value as? String, "R$\u{a0}123,45", "o valor novo volta aos detalhes")
        app.buttons["salvarGasto"].tap()
        XCTAssertTrue(app.elemento("linhaTopico").waitForNonExistence(timeout: 5))
        XCTAssertEqual(app.elemento("gasto-g027").value as? String, "R$\u{a0}123,45")
    }

    func testFolhaFechaQuandoOutroAparelhoApagaOGasto() {
        let app = abrirApp(conta: "senha", dados: "vitrine", abrir: "obra:v1", extra: ["CUSTTA_APAGAR_REMOTO": "v1/g027@0"])
        XCTAssertTrue(app.elemento("tituloDaObra").waitForExistence(timeout: 10))
        let linha = app.elemento("gasto-g027")
        app.rolarAte(linha)
        linha.tap()
        XCTAssertTrue(app.elemento("linhaTopico").waitForExistence(timeout: 5), "a edição abriu antes de o outro aparelho apagar")
        // O outro aparelho apaga agora, com a folha aberta. Um relógio desde a abertura do app corria contra o teste: na CI
        // (consultas ~4× mais lentas) a linha sumia antes do toque.
        notify_post("br.com.custta.falso.apagarRemoto")
        XCTAssertTrue(app.elemento("linhaTopico").waitForNonExistence(timeout: 10), "o gasto sumiu: a folha fecha sem gravar")
        XCTAssertFalse(app.elemento("gasto-g027").exists)
    }

    /// Lançado de dentro da vendida, a obra escolhida na linha "Obra" apagada em outro aparelho com a folha aberta: não há
    /// onde gravar, e a folha fecha na vendida, como quando a obra do gasto some.
    func testFolhaFechaQuandoOutroAparelhoApagaAObraEscolhida() {
        let app = abrirApp(conta: "senha", dados: "vitrine", abrir: "obra:v3", extra: ["CUSTTA_APAGAR_REMOTO": "v2@0"])
        XCTAssertTrue(app.elemento("tituloDaObra").waitForExistence(timeout: 10))
        lancarValor(app, "100")
        let linha = app.elemento("linhaObra")
        linha.tap()
        app.buttons["obraAberta-v2"].tap()
        XCTAssertTrue(linha.waitForExistence(timeout: 5))
        XCTAssertEqual(linha.value as? String, "Sobrado Granja Viana")
        notify_post("br.com.custta.falso.apagarRemoto")
        XCTAssertTrue(app.buttons["salvarGasto"].waitForNonExistence(timeout: 10), "a obra escolhida sumiu: a folha fecha")
        XCTAssertEqual(app.elemento("tituloDaObra").label, "Casa Tamboré 4", "na vendida, que fica por trás")
    }

    func testEditarParcelaMostraOAvisoDoSite() {
        let app = abrirObra()
        let linha = app.elemento("gasto-g031")
        app.rolarAte(linha)
        linha.tap()
        let aviso = app.elemento("avisoParcela")
        XCTAssertTrue(aviso.waitForExistence(timeout: 5))
        XCTAssertEqual(aviso.label, "Parcela 4/10 de uma compra no cartão — a edição vale só pra esta parcela.")
        XCTAssertFalse(app.buttons["pagamento-Pix"].exists, "numa parcela o pagamento não muda")
    }

    func testApagarArrastandoPerguntaComNomeEValor() {
        let app = abrirObra()
        let linha = app.elemento("gasto-g027")
        app.rolarAte(linha)
        linha.swipeLeft()
        let apagar = app.buttons["apagar-g027"]
        XCTAssertTrue(apagar.waitForExistence(timeout: 3), "arrastar para a esquerda mostra Apagar")
        apagar.tap()
        let alerta = app.alerts["Apagar este gasto?"]
        XCTAssertTrue(alerta.waitForExistence(timeout: 3))
        XCTAssertTrue(alerta.staticTexts["Cimento CP-II, 120 sacos · R$\u{a0}4.980,00. Não dá para desfazer."].exists)
        alerta.buttons["Apagar"].tap()
        XCTAssertTrue(app.elemento("gasto-g027").waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.elemento("lancamentos").label.contains("45"))
    }

    func testCancelarFechaALinhaENaoApaga() {
        let app = abrirObra()
        let linha = app.elemento("gasto-g027")
        app.rolarAte(linha)
        linha.swipeLeft()
        app.buttons["apagar-g027"].tap()
        app.alerts["Apagar este gasto?"].buttons["Cancelar"].tap()
        XCTAssertTrue(app.buttons["apagar-g027"].waitForNonExistence(timeout: 3), "cancelar fecha a linha")
        XCTAssertTrue(app.elemento("gasto-g027").exists)
    }

    /// Com uma linha aberta, tocar outra só fecha a aberta; o toque seguinte edita.
    func testTocarOutraLinhaComUmaAbertaSoFecha() {
        let app = abrirObra()
        let linha = app.elemento("gasto-g027")
        app.rolarAte(linha)
        linha.swipeLeft()
        XCTAssertTrue(app.buttons["apagar-g027"].waitForExistence(timeout: 3))
        let outra = app.elemento("gasto-g026")
        outra.tap()
        XCTAssertTrue(app.buttons["apagar-g027"].waitForNonExistence(timeout: 3), "o toque fecha a linha aberta")
        XCTAssertFalse(app.elemento("linhaTopico").waitForExistence(timeout: 2), "e não abre a edição")
        outra.tap()
        XCTAssertTrue(app.elemento("linhaTopico").waitForExistence(timeout: 5), "o toque seguinte edita")
    }

    func testApagarACompraTodaDeUmaParcela() {
        let app = abrirObra()
        let linha = app.elemento("gasto-g031")
        app.rolarAte(linha)
        linha.swipeLeft()
        app.buttons["apagar-g031"].tap()
        let alerta = app.alerts["Porcelanato 60×60 (4/10)"]
        XCTAssertTrue(alerta.waitForExistence(timeout: 3))
        XCTAssertTrue(alerta.buttons["Apagar só esta parcela"].exists)
        alerta.buttons["Apagar a compra toda (10 parcelas)"].tap()
        XCTAssertTrue(app.elemento("gasto-g031").waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.elemento("lancamentos").label.contains("36"), "as 10 parcelas saíram juntas")
    }

    func testApagarSoEstaParcela() {
        let app = abrirObra()
        let linha = app.elemento("gasto-g031")
        app.rolarAte(linha)
        linha.swipeLeft()
        app.buttons["apagar-g031"].tap()
        let alerta = app.alerts["Porcelanato 60×60 (4/10)"]
        XCTAssertTrue(alerta.waitForExistence(timeout: 3))
        alerta.buttons["Apagar só esta parcela"].tap()
        XCTAssertTrue(app.elemento("gasto-g031").waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.elemento("lancamentos").label.contains("45"), "só a parcela saiu; as outras nove ficam")
    }

    func testApagarPelaFolhaDeEdicao() {
        let app = abrirObra()
        let linha = app.elemento("gasto-g027")
        app.rolarAte(linha)
        linha.tap()
        let botao = app.buttons["apagarGasto"]
        XCTAssertTrue(botao.waitForExistence(timeout: 5))
        botao.tap()
        app.alerts["Apagar este gasto?"].buttons["Apagar"].tap()
        XCTAssertTrue(app.elemento("linhaTopico").waitForNonExistence(timeout: 5), "a folha desce")
        XCTAssertTrue(app.elemento("gasto-g027").waitForNonExistence(timeout: 5), "e a linha sai depois")
    }

    /// A linha inteira do grupo é o "Apagar gasto", como no mockup: o toque nas pontas, longe do texto, abre o alerta.
    func testApagarGastoPelasPontasDaLinha() {
        let app = abrirObra()
        let linha = app.elemento("gasto-g027")
        app.rolarAte(linha)
        linha.tap()
        let botao = app.buttons["apagarGasto"]
        XCTAssertTrue(botao.waitForExistence(timeout: 5))
        app.tocarNasPontas(da: botao, abrindo: app.alerts["Apagar este gasto?"])
    }

    func testFecharDepoisDoValorPerguntaAntes() {
        let app = abrirObra()
        lancarValor(app, "1")
        app.buttons["fecharFolha"].tap()
        let alerta = app.alerts["Você já preencheu este gasto."]
        XCTAssertTrue(alerta.waitForExistence(timeout: 3))
        alerta.buttons["Continuar editando"].tap()
        XCTAssertTrue(app.elemento("linhaTopico").exists, "continua na folha")
        app.buttons["fecharFolha"].tap()
        app.alerts["Você já preencheu este gasto."].buttons["Descartar gasto"].tap()
        XCTAssertTrue(app.elemento("linhaTopico").waitForNonExistence(timeout: 5))
        app.rolarAte(app.elemento("lancamentos"))
        XCTAssertTrue(app.elemento("lancamentos").label.contains("46"), "nada foi gravado")
    }

    func testPuxarAFolhaPreenchidaPerguntaESemValorFecha() {
        let app = abrirObra(["-custta.contarPontes", "YES"])
        lancarValor(app, "1")
        puxarFolha(app)
        XCTAssertTrue(app.alerts["Você já preencheu este gasto."].waitForExistence(timeout: 4), "puxar com valor pergunta")
        app.alerts["Você já preencheu este gasto."].buttons["Descartar gasto"].tap()
        XCTAssertTrue(app.elemento("linhaTopico").waitForNonExistence(timeout: 5))
        app.buttons["botaoMais"].tap()
        XCTAssertTrue(app.elemento("visorDoValor").waitForExistence(timeout: 5))
        XCTAssertEqual(app.elemento("visorDoValor").value as? String, "R$ 0,00", "reabre limpa")
        puxarFolha(app)
        XCTAssertTrue(app.elemento("visorDoValor").waitForNonExistence(timeout: 5), "sem valor, puxar fecha sem perguntar")
        let pontes = app.elemento("pontesVivas")
        let zerou = NSPredicate(format: "label == 'pontes 0'")
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: zerou, object: pontes)], timeout: 5), .completed,
                       "nenhuma ponte presa depois de fechar: \(pontes.label)")
    }

    func testVoltarPelaBordaDentroDaFolha() {
        let app = abrirObra()
        lancarValor(app, "1")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0.5))
            .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)))
        XCTAssertTrue(app.elemento("visorDoValor").waitForExistence(timeout: 5), "a borda volta ao valor, dentro da folha")
        XCTAssertTrue(app.elemento("tituloDaFolha").exists, "a folha continua aberta")
    }

    /// Sem descrição o aviso do repetido não segura o segundo toque: o toque duplo lança um gasto só.
    func testToqueDuploNoSalvarLancaUmGasto() {
        let app = abrirObra()
        lancarValor(app, "100")
        app.buttons["salvarGasto"].doubleTap()
        XCTAssertTrue(app.elemento("linhaTopico").waitForNonExistence(timeout: 5))
        sleep(1)
        XCTAssertTrue(app.elemento("lancamentos").label.contains("47"), app.elemento("lancamentos").label)
    }

    func testRepetidoPedeOSegundoToque() {
        let app = abrirObra()
        for vez in 0..<2 {
            lancarValor(app, "10000")
            escrever(app, "Areia fina")
            app.buttons["salvarGasto"].tap()
            if vez == 1 {
                XCTAssertTrue(app.elemento("avisoRepetido").waitForExistence(timeout: 3), "o segundo igual avisa")
                XCTAssertEqual(app.buttons["salvarGasto"].label, "Salvar mesmo assim")
                app.buttons["salvarGasto"].tap()
            }
            XCTAssertTrue(app.elemento("linhaTopico").waitForNonExistence(timeout: 5))
        }
        let linhas = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'gasto-' AND label BEGINSWITH 'Areia fina'"))
        XCTAssertEqual(Set(linhas.allElementsBoundByIndex.map(\.identifier)).count, 2, "os dois gastos iguais foram gravados")
    }

    func testNaoCarregadoAvisaEMantemAFolha() {
        let app = abrirObra(["-custta.recusarGravacao", "nao-carregado"])
        lancarValor(app, "138000")
        app.buttons["salvarGasto"].tap()
        let alerta = app.alerts["Carregando suas obras, tente em instantes."]
        XCTAssertTrue(alerta.waitForExistence(timeout: 3))
        XCTAssertTrue(alerta.staticTexts["O gasto continua aqui; nada foi salvo ainda."].exists)
        alerta.buttons["OK"].tap()
        XCTAssertEqual(app.elemento("linhaValor").value as? String, "R$\u{a0}1.380,00", "o gasto continua na folha")
    }

    /// Os avisos do caminho da ponte (PonteDaRolagem.avisarCaminho, só em Debug), lidos depois da ação.
    private final class AvisosDaPonte {
        private var direto: Int32 = 0, cartao: Int32 = 0

        init() {
            notify_register_check("br.com.custta.falso.ponte.direto", &direto)
            notify_register_check("br.com.custta.falso.ponte.cartao", &cartao)
            _ = caminhos()                                      // o 1º notify_check sempre diz que mudou
        }

        func caminhos() -> [String] {
            var foiDireto: Int32 = 0, foiCartao: Int32 = 0
            notify_check(direto, &foiDireto)
            notify_check(cartao, &foiCartao)
            return (foiDireto != 0 ? ["direto"] : []) + (foiCartao != 0 ? ["cartão"] : [])
        }

        deinit {
            notify_cancel(direto)
            notify_cancel(cartao)
        }
    }
}

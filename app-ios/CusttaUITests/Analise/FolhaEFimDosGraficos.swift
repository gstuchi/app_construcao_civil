import XCTest
import notify

/* Os testes de tela dos Gráficos que faltavam (2a, tarefa 8): o caminho pela folha do tópico (editar um gasto nela e voltar,
   com o anel redesenhado sem a entrada e o escolhido no tópico dele), a obra que perde o último gasto em outro aparelho com a
   tela aberta (o vazio no lugar do anel) e o fim da tela acima da cápsula de abas. A medida do fim é a do
   FolgaDaCapsulaUITests, que mora fora da pasta da análise: um caso dos Gráficos lá levaria o PR ao portão `tudo`. */
extension AnaliseUITests {
    /// Rola a folha até a linha estar à vista, entre a barra dela e o pé da tela.
    @MainActor private func rolarNaFolhaDoAnel(_ app: XCUIApplication, ate id: String) -> XCUIElement {
        let e = app.elemento(id)
        for _ in 0..<8 {
            if e.exists, e.frame.minY > 100, e.frame.maxY < app.frame.maxY - 40 { break }
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
                .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45)),
                       withVelocity: .slow, thenHoldForDuration: 0.3)
        }
        return e
    }

    /// Lê as cores ao longo do anel até elas darem `trechos` (até 2 s): o redesenho do dado novo e o fim de uma animação de
    /// 0,2 s cabem nisso; uma entrada de novo, com a entrada 20 vezes mais lenta, não.
    @MainActor private func coresAte(_ trechosPedidos: [Int], _ anel: XCUIElement, app: XCUIApplication) -> [Int?] {
        var cores = coresAoLongoDoAnel(anel, app: app)
        for _ in 0..<10 {
            guard trechos(cores) != trechosPedidos else { break }
            usleep(200_000)
            cores = coresAoLongoDoAnel(anel, app: app)
        }
        return cores
    }

    /// A Mão de obra escolhida (4º pedaço); pela linha da Cerâmica, a folha dela; o Contrapiso (R$ 15.200, o mais antigo) passa
    /// a R$ 1,00 na edição, e "Salvar" volta à folha; o × fecha. A Cerâmica cai de 9% para 7%, abaixo da Mão de obra, que vira
    /// o 3º pedaço e continua escolhida. Com a entrada 20 vezes mais lenta, uma entrada que voltasse depois da folha deixaria o
    /// anel quase vazio por 24 s.
    @MainActor func testEditarNaFolhaDoTopicoRedesenhaOAnelSemAEntrada() {
        continueAfterFailure = false
        let app = abrirApp(conta: "senha", dados: "analise", abrir: "graficos:v1", argumentos: ["-custta.entradaLenta", "20"])
        defer { app.terminate() }
        let anel = app.elemento("anelDosGraficos")
        XCTAssertTrue(anel.waitForExistence(timeout: 30), "o anel")
        // O 1º toque só encerra a entrada (tarefa 4): o anel fica pronto, com as 7 cores.
        pontoDoAnel(anel, grau: 90, raio: 100).tap()
        let cores = coresAte(Array(0...6), anel, app: app)
        XCTAssertEqual(trechos(cores), Array(0...6), "o anel pronto, com as 7 cores")
        tocar(app, pontoDoAnel(anel, grau: meioDaCor(3, cores), raio: 100), ate: anel.staticTexts["Mão de obra"],
              "o toque escolhe a Mão de obra", cena: "editar na folha")
        XCTAssertEqual(trechos(coresAoLongoDoAnel(anel, app: app)), [3], "só a Mão de obra acesa, no 4º pedaço")

        // A linha da Cerâmica, a 3ª, fica à vista sem rolar (de 602 a 650 pt no iPhone de 874): o anel continua inteiro na tela.
        let ceramica = app.elemento("linhaDoAnel-revest")
        XCTAssertTrue(ceramica.isHittable, "a linha da Cerâmica à vista")
        ceramica.tap()
        XCTAssertTrue(app.elemento("resumoDoTopico").waitForExistence(timeout: 10), "a linha da Cerâmica abre a folha")
        let contrapiso = rolarNaFolhaDoAnel(app, ate: "gasto-g021")
        XCTAssertTrue(contrapiso.exists, "o Contrapiso na folha da Cerâmica")
        contrapiso.tap()
        XCTAssertTrue(app.buttons["salvarGasto"].waitForExistence(timeout: 5), "a edição entra na folha")
        app.elemento("linhaValor").tap()
        XCTAssertTrue(app.elemento("visorDoValor").waitForExistence(timeout: 5), "o teclado de valor")
        for _ in 0..<8 { app.buttons["tecla-del"].tap() }
        for t in "100" { app.buttons["tecla-\(t)"].tap() }
        app.buttons["confirmarValor"].tap()
        XCTAssertTrue(app.elemento("linhaValor").waitForExistence(timeout: 5))
        XCTAssertEqual(app.elemento("linhaValor").value as? String, "R$\u{a0}1,00")
        app.buttons["salvarGasto"].tap()
        XCTAssertTrue(app.buttons["salvarGasto"].waitForNonExistence(timeout: 5), "Salvar volta à folha do tópico")
        XCTAssertTrue(app.buttons["fecharFolha"].waitForExistence(timeout: 3), "a folha da Cerâmica continua aberta")
        app.buttons["fecharFolha"].tap()
        XCTAssertTrue(app.elemento("resumoDoTopico").waitForNonExistence(timeout: 5), "o × fecha")

        let caiu = NSPredicate(format: "label BEGINSWITH 'Cerâmica, 7%'")
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: caiu, object: ceramica)], timeout: 10), .completed,
                       "a Cerâmica com o valor novo: \(ceramica.label)")
        let depois = coresAte([2], anel, app: app)
        XCTAssertEqual(trechos(depois), [2], "só a Mão de obra acesa, agora no 3º pedaço, sem a entrada de novo")
        XCTAssertTrue((150.0...230.0).contains(meioDaCor(2, depois)), "a Mão de obra depois da Estrutura: \(meioDaCor(2, depois))°")
        XCTAssertTrue(anel.staticTexts["Mão de obra"].exists, "a Mão de obra continua no meio")
    }

    /// O Terreno Granja (a3) tem um gasto só, no Terreno, escolhido no anel; outro aparelho o apaga com a tela aberta: o vazio
    /// toma o lugar do anel, sem a contagem, a lista e o "Ver gastos".
    @MainActor func testApagarOUltimoGastoEmOutroAparelhoLevaAoVazio() {
        continueAfterFailure = false
        let app = abrirApp(conta: "senha", dados: "analise", abrir: "graficos:a3", argumentos: ["-custta.reduzirMovimento", "YES"],
                           extra: ["CUSTTA_APAGAR_REMOTO": "a3/u1@0"])
        defer { app.terminate() }
        let anel = app.elemento("anelDosGraficos")
        XCTAssertTrue(anel.waitForExistence(timeout: 30), "o anel")
        tocar(app, pontoDoAnel(anel, grau: 90, raio: 100), ate: app.buttons["verGastos"], "o toque escolhe o Terreno",
              cena: "último gasto")

        notify_post("br.com.custta.falso.apagarRemoto")
        let vazio = app.elemento("vazioDosGraficos")
        XCTAssertTrue(vazio.waitForExistence(timeout: 15), "o vazio no lugar do anel")
        XCTAssertEqual(vazio.label, "Sem gastos ainda. Lance o primeiro gasto no + e os gráficos aparecem aqui.")
        XCTAssertEqual(app.elemento("cabecalhoDoAnel").label, "Gastos por tópico", "sem a contagem")
        XCTAssertFalse(anel.exists, "sem o anel")
        XCTAssertFalse(app.buttons["verGastos"].exists, "sem o Ver gastos do pedaço que sumiu")
        XCTAssertEqual(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'linhaDoAnel-'")).count, 0, "sem a lista")
    }

    /// O fim do contêiner da pilha, de um retrato só da árvore: o filho de primeiro nível da rolagem que não tem a altura dela.
    /// Ele leva o espaço do fim (vai até o indicador de início), então só diz quando a rolagem parou; o fim do bloco sai do
    /// "a vencer", o último texto dele.
    @MainActor private func fimDaPilha(_ app: XCUIApplication) throws -> CGFloat {
        let retrato = try app.scrollViews.firstMatch.snapshot()
        let filhos = retrato.children.filter { $0.frame.height > 0 && abs($0.frame.height - retrato.frame.height) > 1 }
        return filhos.map(\.frame.maxY).max() ?? 0
    }

    /// No fim da rolagem, 48 pt de ar entre o fim do bloco e o topo da cápsula de abas, na letra padrão e na maior (o
    /// `fimDaPilhaAcimaDaCapsula(ar: 48)`, como no "Vale a pena?"). O fim do bloco é o do "a vencer" mais o recuo de baixo
    /// do bloco: 16 pt, 22 na letra de acessibilidade (o `Grade.recuoVertical` do app, que o alvo dos testes de tela não
    /// enxerga). O topo da cápsula, 4 pt acima dos botões das abas, como no FolgaDaCapsulaUITests.
    @MainActor func testFimDosGraficosAcimaDaCapsulaNasDuasLetras() throws {
        let maiorLetra = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        for (letra, extra, recuo) in [("letra padrão", [String](), 16.0), ("maior letra", maiorLetra, 22)] {
            let app = abrirApp(conta: "senha", dados: "analise", abrir: "graficos:v1",
                               argumentos: ["-custta.reduzirMovimento", "YES"] + extra)
            XCTAssertTrue(app.elemento("anelDosGraficos").waitForExistence(timeout: 30), "\(letra): o anel")
            Thread.sleep(forTimeInterval: 1)
            // Até o fim: o fim do conteúdo parado em três leituras seguidas (um arrasto perdido na VM do iOS 26 para a tela
            // no meio, e o seguinte volta a rolar).
            var antes: CGFloat = -1, parados = 0
            for _ in 0..<40 {
                guard parados < 2 else { break }
                app.swipeUp(velocity: .fast)
                Thread.sleep(forTimeInterval: 1)
                let agora = try fimDaPilha(app)
                if abs(agora - antes) < 0.5 { parados += 1 } else { parados = 0 }
                antes = agora
            }
            XCTAssertEqual(parados, 2, "\(letra): a rolagem parou no fim")
            let ar = app.buttons["aba-obras"].frame.minY - 4 - (app.elemento("aVencerDoAnel").frame.maxY + recuo)
            print(String(format: "folga | gráficos, %@ | ar %.1f (pedido 48)", letra, ar))
            XCTAssertEqual(ar, 48, accuracy: 2, "\(letra): o ar entre o fim do bloco e a cápsula")
            app.terminate()
        }
    }
}

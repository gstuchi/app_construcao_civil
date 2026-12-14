import XCTest

/* O toque e o arrasto na evolução (2c, commit 5; spec, "Toque e arrasto nos meses"), na Casa Alphaville, com os gestos do
   gasto por mês (GestoNoGastoPorMes.swift), agora nos pontos:
   - o toque e o arrasto na horizontal escolhem o mês sob o dedo, sem rolar a tela e sem voltar para a obra;
   - o arrasto na vertical que começa no gráfico rola a tela e não troca o mês;
   - o voltar pela borda esquerda, na altura do gráfico, segue com o sistema;
   - o arrasto que termina no mês que estava aceso quando ele começou acende esse mês.

   O mês sob o dedo se confere pela cruz do mês aceso no print e pelo mês da leitura, que diz o ano. Os rótulos dos meses
   estão fora da árvore de acessibilidade, e o miolo começa depois dos valores do eixo, que mudam com o texto e com a letra:
   o teste não sabe de antemão onde fica cada mês. O passo entre dois meses sai de duas cruzes, a de antes e a de depois do
   gesto, e dos dois meses da leitura; o dedo tem de ficar a até meio passo da sua cruz, mais 1 pt, e os dois meses são
   diferentes (Lupa, 14/12). A leitura espera o mês novo: nunca é lida logo depois do gesto. */
extension AnaliseUITests {
    private static let nomesDosMeses = ["janeiro", "fevereiro", "março", "abril", "maio", "junho", "julho", "agosto",
                                        "setembro", "outubro", "novembro", "dezembro"]

    /// Abre os Gráficos da Casa Alphaville com a evolução inteira à vista e a tela parada.
    @MainActor private func abrirNaEvolucao() -> (XCUIApplication, XCUIElement) {
        let app = abrirAEvolucao("v1")
        let grafico = app.elemento("evolucao")
        // O último deslize ainda desacelera: um toque com a tela andando só a para.
        var y = grafico.frame.minY
        for _ in 0..<15 {
            usleep(300_000)
            let agora = grafico.frame.minY
            if agora == y { break }
            y = agora
        }
        XCTAssertTrue(app.naFaixa(grafico), "o gráfico inteiro à vista: \(grafico.frame)")
        return (app, grafico)
    }

    /// O mês aceso, pelo começo da leitura ("outubro de 2026, até hoje, gasto R$ …"), contado em meses desde o ano zero;
    /// nil sem a leitura.
    @MainActor private func mesDaLeitura(_ app: XCUIApplication) -> Int? {
        let leitura = app.elemento("leituraDaEvolucao")
        guard leitura.exists, let mes = leitura.label.split(separator: ",", maxSplits: 1).first else { return nil }
        let partes = mes.split(separator: " ")
        guard partes.count == 3, partes[1] == "de", let nome = Self.nomesDosMeses.firstIndex(of: String(partes[0])),
              let ano = Int(partes[2]) else { return nil }
        return ano * 12 + nome
    }

    /// O x da cruz do mês aceso no print da tela, em pt; nil sem ela. A cruz é o único traço vertical do miolo, de 1,5 pt,
    /// na cor do eixo, que é translúcida (#EAFFF6 a 30% no tema escuro, o padrão dos testes): o pixel dela depende do vidro
    /// embaixo. Por isso a conta vai pelo brilho, e não pela cor: a coluna de pixels mais clara que as duas vizinhas, a 2 pt
    /// de cada lado, no maior número de linhas do quadro do gráfico, e em pelo menos um terço delas. A linha do gasto e os
    /// valores do eixo passam por poucas linhas de cada coluna, e o halo e os pontos só cobrem um trecho da cruz.
    @MainActor private func cruzAcesa(_ grafico: XCUIElement, app: XCUIApplication) -> CGFloat? {
        let imagem = XCUIScreen.main.screenshot().image.cgImage!
        let retrato = Retrato(imagem), escala = CGFloat(imagem.width) / app.frame.width, quadro = grafico.frame
        let lado = Int((2 * escala).rounded()), passo = max(1, Int(escala.rounded()))
        let brilho = { (x: Int, y: Int) -> Int in
            let k = (y * retrato.largura + x) * 4
            return Int(retrato.rgba[k]) + Int(retrato.rgba[k + 1]) + Int(retrato.rgba[k + 2])
        }
        // Uma linha de pixels por pt basta: a cruz vai do alto do miolo à base.
        let linhas = Array(stride(from: max(0, Int(quadro.minY * escala)), to: min(retrato.altura, Int(quadro.maxY * escala)),
                                  by: passo))
        let colunas = max(lado, Int(quadro.minX * escala))..<min(retrato.largura - lado, Int(quadro.maxX * escala))
        let contas = colunas.map { x in
            linhas.filter { y in brilho(x, y) - max(brilho(x - lado, y), brilho(x + lado, y)) > 45 }.count
        }
        guard let maior = contas.max(), maior * 3 >= linhas.count else { return nil }
        let altas = contas.indices.filter { contas[$0] * 2 >= maior }
        guard let primeira = altas.first, let ultima = altas.last, ultima - primeira <= 2 * lado else { return nil }
        return CGFloat(2 * colunas.lowerBound + primeira + ultima + 1) / 2 / escala
    }

    /// O mês aceso, pela leitura, e o x da cruz dele no print; nil sem um dos dois.
    @MainActor private func acesoNaEvolucao(_ grafico: XCUIElement, app: XCUIApplication) -> (mes: Int, x: CGFloat)? {
        guard let mes = mesDaLeitura(app), let x = cruzAcesa(grafico, app: app) else { return nil }
        return (mes, x)
    }

    /// O dedo em `x` está no mês aceso agora, que não é o de `antes`? O passo entre dois meses sai das duas cruzes e dos dois
    /// meses da leitura; o dedo fica a até meio passo da cruz de agora, mais 1 pt da borda suavizada.
    @MainActor private func noMesSobODedo(_ x: CGFloat, antes: (mes: Int, x: CGFloat), _ grafico: XCUIElement,
                                          app: XCUIApplication) -> Bool {
        guard let agora = acesoNaEvolucao(grafico, app: app), agora.mes != antes.mes else { return false }
        let passo = (agora.x - antes.x) / CGFloat(agora.mes - antes.mes)
        return passo > 0 && abs(x - agora.x) <= passo / 2 + 1
    }

    /// O que a falha mostra: o mês e a cruz de agora, os de antes e o dedo.
    @MainActor private func cena(_ x: CGFloat, antes: (mes: Int, x: CGFloat), _ grafico: XCUIElement,
                                 app: XCUIApplication) -> String {
        "agora \(String(describing: acesoNaEvolucao(grafico, app: app))), antes \(antes), dedo em \(x)"
    }

    /// O toque a 35% da largura escolhe o mês sob o dedo, e o arrasto de 35% a 70% troca o mês pelo do dedo ao soltar e fica
    /// nos Gráficos: no iOS 26, o voltar do sistema também começa no meio da tela, e o arrasto do gráfico ganha dele.
    @MainActor func testArrastoParaADireitaNaEvolucaoTrocaOMesSemVoltar() {
        continueAfterFailure = false
        let (app, grafico) = abrirNaEvolucao()
        defer { app.terminate() }
        guard let padrao = acesoNaEvolucao(grafico, app: app) else {
            return XCTFail("o mês padrão na leitura e a cruz dele no print: \(app.elemento("leituraDaEvolucao").label)")
        }
        let de = dedo(grafico, 0.35), ate = dedo(grafico, 0.7)
        self.ate(app, "toque", { self.noMesSobODedo(de.x, antes: padrao, grafico, app: app) }) { de.ponto.tap() }
        XCTAssertTrue(noMesSobODedo(de.x, antes: padrao, grafico, app: app),
                      "o toque acende o mês sob o dedo: \(cena(de.x, antes: padrao, grafico, app: app))")
        guard let tocado = acesoNaEvolucao(grafico, app: app) else { return XCTFail("o mês tocado e a cruz dele") }
        XCTAssertEqual(grafico.value as? String, app.elemento("leituraDaEvolucao").label,
                       "a leitura de cima e o gráfico dizem o mesmo mês")

        self.ate(app, "direita", { !grafico.exists || self.noMesSobODedo(ate.x, antes: tocado, grafico, app: app) }) {
            de.ponto.press(forDuration: 0.05, thenDragTo: ate.ponto, withVelocity: 400, thenHoldForDuration: 0.1)
        }
        XCTAssertTrue(app.navigationBars["Gráficos"].exists, "o arrasto para a direita no gráfico não volta para a obra")
        XCTAssertTrue(noMesSobODedo(ate.x, antes: tocado, grafico, app: app),
                      "o arrasto acende o mês sob o dedo ao soltar: \(cena(ate.x, antes: tocado, grafico, app: app))")
        // O dedo do toque também fica a até meio passo da cruz dele, no passo medido entre o toque e o arrasto.
        guard let arrastado = acesoNaEvolucao(grafico, app: app) else { return XCTFail("o mês do arrasto e a cruz dele") }
        let passo = (arrastado.x - tocado.x) / CGFloat(arrastado.mes - tocado.mes)
        XCTAssertLessThanOrEqual(abs(de.x - tocado.x), passo / 2 + 1,
                                 "o dedo do toque a até meio passo da cruz: passo \(passo), cruz em \(tocado.x), dedo em \(de.x)")
    }

    /// O arrasto de 70% a 35% da largura troca o mês pelo do dedo ao soltar, e a tela não rola.
    @MainActor func testArrastoParaAEsquerdaNaEvolucaoTrocaOMesSemRolar() {
        continueAfterFailure = false
        let (app, grafico) = abrirNaEvolucao()
        defer { app.terminate() }
        guard let padrao = acesoNaEvolucao(grafico, app: app) else {
            return XCTFail("o mês padrão na leitura e a cruz dele no print: \(app.elemento("leituraDaEvolucao").label)")
        }
        let de = dedo(grafico, 0.7), ate = dedo(grafico, 0.35), y = grafico.frame.minY
        self.ate(app, "esquerda", { self.noMesSobODedo(ate.x, antes: padrao, grafico, app: app) }) {
            de.ponto.press(forDuration: 0.05, thenDragTo: ate.ponto, withVelocity: 400, thenHoldForDuration: 0.1)
        }
        XCTAssertTrue(noMesSobODedo(ate.x, antes: padrao, grafico, app: app),
                      "o arrasto acende o mês sob o dedo ao soltar: \(cena(ate.x, antes: padrao, grafico, app: app))")
        XCTAssertEqual(grafico.frame.minY, y, accuracy: 1, "a tela não rolou")
    }

    /// O arrasto que termina no mês que estava aceso quando ele começou acende esse mês. Durante o arrasto, o gesto do UIKit
    /// segue com a closure do começo dele (GestoNosMeses.swift): com o mês aceso guardado nela, o dedo que voltava a esse mês
    /// deixava aceso o vizinho. São dois arrastos: o que termina no mês padrão, o último, aceso desde que a tela abriu (a
    /// cruz do print diz onde ele está), e o que termina no mês aceso pelo toque.
    /// O arrasto não se repete, como no gasto por mês: o segundo já começaria com o vizinho aceso e daria certo mesmo com o
    /// defeito. Um arrasto que se perde deixa aceso o mês de antes, e o teste passa sem provar nada (o estado certo é o de
    /// antes do gesto); a guarda do `escolher` em tests/app-ios.test.cjs não depende da VM. O nome põe o teste depois dos
    /// outros arrastos na ordem alfabética: eles se repetem até dar efeito e gastam os primeiros toques depois do boot.
    @MainActor func testArrastoVoltaAoMesQueEstavaAcesoNaEvolucao() {
        continueAfterFailure = false
        let (app, grafico) = abrirNaEvolucao()
        defer { app.terminate() }
        guard let padrao = acesoNaEvolucao(grafico, app: app) else {
            return XCTFail("o mês padrão na leitura e a cruz dele no print: \(app.elemento("leituraDaEvolucao").label)")
        }
        let noPadrao = dedo(grafico, (padrao.x - grafico.frame.minX) / grafico.frame.width), longe = dedo(grafico, 0.35)
        let espera = { (mes: Int) in
            let limite = Date.now.addingTimeInterval(10)
            while self.mesDaLeitura(app) != mes, Date.now < limite { usleep(200_000) }
        }

        longe.ponto.press(forDuration: 0.05, thenDragTo: noPadrao.ponto, withVelocity: 400, thenHoldForDuration: 0.1)
        espera(padrao.mes)
        XCTAssertTrue(app.navigationBars["Gráficos"].exists, "o arrasto no gráfico não volta para a obra")
        let fim = acesoNaEvolucao(grafico, app: app)
        XCTAssertEqual(fim?.mes, padrao.mes, "o arrasto que termina no mês padrão acende esse mês: agora \(String(describing: fim)), padrão \(padrao)")
        XCTAssertEqual(fim?.x ?? 0, padrao.x, accuracy: 1, "a cruz volta à do mês padrão")

        self.ate(app, "toque longe do padrão", { self.noMesSobODedo(longe.x, antes: padrao, grafico, app: app) }) {
            longe.ponto.tap()
        }
        XCTAssertTrue(noMesSobODedo(longe.x, antes: padrao, grafico, app: app),
                      "o toque acende o mês sob o dedo: \(cena(longe.x, antes: padrao, grafico, app: app))")
        guard let tocado = acesoNaEvolucao(grafico, app: app) else { return XCTFail("o mês tocado e a cruz dele") }
        noPadrao.ponto.press(forDuration: 0.05, thenDragTo: longe.ponto, withVelocity: 400, thenHoldForDuration: 0.1)
        espera(tocado.mes)
        let volta = acesoNaEvolucao(grafico, app: app)
        XCTAssertEqual(volta?.mes, tocado.mes, "o arrasto que termina no mês do toque acende esse mês: agora \(String(describing: volta)), tocado \(tocado)")
        XCTAssertEqual(volta?.x ?? 0, tocado.x, accuracy: 1, "a cruz volta à do mês do toque")
    }

    /// O arrasto na vertical que começa no gráfico rola a tela e não troca o mês.
    @MainActor func testArrastoVerticalNaEvolucaoRolaATela() {
        continueAfterFailure = false
        let (app, grafico) = abrirNaEvolucao()
        defer { app.terminate() }
        let padrao = grafico.value as? String, y = grafico.frame.minY
        // O ponto pela tela, e não pelo gráfico: o fim pelo gráfico anda com a rolagem, e o arrasto rolava o dobro (S1).
        let de = app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: grafico.frame.midX, dy: grafico.frame.minY + 0.2 * grafico.frame.height))
        let ate = de.withOffset(CGVector(dx: 0, dy: 220))
        self.ate(app, "vertical", { grafico.frame.minY - y > 100 }) {
            de.press(forDuration: 0.05, thenDragTo: ate, withVelocity: 600, thenHoldForDuration: 0.3)
        }
        XCTAssertGreaterThan(grafico.frame.minY - y, 100, "a tela rolou com o dedo começando no gráfico")
        XCTAssertEqual(grafico.value as? String, padrao, "o arrasto na vertical não troca o mês")
    }

    /// O voltar pela borda esquerda, na altura do gráfico, leva à obra: os 20 pt da borda não são do gráfico.
    @MainActor func testVoltarPelaBordaNaAlturaDaEvolucao() {
        continueAfterFailure = false
        let (app, grafico) = abrirNaEvolucao()
        defer { app.terminate() }
        let alto = app.coordinate(withNormalizedOffset: .zero), y = grafico.frame.midY
        let borda = alto.withOffset(CGVector(dx: 0, dy: y)), fim = alto.withOffset(CGVector(dx: app.frame.width * 0.8, dy: y))
        let titulo = app.navigationBars["Gráficos"]
        self.ate(app, "borda", { !titulo.exists }) { borda.press(forDuration: 0.05, thenDragTo: fim) }
        XCTAssertTrue(app.elemento("tituloDaObra").waitForExistence(timeout: 10), "o voltar pela borda leva à obra")
        XCTAssertFalse(titulo.exists, "os Gráficos saíram")
    }
}

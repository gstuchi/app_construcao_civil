import XCTest

/* O toque e o arrasto no gasto por mês (2b, tarefa 5; spec, "Toque e arrasto nos meses"), na Casa Alphaville. São os
   gestos da sonda S1, agora no gráfico de verdade:
   - o toque e o arrasto na horizontal escolhem o mês sob o dedo, sem rolar a tela e sem voltar para a obra;
   - o arrasto na vertical que começa no gráfico rola a tela e não troca o mês;
   - o voltar pela borda esquerda, na altura do gráfico, segue com o sistema.
   Fora da sonda, o arrasto que termina no mês que estava aceso quando ele começou acende esse mês.

   O mês sob o dedo se confere no print: a barra acesa, no verde do destaque, fica na coluna do dedo. Os rótulos dos meses
   estão fora da árvore de acessibilidade, e as datas da obra andam com o dia: o teste não sabe de antemão que mês há em
   cada coluna. Os dedos param a 35% e a 70% da largura do gráfico, em meses pagos, de barra cheia (a obra tem de 20 a 21
   meses, com os 5 ou 6 últimos a vencer).

   O gesto que não dá o efeito em 30 s se repete, até 3 vezes, com um print e uma linha `gesto |` no log. O toque e o arrasto
   dão sempre o mês sob o dedo ao soltar, e repetir é seguro. Na VM do iOS 26, os primeiros toques depois do boot já se
   perderam, e estes testes vêm cedo na ordem alfabética. */
extension AnaliseUITests {
    /// Abre os Gráficos da Casa Alphaville com o gasto por mês inteiro à vista e a tela parada.
    @MainActor private func abrirNoGastoPorMes() -> (XCUIApplication, XCUIElement) {
        let app = abrirOGastoPorMes("v1")
        let grafico = app.elemento("gastoPorMes")
        for _ in 0..<6 {
            guard !app.naFaixa(grafico) else { break }
            app.swipeUp(velocity: .slow)
        }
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

    /// O ponto do gráfico a `fracao` da largura e a `altura` do quadro (o meio, se nada for dito), e o x dele na tela.
    @MainActor private func dedo(_ grafico: XCUIElement, _ fracao: CGFloat, altura: CGFloat = 0.5)
        -> (ponto: XCUICoordinate, x: CGFloat) {
        (grafico.coordinate(withNormalizedOffset: CGVector(dx: fracao, dy: altura)),
         grafico.frame.minX + grafico.frame.width * fracao)
    }

    /// A barra acesa no print da tela: de onde a onde vai, em pt, o verde do destaque do tema escuro (#3AD17E, a até 28 por
    /// canal) no quadro do gráfico; nil sem verde (o mês aceso zerado fica no traço cinza).
    @MainActor private func barraAcesa(_ grafico: XCUIElement, app: XCUIApplication) -> ClosedRange<CGFloat>? {
        let imagem = XCUIScreen.main.screenshot().image.cgImage!
        let retrato = Retrato(imagem), escala = CGFloat(imagem.width) / app.frame.width, quadro = grafico.frame
        let linhas = Int(quadro.minY * escala)..<min(retrato.altura, Int(quadro.maxY * escala))
        // A coluna de pixels conta com 3 ou mais pixels verdes: um só é sobra da borda suavizada de outra peça.
        var verdes: [Int] = []
        for x in Int(quadro.minX * escala)..<min(retrato.largura, Int(quadro.maxX * escala)) {
            var achados = 0
            for y in linhas {
                let k = (y * retrato.largura + x) * 4
                guard abs(Int(retrato.rgba[k]) - 0x3A) <= 28, abs(Int(retrato.rgba[k + 1]) - 0xD1) <= 28,
                      abs(Int(retrato.rgba[k + 2]) - 0x7E) <= 28 else { continue }
                achados += 1
                if achados == 3 { break }
            }
            if achados == 3 { verdes.append(x) }
        }
        guard let primeira = verdes.first, let ultima = verdes.last else { return nil }
        return CGFloat(primeira) / escala...CGFloat(ultima + 1) / escala
    }

    /// O dedo em `x` está na coluna da barra acesa? A barra tem 62% da coluna e fica no meio dela (parte1.js:179): o dedo
    /// fica a até meia coluna do meio da barra, mais 1 pt da borda suavizada.
    @MainActor private func acesaSobODedo(_ x: CGFloat, _ grafico: XCUIElement, app: XCUIApplication) -> Bool {
        guard let barra = barraAcesa(grafico, app: app) else { return false }
        let coluna = (barra.upperBound - barra.lowerBound) / 0.62
        return abs(x - (barra.lowerBound + barra.upperBound) / 2) <= coluna / 2 + 1
    }

    /// Faz o gesto e espera o efeito por 30 s; sem ele, repete, até 3 gestos, com um print e uma linha no log.
    @MainActor private func ate(_ app: XCUIApplication, _ cena: String, _ efeito: () -> Bool, gesto: () -> Void) {
        let comeco = Date.now
        var vezes = 0, veio = false
        while !veio && vezes < 3 {
            vezes += 1
            if vezes > 1 {
                let foto = XCTAttachment(screenshot: app.screenshot())
                foto.name = "gesto | \(cena) | \(vezes)ª tentativa"
                foto.lifetime = .keepAlways
                add(foto)
                Swift.print("gesto | \(cena) | \(vezes)ª tentativa")
            }
            gesto()
            let limite = Date.now.addingTimeInterval(30)
            repeat {
                veio = efeito()
                if !veio { usleep(200_000) }
            } while !veio && Date.now < limite
        }
        // Para ler na CI, que não guarda o resultado dos testes: em quantos gestos e em quanto tempo o efeito veio.
        Swift.print("gesto | \(cena) | \(veio ? "efeito" : "sem efeito") com \(vezes) gesto(s), "
                    + String(format: "%.1f s", Date.now.timeIntervalSince(comeco)))
    }

    /// O toque a 35% da largura escolhe o mês sob o dedo, e o gráfico inteiro é o alvo (o svg do mockup, parte1.js:206): a
    /// linha dos meses, embaixo, e o alto do miolo, acima das barras, escolhem como o meio. O arrasto de 35% a 70% troca o
    /// mês pelo do dedo ao soltar e fica nos Gráficos: no iOS 26, o voltar do sistema também começa no meio da tela, e o
    /// arrasto do gráfico ganha dele.
    @MainActor func testArrastoParaADireitaNoGastoPorMesTrocaOMesSemVoltar() {
        continueAfterFailure = false
        let (app, grafico) = abrirNoGastoPorMes()
        defer { app.terminate() }
        let de = dedo(grafico, 0.35), ate = dedo(grafico, 0.7), padrao = grafico.value as? String
        self.ate(app, "toque", { self.acesaSobODedo(de.x, grafico, app: app) }) { de.ponto.tap() }
        XCTAssertTrue(acesaSobODedo(de.x, grafico, app: app), "o toque acende a barra sob o dedo: \(String(describing: barraAcesa(grafico, app: app))), dedo em \(de.x)")
        let tocado = grafico.value as? String
        XCTAssertNotEqual(tocado, padrao, "a leitura trocou para o mês tocado")
        XCTAssertEqual(app.elemento("leituraDoGastoPorMes").label, tocado, "a leitura de cima e o gráfico dizem o mesmo mês")

        let embaixo = dedo(grafico, 0.7, altura: 0.97), noAlto = dedo(grafico, 0.35, altura: 0.1)
        self.ate(app, "toque na linha dos meses", { self.acesaSobODedo(embaixo.x, grafico, app: app) }) { embaixo.ponto.tap() }
        XCTAssertTrue(acesaSobODedo(embaixo.x, grafico, app: app), "o toque na linha dos meses acende a barra sob o dedo: \(String(describing: barraAcesa(grafico, app: app))), dedo em \(embaixo.x)")
        XCTAssertNotEqual(grafico.value as? String, tocado, "a leitura trocou para o mês tocado embaixo")
        self.ate(app, "toque no alto", { self.acesaSobODedo(noAlto.x, grafico, app: app) }) { noAlto.ponto.tap() }
        XCTAssertTrue(acesaSobODedo(noAlto.x, grafico, app: app), "o toque no alto do gráfico acende a barra sob o dedo: \(String(describing: barraAcesa(grafico, app: app))), dedo em \(noAlto.x)")
        XCTAssertEqual(grafico.value as? String, tocado, "o toque no alto volta ao mês do 1º toque")

        self.ate(app, "direita", { !grafico.exists || self.acesaSobODedo(ate.x, grafico, app: app) }) {
            de.ponto.press(forDuration: 0.05, thenDragTo: ate.ponto, withVelocity: 400, thenHoldForDuration: 0.1)
        }
        XCTAssertTrue(app.navigationBars["Gráficos"].exists, "o arrasto para a direita no gráfico não volta para a obra")
        XCTAssertTrue(acesaSobODedo(ate.x, grafico, app: app), "o arrasto acende a barra sob o dedo ao soltar: \(String(describing: barraAcesa(grafico, app: app))), dedo em \(ate.x)")
        XCTAssertNotEqual(grafico.value as? String, tocado, "a leitura trocou de novo")
    }

    /// O arrasto de 70% a 35% da largura troca o mês pelo do dedo ao soltar, e a tela não rola.
    @MainActor func testArrastoParaAEsquerdaNoGastoPorMesTrocaOMesSemRolar() {
        continueAfterFailure = false
        let (app, grafico) = abrirNoGastoPorMes()
        defer { app.terminate() }
        let de = dedo(grafico, 0.7), ate = dedo(grafico, 0.35), padrao = grafico.value as? String, y = grafico.frame.minY
        self.ate(app, "esquerda", { self.acesaSobODedo(ate.x, grafico, app: app) }) {
            de.ponto.press(forDuration: 0.05, thenDragTo: ate.ponto, withVelocity: 400, thenHoldForDuration: 0.1)
        }
        XCTAssertTrue(acesaSobODedo(ate.x, grafico, app: app), "o arrasto acende a barra sob o dedo ao soltar: \(String(describing: barraAcesa(grafico, app: app))), dedo em \(ate.x)")
        XCTAssertNotEqual(grafico.value as? String, padrao, "a leitura trocou")
        XCTAssertEqual(grafico.frame.minY, y, accuracy: 1, "a tela não rolou")
    }

    /// O arrasto que termina no mês que estava aceso quando ele começou acende esse mês. Durante o arrasto, o gesto do UIKit
    /// segue com a closure do começo dele: com o mês aceso guardado nela, o dedo que voltava a esse mês deixava aceso o
    /// vizinho. São dois arrastos: o que termina no mês padrão, aceso desde que a tela abriu (a barra verde do print diz
    /// onde ele está), e o que termina no mês aceso pelo toque.
    /// O arrasto não se repete: o segundo já começaria com o vizinho aceso e daria certo mesmo com o defeito. Um arrasto
    /// que se perde deixa aceso o mês de antes, e o teste passa sem provar nada (o estado certo é o de antes do gesto).
    /// Por isso o nome o põe depois dos outros arrastos na ordem alfabética: eles se repetem até dar efeito e gastam os
    /// primeiros toques depois do boot, que a VM do iOS 26 já perdeu.
    @MainActor func testArrastoVoltaAoMesQueEstavaAcesoNoGastoPorMes() {
        continueAfterFailure = false
        let (app, grafico) = abrirNoGastoPorMes()
        defer { app.terminate() }
        let padrao = grafico.value as? String
        guard let barra = barraAcesa(grafico, app: app) else { return XCTFail("a barra do mês padrão, acesa no print") }
        let fracao = ((barra.lowerBound + barra.upperBound) / 2 - grafico.frame.minX) / grafico.frame.width
        // O outro dedo fica a 35% da largura (ou a 80%, se o mês padrão estiver na metade esquerda), longe do padrão.
        let noPadrao = dedo(grafico, fracao), longe = dedo(grafico, fracao > 0.55 ? 0.35 : 0.8)
        let espera = { (x: CGFloat) in
            let limite = Date.now.addingTimeInterval(10)
            while !self.acesaSobODedo(x, grafico, app: app), Date.now < limite { usleep(200_000) }
        }

        longe.ponto.press(forDuration: 0.05, thenDragTo: noPadrao.ponto, withVelocity: 400, thenHoldForDuration: 0.1)
        espera(noPadrao.x)
        XCTAssertTrue(app.navigationBars["Gráficos"].exists, "o arrasto no gráfico não volta para a obra")
        XCTAssertTrue(acesaSobODedo(noPadrao.x, grafico, app: app), "o arrasto que termina no mês padrão acende a barra sob o dedo: \(String(describing: barraAcesa(grafico, app: app))), dedo em \(noPadrao.x)")
        XCTAssertEqual(grafico.value as? String, padrao, "a leitura é a do mês padrão, em que o arrasto terminou")

        self.ate(app, "toque longe do padrão", { self.acesaSobODedo(longe.x, grafico, app: app) }) { longe.ponto.tap() }
        XCTAssertTrue(acesaSobODedo(longe.x, grafico, app: app), "o toque acende a barra sob o dedo: \(String(describing: barraAcesa(grafico, app: app))), dedo em \(longe.x)")
        let tocado = grafico.value as? String
        XCTAssertNotEqual(tocado, padrao, "a leitura trocou para o mês tocado")
        noPadrao.ponto.press(forDuration: 0.05, thenDragTo: longe.ponto, withVelocity: 400, thenHoldForDuration: 0.1)
        espera(longe.x)
        XCTAssertTrue(acesaSobODedo(longe.x, grafico, app: app), "o arrasto que termina no mês do toque acende a barra sob o dedo: \(String(describing: barraAcesa(grafico, app: app))), dedo em \(longe.x)")
        XCTAssertEqual(grafico.value as? String, tocado, "a leitura é a do mês do toque, em que o arrasto terminou")
    }

    /// O arrasto na vertical que começa no gráfico rola a tela e não troca o mês.
    @MainActor func testArrastoVerticalNoGastoPorMesRolaATela() {
        continueAfterFailure = false
        let (app, grafico) = abrirNoGastoPorMes()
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
    @MainActor func testVoltarPelaBordaNaAlturaDoGastoPorMes() {
        continueAfterFailure = false
        let (app, grafico) = abrirNoGastoPorMes()
        defer { app.terminate() }
        let alto = app.coordinate(withNormalizedOffset: .zero), y = grafico.frame.midY
        let borda = alto.withOffset(CGVector(dx: 0, dy: y)), fim = alto.withOffset(CGVector(dx: app.frame.width * 0.8, dy: y))
        let titulo = app.navigationBars["Gráficos"]
        self.ate(app, "borda", { !titulo.exists }) { borda.press(forDuration: 0.05, thenDragTo: fim) }
        XCTAssertTrue(app.elemento("tituloDaObra").waitForExistence(timeout: 10), "o voltar pela borda leva à obra")
        XCTAssertFalse(titulo.exists, "os Gráficos saíram")
    }
}

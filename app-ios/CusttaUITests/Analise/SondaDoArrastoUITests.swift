import XCTest

/* Sonda S1 do 2b (plano do marco 2, "Sondas na CI do iOS 26"), só no ramo `proto/`. O gasto por mês provisório fica no fim
   dos Gráficos da Casa Alphaville (GastoPorMesDaSonda.swift), e cada teste rola até ele antes do gesto.

   Cada gesto que não dá o efeito em 30 s se repete, até 3 vezes, com um print e uma linha `s1 |` no log. O arrasto nos
   meses termina sempre no mesmo mês, então repetir é seguro. Os primeiros toques do job já se perderam no backboardd da VM,
   e o log diz em qual tentativa cada efeito veio. Cada teste também escreve uma linha `s1 |` com o que mediu. */
@MainActor
final class SondaDoArrastoUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    /// Abre os Gráficos da Casa Alphaville e rola até o gasto por mês ficar inteiro à vista, abaixo da barra e acima da
    /// cápsula de abas.
    private func abrirNoGrafico() -> (XCUIApplication, XCUIElement) {
        let app = abrirApp(conta: "senha", dados: "vitrine", abrir: "graficos:v1")
        XCTAssertTrue(app.navigationBars["Gráficos"].waitForExistence(timeout: 10), "a tela Gráficos")
        let grafico = app.elemento("gastoPorMes"), capsula = app.buttons["aba-obras"]
        XCTAssertTrue(capsula.waitForExistence(timeout: 5), "a cápsula de abas")
        func inteiro() -> Bool {
            grafico.exists && grafico.frame.minY > 120 && grafico.frame.maxY < capsula.frame.minY - 8
        }
        for _ in 0..<12 {
            if inteiro() { break }
            app.swipeUp()
        }
        XCTAssertTrue(inteiro(), "o gasto por mês inteiro à vista: \(grafico.frame), cápsula em \(capsula.frame.minY)")
        return (app, grafico)
    }

    /// O mês escolhido e quantos meses, lidos do valor do gráfico ("3 de 22: 2025-06").
    private func mes(_ grafico: XCUIElement) -> (indice: Int, meses: Int) {
        let partes = (grafico.value as? String ?? "").split(separator: ":")[0].split(separator: " ")
        return (Int(partes[0]) ?? -1, Int(partes[2]) ?? -1)
    }

    private func registrar(_ app: XCUIApplication, _ texto: String) {
        let foto = XCTAttachment(screenshot: app.screenshot())
        foto.name = texto
        foto.lifetime = .keepAlways
        XCTContext.runActivity(named: texto) { $0.add(foto) }
        Swift.print(texto)
    }

    /// Faz o gesto e espera o efeito por 30 s; sem ele, repete, até 3 gestos. Devolve quantos gestos fez.
    @discardableResult
    private func ate(_ app: XCUIApplication, _ cena: String, _ efeito: @escaping () -> Bool, gesto: () -> Void) -> Int {
        let comeco = Date.now
        var vezes = 0
        repeat {
            vezes += 1
            if vezes > 1 { registrar(app, "s1 | \(cena) | \(vezes)ª tentativa") }
            gesto()
            let veio = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in efeito() }, object: nil)
            if XCTWaiter().wait(for: [veio], timeout: 30) == .completed { break }
        } while vezes < 3
        let segundos = String(format: "%.1f", Date.now.timeIntervalSince(comeco))
        Swift.print("s1 | \(cena) | \(efeito() ? "efeito" : "sem efeito") com \(vezes) gesto(s), \(segundos) s")
        return vezes
    }

    /// O arrasto para a esquerda, do mês de 90% da largura ao de 10%, troca o mês pelo do dedo ao soltar, e a tela não rola.
    func testArrastoParaAEsquerdaTrocaOMesSemRolar() {
        let (app, grafico) = abrirNoGrafico()
        let meses = mes(grafico).meses, alvo = Int((0.1 * Double(meses)).rounded(.down)), y = grafico.frame.minY
        let de = grafico.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5))
        let ate = grafico.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.5))
        self.ate(app, "esquerda", { self.mes(grafico).indice == alvo }) {
            de.press(forDuration: 0.05, thenDragTo: ate, withVelocity: 400, thenHoldForDuration: 0.1)
        }
        Swift.print("s1 | esquerda | mês \(mes(grafico).indice) de \(meses) (alvo \(alvo)), a tela andou \(grafico.frame.minY - y) pt")
        XCTAssertEqual(mes(grafico).indice, alvo, "o mês sob o dedo ao soltar")
        XCTAssertEqual(grafico.frame.minY, y, accuracy: 1, "a tela não rolou")
    }

    /// O arrasto para a direita troca o mês e fica nos Gráficos: no iOS 26, o voltar do sistema também começa no meio da
    /// tela, e o arrasto do gráfico tem de ganhar dele. Antes, um toque escolhe o mês de 10% da largura.
    func testArrastoParaADireitaTrocaOMesSemVoltar() {
        let (app, grafico) = abrirNoGrafico()
        let meses = mes(grafico).meses, inicio = Int((0.1 * Double(meses)).rounded(.down))
        let alvo = Int((0.9 * Double(meses)).rounded(.down))
        let de = grafico.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.5))
        let ate = grafico.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5))
        self.ate(app, "toque", { self.mes(grafico).indice == inicio }) { de.tap() }
        XCTAssertEqual(mes(grafico).indice, inicio, "o toque escolhe o mês sob o dedo")
        self.ate(app, "direita", { !grafico.exists || self.mes(grafico).indice == alvo }) {
            de.press(forDuration: 0.05, thenDragTo: ate, withVelocity: 400, thenHoldForDuration: 0.1)
        }
        let ficou = app.navigationBars["Gráficos"].exists
        Swift.print("s1 | direita | \(ficou ? "nos Gráficos, mês \(mes(grafico).indice) de \(meses) (alvo \(alvo))" : "voltou para a obra")")
        XCTAssertTrue(ficou, "o arrasto para a direita no gráfico não volta")
        XCTAssertEqual(mes(grafico).indice, alvo, "o mês sob o dedo ao soltar")
    }

    /// O arrasto vertical que começa no gráfico rola a tela e não troca o mês.
    func testArrastoVerticalComecandoNoGraficoRolaATela() {
        let (app, grafico) = abrirNoGrafico()
        let antes = mes(grafico).indice, y = grafico.frame.minY
        // O ponto pela tela, e não pelo gráfico: o fim pelo gráfico anda com a rolagem, e o arrasto rolava o dobro.
        let de = app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: grafico.frame.midX, dy: grafico.frame.minY + 0.2 * grafico.frame.height))
        let ate = de.withOffset(CGVector(dx: 0, dy: 220))
        self.ate(app, "vertical", { grafico.frame.minY - y > 100 }) {
            de.press(forDuration: 0.05, thenDragTo: ate, withVelocity: 600, thenHoldForDuration: 0.3)
        }
        Swift.print("s1 | vertical | a tela andou \(grafico.frame.minY - y) pt, mês \(mes(grafico).indice) (antes \(antes))")
        XCTAssertGreaterThan(grafico.frame.minY - y, 100, "a tela rolou com o dedo começando no gráfico")
        XCTAssertEqual(mes(grafico).indice, antes, "o arrasto vertical não troca o mês")
    }

    /// O voltar pela borda esquerda, na altura do gráfico, leva à obra.
    func testVoltarPelaBordaNaAlturaDoGrafico() {
        let (app, grafico) = abrirNoGrafico()
        let alto = app.coordinate(withNormalizedOffset: .zero), y = grafico.frame.midY
        let borda = alto.withOffset(CGVector(dx: 0, dy: y)), fim = alto.withOffset(CGVector(dx: app.frame.width * 0.8, dy: y))
        let titulo = app.navigationBars["Gráficos"]
        self.ate(app, "borda", { !titulo.exists }) { borda.press(forDuration: 0.05, thenDragTo: fim) }
        XCTAssertTrue(app.elemento("tituloDaObra").waitForExistence(timeout: 10), "o voltar pela borda leva à obra")
        XCTAssertFalse(titulo.exists, "os Gráficos saíram")
    }
}

import XCTest

/* O anel dos Gráficos no print da tela e o toque nele (2a, tarefas 4 e 5): as cores ao longo do meio do traço, o meio do arco
   de uma cor e o toque num ponto do anel, que confere o efeito também depois de repetir (a VM lenta do iOS 26). Numa
   `extension XCTestCase`, para as classes da pasta (o plano, "Toque na VM lenta"). */
extension XCTestCase {
    /// As cores ao longo do meio do traço do anel, de grau em grau a partir do topo, no print da tela: a cor do catálogo
    /// (escuro) mais perto, a até 28 por canal, ou nil (trilho, aro, emenda, pedaço apagado pelo toque).
    @MainActor func coresAoLongoDoAnel(_ anel: XCUIElement, app: XCUIApplication) -> [Int?] {
        let imagem = XCUIScreen.main.screenshot().image.cgImage!
        let retrato = Retrato(imagem), escala = Double(imagem.width) / Double(app.frame.width)
        // O quadro do anel é a largura do bloco e a altura da placa, 8 pt maior que o anel de cada lado.
        let quadro = anel.frame, raio = 100 * Double(quadro.height - 16) / 240 * escala
        let cx = Double(quadro.midX) * escala, cy = Double(quadro.midY) * escala
        let cores = LaudoDeContraste.coresDoAnel["escuro"]!
        return (0..<360).map { grau in
            let angulo = Double(grau) * .pi / 180
            let x = Int((cx + raio * sin(angulo)).rounded(.down)), y = Int((cy - raio * cos(angulo)).rounded(.down))
            let k = (y * retrato.largura + x) * 4
            let distancias = cores.map { c in
                max(abs(Int(retrato.rgba[k]) - Int(c.r)), abs(Int(retrato.rgba[k + 1]) - Int(c.g)),
                    abs(Int(retrato.rgba[k + 2]) - Int(c.b)))
            }
            let menor = distancias.min()!
            return menor <= 28 ? distancias.firstIndex(of: menor) : nil
        }
    }

    /// A sequência das cores achadas, sem repetir as seguidas e sem os nil.
    func trechos(_ cores: [Int?]) -> [Int] {
        cores.compactMap { $0 }.reduce(into: []) { if $0.last != $1 { $0.append($1) } }
    }

    /// O grau do meio do trecho da cor `cor` ao longo do anel (a mediana dos graus em que ela aparece).
    func meioDaCor(_ cor: Int, _ cores: [Int?]) -> Double {
        let graus = cores.indices.filter { cores[$0] == cor }
        XCTAssertFalse(graus.isEmpty, "a cor \(cor) no anel: \(trechos(cores))")
        return graus.isEmpty ? 0 : Double(graus[graus.count / 2])
    }

    /// O ponto do anel no `grau` (a partir do topo, no sentido do relógio) e no `raio`, medido na caixa de 240 pt do mockup
    /// (o meio do traço é 100; o traço vai de 86 a 114), na escala da caixa da tela.
    @MainActor func pontoDoAnel(_ anel: XCUIElement, grau: Double, raio: Double) -> XCUICoordinate {
        let e = Double(anel.frame.height - 16) / 240, angulo = grau * .pi / 180
        return anel.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .withOffset(CGVector(dx: raio * e * sin(angulo), dy: -raio * e * cos(angulo)))
    }

    /// Toca e espera o efeito; sem ele, toca de novo, até 4 toques. Na CI do iOS 26, o toque sintético chegou 17 s atrasado
    /// ou se perdeu no backboardd do simulador, sem erro do XCTest (o `tocar` da AuditoriaDaAnaliseUITests). No anel, o 2º
    /// toque desfaz o 1º (solta o pedaço): o toque atrasado que chega depois da repetição desfaz o efeito. Por isso, depois
    /// de repetir, a conferência olha de novo por 5 s e, se o efeito sumiu, toca outra vez, dentro dos 4. Cada repetição vai
    /// para o log, com um print da tela, e com a `cena` no rótulo.
    @discardableResult
    @MainActor func tocar(_ app: XCUIApplication, _ ponto: XCUICoordinate, ate efeito: XCUIElement, _ oQue: String,
                          cena: String) -> Bool {
        func registrar(_ texto: String) {
            let foto = XCTAttachment(screenshot: app.screenshot())
            foto.name = texto
            foto.lifetime = .keepAlways
            XCTContext.runActivity(named: texto) { $0.add(foto) }
            Swift.print(texto)
        }
        var vez = 0
        while vez < 4 {
            if !efeito.exists {
                vez += 1
                if vez > 1 { registrar("\(cena) | \(vez)ª tentativa: \(oQue)") }
                ponto.tap()
                guard efeito.waitForExistence(timeout: 30) else { continue }
            }
            guard vez > 1 else { break }
            let sumiu = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in !efeito.exists }, object: nil)
            guard XCTWaiter().wait(for: [sumiu], timeout: 5) == .completed else { break }
            registrar("\(cena) | o efeito sumiu depois da \(vez)ª tentativa: \(oQue)")
        }
        let veio = efeito.exists
        XCTAssertTrue(veio, oQue)
        return veio
    }
}

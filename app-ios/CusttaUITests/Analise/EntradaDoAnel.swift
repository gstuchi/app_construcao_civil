import XCTest

/* A entrada do anel dos Gráficos na tela (2a, tarefa 4). O XCUITest não vê transiente: a entrada vem 20 vezes mais lenta
   (Debug, `-custta.entradaLenta 20`, 36 s em vez de 1,8 s), e os prints chegam no começo dela, sem o último pedaço. Um toque
   no anel encerra a entrada: no print seguinte, ele está pronto. Voltar de outra aba recria a tela (só a aba escolhida fica
   montada, PrincipalView), mas não é empurrão: o anel volta pronto, sem a entrada. */
extension AnaliseUITests {
    @MainActor func testToqueNoAnelEncerraAEntradaQueNaoVoltaComAAba() {
        let app = abrirApp(conta: "senha", dados: "analise", abrir: "graficos:v1", argumentos: ["-custta.entradaLenta", "20"])
        defer { app.terminate() }
        let anel = app.elemento("anelDosGraficos")
        XCTAssertTrue(anel.waitForExistence(timeout: 30), "o anel")
        let antes = coresAoLongoDoAnel(anel, app: app)
        XCTAssertFalse(antes.contains(6), "no começo da entrada, o último pedaço ainda não chegou: \(trechos(antes))")
        anel.tap()
        let depois = coresAoLongoDoAnel(anel, app: app)
        XCTAssertEqual(trechos(depois), Array(0...6), "depois do toque, as 7 cores na ordem, a partir do topo")
        XCTAssertGreaterThan(depois.compactMap { $0 }.count, 340, "depois do toque, o anel inteiro pintado: \(trechos(depois))")
        app.abrirAba("ajustes")
        app.abrirAba("obras")
        XCTAssertTrue(anel.waitForExistence(timeout: 10), "o anel, de volta de outra aba")
        let deVolta = coresAoLongoDoAnel(anel, app: app)
        XCTAssertEqual(trechos(deVolta), Array(0...6), "de volta de outra aba, o anel pronto, sem a entrada de novo")
    }

    /// As cores ao longo do meio do traço do anel, de grau em grau a partir do topo, no print da tela: a cor do catálogo
    /// (escuro) mais perto, a até 28 por canal, ou nil (trilho, aro, emenda).
    @MainActor private func coresAoLongoDoAnel(_ anel: XCUIElement, app: XCUIApplication) -> [Int?] {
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
    private func trechos(_ cores: [Int?]) -> [Int] {
        cores.compactMap { $0 }.reduce(into: []) { if $0.last != $1 { $0.append($1) } }
    }
}

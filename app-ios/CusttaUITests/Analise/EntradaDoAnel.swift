import XCTest

/* A entrada do anel dos Gráficos na tela (2a, tarefa 4). O XCUITest não vê transiente: a entrada vem 30 vezes mais lenta
   (Debug, `-custta.entradaLenta 30`, 54 s em vez de 1,8 s), e os prints chegam no começo dela, sem o último pedaço. Um toque
   no anel encerra a entrada: nos prints seguintes, ele está pronto, sem pedaço escolhido (as 7 cores, nenhuma apagada). Voltar de outra aba recria a tela (só a aba escolhida fica
   montada, PrincipalView), mas não é empurrão: o anel volta pronto, sem a entrada. */
extension AnaliseUITests {
    @MainActor func testToqueNoAnelEncerraAEntradaQueNaoVoltaComAAba() {
        let app = abrirApp(conta: "senha", dados: "analise", abrir: "graficos:v1", argumentos: ["-custta.entradaLenta", "30"])
        defer { app.terminate() }
        let anel = app.elemento("anelDosGraficos")
        XCTAssertTrue(anel.waitForExistence(timeout: 30), "o anel")
        let antes = coresAoLongoDoAnel(anel, app: app)
        XCTAssertFalse(antes.contains(6), "no começo da entrada, o último pedaço ainda não chegou: \(trechos(antes))")
        // O toque na faixa do traço, onde o Terreno assenta: na entrada, ele só a encerra, sem escolher o pedaço (tarefa 5).
        // Na VM lenta do iOS 26, o toque sintético já chegou 17 s atrasado. Sem o `tocar`: o efeito é de pixel, e um 2º toque,
        // depois da entrada, escolheria o pedaço. As cores são lidas de novo até as 7 aparecerem, por 20 s: o último pedaço
        // sai do topo aos 18 s e aparece inteiro até os 27, e a entrada lenta só acaba sozinha aos 54.
        pontoDoAnel(anel, grau: 90, raio: 100).tap()
        let prazo = Date.now.addingTimeInterval(20)
        func pronto(_ cores: [Int?]) -> Bool { trechos(cores) == Array(0...6) && cores.compactMap { $0 }.count > 340 }
        var depois = coresAoLongoDoAnel(anel, app: app), leituras = 1
        while !pronto(depois) && Date.now < prazo {
            depois = coresAoLongoDoAnel(anel, app: app)
            leituras += 1
        }
        if leituras > 1 {
            let estado = pronto(depois) ? "com o anel pronto" : "sem o anel pronto"
            Swift.print("entrada | \(leituras) leituras depois do toque, \(estado): \(trechos(depois))")
        }
        XCTAssertEqual(trechos(depois), Array(0...6), "depois do toque, as 7 cores na ordem, a partir do topo")
        XCTAssertGreaterThan(depois.compactMap { $0 }.count, 340, "depois do toque, o anel inteiro pintado: \(trechos(depois))")
        app.abrirAba("ajustes")
        app.abrirAba("obras")
        XCTAssertTrue(anel.waitForExistence(timeout: 10), "o anel, de volta de outra aba")
        let deVolta = coresAoLongoDoAnel(anel, app: app)
        XCTAssertEqual(trechos(deVolta), Array(0...6), "de volta de outra aba, o anel pronto, sem a entrada de novo")
    }
}

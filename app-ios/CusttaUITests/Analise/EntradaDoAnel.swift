import XCTest

/* A entrada do anel dos Gráficos na tela (2a, tarefa 4). O XCUITest não vê transiente: a entrada vem 20 vezes mais lenta
   (Debug, `-custta.entradaLenta 20`, 36 s em vez de 1,8 s), e os prints chegam no começo dela, sem o último pedaço. Um toque
   no anel encerra a entrada: no print seguinte, ele está pronto, sem pedaço escolhido (as 7 cores, nenhuma apagada). Voltar de outra aba recria a tela (só a aba escolhida fica
   montada, PrincipalView), mas não é empurrão: o anel volta pronto, sem a entrada. */
extension AnaliseUITests {
    @MainActor func testToqueNoAnelEncerraAEntradaQueNaoVoltaComAAba() {
        let app = abrirApp(conta: "senha", dados: "analise", abrir: "graficos:v1", argumentos: ["-custta.entradaLenta", "20"])
        defer { app.terminate() }
        let anel = app.elemento("anelDosGraficos")
        XCTAssertTrue(anel.waitForExistence(timeout: 30), "o anel")
        let antes = coresAoLongoDoAnel(anel, app: app)
        XCTAssertFalse(antes.contains(6), "no começo da entrada, o último pedaço ainda não chegou: \(trechos(antes))")
        // O toque na faixa do traço, onde o Terreno assenta: na entrada, ele só a encerra, sem escolher o pedaço (tarefa 5).
        pontoDoAnel(anel, grau: 90, raio: 100).tap()
        let depois = coresAoLongoDoAnel(anel, app: app)
        XCTAssertEqual(trechos(depois), Array(0...6), "depois do toque, as 7 cores na ordem, a partir do topo")
        XCTAssertGreaterThan(depois.compactMap { $0 }.count, 340, "depois do toque, o anel inteiro pintado: \(trechos(depois))")
        app.abrirAba("ajustes")
        app.abrirAba("obras")
        XCTAssertTrue(anel.waitForExistence(timeout: 10), "o anel, de volta de outra aba")
        let deVolta = coresAoLongoDoAnel(anel, app: app)
        XCTAssertEqual(trechos(deVolta), Array(0...6), "de volta de outra aba, o anel pronto, sem a entrada de novo")
    }
}

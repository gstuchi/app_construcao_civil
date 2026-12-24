import XCTest
import notify

/* Os Gráficos sem gastos na obra vendida (etapa 4, PR 3a), que perde o último noutro aparelho, com a tela aberta. Sem a dica: o + de lá
   não lança gasto nela. */
extension RelatorioUITests {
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
}

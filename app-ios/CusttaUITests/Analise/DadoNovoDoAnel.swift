import XCTest
import notify

/* Dado novo nos Gráficos (2a, tarefa 7; spec, "VoiceOver" e "Dado novo"): o anel troca sem repetir a entrada, e o pedaço
   escolhido segue o tópico dele, que pode mudar de lugar. O anúncio do resumo novo ao VoiceOver fica com a guarda Node: o
   XCUITest não ouve anúncios. */
extension AnaliseUITests {
    /// Outro aparelho apaga o Contrapiso (R$ 15.200, Cerâmica) com a Mão de obra escolhida: a Cerâmica cai de 9% para 7%,
    /// abaixo da Mão de obra, que passa do 4º para o 3º pedaço e continua escolhida, acesa no lugar novo. Com a entrada 20
    /// vezes mais lenta, uma entrada que voltasse com o dado novo deixaria o anel quase vazio por 24 s.
    @MainActor func testDadoNovoTrocaOAnelSemGirarEOEscolhidoSegueOTopico() {
        continueAfterFailure = false
        let app = abrirApp(conta: "senha", dados: "analise", abrir: "graficos:v1", argumentos: ["-custta.entradaLenta", "20"],
                           extra: ["CUSTTA_APAGAR_REMOTO": "v1/g021@0"])
        defer { app.terminate() }
        let anel = app.elemento("anelDosGraficos")
        XCTAssertTrue(anel.waitForExistence(timeout: 30), "o anel")
        // O 1º toque só encerra a entrada (tarefa 4, como no `testToqueNoAnelEncerraAEntradaQueNaoVoltaComAAba`): o anel fica
        // pronto, com as 7 cores, em até 2 s.
        pontoDoAnel(anel, grau: 90, raio: 100).tap()
        var cores = coresAoLongoDoAnel(anel, app: app)
        for _ in 0..<10 {
            guard trechos(cores) != Array(0...6) else { break }
            usleep(200_000)
            cores = coresAoLongoDoAnel(anel, app: app)
        }
        XCTAssertEqual(trechos(cores), Array(0...6), "o anel pronto, com as 7 cores")
        tocar(app, pontoDoAnel(anel, grau: meioDaCor(3, cores), raio: 100), ate: anel.staticTexts["Mão de obra"],
              "o toque escolhe a Mão de obra", cena: "dado novo")
        XCTAssertEqual(trechos(coresAoLongoDoAnel(anel, app: app)), [3], "só a Mão de obra acesa, no 4º pedaço")

        notify_post("br.com.custta.falso.apagarRemoto")
        let ceramica = app.elemento("linhaDoAnel-revest")
        XCTAssertTrue(ceramica.waitForExistence(timeout: 10), "a linha da Cerâmica")
        let caiu = NSPredicate(format: "label BEGINSWITH 'Cerâmica, 7%'")
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: caiu, object: ceramica)], timeout: 15), .completed,
                       "o dado novo chegou: \(ceramica.label)")
        // O escolhido seguiu a Mão de obra até o 3º pedaço, sem a entrada de novo: o anel inteiro, com só ela acesa.
        var depois = coresAoLongoDoAnel(anel, app: app)
        for _ in 0..<10 {
            guard trechos(depois) != [2] else { break }
            usleep(200_000)
            depois = coresAoLongoDoAnel(anel, app: app)
        }
        XCTAssertEqual(trechos(depois), [2], "só a Mão de obra acesa, agora no 3º pedaço")
        XCTAssertTrue((150.0...230.0).contains(meioDaCor(2, depois)), "a Mão de obra depois da Estrutura: \(meioDaCor(2, depois))°")
        XCTAssertTrue(anel.staticTexts["Mão de obra"].exists, "a Mão de obra continua no meio")
    }
}

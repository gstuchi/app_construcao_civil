import XCTest

/* As cenas da sonda S1 na tela de verdade: a List do Relatório na VM do iOS 26, na maior letra, onde o laço de layout e a parada
   da principal apareceram no #99. O critério foi escrito no relato antes do push: nenhum passo chega a 30 s, o app conta zero
   laços no próprio log, e o zero só vale com as duas linhas de controle achadas. */
extension RelatorioUITests {
    /// O Galpão Jundiaí (7 gastos num tópico só) com o bloco fechado: 4 arrastos rápidos para cima e 4 de volta. O título, fora
    /// do tempo medido, prova que a lista andou: um arrasto perdido também é rápido e sem laço. Com um passo reprovado, a cena
    /// segue até o fim, para o laço ser lido no mesmo run. Abrir o app também fica fora do limite de 30 s: na sonda S1, só a
    /// abertura chegou a 47 s na VM.
    @MainActor func testRelatorioNaMaiorLetraRolaSemLacoNemParada() {
        let leitor = LeitorDoLaco(), inicio = ContinuousClock.now
        let app = abrirORelatorio("a5", dados: "analise", argumentos: leitor.argumentos
            + ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        let titulo = app.elemento("tituloDoRelatorio")
        guard titulo.waitForExistence(timeout: 90) else { return XCTFail("a tela não abriu") }
        Swift.print("RELATORIO abriu em \(String(format: "%.1f", (ContinuousClock.now - inicio) / .seconds(1))) s")
        let alto = titulo.frame.minY
        for i in 1...4 {
            passo("sobe\(i)") { app.swipeUp(velocity: .fast) }
            // A VM às vezes perde um dos primeiros toques do job: o 1º arrasto vai de novo, também cronometrado, até a lista andar.
            if i == 1 {
                for vez in 2...3 where titulo.exists && titulo.frame.minY > alto - 200 {
                    passo("sobe1, \(vez)ª vez") { app.swipeUp(velocity: .fast) }
                }
                XCTAssertFalse(titulo.exists && titulo.frame.minY > alto - 200, "a lista não andou em 3 arrastos")
            }
            passo("desce\(i)") { app.swipeDown(velocity: .fast) }
        }
        // O impulso da volta às vezes para uns pontos antes do alto.
        var aMais = 0
        while aMais < 4, !titulo.exists || abs(titulo.frame.minY - alto) > 1 { app.swipeDown(velocity: .fast); aMais += 1 }
        Swift.print("RELATORIO voltou ao alto com \(aMais) arrastos a mais")
        XCTAssertEqual(titulo.frame.minY, alto, accuracy: 1, "a lista não voltou ao alto")
        conferirOLaco(leitor)
    }

    /// Um passo cronometrado: a principal presa segura o XCUITest, e o tempo do passo cresce com ela.
    @MainActor private func passo(_ nome: String, _ acao: () -> Void) {
        let inicio = ContinuousClock.now
        acao()
        let tempo = (ContinuousClock.now - inicio) / .seconds(1)
        Swift.print("RELATORIO passo \(nome) \(String(format: "%.1f", tempo)) s")
        XCTAssertLessThan(tempo, 30, "\(nome) levou \(tempo) s: a principal ficou presa")
    }

    @MainActor private func conferirOLaco(_ leitor: LeitorDoLaco) {
        guard let lido = leitor.ler() else { return XCTFail("o app não respondeu à leitura do log em 30 s") }
        Swift.print("RELATORIO laco lacos=\(lido.lacos) comeco=\(lido.comeco) fim=\(lido.fim) ms=\(lido.milissegundos)")
        XCTAssertTrue(lido.valeu, "a leitura não vale: começo \(lido.comeco), fim \(lido.fim), laços \(lido.lacos)")
        XCTAssertEqual(lido.lacos, 0, "a List entrou em laço de layout")
    }
}

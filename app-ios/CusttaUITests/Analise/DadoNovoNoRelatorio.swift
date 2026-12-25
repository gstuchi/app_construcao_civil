import XCTest
import notify

/* O Relatório com um dado novo e a tela aberta (etapa 4, PR 3a): o tópico que some, o que fica e o que volta. E a cor do ponto, a do
   anel. Quando o VoiceOver fala, e quando o foco vai ao convite, está nos testes de unidade (EstadoDoRelatorioTests); a fala e o foco
   de verdade, no checklist do aparelho. */
extension RelatorioUITests {
    /// Dois tópicos abertos, e o único gasto de um deles apagado noutro aparelho: ele some, e o outro continua aberto, com os gastos
    /// dele e a parte nova da obra. Lançado um gasto no que sumiu, ele volta fechado, e o outro segue aberto.
    @MainActor func testTopicoQueSomeVoltaFechadoEOOutroContinuaAberto() {
        continueAfterFailure = false
        let app = abrirORelatorio("a4", dados: "analise", argumentos: ["-custta.topicosAbertos", "projeto,matbasicos"],
                                  extra: ["CUSTTA_APAGAR_REMOTO": "a4/m4@0"])
        let projeto = app.elemento("topicoDoRelatorio-projeto"), some = app.elemento("topicoDoRelatorio-matbasicos")
        XCTAssertTrue(projeto.waitForExistence(timeout: 30), "a Documentação")
        app.rolarAte(some)
        XCTAssertEqual([projeto.value as? String, some.value as? String], ["aberto", "aberto"], "os dois abertos")
        XCTAssertTrue(projeto.label.contains(", 2 gastos, 10,1%, "), projeto.label)
        notify_post("br.com.custta.falso.apagarRemoto")
        XCTAssertTrue(some.waitForNonExistence(timeout: 30), "o tópico sem gasto some")
        XCTAssertTrue(esperar { projeto.label.contains(", 2 gastos, 10,8%, ") }, "a parte nova: \(projeto.label)")
        continueAfterFailure = true
        XCTAssertEqual(projeto.value as? String, "aberto", "o outro continua aberto")
        XCTAssertTrue(app.elemento("gastoDoRelatorio-m2").exists && app.elemento("gastoDoRelatorio-m5").exists, "com os gastos dele")

        let lancado = lancarPeloMais(app, no: "matbasicos")
        app.rolarAte(some)
        XCTAssertTrue(app.cabecalho("matbasicos", "fechado").waitForExistence(timeout: 30), "o que volta, fechado: \(some.value ?? "não veio")")
        XCTAssertTrue(some.label.contains(", \(lancado), 1 gasto, "), "com o gasto lançado, de \(lancado): \(some.label)")
        XCTAssertEqual(projeto.value as? String, "aberto", "e o outro, aberto")
    }

    /// Os abertos moram na tela, que a troca de aba desmonta: na volta, o Relatório continua no caminho, com os tópicos fechados. O
    /// tópico abre com o toque, e não pelo argumento, que o reabriria na volta.
    @MainActor func testTrocaDeAbaFechaOsTopicos() {
        continueAfterFailure = false
        let app = abrirORelatorio("a5", dados: "analise"), titulo = app.elemento("tituloDoRelatorio")
        XCTAssertTrue(titulo.waitForExistence(timeout: 30), "o Relatório")
        alternar(app, "estrutura", para: "aberto")
        app.buttons["aba-ajustes"].tap()
        XCTAssertTrue(titulo.waitForNonExistence(timeout: 30), "nos Ajustes")
        app.buttons["aba-obras"].tap()
        XCTAssertTrue(app.cabecalho("estrutura", "fechado").waitForExistence(timeout: 30), "de volta ao Relatório, com o tópico fechado")
    }

    /// O ponto de cada tópico, lido no print: a cor do pedaço dele no anel. O "Outros" fixo é cinza no meio da lista e não gasta uma
    /// cor; o 7º comum é cinza também.
    @MainActor func testPontoDoTopicoNaCorDoAnel() {
        continueAfterFailure = false
        for (obra, pontos) in [("a6", [("projeto", 3), ("outros", 7), ("extras", 4)]), ("a7", [("telhado", 6), ("alvenaria", 7)])] {
            let app = abrirORelatorio(obra, dados: "analise", argumentos: ["-custta.tema", "escuro"])
            XCTAssertTrue(app.elemento("tituloDoRelatorio").waitForExistence(timeout: 30), "o Relatório da \(obra)")
            for (topico, cor) in pontos {
                let cabecalho = app.elemento("topicoDoRelatorio-\(topico)")
                app.rolarAte(cabecalho)
                XCTAssertTrue(app.naFaixa(cabecalho), "\(topico) inteiro à vista: \(cabecalho.exists ? "\(cabecalho.frame)" : "não existe")")
                let lida = corDoPonto(app, cabecalho.frame)
                XCTAssertEqual(lida.cor, cor, "\(obra), \(topico): a cor \(cor) do anel (7 é o cinza); pixels de cada uma: \(lida.pixels)")
            }
        }
    }

    /// A cor do anel (1 a 7) que mais aparece onde o ponto fica: os 12 pt depois do recuo do bloco, abaixo da linha do nome.
    @MainActor private func corDoPonto(_ app: XCUIApplication, _ quadro: CGRect) -> (cor: Int, pixels: [Int]) {
        guard let imagem = app.screenshot().image.cgImage else { return (0, []) }
        let foto = Retrato(imagem), escala = CGFloat(foto.largura) / app.frame.width
        var pixels = [Int](repeating: 0, count: 7)
        for y in Int((quadro.minY + 34) * escala)..<Int((quadro.maxY - 8) * escala) {
            for x in Int((quadro.minX + 18) * escala)..<Int((quadro.minX + 30) * escala) {
                let k = (y * foto.largura + x) * 4
                for (i, c) in LaudoDeContraste.coresDoAnel["escuro"]!.enumerated()
                where abs(Int(foto.rgba[k]) - Int(c.r)) < 9 && abs(Int(foto.rgba[k + 1]) - Int(c.g)) < 9 && abs(Int(foto.rgba[k + 2]) - Int(c.b)) < 9 {
                    pixels[i] += 1
                }
            }
        }
        // O ponto tem 12 pt: ~1.000 pixels na escala 3. Menos de um terço disso não é ele.
        guard let maior = pixels.max(), Double(maior) > 36 * escala * escala else { return (0, pixels) }
        return (pixels.firstIndex(of: maior)! + 1, pixels)
    }

    @MainActor private func esperar(_ condicao: () -> Bool) -> Bool {
        let limite = Date.now.addingTimeInterval(30)
        while !condicao() { if Date.now > limite { return false }; usleep(200_000) }
        return true
    }
}

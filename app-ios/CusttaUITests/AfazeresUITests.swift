import XCTest
import notify

/* Os afazeres (etapa 3, PR 3; mockup da parte 2, seção 4): a linha na obra nos três estados, que abre a tela "Tarefas";
   adicionar vários seguidos (o novo no alto, o cursor no campo), o campo vazio que não faz nada e o que para em 500
   caracteres, com o + que grava os 500 mesmo depois de rajadas de teclas; marcar pelo círculo e desmarcar pelo texto, na
   ordem nova (o feito no alto dos Feitos, o desmarcado no alto dos pendentes), com o círculo que troca na hora e o segundo
   toque que desiste; "Feitas" fechado, que abre; apagar arrastando, sem pergunta; o texto longo inteiro na tela e cortado
   em duas linhas na obra; o vazio; a gravação recusada antes de ver os dados; a obra apagada em outro aparelho; o + da
   cápsula, que lança gasto na obra; e a mudança vinda de outro aparelho durante a digitação (achado 3). Na vitrine, a
   Casa Alphaville tem os 7 afazeres do mockup (3 pendentes e 4 feitos), o Sobrado Granja Viana, 2 feitos, e a Casa
   Tamboré 4, nenhum. */
@MainActor
final class AfazeresUITests: XCTestCase {
    private func abrirAfazeres(_ obra: String = "v1", argumentos: [String] = []) -> XCUIApplication {
        let app = abrirApp(conta: "senha", dados: "vitrine", abrir: "afazeres:\(obra)", argumentos: argumentos)
        XCTAssertTrue(app.textFields["novoAfazer"].waitForExistence(timeout: 10))
        return app
    }

    /// Os afazeres à vista, de cima para baixo, pelo texto.
    private func ordem(_ app: XCUIApplication) -> [String] {
        app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'afazer-'")).allElementsBoundByIndex
            .sorted { $0.frame.minY < $1.frame.minY }.map(\.label)
    }

    private func pendentes(_ app: XCUIApplication) -> String { app.elemento("pendentes").label }

    /// O valor do campo depois de digitar. O typeText volta quando a tecla chega ao app, e o teclado só põe o texto no campo
    /// depois: na VM lenta do iOS 26, até ~1 s depois (o "x" do #130, em 03/12). Lê a cada 200 ms até o valor esperado ou
    /// 5 s, como o laço da pílula, e relê se o valor não veio, como a conferência dela. Com o teclado em dia, é uma consulta.
    private func valor(de campo: XCUIElement, esperando esperado: String) -> String? {
        let ate = Date.now.addingTimeInterval(5)
        var lido = campo.value as? String
        while lido != esperado && Date.now < ate {
            usleep(200_000)
            lido = campo.value as? String
        }
        return lido == esperado ? lido : campo.value as? String   // uma leitura lenta passa dos 5 s com o valor velho (#150)
    }

    /// A linha da obra nos três estados, cada uma abrindo a tela da obra dela.
    func testLinhaNosTresEstadosAbreAfazeres() {
        let app = abrirApp(conta: "senha", dados: "vitrine")
        for (obra, valor) in [("v1", "3 pendentes, Pagar a quinzena do pedreiro na sexta"), ("v2", "tudo feito, 2 feitas"),
                              ("v3", "Anote o que falta na obra.")] {
            let cartao = app.elemento("obra-\(obra)")
            XCTAssertTrue(cartao.waitForExistence(timeout: 10))
            cartao.tap()
            let linha = app.elemento("linhaDosAfazeres")
            XCTAssertTrue(app.elemento("tituloDaObra").waitForExistence(timeout: 5))
            app.rolarAte(linha)
            XCTAssertTrue(linha.exists)
            XCTAssertEqual(linha.label, "Tarefas")
            XCTAssertEqual(linha.value as? String, valor, obra)
            linha.tap()
            XCTAssertTrue(app.textFields["novoAfazer"].waitForExistence(timeout: 5), "a linha empurra a tela Afazeres")
            XCTAssertTrue(app.navigationBars["Tarefas"].exists)
            app.navigationBars.buttons["BackButton"].tap()
            XCTAssertTrue(linha.waitForExistence(timeout: 5), "volta para a obra")
            app.navigationBars.buttons["BackButton"].tap()
        }
    }

    /// O "OK" do teclado e o + adicionam, aparado; o novo entra no alto dos pendentes, o campo limpa e o teclado fica.
    func testAdicionarVariosSeguidosNoAltoComOCursorNoCampo() {
        let app = abrirAfazeres()
        let campo = app.textFields["novoAfazer"]
        XCTAssertEqual(campo.label, "Nova tarefa", "o rótulo do campo para o VoiceOver")
        XCTAssertEqual(app.buttons["adicionarAfazer"].label, "Adicionar tarefa", "o rótulo do + para o VoiceOver")
        XCTAssertEqual(pendentes(app), "Pendentes, 3")
        app.digitarComFoco("Comprar disjuntor de 40 A\n", em: campo)
        // O "OK" grava na volta seguinte do app (o Task do campo, na AfazeresView), e não na hora, como o +. Na VM lenta
        // do iOS 26, a leitura logo depois dele pegou a pílula de antes (03/12): espera, como depois de marcar.
        let ate = Date.now.addingTimeInterval(5)
        while pendentes(app) != "Pendentes, 4" && Date.now < ate { usleep(200_000) }
        XCTAssertEqual(pendentes(app), "Pendentes, 4")
        XCTAssertEqual(ordem(app).first, "Comprar disjuntor de 40 A")
        XCTAssertTrue(app.keyboards.firstMatch.exists, "o cursor continua no campo")
        campo.typeText("  Ligar pro eletricista  ")
        // O + grava o que está no campo, e o teclado põe o texto nele depois de o typeText voltar: espera, antes do toque.
        XCTAssertEqual(valor(de: campo, esperando: "  Ligar pro eletricista  "), "  Ligar pro eletricista  ",
                       "o texto no campo antes do +")
        app.buttons["adicionarAfazer"].tap()
        XCTAssertEqual(pendentes(app), "Pendentes, 5")
        XCTAssertEqual(Array(ordem(app).prefix(3)), ["Ligar pro eletricista", "Comprar disjuntor de 40 A",
                                                    "Pagar a quinzena do pedreiro na sexta"], "aparado, no alto")
        XCTAssertTrue(app.keyboards.firstMatch.exists, "o + também deixa o cursor no campo")
        campo.typeText("x")
        XCTAssertEqual(valor(de: campo, esperando: "x"), "x", "o campo limpou depois de adicionar")
    }

    /// Vazio (ou só espaços) não faz nada: o "OK" sai do campo mesmo assim (sem a quebra de linha que ele traz), e o campo
    /// continua com o cursor.
    func testCampoVazioNaoFazNada() {
        let app = abrirAfazeres()
        app.buttons["adicionarAfazer"].tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5), "o + sem texto põe o cursor no campo")
        app.textFields["novoAfazer"].typeText("   \n")
        XCTAssertEqual(pendentes(app), "Pendentes, 3")
        XCTAssertEqual(valor(de: app.textFields["novoAfazer"], esperando: "   "), "   ",
                       "o OK sai do campo, mesmo sem adicionar")
        XCTAssertTrue(app.keyboards.firstMatch.exists)
    }

    /// O campo para em 500 caracteres, como o maxlength do site: digitando tecla a tecla, a que passa não fica, e o + grava
    /// os 500. (Os 500 vão de uma vez, e as teclas a mais uma por vez, como a mão digita.)
    func testCampoParaEm500Caracteres() {
        let app = abrirAfazeres()
        let campo = app.textFields["novoAfazer"]
        let quinhentos = String(repeating: "a", count: 500)
        app.digitarComFoco(quinhentos, em: campo)
        for tecla in 1...5 {
            campo.typeText("a")
            // Com o teclado atrasado da VM, o fim dos 500 chega ao campo depois de o typeText voltar: a leitura espera.
            XCTAssertEqual(valor(de: campo, esperando: quinhentos)?.count, 500, "tecla \(tecla) a mais")
        }
        app.buttons["adicionarAfazer"].tap()
        XCTAssertEqual(pendentes(app), "Pendentes, 4")
        XCTAssertEqual(ordem(app).first, quinhentos, "o afazer novo, com os 500")
    }

    /// Com o campo em 500, rajadas de teclas (o XCUITest digita a ~1 ms, mais rápido que a mão) e o +: o afazer novo é
    /// gravado com os 500, e os pendentes crescem um. No meio de uma rajada a tela pode passar de 500 (a tecla seguinte
    /// corrige), mas o estado e o gravado não, e o + nunca fica calado. As rajadas param na primeira em que a tela não mostra
    /// 500, para o + chegar logo depois dela.
    func testRajadasEm500EOMaisGravaOs500() {
        let app = abrirAfazeres()
        let campo = app.textFields["novoAfazer"]
        let quinhentos = String(repeating: "a", count: 500)
        app.digitarComFoco(quinhentos, em: campo)
        // Os 500 no campo antes das rajadas: com o teclado atrasado da VM, o fim deles chega depois de o typeText voltar, e
        // a 1ª rajada pararia com menos de 500.
        XCTAssertEqual(valor(de: campo, esperando: quinhentos)?.count, 500, "os 500 no campo")
        for _ in 1...40 {
            campo.typeText("aaa")
            guard (campo.value as? String)?.count == 500 else { break }   // sem espera: procura a tela no meio da rajada
        }
        app.buttons["adicionarAfazer"].tap()
        XCTAssertEqual(pendentes(app), "Pendentes, 4", "o + gravou, sem ficar calado")
        XCTAssertEqual(ordem(app).first, quinhentos, "o afazer novo, com os 500")
        campo.typeText("x")
        XCTAssertEqual(valor(de: campo, esperando: "x"), "x", "o campo limpou depois do +")
    }

    /// Marcar pelo círculo leva o afazer ao alto dos Feitos (fechados, que abrem); desmarcar pelo texto, ao alto dos
    /// pendentes. O feito fica riscado e, para o VoiceOver, "feita".
    func testMarcarEDesmarcarNaOrdemNova() {
        let app = abrirAfazeres()
        let a1 = app.elemento("afazer-a1")
        XCTAssertEqual(a1.value as? String, "pendente")
        // O círculo, à esquerda do texto: alvo de 44 pt a partir de 12 da borda da linha.
        a1.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 34, dy: 28)).tap()
        XCTAssertTrue(app.elemento("pendentes").waitForExistence(timeout: 3))
        let feitos = app.elemento("feitos")
        let ate = Date.now.addingTimeInterval(5)
        while pendentes(app) != "Pendentes, 2" && Date.now < ate { usleep(200_000) }
        XCTAssertEqual(pendentes(app), "Pendentes, 2", "meio segundo depois, o afazer sai dos pendentes")
        XCTAssertEqual(feitos.label, "Feitas, 5")
        XCTAssertEqual(feitos.value as? String, "fechado", "os Feitos começam fechados")
        XCTAssertFalse(a1.exists, "com os Feitos fechados, o marcado some")
        feitos.tap()
        XCTAssertEqual(feitos.value as? String, "aberto")
        XCTAssertTrue(a1.waitForExistence(timeout: 3))
        XCTAssertEqual(a1.value as? String, "feita")
        let rotulos = ordem(app)
        XCTAssertEqual(Array(rotulos.suffix(5)).first, "Pagar a quinzena do pedreiro na sexta", "no alto dos Feitos")
        a1.tap()
        let ate2 = Date.now.addingTimeInterval(5)
        while pendentes(app) != "Pendentes, 3" && Date.now < ate2 { usleep(200_000) }
        XCTAssertEqual(pendentes(app), "Pendentes, 3")
        XCTAssertEqual(ordem(app).first, "Pagar a quinzena do pedreiro na sexta", "desmarcado, no alto dos pendentes")
        XCTAssertEqual(a1.value as? String, "pendente")
        XCTAssertEqual(feitos.label, "Feitas, 4")
    }

    /// O círculo troca na hora (e o VoiceOver já ouve "feita"), e o afazer só muda de lugar depois; um segundo toque nesse
    /// meio-tempo desiste. No gancho do Debug, a linha só muda de lugar quando o teste avisa, e não num relógio: com a espera
    /// de 10 s, a VM do iOS 26 da CI chegou a dar o segundo toque 16 s depois do primeiro, com o afazer já nos Feitos (runs
    /// 45494341107 e 45838128547).
    func testCirculoTrocaNaHoraESegundoToqueDesiste() {
        let app = abrirAfazeres(argumentos: ["-custta.afazerEsperaOAviso", "YES"])
        let a1 = app.elemento("afazer-a1"), a3 = app.elemento("afazer-a3")
        let mudaDeLugar = "br.com.custta.teste.afazerMudaDeLugar"
        XCTAssertTrue(a1.waitForExistence(timeout: 5))
        a1.tap()
        XCTAssertEqual(a1.value as? String, "feita", "o círculo troca na hora")
        XCTAssertEqual(pendentes(app), "Pendentes, 3", "e o afazer ainda não saiu dos pendentes")
        a1.tap()
        XCTAssertEqual(a1.value as? String, "pendente", "o segundo toque desiste")
        a3.tap()
        XCTAssertEqual(a3.value as? String, "feita")
        XCTAssertEqual(pendentes(app), "Pendentes, 3", "sem o aviso, nada mudou de lugar")
        XCTAssertEqual(ordem(app).first, "Pagar a quinzena do pedreiro na sexta")
        notify_post(mudaDeLugar)                          // a hora de mudar chega para os dois: só o a3 continua pedido
        let ate = Date.now.addingTimeInterval(10)
        while pendentes(app) != "Pendentes, 2" && Date.now < ate { usleep(200_000) }
        XCTAssertEqual(pendentes(app), "Pendentes, 2", "com o aviso, o marcado vai para os Feitos")
        XCTAssertEqual(app.elemento("feitos").label, "Feitas, 5")
        XCTAssertEqual(ordem(app).first, "Pagar a quinzena do pedreiro na sexta", "e o desistido segue no alto dos pendentes")
    }

    /// Na linha da obra, o primeiro pendente para em duas linhas (o texto inteiro está na tela Afazeres e no VoiceOver).
    func testLinhaCortaOPrimeiroPendenteEmDuasLinhas() {
        let app = abrirAfazeres()
        app.elemento("afazer-a1").tap()
        let ate = Date.now.addingTimeInterval(5)
        while pendentes(app) != "Pendentes, 2" && Date.now < ate { usleep(200_000) }
        app.navigationBars.buttons["BackButton"].tap()
        let linha = app.elemento("linhaDosAfazeres")
        XCTAssertTrue(app.elemento("tituloDaObra").waitForExistence(timeout: 5))
        app.rolarAte(linha)
        XCTAssertTrue(linha.exists)
        XCTAssertTrue((linha.value as? String ?? "").hasSuffix("com a altura do peitoril e o lado de abrir de cada folha."),
                      "o VoiceOver lê o pendente de 213 caracteres inteiro")
        XCTAssertLessThan(linha.frame.height, 110, "duas linhas do pendente, e não seis")
    }

    /// A obra apagada em outro aparelho com os afazeres abertos: volta para Obras, como a tela da obra.
    func testObraApagadaEmOutroAparelhoVoltaParaObras() {
        let app = abrirApp(conta: "senha", dados: "vitrine", abrir: "afazeres:v1", extra: ["CUSTTA_APAGAR_REMOTO": "v1@0"])
        XCTAssertTrue(app.textFields["novoAfazer"].waitForExistence(timeout: 10))
        notify_post("br.com.custta.falso.apagarRemoto")
        XCTAssertTrue(app.elemento("obra-v2").waitForExistence(timeout: 10), "voltou para a lista de obras")
        XCTAssertFalse(app.textFields["novoAfazer"].exists)
        XCTAssertFalse(app.elemento("obra-v1").exists)
    }

    /// Arrastar mostra "Apagar", que apaga na hora, sem pergunta.
    func testApagarArrastandoSemPergunta() {
        let app = abrirAfazeres()
        let a3 = app.elemento("afazer-a3")
        XCTAssertTrue(a3.waitForExistence(timeout: 5))
        app.arrastarParaApagar(a3, "a3").tap()
        XCTAssertTrue(a3.waitForNonExistence(timeout: 5))
        XCTAssertEqual(app.alerts.count, 0, "sem pergunta")
        XCTAssertEqual(pendentes(app), "Pendentes, 2")
    }

    /// Com uma linha aberta, o toque no vazio abaixo do fim da lista a fecha, como no resto da tela: o fim da lista acima da
    /// cápsula é uma margem da rolagem, fora do conteúdo, e o toque que fecha fica na rolagem inteira (Lupa, menor 3 do #131).
    func testToqueAbaixoDaListaFechaALinhaAberta() {
        let app = abrirAfazeres()
        let feitos = app.elemento("feitos"), a3 = app.elemento("afazer-a3")
        XCTAssertTrue(feitos.waitForExistence(timeout: 5) && a3.exists)
        let topoDaCapsula = app.buttons["aba-obras"].frame.minY - 4
        for abaixo: CGFloat in [30, 60] {
            let apagar = app.arrastarParaApagar(a3, "a3")
            // Abaixo do cartão dos feitos (fechado), no vazio entre o fim da lista e a cápsula.
            let y = feitos.frame.maxY + abaixo
            XCTAssertLessThan(y, topoDaCapsula - 8, "o toque fica acima da cápsula")
            app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: app.frame.midX, dy: y)).tap()
            XCTAssertTrue(apagar.waitForNonExistence(timeout: 3), "o toque \(Int(abaixo)) pt abaixo da lista fecha a linha")
            XCTAssertTrue(a3.exists, "e não apaga")
        }
    }

    /// O pendente longo (213 caracteres) se lê inteiro, quebrando linha.
    func testTextoLongoSeLeInteiro() {
        let app = abrirAfazeres()
        let a2 = app.elemento("afazer-a2")
        XCTAssertTrue(a2.waitForExistence(timeout: 5))
        XCTAssertTrue(a2.label.hasSuffix("com a altura do peitoril e o lado de abrir de cada folha."), a2.label)
        XCTAssertGreaterThan(a2.frame.height, 6 * 20, "seis linhas, nenhuma cortada")
    }

    /// Sem nenhum afazer, o vazio do site; o primeiro adicionado o tira.
    func testVazioEOPrimeiroAfazer() {
        let app = abrirAfazeres("v3")
        let vazio = app.elemento("afazeresVazio")
        XCTAssertTrue(vazio.waitForExistence(timeout: 5))
        XCTAssertEqual(vazio.label, "Nenhuma tarefa.")
        XCTAssertTrue(app.staticTexts["Anote o que falta na obra."].exists)
        XCTAssertFalse(app.elemento("pendentes").exists)
        app.digitarComFoco("Pagar o eletricista\n", em: app.textFields["novoAfazer"])
        XCTAssertTrue(vazio.waitForNonExistence(timeout: 5))
        XCTAssertEqual(pendentes(app), "Pendentes, 1")
    }

    /// Antes de ver os dados, o alerta do site, e o texto continua no campo.
    func testNaoCarregadoAvisaEMantemOTexto() {
        let app = abrirAfazeres(argumentos: ["-custta.recusarGravacao", "nao-carregado"])
        let campo = app.textFields["novoAfazer"]
        app.digitarComFoco("Comprar areia\n", em: campo)
        let alerta = app.alerts["Carregando suas obras, tente em instantes."]
        XCTAssertTrue(alerta.waitForExistence(timeout: 3))
        alerta.buttons["OK"].tap()
        XCTAssertEqual(campo.value as? String, "Comprar areia", "o texto continua no campo")
        XCTAssertEqual(pendentes(app), "Pendentes, 3", "nada foi gravado")
    }

    /// Achado 3: outro aparelho anota um afazer enquanto um é digitado aqui. A lista ganha o de lá, e o texto e o cursor
    /// ficam no campo (o texto em digitação e o foco moram na tela, e o redesenho que chega do Sincronizador não os recria).
    func testMudancaDeOutroAparelhoNaoApagaOAfazerEmDigitacao() {
        let app = abrirApp(conta: "senha", dados: "vitrine", abrir: "afazeres:v1", extra: ["CUSTTA_MUDANCA_REMOTA": "afazer:v1"])
        let campo = app.textFields["novoAfazer"]
        app.digitarComFoco("Comprar cimen", em: campo)
        // O texto no campo antes da mudança de fora: o teclado o põe depois de o typeText voltar, e em 08/11 a leitura depois
        // da mudança viu "Compr".
        XCTAssertEqual(valor(de: campo, esperando: "Comprar cimen"), "Comprar cimen", "o texto no campo antes da mudança")
        // O outro aparelho grava agora, com o afazer em digitação (um relógio desde a abertura correria contra o teste).
        notify_post("br.com.custta.falso.mudancaRemota")
        XCTAssertTrue(app.elemento("afazer-remoto1").waitForExistence(timeout: 10), "o afazer do outro aparelho chega")
        XCTAssertEqual(pendentes(app), "Pendentes, 4")
        XCTAssertEqual(campo.value as? String, "Comprar cimen", "o texto em digitação fica")
        XCTAssertTrue(app.keyboards.firstMatch.exists, "e o teclado também")
        campo.typeText("to\n")                         // sem o foco, o XCUITest não digita ("no keyboard focus")
        // O "OK" grava na volta seguinte, como no adicionar vários seguidos; a leitura na hora caiu na VM em 04/11.
        let ate = Date.now.addingTimeInterval(5)
        while pendentes(app) != "Pendentes, 5" && Date.now < ate { usleep(200_000) }
        XCTAssertEqual(pendentes(app), "Pendentes, 5")
        XCTAssertEqual(Array(ordem(app).prefix(2)), ["Comprar cimento", "Ver a entrega do gesso"])
    }

    /// Nos afazeres, o + da cápsula lança gasto na obra, como dentro dela.
    func testOMaisDaCapsulaLancaGastoNaObra() {
        let app = abrirAfazeres()
        let mais = app.buttons["botaoMais"]
        XCTAssertEqual(mais.label, "Lançar gasto")
        mais.tap()
        XCTAssertTrue(app.elemento("visorDoValor").waitForExistence(timeout: 5), "a folha do gasto abre")
    }

    /// Na maior letra, os afazeres passam da tela, e rolar até o fim não trava. No iOS 26 da CI, com a pilha preguiçosa de
    /// fora (`LazyVStack`) e o cartão dos pendentes como um filho só e alto dela, o arrasto que chegava ao fim prendia a
    /// thread principal do app ("main thread busy for 30.0s"; sondas 46061615607, 46061618851 e 46061622394: 16 de 27).
    /// Cada leitura é uma consulta à árvore: com a thread presa, ela esgota o tempo, e o teste cai aqui.
    func testMaiorLetraRolaAteOFimSemTravar() {
        let app = abrirAfazeres(argumentos: ["-custta.reduzirMovimento", "YES",
                                             "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        let feitos = app.elemento("feitos"), capsula = app.buttons["aba-obras"]
        // Arrasta até o cartão dos feitos, o último, ficar parado em quatro leituras seguidas. Na VM do iOS 26 da CI, até dois
        // arrastos seguidos se perdem nos primeiros toques do job, e com três leituras eles davam verde falso antes do fim.
        let paradosNoFim = 3
        var antes: CGFloat = -1, parados = 0
        for _ in 0..<20 {
            app.swipeUp(velocity: .fast)
            Thread.sleep(forTimeInterval: 1)
            guard feitos.exists else { parados = 0; continue }
            let agora = feitos.frame.maxY
            parados = abs(agora - antes) < 0.5 ? parados + 1 : 0
            antes = agora
            if parados == paradosNoFim { break }
        }
        XCTAssertEqual(parados, paradosNoFim, "a rolagem para no fim")
        XCTAssertLessThan(feitos.frame.maxY, capsula.frame.minY, "o fim da lista acima da cápsula")
    }
}

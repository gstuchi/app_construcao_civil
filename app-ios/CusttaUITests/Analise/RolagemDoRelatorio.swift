import XCTest
import notify

/* As cenas da sonda S1 na tela de verdade: a List do Relatório na VM do iOS 26, na maior letra, onde o laço de layout e a parada
   da principal apareceram no #99, e na letra padrão, com um tópico comprido. O critério foi escrito no relato antes do push:
   nenhum passo chega a 30 s, o app conta zero laços no próprio log, e o zero só vale com as duas linhas de controle achadas. O
   movimento fica ligado, como na sonda. Abrir o app fica fora do limite: na sonda, só a abertura chegou a 47 s na VM. */
extension RelatorioUITests {
    /// O Galpão Jundiaí (7 gastos num tópico só) com o bloco fechado: 4 arrastos rápidos para cima e 4 de volta.
    @MainActor func testRelatorioNaMaiorLetraRolaSemLacoNemParada() {
        guard let cena = abrirACena("a5", dados: "analise", maiorLetra: true) else { return }
        for i in 1...4 { subir(cena.app, i, marca: cena.titulo); passo("desce\(i)") { cena.app.swipeDown(velocity: .fast) } }
        voltarAoAlto(cena)
        conferirOLaco(cena)
    }

    /// O mesmo Galpão com o tópico aberto. O cabeçalho nasce abaixo da tela, e trazer ele à vista fica fora do tempo.
    @MainActor func testTopicoAbertoNaMaiorLetraRolaSemLacoNemParada() {
        guard let cena = abrirACena("a5", dados: "analise", maiorLetra: true) else { return }
        let cabecalho = cena.app.elemento("topicoDoRelatorio-estrutura")
        cena.app.rolarAte(cabecalho)
        guard alternarNoTempo(cena.app, "estrutura", para: "aberto") else { return }
        for i in 1...4 { subir(cena.app, i, marca: cabecalho); passo("desce\(i)") { cena.app.swipeDown(velocity: .fast) } }
        fecharNoAlto(cena, "estrutura")
        conferirOLaco(cena)
    }

    /// A Casa Alphaville de 566 gastos com a Cerâmica aberta, 76 deles numa célula só: 4 arrastos rápidos seguidos, até passar do
    /// fim do tópico, e 4 de volta. Alternados, eles não sairiam de dentro dele, e a List só mede a célula por que passa.
    @MainActor func testTopicoDe76GastosRolaSemLacoNemParada() {
        guard let cena = abrirACena("v1", dados: "pesada", maiorLetra: false) else { return }
        let cabecalho = cena.app.elemento("topicoDoRelatorio-revest"), embaixo = cena.app.elemento("topicoDoRelatorio-maoobra")
        cena.app.rolarAte(cabecalho)
        guard alternarNoTempo(cena.app, "revest", para: "aberto") else { return }
        func passou() -> Bool { embaixo.exists && embaixo.frame.minY < cena.app.frame.maxY }
        XCTAssertFalse(passou(), "a Mão de obra desce para fora da tela")
        var arrastos = 0
        while arrastos < 4 || arrastos < 12 && !passou() { arrastos += 1; subir(cena.app, arrastos, marca: cabecalho) }
        XCTAssertTrue(passou(), "\(arrastos) arrastos não passaram do fim da Cerâmica")
        for i in 1...arrastos { passo("desce\(i)") { cena.app.swipeDown(velocity: .fast) } }
        fecharNoAlto(cena, "revest")
        conferirOLaco(cena)
    }

    /// O último gasto apagado noutro aparelho com a lista rolada até o fim, na maior letra: o conteúdo encolhe por baixo da rolagem.
    /// O convite vem inteiro à vista, com o título na tela ou na barra, nunca nos dois nem em nenhum. Laço e passo de 30 s contam
    /// como nas outras cenas; o convite fora da vista e o título trocado são defeito da tela, e não da List.
    @MainActor func testUltimoGastoApagadoComAListaNoFimMostraOConvite() {
        guard let cena = abrirACena("o4", dados: "exemplo", maiorLetra: true, argumentos: ["-custta.topicosAbertos", "estrutura"],
                                    extra: ["CUSTTA_APAGAR_REMOTO": "o4/j1@0"]) else { return }
        let app = cena.app, gasto = app.elemento("gastoDoRelatorio-j1"), convite = app.elemento("vazioDoRelatorio")
        var arrastos = 0
        while arrastos < 4 || arrastos < 8 && !app.naFaixa(gasto) { arrastos += 1; subir(app, arrastos, marca: cena.titulo) }
        guard vale({ app.naFaixa(gasto) && !naTela(app.elemento("metadadosDoRelatorio"), app) }) else {
            return XCTFail("não provou: a lista não chegou ao gasto, a última peça dela, em \(arrastos) arrastos")
        }
        // 25 s, menos que o limite do passo: o convite que não vem não se confunde com a principal presa.
        passo("do aviso ao convite") {
            notify_post("br.com.custta.falso.apagarRemoto")
            _ = convite.waitForExistence(timeout: 25)
        }
        XCTAssertTrue(vale { app.naFaixa(convite) }, "o convite fora da vista: \(convite.exists ? "\(convite.frame)" : "não existe")")
        XCTAssertTrue(vale { naTela(cena.titulo, app) != app.elemento("tituloPequenoDaBarra").exists }, "o título nos dois lugares, ou em nenhum")
        conferirOLaco(cena)
    }

    /// Uma peça do alto da lista, com alguma parte abaixo da barra.
    @MainActor private func naTela(_ peca: XCUIElement, _ app: XCUIApplication) -> Bool {
        peca.exists && peca.frame.maxY > app.topoDaFaixa
    }

    /// Lê a condição até ela valer, por 20 s: na VM, a tela assenta depois.
    @MainActor private func vale(_ condicao: () -> Bool) -> Bool {
        let limite = Date.now.addingTimeInterval(20)
        while !condicao() { if Date.now > limite { return false }; usleep(200_000) }
        return true
    }

    /// Uma cena aberta: o app, o título, que marca o alto da lista, e o leitor do laço.
    private struct Cena { let app: XCUIApplication, titulo: XCUIElement, alto: CGFloat, leitor: LeitorDoLaco }

    @MainActor private func abrirACena(_ obra: String, dados: String, maiorLetra: Bool, argumentos: [String] = [],
                                       extra: [String: String] = [:]) -> Cena? {
        let leitor = LeitorDoLaco(), inicio = ContinuousClock.now
        let letra = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        let app = abrirORelatorio(obra, dados: dados, argumentos: leitor.argumentos + (maiorLetra ? letra : []) + argumentos,
                                  movimento: true, extra: extra)
        let titulo = app.elemento("tituloDoRelatorio")
        guard titulo.waitForExistence(timeout: 90) else { XCTFail("a tela não abriu"); return nil }
        Swift.print("RELATORIO abriu em \(String(format: "%.1f", (ContinuousClock.now - inicio) / .seconds(1))) s")
        return Cena(app: app, titulo: titulo, alto: titulo.frame.minY, leitor: leitor)
    }

    /// Um arrasto rápido para cima, no tempo. A marca, fora do tempo medido, prova que a lista andou: um arrasto perdido também é
    /// rápido e sem laço. A VM às vezes perde um dos primeiros toques do job: o 1º vai de novo, também cronometrado, até a lista
    /// andar. Com um passo reprovado, a cena segue até o fim, para o laço ser lido no mesmo run.
    @MainActor private func subir(_ app: XCUIApplication, _ i: Int, marca: XCUIElement) {
        let alto = marca.exists ? marca.frame.minY : 0
        passo("sobe\(i)") { app.swipeUp(velocity: .fast) }
        guard i == 1 else { return }
        for vez in 2...3 where marca.exists && marca.frame.minY > alto - 200 {
            passo("sobe1, \(vez)ª vez") { app.swipeUp(velocity: .fast) }
        }
        XCTAssertFalse(marca.exists && marca.frame.minY > alto - 200, "a lista não andou em 3 arrastos")
    }

    /// O impulso da volta às vezes para antes do alto: arrasta até o título voltar ao lugar.
    @MainActor private func voltarAoAlto(_ cena: Cena) {
        var aMais = 0
        while aMais < 8, !cena.titulo.exists || abs(cena.titulo.frame.minY - cena.alto) > 1 { cena.app.swipeDown(velocity: .fast); aMais += 1 }
        Swift.print("RELATORIO voltou ao alto com \(aMais) arrastos a mais")
        XCTAssertEqual(cena.titulo.frame.minY, cena.alto, accuracy: 1, "a lista não voltou ao alto")
    }

    /// Confere que a lista rolou com o tópico aberto e o fecha, no tempo.
    @MainActor private func fecharNoAlto(_ cena: Cena, _ topico: String) {
        voltarAoAlto(cena)
        let cabecalho = cena.app.elemento("topicoDoRelatorio-\(topico)")
        cena.app.rolarAte(cabecalho)
        XCTAssertEqual(cabecalho.value as? String, "aberto", "o tópico fechou no meio dos arrastos")
        _ = alternarNoTempo(cena.app, topico, para: "fechado")
    }

    /// Toca no cabeçalho até o tópico mudar de estado. O toque e a espera pelo efeito são dois passos, cada um no limite dele. O
    /// toque que a VM perdeu, 30 s sem efeito, não conta como passo e vai de novo; com 3 perdidos, a cena não provou nada, e o
    /// job roda outra vez: não quer dizer que a lista parou. O efeito que chega depois dos 30 s é parada, e não toque perdido:
    /// por isso o estado é lido de novo antes do outro toque, que desfaria o primeiro.
    @MainActor private func alternarNoTempo(_ app: XCUIApplication, _ topico: String, para estado: String) -> Bool {
        let mudado = app.cabecalho(topico, estado)
        for vez in 1...3 {
            let toque = tempo { app.elemento("topicoDoRelatorio-\(topico)").tap() }
            let efeito = tempo { _ = mudado.waitForExistence(timeout: 30) }
            if mudado.exists {
                conferir("o toque, \(estado)", toque)
                conferir("o efeito, \(estado)", efeito)
                return true
            }
            Swift.print("RELATORIO toque perdido, \(estado), \(vez)ª vez: \(String(format: "%.1f e %.1f", toque, efeito)) s")
        }
        XCTFail("não provou: 3 toques perdidos no cabeçalho")
        return false
    }

    /// Um passo cronometrado: a principal presa segura o XCUITest, e o tempo do passo cresce com ela.
    @MainActor private func passo(_ nome: String, _ acao: () -> Void) { conferir(nome, tempo(acao)) }

    @MainActor private func tempo(_ acao: () -> Void) -> Double {
        let inicio = ContinuousClock.now
        acao()
        return (ContinuousClock.now - inicio) / .seconds(1)
    }

    @MainActor private func conferir(_ nome: String, _ tempo: Double) {
        Swift.print("RELATORIO passo \(nome) \(String(format: "%.1f", tempo)) s")
        XCTAssertLessThan(tempo, 30, "\(nome) levou \(tempo) s: a principal ficou presa")
    }

    /// O app lê o log fora da principal, e com ela presa responde do mesmo jeito: a conta não diz que a tela anda. Por isso a cena acaba
    /// numa consulta à tela, no limite dos passos, e uma parada depois do último arrasto também cai. Sem a conta, a cena não provou
    /// nada, e o tempo dessa consulta diz no log do job se foi só o leitor que demorou.
    @MainActor private func conferirOLaco(_ cena: Cena) {
        defer { passo("a tela, depois da conta") { _ = cena.titulo.exists } }
        guard let lido = cena.leitor.ler() else { return XCTFail("não provou: a conta dos laços não voltou em 90 s") }
        Swift.print("RELATORIO laco lacos=\(lido.lacos) comeco=\(lido.comeco) fim=\(lido.fim) ms=\(lido.milissegundos)")
        XCTAssertTrue(lido.valeu, "a leitura não vale: começo \(lido.comeco), fim \(lido.fim), laços \(lido.lacos)")
        XCTAssertEqual(lido.lacos, 0, "a List entrou em laço de layout")
    }
}

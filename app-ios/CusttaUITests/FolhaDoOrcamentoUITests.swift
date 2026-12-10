import XCTest
import UIKit
import notify

/* A folha "Orçamento da obra" (etapa 3, PR 1): definir por total e por tópico (com ‹ › e "Pronto"), trocar de modo com o
   total vazio, salvar vazio, tirar e o caminho de volta para a obra, o teto do teclado, a folha na maior letra e a rolagem até
   a linha ativa nas 71 linhas. Com a vitrine e os orçamentos do mockup (VitrineDoOrcamento.swift). */
private let maiorLetra = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]

extension OrcamentoUITests {
    /// A Casa Alphaville sem orçamento: "Definir orçamento" nas ações da fase abre a folha. Na maior letra, as ações ficam longe
    /// do alto e a lista preguiçosa só monta o botão perto da vista: rola antes de procurar.
    private func definir(_ app: XCUIApplication) {
        XCTAssertTrue(app.elemento("tituloDaObra").waitForExistence(timeout: 10))
        let definir = app.buttons["definirOrcamento"]
        app.rolarAte(definir)
        XCTAssertTrue(definir.exists)
        definir.tap()
        XCTAssertTrue(app.elemento("tituloDaFolha").waitForExistence(timeout: 5))
    }

    private func digitar(_ app: XCUIApplication, _ teclas: String) {
        for t in teclas { app.buttons["tecla-\(t)"].tap() }
    }

    /// O cursor da linha ativa contra o `.caret` do mockup (parte1.html no Chromium a 1×, medido por tinta em 23/10): a folga
    /// até o último dígito, 2 pt de largura, 1,15 do em de 17 da linha de altura (o em do `.caret` é o da `.f-lin`, também no
    /// "Só o total") e o meio dele contra o meio da tinta do último dígito (o `align-items:center` do `.d`). Num print só, com
    /// o cursor parado (Reduzir movimento): piscando pelo relógio, com período de 1 s, os prints a cada ~1 s podiam cair todos
    /// na fase apagada (2 quedas em 7 no 26.5 do Mac, em 01/12). Os dois ramos desenham a mesma barra, e que ela acende
    /// piscando é guarda do fonte (tests/app-ios.test.cjs).
    private func conferirCursor(_ linha: XCUIElement, borda: CGFloat, folga: CGFloat, meio: CGFloat, _ onde: String) {
        guard let medida = cursorDoValor(linha, borda: borda) else { return XCTFail("\(onde): o cursor parado não apareceu no print") }
        XCTAssertEqual(medida.folga, folga, accuracy: 0.5, "\(onde): a folga de tinta do cursor ao último dígito \(medida)")
        XCTAssertEqual(medida.largura, 2, accuracy: 0.5, "\(onde): a largura do cursor \(medida)")
        XCTAssertEqual(medida.altura, 1.15 * 17, accuracy: 1, "\(onde): a altura do cursor \(medida)")
        XCTAssertEqual(medida.meio, meio, accuracy: 1, "\(onde): o meio do cursor contra o do último dígito \(medida)")
    }

    /// O cursor do valor na linha, por pixel (a linha é um elemento só para o VoiceOver), como a `larguraDaBarra`: tinta é o
    /// pixel a mais de 64, em algum canal, do fundo lido 8 pt depois do fim do conteúdo (`borda` pt antes da direita do
    /// elemento), no meio da altura, e só conta 6 pt dentro do alto e da base. Da direita: o cursor (a corrida de colunas de
    /// tinta), o vão e o último dígito. Com o cursor apagado, a corrida da direita é o "0", larga: nil. Em pontos.
    private func cursorDoValor(_ linha: XCUIElement, borda: CGFloat)
        -> (folga: CGFloat, largura: CGFloat, altura: CGFloat, meio: CGFloat)? {
        guard let cg = linha.screenshot().image.cgImage else { return nil }
        let (l, a, e) = (cg.width, cg.height, CGFloat(cg.width) / linha.frame.width)
        var px = [UInt8](repeating: 0, count: l * a * 4)
        let desenhou = px.withUnsafeMutableBytes { b -> Bool in
            guard let c = CGContext(data: b.baseAddress, width: l, height: a, bitsPerComponent: 8, bytesPerRow: l * 4,
                                    space: CGColorSpaceCreateDeviceRGB(),
                                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            c.draw(cg, in: CGRect(x: 0, y: 0, width: l, height: a))
            return true
        }
        guard desenhou else { return nil }
        let fim = Int((linha.frame.width - borda) * e), fundo = ((a / 2) * l + fim + Int(8 * e)) * 4
        let faixa = Int(6 * e)..<(a - Int(6 * e))
        func tinta(_ x: Int, _ y: Int) -> Bool {
            (0..<3).contains { abs(Int(px[(y * l + x) * 4 + $0]) - Int(px[fundo + $0])) > 64 }
        }
        func coluna(_ x: Int) -> Bool { faixa.contains { tinta(x, $0) } }
        var x = fim + Int(4 * e)
        while x > 0, !coluna(x) { x -= 1 }
        let direita = x
        while x > 0, coluna(x) { x -= 1 }
        let esquerda = x + 1
        while x > 0, !coluna(x) { x -= 1 }
        let digito = x
        while x > 0, coluna(x) { x -= 1 }
        guard CGFloat(direita - esquerda + 1) / e < 4 else { return nil }
        func linhas(_ colunas: ClosedRange<Int>) -> ClosedRange<Int> {
            let comTinta = faixa.filter { y in colunas.contains { tinta($0, y) } }
            return (comTinta.first ?? 0)...(comTinta.last ?? 0)
        }
        let cursor = linhas((esquerda + direita) / 2...(esquerda + direita) / 2), zero = linhas((x + 1)...digito)
        return (CGFloat(esquerda - digito - 1) / e, CGFloat(direita - esquerda + 1) / e, CGFloat(cursor.count) / e,
                CGFloat(cursor.lowerBound + cursor.upperBound - zero.lowerBound - zero.upperBound) / 2 / e)
    }

    /// A tela Orçamento da obra e o lápis dela.
    private func editarPeloLapis(_ app: XCUIApplication) {
        let lapis = app.buttons["editarOrcamento"]
        XCTAssertTrue(lapis.waitForExistence(timeout: 10))
        lapis.tap()
        XCTAssertTrue(app.elemento("tituloDaFolha").waitForExistence(timeout: 5))
    }

    /// Sem orçamento, "Definir orçamento" aparece na obra em construção e na pronta; na vendida, não (achado 5, como o site).
    func testDefinirOrcamentoForaDaVendida() {
        // A ação da fase de cada obra, montada junto com o "Definir" (o mesmo grupo): à vista ela, o "Definir" também estaria.
        for (obra, acao, aparece) in [("v1", "acao-marcarPronta", true), ("v2", "acao-registrarVenda", true), ("v3", "acao-desfazerVenda", false)] {
            let app = abrirApp(conta: "senha", dados: "semOrcamento", abrir: "obra:\(obra)")
            XCTAssertTrue(app.elemento("tituloDaObra").waitForExistence(timeout: 10))
            app.rolarAte(app.buttons[acao])
            XCTAssertTrue(app.buttons[acao].exists, obra)
            XCTAssertEqual(app.buttons["definirOrcamento"].exists, aparece, obra)
            app.terminate()
        }
    }

    /// "Definir": "Só o total", com as teclas já abertas, sem a barra, o "Salvar" apagado até ter valor e sem "Tirar
    /// orçamento"; salvar mostra a linha na obra, e o "Definir" sai das ações.
    func testDefinirPorTotal() {
        let app = abrirApp(conta: "senha", dados: "semOrcamento", abrir: "obra:v1")
        definir(app)
        XCTAssertTrue(app.buttons["modoDoOrcamento-Só o total"].isSelected)
        XCTAssertTrue(app.buttons["tecla-1"].exists, "as teclas já abertas")
        XCTAssertFalse(app.buttons["barraDasTeclas-pronto"].exists, "no \"Só o total\", sem a barra")
        XCTAssertEqual(app.buttons["tecla-1"].frame.minY - app.elemento("tecladoEncaixado").frame.minY, 12, accuracy: 0.5,
                       "no \"Só o total\", da linha de cima das teclas encaixadas às teclas")
        XCTAssertFalse(app.buttons["tirarOrcamento"].exists, "sem orçamento, nada a tirar")
        let salvar = app.buttons["salvarOrcamento"]
        XCTAssertFalse(salvar.isEnabled, "o \"Salvar\" apagado até ter valor")
        digitar(app, "120000000")
        XCTAssertEqual(app.elemento("linhaOrcamentoTotal").value as? String, "R$\u{a0}1.200.000,00")
        XCTAssertTrue(salvar.isEnabled)
        salvar.tap()
        XCTAssertTrue(salvar.waitForNonExistence(timeout: 5), "a folha desce")
        let linha = app.elemento("indicadorOrcamento")
        XCTAssertTrue(linha.waitForExistence(timeout: 5))
        XCTAssertTrue(linha.label.contains("70% usado de R$\u{a0}1.200.000,00"), linha.label)
        XCTAssertFalse(app.buttons["definirOrcamento"].exists, "com orçamento, o \"Definir\" sai")
    }

    /// O cursor do "Só o total", parado (Reduzir movimento), contra o `.caret` do mockup, no valor do `testDefinirPorTotal`.
    func testOCursorDoSoOTotal() {
        let app = abrirApp(conta: "senha", dados: "semOrcamento", abrir: "obra:v1", argumentos: ["-custta.reduzirMovimento", "YES"])
        definir(app)
        digitar(app, "120000000")
        XCTAssertEqual(app.elemento("linhaOrcamentoTotal").value as? String, "R$\u{a0}1.200.000,00")
        conferirCursor(app.elemento("linhaOrcamentoTotal"), borda: 16, folga: 11, meio: -0.5, "no \"Só o total\"")
    }

    /// O cursor da linha do tópico, parado (Reduzir movimento), contra o `.caret` do mockup. O valor vem conferido antes do
    /// print: "R$ 10.000,00" tem a largura do "R$ 30.000,00" da Elétrica do mockup (algarismos tabulares), e a medida é contra
    /// a tinta do último dígito.
    func testOCursorDaLinhaDoTopico() {
        let app = abrirApp(conta: "senha", dados: "semOrcamento", abrir: "obra:v1", argumentos: ["-custta.reduzirMovimento", "YES"])
        definir(app)
        app.buttons["modoDoOrcamento-Por tópico"].tap()
        app.elemento("linhaOrc-projeto").tap()
        XCTAssertTrue(app.staticTexts["barraDasTeclas-nome"].waitForExistence(timeout: 5), "as teclas na linha do projeto")
        digitar(app, "1000000")
        XCTAssertEqual(app.elemento("linhaOrc-projeto").value as? String, "R$\u{a0}10.000,00")
        conferirCursor(app.elemento("linhaOrc-projeto"), borda: 32, folga: 10, meio: 0.5, "na linha do tópico")
    }

    /// Por tópico: tocar numa linha abre as teclas nela; ‹ › andam pelas linhas sem fechar as teclas; "Pronto" fecha; o
    /// total ao vivo e o que vai para a obra.
    func testDefinirPorTopicoComAsSetas() {
        let app = abrirApp(conta: "senha", dados: "semOrcamento", abrir: "obra:v1")
        definir(app)
        app.buttons["modoDoOrcamento-Por tópico"].tap()
        XCTAssertFalse(app.buttons["tecla-1"].exists, "trocar de modo fecha as teclas")
        XCTAssertFalse(app.buttons["salvarOrcamento"].isEnabled, "sem orçamento e nada com valor")
        app.elemento("linhaOrc-terreno").tap()
        let nome = app.staticTexts["barraDasTeclas-nome"]
        XCTAssertTrue(nome.waitForExistence(timeout: 5))
        XCTAssertEqual(nome.label, "Terreno · 1 de 21")
        digitar(app, "32000000")
        // O › e o 1º ‹ pelo `avancar`, que confere a troca de linha e toca de novo: no run 47276069361 (#140), o › se perdeu no
        // backboardd do simulador, e a ativa ficou no Terreno. O 2º ‹ não muda a linha, e um toque perdido nele não reprova.
        _ = avancar(app, app.buttons["barraDasTeclas-proximo"], de: "terreno", para: "projeto", cena: "setas")
        XCTAssertEqual(nome.label, "Documentação · 2 de 21")
        digitar(app, "1000000")
        _ = avancar(app, app.buttons["barraDasTeclas-anterior"], de: "projeto", para: "terreno", seta: "‹", cena: "setas")
        XCTAssertEqual(nome.label, "Terreno · 1 de 21")
        app.buttons["barraDasTeclas-anterior"].tap()
        XCTAssertEqual(nome.label, "Terreno · 1 de 21", "na primeira linha, ‹ não faz nada")
        XCTAssertEqual(app.elemento("linhaOrc-projeto").value as? String, "R$\u{a0}10.000,00")
        let total = app.elemento("totalDoOrcamento").label
        XCTAssertTrue(total.contains("R$\u{a0}330.000,00") && total.contains("2 de 21 tópicos com valor"), total)
        app.buttons["barraDasTeclas-pronto"].tap()
        XCTAssertFalse(app.buttons["tecla-1"].exists, "\"Pronto\" fecha as teclas")
        app.buttons["salvarOrcamento"].tap()
        let linha = app.elemento("indicadorOrcamento")
        XCTAssertTrue(linha.waitForExistence(timeout: 5))
        XCTAssertTrue(linha.label.contains("passou do previsto") && linha.label.contains("1 tópico passou do previsto"), linha.label)
    }

    /// Trocar para "Só o total" com o total vazio preenche com a soma dos tópicos (a frase em âmbar diz isso); trocar não
    /// grava: fechar pergunta, e descartar deixa o orçamento por tópico como estava.
    func testTrocarParaSoOTotalPreencheComASomaENaoGrava() {
        let app = abrirApp(conta: "senha", dados: "porTopico", abrir: "orcamento:v1")
        editarPeloLapis(app)
        XCTAssertTrue(app.buttons["modoDoOrcamento-Por tópico"].isSelected, "abre no modo salvo")
        app.buttons["modoDoOrcamento-Só o total"].tap()
        XCTAssertTrue(app.staticTexts["Preenchido com a soma dos tópicos."].waitForExistence(timeout: 5))
        XCTAssertEqual(app.elemento("linhaOrcamentoTotal").value as? String, "R$\u{a0}1.019.847,85")
        XCTAssertTrue(app.staticTexts["Comparado com o Total gasto (bruto), com as parcelas a vencer."].exists)
        app.buttons["fecharFolha"].tap()
        let alerta = app.alerts["Você mudou este orçamento."]
        XCTAssertTrue(alerta.waitForExistence(timeout: 5))
        alerta.buttons["Descartar alterações"].tap()
        XCTAssertTrue(app.elemento("cartaoDoOrcamento").waitForExistence(timeout: 5))
        XCTAssertTrue(app.elemento("cartaoDoOrcamento").label.contains("Orçamento por tópico"), "nada foi gravado")
    }

    /// O alto da folha nas medidas do mockup (conferência do Verniz): no "Só o total", 18 pt do trilho do segmentado até a linha
    /// do total; no "Por tópico", 12 até o Total ao vivo; e 18 de novo ao voltar, porque o vão segue o modo da folha, e não o da
    /// abertura. O trilho tem 3 pt em volta dos botões.
    func testOAltoDaFolhaTemOsVaosDoMockupNosDoisModos() {
        let app = abrirApp(conta: "senha", dados: "vitrine", abrir: "orcamento:v1")
        editarPeloLapis(app)
        let soTotal = app.buttons["modoDoOrcamento-Só o total"]
        XCTAssertTrue(soTotal.isSelected, "abre no modo salvo")
        func vao(ate identificador: String) -> CGFloat {
            let peca = app.elemento(identificador)
            XCTAssertTrue(peca.waitForExistence(timeout: 5), identificador)
            return peca.frame.minY - (soTotal.frame.maxY + 3)
        }
        XCTAssertEqual(vao(ate: "linhaOrcamentoTotal"), 18, accuracy: 0.5, "Só o total")
        app.buttons["modoDoOrcamento-Por tópico"].tap()
        XCTAssertEqual(vao(ate: "totalDoOrcamento"), 12, accuracy: 0.5, "Por tópico")
        // O Total ao vivo com os 64 pt do mockup; a lista é cortada 6 abaixo dele, e a primeira linha vem 6 depois do corte.
        let total = app.elemento("totalDoOrcamento").frame
        XCTAssertEqual(total.height, 64, accuracy: 0.5, "Por tópico: a altura do Total ao vivo")
        XCTAssertEqual(app.elemento("listaDoOrcamento").frame.minY - total.maxY, 6, accuracy: 0.5,
                       "Por tópico: do Total ao vivo ao corte da lista")
        let primeira = app.elemento("linhaOrc-terreno")
        XCTAssertTrue(primeira.waitForExistence(timeout: 5), "linhaOrc-terreno")
        XCTAssertEqual(primeira.frame.minY - total.maxY, 12, accuracy: 0.5, "Por tópico: do Total ao vivo à primeira linha")
        soTotal.tap()
        XCTAssertEqual(vao(ate: "linhaOrcamentoTotal"), 18, accuracy: 0.5, "Só o total, de volta")
    }

    /// "Tirar orçamento" pergunta com o texto do site; tirar leva a tela Orçamento de volta para a obra, sem a linha e com o
    /// "Definir" de volta.
    func testTirarOrcamentoPerguntaEVoltaParaAObra() {
        let app = abrirApp(conta: "senha", dados: "porTopico", abrir: "orcamento:v1")
        editarPeloLapis(app)
        let tirar = app.buttons["tirarOrcamento"]
        app.rolarAte(tirar)
        tirar.tap()
        let alerta = app.alerts["Tirar o orçamento desta obra?"]
        XCTAssertTrue(alerta.waitForExistence(timeout: 5))
        XCTAssertTrue(alerta.staticTexts["Os gastos continuam como estão."].exists)
        alerta.buttons["Cancelar"].tap()
        XCTAssertTrue(alerta.waitForNonExistence(timeout: 5))
        tirar.tap()
        XCTAssertTrue(alerta.waitForExistence(timeout: 5))
        alerta.buttons["Tirar orçamento"].tap()
        XCTAssertTrue(app.elemento("tituloDaObra").waitForExistence(timeout: 5), "a tela Orçamento voltou para a obra")
        XCTAssertFalse(app.elemento("tituloDoOrcamento").exists)
        XCTAssertFalse(app.elemento("indicadorOrcamento").exists, "a linha sumiu da obra")
        XCTAssertTrue(app.buttons["definirOrcamento"].waitForExistence(timeout: 5))
    }

    /// Salvar com tudo vazio faz a mesma pergunta do "Tirar orçamento" (no site, tira sem perguntar).
    func testSalvarVazioPerguntaComoTirar() {
        let app = abrirApp(conta: "senha", dados: "vitrine", abrir: "orcamento:v1")
        editarPeloLapis(app)
        app.elemento("linhaOrcamentoTotal").tap()
        for _ in 0..<9 { app.buttons["tecla-del"].tap() }
        XCTAssertEqual(app.elemento("linhaOrcamentoTotal").value as? String, "R$\u{a0}0,00")
        let salvar = app.buttons["salvarOrcamento"]
        XCTAssertTrue(salvar.isEnabled, "com orçamento antes, salvar vazio vale")
        salvar.tap()
        let alerta = app.alerts["Tirar o orçamento desta obra?"]
        XCTAssertTrue(alerta.waitForExistence(timeout: 5))
        alerta.buttons["Tirar orçamento"].tap()
        XCTAssertTrue(app.elemento("tituloDaObra").waitForExistence(timeout: 5))
        XCTAssertFalse(app.elemento("indicadorOrcamento").exists)
    }

    /// O teto do teclado do app (R$ 99.999.999,99): a tecla que passaria dele é ignorada (o site não tem teto, achado 12).
    func testTetoDoTeclado() {
        let app = abrirApp(conta: "senha", dados: "semOrcamento", abrir: "obra:v1")
        definir(app)
        digitar(app, "99999999990")
        XCTAssertEqual(app.elemento("linhaOrcamentoTotal").value as? String, "R$\u{a0}99.999.999,99")
        app.buttons["tecla-00"].tap()
        XCTAssertEqual(app.elemento("linhaOrcamentoTotal").value as? String, "R$\u{a0}99.999.999,99")
    }

    /// Na maior letra: com as teclas abertas, o "Salvar" sai, a barra fica sem o nome e "Pronto" fecha (o "Salvar" volta); no
    /// "Só o total", a barra aparece com o "Pronto" (sem ela, não sobraria nem "Salvar" nem "Pronto").
    func testNaMaiorLetraOSalvarSaiComAsTeclas() {
        let app = abrirApp(conta: "senha", dados: "porTopico", abrir: "orcamento:v1", argumentos: maiorLetra)
        editarPeloLapis(app)
        let linha = app.elemento("linhaOrc-terreno")
        app.rolarAte(linha)
        linha.tap()
        let pronto = app.buttons["barraDasTeclas-pronto"]
        XCTAssertTrue(pronto.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["salvarOrcamento"].exists, "com as teclas abertas, o \"Salvar\" sai")
        XCTAssertFalse(app.staticTexts["barraDasTeclas-nome"].exists, "na maior letra, sem o nome na barra")
        XCTAssertEqual(app.buttons["tecla-1"].frame.height, 64, accuracy: 0.5, "as teclas param em 64 pt")
        pronto.tap()
        XCTAssertTrue(app.buttons["salvarOrcamento"].waitForExistence(timeout: 5), "\"Pronto\" fecha e o \"Salvar\" volta")
        app.terminate()
        let sem = abrirApp(conta: "senha", dados: "semOrcamento", abrir: "obra:v1", argumentos: maiorLetra)
        definir(sem)
        XCTAssertTrue(sem.buttons["barraDasTeclas-pronto"].waitForExistence(timeout: 5), "no \"Só o total\", o \"Pronto\"")
        XCTAssertFalse(sem.buttons["barraDasTeclas-proximo"].exists, "sem as setas")
        sem.buttons["barraDasTeclas-pronto"].tap()
        XCTAssertTrue(sem.buttons["salvarOrcamento"].waitForExistence(timeout: 5))
    }

    /// Antes de ver os dados, o "Salvar" avisa com o texto do site dentro da folha, que continua aberta com o que foi digitado.
    func testSalvarAntesDeVerOsDadosAvisaENaoFecha() {
        let app = abrirApp(conta: "senha", dados: "semOrcamento", abrir: "obra:v1", argumentos: ["-custta.recusarGravacao", "nao-carregado"])
        definir(app)
        digitar(app, "100000")
        app.buttons["salvarOrcamento"].tap()
        let alerta = app.alerts.firstMatch
        XCTAssertTrue(alerta.waitForExistence(timeout: 5))
        XCTAssertTrue(alerta.staticTexts["O orçamento continua aqui; nada foi salvo ainda."].exists)
        alerta.buttons["OK"].tap()
        XCTAssertTrue(alerta.waitForNonExistence(timeout: 5))
        XCTAssertEqual(app.elemento("linhaOrcamentoTotal").value as? String, "R$\u{a0}1.000,00", "a folha continua, com o valor")
    }

    /// A obra apagada em outro aparelho com a folha aberta: não há onde gravar; a folha desce e, sem a obra, volta a lista de
    /// Obras.
    func testFolhaFechaQuandoOutroAparelhoApagaAObra() {
        let app = abrirApp(conta: "senha", dados: "porTopico", abrir: "orcamento:v1", folha: "orcamento:v1",
                           extra: ["CUSTTA_APAGAR_REMOTO": "v1@0"])
        XCTAssertTrue(app.elemento("tituloDaFolha").waitForExistence(timeout: 10))
        notify_post("br.com.custta.falso.apagarRemoto")
        XCTAssertTrue(app.elemento("tituloDaFolha").waitForNonExistence(timeout: 10), "a folha desceu")
        XCTAssertTrue(app.elemento("obra-v2").waitForExistence(timeout: 5), "de volta à lista de Obras")
    }

    /// Teclado físico: com as teclas abertas, os dígitos entram na linha ativa. O apagar fica com a guarda Node da folha: o
    /// `typeKey` do XCTest não entrega nenhum apagar (⌫, ⌦ nem U+0008) a uma view que não é campo de texto, e o `typeText`
    /// exige um campo com o foco; o ⌫ de um teclado de verdade (o HID do teclado do Mac no simulador) chega como `.delete` e
    /// apaga (registro do PR 1, tarefa 6, 21/10).
    func testTecladoFisicoDigitaNaLinhaAtiva() {
        let app = abrirApp(conta: "senha", dados: "semOrcamento", abrir: "obra:v1")
        definir(app)
        for tecla in ["1", "2", "5"] { app.typeKey(tecla, modifierFlags: []) }
        XCTAssertEqual(app.elemento("linhaOrcamentoTotal").value as? String, "R$\u{a0}1,25")
    }

    /// Com as teclas fechadas, tocar numa linha de baixo abre as teclas e leva a linha para o meio da faixa à vista: ao abrir,
    /// a lista encolhe, e a rolagem espera a altura nova.
    func testTocarUmaLinhaDeBaixoAbreAsTeclasComElaNoMeio() throws { try tocarUmaLinhaDeBaixo(reduzirMovimento: true) }

    /// O mesmo sem Reduzir movimento, o caminho de quem não liga a opção: com a rolagem animada, a linha também termina no meio
    /// da faixa.
    func testTocarUmaLinhaDeBaixoComAnimacaoAbreAsTeclasComElaNoMeio() throws { try tocarUmaLinhaDeBaixo(reduzirMovimento: false) }

    private func tocarUmaLinhaDeBaixo(reduzirMovimento: Bool) throws {
        let app = abrirApp(conta: "senha", dados: "porTopico", abrir: "orcamento:v1", folha: "orcamento:v1",
                           argumentos: ["-custta.folha", "topicos"] + (reduzirMovimento ? ["-custta.reduzirMovimento", "YES"] : []))
        XCTAssertTrue(app.elemento("linhaOrc-terreno").waitForExistence(timeout: 10))
        let lista = app.elemento("listaDoOrcamento")
        // A última linha inteira à vista antes de as teclas abrirem: depois, ela ficaria embaixo delas.
        // A lista passa por baixo do "Salvar", que pega o toque até 7 pt acima do botão: a linha acaba antes da faixa dele.
        let faixaDoSalvar = app.buttons["salvarOrcamento"].frame.minY - 14
        let ids = ["terreno", "projeto", "matbasicos", "fundacao", "ferragem", "estrutura", "alvenaria", "telhado", "eletrica", "hidraulica"]
        let alvo = try XCTUnwrap(ids.last { app.elemento("linhaOrc-\($0)").exists && app.elemento("linhaOrc-\($0)").frame.maxY < faixaDoSalvar })
        let linha = app.elemento("linhaOrc-\(alvo)")
        linha.tap()
        let teclas = app.elemento("tecladoEncaixado")
        XCTAssertTrue(teclas.waitForExistence(timeout: 5))
        Thread.sleep(forTimeInterval: 1)
        XCTAssertGreaterThanOrEqual(linha.frame.minY, lista.frame.minY - 0.5, alvo)
        XCTAssertLessThanOrEqual(linha.frame.maxY, teclas.frame.minY + 0.5, "\(alvo): inteira acima das teclas")
        XCTAssertEqual(linha.frame.midY, (lista.frame.minY + teclas.frame.minY) / 2, accuracy: 2, "\(alvo): no meio da faixa")
    }

    /// Na maior letra, a folha aberta com as teclas numa linha longe do alto (a Elétrica, a 9ª) a mostra no meio da faixa à
    /// vista, entre a barra da folha e as teclas (2 pt de tolerância, a das outras rolagens), com e sem Reduzir movimento. Na
    /// lista preguiçosa, as linhas que ela ainda não criou têm altura estimada: no iOS 26, o primeiro `scrollTo` deixava a
    /// Elétrica fora da vista, e a folha agora confere onde ela ficou e rola de novo. Depois, quem rola a lista não é puxado de
    /// volta.
    func testNaMaiorLetraAFolhaAbreComALinhaAtivaNoMeio() {
        for reduzir in [true, false] {
            let app = abrirApp(conta: "senha", dados: "porTopico", abrir: "orcamento:v1", folha: "orcamento:v1",
                               argumentos: maiorLetra + ["-custta.folha", "teclas:eletrica"]
                                   + (reduzir ? ["-custta.reduzirMovimento", "YES"] : []))
            let modo = reduzir ? "com Reduzir movimento" : "com animação"
            XCTAssertTrue(app.buttons["barraDasTeclas-pronto"].waitForExistence(timeout: 10), modo)
            Thread.sleep(forTimeInterval: 1)
            let linha = app.elemento("linhaOrc-eletrica"), lista = app.elemento("listaDoOrcamento")
            let teclas = app.elemento("tecladoEncaixado")
            let barra = app.navigationBars.containing(.any, identifier: "tituloDaFolha").firstMatch
            let faixa = (max(lista.frame.minY, barra.frame.maxY), teclas.frame.minY), meio = (faixa.0 + faixa.1) / 2
            XCTAssertTrue(linha.exists, "\(modo): a Elétrica na lista")
            XCTAssertGreaterThanOrEqual(linha.frame.minY, faixa.0 - 0.5, "\(modo): abaixo da barra")
            XCTAssertLessThanOrEqual(linha.frame.maxY, faixa.1 + 0.5, "\(modo): acima das teclas")
            XCTAssertEqual(linha.frame.midY, meio, accuracy: 2, "\(modo): no meio da faixa")
            // Rolada para o alto, a lista fica onde o dedo a deixou: a Elétrica longe do meio ou fora da lista preguiçosa.
            lista.swipeDown()
            Thread.sleep(forTimeInterval: 1.5)
            XCTAssertTrue(!linha.exists || abs(linha.frame.midY - meio) > 40, "\(modo): a lista não volta para a Elétrica")
            app.terminate()
        }
    }

    /// Na maior letra, o total ao vivo da folha (o "Total", a soma e "N de M tópicos com valor") cresce e nada nele corta. No
    /// iOS 26, as auditorias de tipo dinâmico e de texto cortado acusam esses três textos (que mudam de lugar: dentro da lista
    /// na letra de acessibilidade, fixos em cima dela abaixo disso), e a AuditoriaUITests os deixa de fora pelo identificador:
    /// esta é a prova no lugar dela, e acha cada texto pelo mesmo identificador, nas duas letras.
    /// Cada texto fica mais alto que na letra padrão (a soma, que encolhe para caber na largura, também); a soma tem a
    /// proporção da letra padrão (inteira, sem "…": cortada, ela ficaria mais estreita para a altura); os três ficam um
    /// embaixo do outro, dentro do cartão, cada um com a largura e a altura que o texto pede na fonte da maior letra.
    func testNaMaiorLetraOTotalCresceSemCortar() throws {
        let rotulo = "Total", soma = "R$\u{a0}1.019.847,85", comValor = "14 de 22 tópicos com valor"
        let porIdentificador = ["totalDoOrcamento-rotulo": rotulo, "totalDoOrcamento-soma": soma, "totalDoOrcamento-comValor": comValor]
        func medir(_ argumentos: [String]) throws -> (cartao: CGRect, textos: [String: CGRect]) {
            let letra = argumentos.isEmpty ? "padrão" : "maior letra"
            let app = abrirApp(conta: "senha", dados: "porTopico", abrir: "orcamento:v1", folha: "orcamento:v1",
                               argumentos: ["-custta.folha", "topicos"] + argumentos)
            defer { app.terminate() }
            let total = app.elemento("totalDoOrcamento")
            XCTAssertTrue(total.waitForExistence(timeout: 10))
            Thread.sleep(forTimeInterval: 1)
            var textos: [String: CGRect] = [:]
            for (id, texto) in porIdentificador {
                let elemento = total.staticTexts.matching(identifier: id).firstMatch
                XCTAssertTrue(elemento.exists, "\(id) na letra \(letra)")
                guard elemento.exists else { continue }
                XCTAssertEqual(elemento.identifier, id, "\(id) na letra \(letra)")
                XCTAssertEqual(elemento.label, texto, "\(id) na letra \(letra)")
                textos[texto] = elemento.frame
            }
            Swift.print("total | \(letra) | \(total.frame) | \(total.label) | \(textos)")
            return (total.frame, textos)
        }
        let padrao = try medir([]), grande = try medir(maiorLetra)
        for nome in [rotulo, soma, comValor] {
            let antes = try XCTUnwrap(padrao.textos[nome], "\(nome) na letra padrão")
            let depois = try XCTUnwrap(grande.textos[nome], "\(nome) na maior letra")
            XCTAssertGreaterThan(depois.height, antes.height * 1.5, "\(nome): cresce com a letra")
            XCTAssertTrue(grande.cartao.insetBy(dx: -0.5, dy: -0.5).contains(depois), "\(nome): dentro do cartão")
        }
        let r = try XCTUnwrap(grande.textos[rotulo]), s = try XCTUnwrap(grande.textos[soma]), c = try XCTUnwrap(grande.textos[comValor])
        XCTAssertLessThanOrEqual(r.maxY, s.minY + 0.5, "a soma embaixo do \"Total\"")
        XCTAssertLessThanOrEqual(s.maxY, c.minY + 0.5, "\"N de M tópicos com valor\" embaixo da soma")
        let somaPadrao = try XCTUnwrap(padrao.textos[soma])
        XCTAssertGreaterThanOrEqual(s.width / s.height, somaPadrao.width / somaPadrao.height * 0.97, "a soma inteira")
        // O "Total" numa linha e a frase em quantas linhas pedir, na fonte da maior letra e na largura de cada um.
        let ax5 = UITraitCollection(preferredContentSizeCategory: .accessibilityExtraExtraExtraLarge)
        func precisa(_ texto: String, _ estilo: UIFont.TextStyle, _ peso: UIFont.Weight, largura: CGFloat) -> CGSize {
            let descritor = UIFontDescriptor.preferredFontDescriptor(withTextStyle: estilo, compatibleWith: ax5)
                .addingAttributes([.traits: [UIFontDescriptor.TraitKey.weight: peso]])
            return (texto as NSString).boundingRect(with: CGSize(width: largura, height: .greatestFiniteMagnitude),
                                                     options: [.usesLineFragmentOrigin, .usesFontLeading],
                                                     attributes: [.font: UIFont(descriptor: descritor, size: 0)], context: nil).size
        }
        let pedeORotulo = precisa(rotulo, .subheadline, .semibold, largura: .greatestFiniteMagnitude)
        XCTAssertGreaterThanOrEqual(r.width, pedeORotulo.width - 2, "o \"Total\" inteiro")
        XCTAssertGreaterThanOrEqual(r.height, pedeORotulo.height - 2, "o \"Total\" inteiro")
        XCTAssertGreaterThanOrEqual(c.height, precisa(comValor, .footnote, .regular, largura: c.width).height - 2,
                                    "\"N de M tópicos com valor\" com todas as linhas")
    }

    /// A linha ativa fica inteira à vista entre o alto da lista e as teclas a cada ›, nas 71 linhas (os 21 fixos e os 50
    /// próprios, o limite das rules), também ao abrir; longe das pontas da lista, no meio da faixa (decisão 2).
    private func varrer(letraGrande: Bool) {
        let app = abrirApp(conta: "senha", dados: "muitosTopicos", abrir: "orcamento:v1", folha: "orcamento:v1",
                           argumentos: ["-custta.folha", "teclas:terreno", "-custta.reduzirMovimento", "YES"] + (letraGrande ? maiorLetra : []))
        let proximo = app.buttons["barraDasTeclas-proximo"]
        XCTAssertTrue(proximo.waitForExistence(timeout: 10))
        let teclas = app.elemento("tecladoEncaixado"), lista = app.elemento("listaDoOrcamento")
        // Na maior letra o alto da folha rola com a lista, que passa por baixo da barra da folha: a faixa à vista começa onde a
        // barra acaba. A barra da folha, e não a da tela Orçamento atrás dela (a primeira da árvore).
        let barra = app.navigationBars.containing(.any, identifier: "tituloDaFolha").firstMatch
        var fora: [String] = []
        var indice = 0
        // A linha chega já conferida como a ativa, e a faixa é lida por ela.
        func conferir(_ id: String, _ linha: XCUIElement) {
            defer { indice += 1 }
            let f = linha.frame, faixa = (max(lista.frame.minY, barra.frame.maxY), teclas.frame.minY)
            if f.minY < faixa.0 - 0.5 || f.maxY > faixa.1 + 0.5 {
                fora.append("\(id) [\(Int(f.minY))–\(Int(f.maxY))] na faixa [\(Int(faixa.0))–\(Int(faixa.1))]")
            } else if (5..<66).contains(indice), abs(f.midY - (faixa.0 + faixa.1) / 2) > 2 {
                // Longe das pontas (onde a lista não rola mais), a linha fica no meio da faixa.
                fora.append("\(id) com o meio em \(Int(f.midY)), longe do meio da faixa (\(Int((faixa.0 + faixa.1) / 2)))")
            }
        }
        let terreno = ativa(app, "terreno")
        XCTAssertTrue(terreno.waitForExistence(timeout: 10), "o terreno ativo ao abrir")
        conferir("terreno", terreno)
        let ids = ["projeto", "matbasicos", "fundacao", "ferragem", "estrutura", "alvenaria", "telhado", "eletrica", "hidraulica",
                   "esquadrias", "revest", "pintura", "acabamento", "piscina", "paisagismo", "maoobra", "aluguelmaq", "matextra",
                   "extras", "outros", "c_gesso"] + (2...50).map { "c_proprio\($0)" }
        for (anterior, id) in zip(["terreno"] + ids, ids) {
            conferir(id, avancar(app, proximo, de: anterior, para: id))
        }
        XCTAssertTrue(fora.isEmpty, "linha ativa fora da faixa:\n" + fora.joined(separator: "\n"))
    }

    /// A linha `id` como linha ativa: a folha marca a linha das teclas com o `.isSelected`.
    private func ativa(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "identifier == %@ AND selected == true", "linhaOrc-\(id)")).firstMatch
    }

    /// Toca na seta e espera a linha de destino ficar ativa; sem isso, toca de novo, até 4 toques de 30 s. Na CI do iOS 26, um ›
    /// se perdeu no backboardd do simulador sem erro do XCTest (o toque 380 do job no run 46530142151: "unknown digitizer",
    /// toque cancelado), e a linha ativa ficou um passo atrás até o fim; a varredura caiu 4 vezes assim (02/11, 08/11, 09/11
    /// e 01/12). Na VM lenta o toque também chega atrasado (o levantar, até 17 s depois), e um › repetido com o atrasado a
    /// caminho anda duas linhas: a espera de 30 s cobre o atraso, e o toque só se repete com a anterior ainda ativa. Depois de
    /// repetir, a ativa tem de ser a de destino, e só ela. Cada toque repetido vai para o log, com a cena, a seta e um print da
    /// tela. Devolve a linha ativa.
    private func avancar(_ app: XCUIApplication, _ proximo: XCUIElement, de anterior: String, para id: String,
                         seta: String = "›", cena: String = "varredura") -> XCUIElement {
        let seguinte = ativa(app, id)
        for vez in 1...4 {
            if vez > 1 {
                // O print sai antes da guarda, para ela ficar colada no toque: um atrasado entre a guarda e o toque reprova.
                let foto = XCTAttachment(screenshot: app.screenshot())
                guard ativa(app, anterior).exists else { break }
                let tentativa = "\(cena) | \(vez)ª tentativa: o \(seta) de \(anterior) para \(id)"
                foto.name = tentativa
                foto.lifetime = .keepAlways
                XCTContext.runActivity(named: tentativa) { $0.add(foto) }
                Swift.print(tentativa)
            }
            proximo.tap()
            // Confere na hora antes de esperar: o waitForExistence só olha a 1ª vez ~1 s depois, o que somava 80 s nos 70 ›.
            if seguinte.exists || seguinte.waitForExistence(timeout: 30) {
                if vez == 1 { return seguinte }
                break
            }
        }
        let ativas = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@ AND selected == true", "linhaOrc-"))
            .allElementsBoundByIndex.map(\.identifier)
        XCTAssertEqual(ativas, ["linhaOrc-\(id)"], "depois do \(seta) de \(anterior), a ativa é a de destino, uma linha só")
        return seguinte
    }

    func testVarreduraDoProximoNas71Linhas() { varrer(letraGrande: false) }
    func testVarreduraDoProximoNas71LinhasNaMaiorLetra() { varrer(letraGrande: true) }
}

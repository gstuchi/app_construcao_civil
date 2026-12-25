import XCTest
import notify

private let maiorLetra = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]

/* A busca do Relatório na tela de verdade (etapa 4, PR 3a2): a lupa da barra, o campo com o teclado, o chip e o lugar da lista. O que cada
   gesto faz com o texto está no BuscaDoRelatorioTests; o foco do VoiceOver, no checklist do aparelho. */
extension RelatorioUITests {
    /// A lupa troca a cápsula de metadados pelo campo, com o teclado, e vira o X. O X devolve a cápsula e leva a lista ao alto.
    @MainActor func testLupaAbreOCampoEOXFechaABusca() {
        continueAfterFailure = false
        let app = abrirORelatorio("v1", dados: "analise", movimento: true), lupa = app.buttons["buscarNoRelatorio"]
        let titulo = app.elemento("tituloDoRelatorio"), metadados = app.elemento("metadadosDoRelatorio")
        XCTAssertTrue(metadados.waitForExistence(timeout: 30), "o Relatório")
        let alto = titulo.frame.minY
        let campo = abrirABusca(app)
        continueAfterFailure = true
        XCTAssertEqual(lupa.label, "Fechar a busca")
        XCTAssertEqual(lupa.frame.size, CGSize(width: 44, height: 44))
        XCTAssertEqual(campo.label, "Buscar gasto ou tópico", "o rótulo do campo para o VoiceOver")
        XCTAssertFalse(metadados.exists, "a cápsula de metadados sai, mesmo sem texto")
        XCTAssertTrue(vale { noLugar(campo, app) }, "o campo logo abaixo da barra: \(campo.frame)")
        XCTAssertEqual(app.elemento("totalDoRelatorio").frame.minY - campo.frame.midY, 26 + 12, accuracy: 1, "o sólido 12 pt abaixo do campo")

        campo.typeText("ceramica")
        campo.esperarTexto("ceramica")
        XCTAssertTrue(noLugar(campo, app), "a letra não tira a lista do lugar: \(campo.frame)")
        app.buttons["campoDaBusca-apagar"].tap()
        campo.esperarTexto("")
        XCTAssertFalse(app.buttons["campoDaBusca-apagar"].exists, "sem texto, nada a apagar")
        XCTAssertTrue(app.keyboards.firstMatch.exists, "apagar o texto não fecha a busca")

        campo.typeText("cimento")
        campo.esperarTexto("cimento")
        tocar(app, meio(lupa), ate: metadados, "o X devolve a cápsula de metadados", cena: "a busca do Relatório")
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 30), "e fecha o teclado")
        XCTAssertFalse(campo.exists || app.buttons["chipDaBusca"].exists, "sem o campo nem o chip")
        XCTAssertEqual(lupa.label, "Buscar gasto ou tópico")
        XCTAssertTrue(vale { titulo.exists && abs(titulo.frame.minY - alto) < 1 }, "a lista volta ao alto: \(titulo.frame)")
        XCTAssertTrue(abrirABusca(app).esperarTexto(""), "a busca seguinte começa sem o texto da outra")
    }

    /// O teclado que desce com o arrasto, sem o app pedir, deixa o chip embaixo do título, e a lupa volta. Ela devolve o campo com o texto. O
    /// "buscar" também deixa o chip, no lugar do campo, e o × dele limpa e fecha.
    @MainActor func testTecladoFechadoDeixaOChipEALupaDevolveOCampo() {
        continueAfterFailure = false
        let app = abrirORelatorio("v1", dados: "analise"), lupa = app.buttons["buscarNoRelatorio"], chip = app.buttons["chipDaBusca"]
        let metadados = app.elemento("metadadosDoRelatorio"), titulo = app.elemento("tituloDoRelatorio"), teclado = app.keyboards.firstMatch
        XCTAssertTrue(titulo.waitForExistence(timeout: 30), "o Relatório")
        let alto = titulo.frame.minY
        var campo = abrirABusca(app)
        campo.typeText(" ceramica ")
        campo.esperarTexto(" ceramica ")
        let meio = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: app.frame.width - 8, dy: app.frame.height / 2))
        meio.press(forDuration: 0.05, thenDragTo: meio.withOffset(CGVector(dx: 0, dy: app.frame.height / 2 - 4)), withVelocity: .slow,
                   thenHoldForDuration: 0.1)
        XCTAssertTrue(teclado.waitForNonExistence(timeout: 30), "o arrasto leva o teclado")
        XCTAssertTrue(chip.waitForExistence(timeout: 30), "e o campo vira o chip")
        XCTAssertEqual(chip.label, "Busca: ceramica, remover")
        XCTAssertEqual(lupa.label, "Buscar gasto ou tópico", "com o chip, a lupa volta")
        XCTAssertFalse(campo.exists || metadados.exists, "só o chip embaixo do título")

        campo = abrirABusca(app)
        XCTAssertEqual(campo.value as? String, " ceramica ", "o campo volta com o texto")
        campo.typeText("\n")
        XCTAssertTrue(chip.waitForExistence(timeout: 30), "o “buscar” também deixa o chip")
        XCTAssertTrue(teclado.waitForNonExistence(timeout: 30), "sem o teclado")
        XCTAssertFalse(campo.exists)
        XCTAssertTrue(vale { noLugar(chip, app) }, "o chip no lugar do campo: \(chip.frame)")
        XCTAssertLessThan(chip.frame.width, 200, "o chip abraça o texto: \(chip.frame)")
        XCTAssertEqual(chip.frame.height, 44, accuracy: 0.5, "e o anel do VoiceOver, o chip: \(chip.frame)")
        XCTAssertFalse(titulo.exists && abs(titulo.frame.minY - alto) < 20, "o controle do ×: a lista fora do alto")

        // Tocado a 2 pt do pé: os 44 pt do chip respondem, e não só os que cabem na linha.
        let pe = chip.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0)).withOffset(CGVector(dx: 0, dy: chip.frame.height - 2))
        tocar(app, pe, ate: metadados, "o chip fecha a busca", cena: "a busca do Relatório")
        XCTAssertFalse(chip.exists)
        XCTAssertTrue(vale { titulo.exists && abs(titulo.frame.minY - alto) < 1 }, "e leva a lista ao alto: \(titulo.frame)")
        XCTAssertTrue(abrirABusca(app).esperarTexto(""), "e limpa o texto")
    }

    /// Sem texto, ou só com espaços, não há chip a mostrar: o teclado que fecha leva a busca com ele.
    @MainActor func testTecladoFechadoSemTextoFechaABusca() {
        continueAfterFailure = false
        let app = abrirORelatorio("v1", dados: "analise"), metadados = app.elemento("metadadosDoRelatorio")
        let campo = abrirABusca(app)
        campo.typeText("  \n")
        XCTAssertTrue(metadados.waitForExistence(timeout: 30), "a cápsula de metadados volta")
        XCTAssertFalse(app.buttons["chipDaBusca"].exists || campo.exists, "sem chip nem campo")
        XCTAssertEqual(app.buttons["buscarNoRelatorio"].label, "Buscar gasto ou tópico")
    }

    /// A lupa mora na barra: tocada com a lista milhares de pontos abaixo, onde o campo nem existe, ela traz a lista, o campo e o teclado.
    @MainActor func testLupaDeLongeTrazOCampoAoLugar() {
        continueAfterFailure = false
        let app = abrirORelatorio("v1", dados: "pesada", argumentos: ["-custta.topicosAbertos", "revest"], movimento: true)
        let titulo = app.elemento("tituloDoRelatorio")
        XCTAssertTrue(titulo.waitForExistence(timeout: 30), "o Relatório")
        for _ in 1...4 { app.swipeUp(velocity: .fast) }
        XCTAssertFalse(titulo.exists, "a lista longe do alto")
        let campo = abrirABusca(app)
        XCTAssertTrue(vale { noLugar(campo, app) }, "o campo logo abaixo da barra: \(campo.frame)")
        campo.typeText("ceramica")
        XCTAssertTrue(campo.esperarTexto("ceramica"), "com o foco no campo")
    }

    /// Perto, o teclado fica, para a pessoa ver os achados de baixo e seguir digitando. O dedo que leva o campo meia tela além da tela o
    /// fecha, como na busca da obra, e o campo vira o chip ou, sem texto, a cápsula de metadados, bem mais alta. A linha à vista fica onde o
    /// dedo a deixou: os arrastos são iguais, e o que fecha o teclado leva a lista tanto quanto o anterior. De um para outro, a distância varia
    /// até um passo do dedo (3,7 pt); a cápsula no lugar do campo empurraria a lista 48 pt, e na maior letra, centenas.
    @MainActor func testDedoQueLevaOCampoLongeFechaOTecladoSemMexerNaLista() throws {
        // "a" acha quase tudo: com poucos achados, a lista acabaria antes de o campo ir longe.
        for (cena, texto, letra) in [("com texto", "a", []), ("sem texto", "", []), ("sem texto, na maior letra", "", maiorLetra)] {
            continueAfterFailure = false
            let app = abrirORelatorio("v1", dados: "analise", argumentos: ["-custta.topicosAbertos", "terreno,estrutura,revest"] + letra)
            let teclado = app.keyboards.firstMatch, campo = abrirABusca(app)
            if !texto.isEmpty { campo.typeText(texto) }
            campo.esperarTexto(texto)
            continueAfterFailure = true
            var passos: [CGFloat] = []
            while passos.count < 12, teclado.exists { passos.append(try subir(app, 160)) }
            Swift.print("busca | \(cena): o teclado aberto por \(passos.count) arrastos, a lista andou \(passos)")
            XCTAssertFalse(teclado.exists, "\(cena): o teclado não fechou em \(passos.count) arrastos")
            XCTAssertGreaterThan(passos.count, 2, "\(cena): perto, o teclado fica")
            XCTAssertEqual(passos.last ?? 0, passos.dropLast().last ?? 0, accuracy: 8, "\(cena): a lista andou com a troca: \(passos)")
            let embaixo = texto.isEmpty ? app.elemento("metadadosDoRelatorio") : app.buttons["chipDaBusca"]
            var voltas = 0
            while voltas < 12, !(embaixo.exists && embaixo.frame.minY >= app.topoDaFaixa) { voltas += 1; app.swipeDown(velocity: .fast) }
            XCTAssertTrue(embaixo.exists, "\(cena): embaixo do título, a peça que ficou")
            XCTAssertFalse(campo.exists, "\(cena): sem o campo")
            app.terminate()
        }
    }

    /// Outro aparelho apaga um gasto com o campo em foco: a tela muda, e o texto, o foco e o lugar ficam (spec, seção da sincronização).
    @MainActor func testDadoNovoNaoMexeNaBuscaEmCurso() {
        continueAfterFailure = false
        let app = abrirORelatorio("a4", dados: "analise", extra: ["CUSTTA_APAGAR_REMOTO": "a4/m4@0"])
        let total = app.elemento("totalDoRelatorio"), campo = abrirABusca(app)
        campo.typeText("proj")
        campo.esperarTexto("proj")
        XCTAssertTrue(vale { noLugar(campo, app) }, "o campo no lugar: \(campo.frame)")
        let antes = total.label
        notify_post("br.com.custta.falso.apagarRemoto")
        XCTAssertTrue(vale { total.label != antes }, "o dado novo não chegou: \(antes)")
        XCTAssertTrue(app.keyboards.firstMatch.exists, "o teclado fica")
        XCTAssertTrue(noLugar(campo, app), "a lista fica no lugar: \(campo.frame)")
        campo.typeText("eto")                           // sem o foco, o XCUITest não digita
        XCTAssertTrue(campo.esperarTexto("projeto"), "o texto fica, e o foco também")
    }

    /// Na maior letra, o campo cabe entre a barra e o teclado. O último gasto apagado noutro aparelho fecha a busca, com o campo ou com o
    /// chip: a lupa some, o teclado também, e o convite fica inteiro à vista.
    @MainActor func testUltimoGastoApagadoFechaABusca() {
        for comOChip in [false, true] {
            continueAfterFailure = false
            let app = abrirORelatorio("o4", dados: "exemplo", argumentos: maiorLetra, extra: ["CUSTTA_APAGAR_REMOTO": "o4/j1@0"])
            let teclado = app.keyboards.firstMatch, campo = abrirABusca(app)
            let chip = app.buttons["chipDaBusca"], convite = app.elemento("vazioDoRelatorio")
            // O quadro do teclado começa embaixo da barra de sugestões, que tem 44 pt.
            XCTAssertTrue(vale { campo.frame.minY > app.topoDaFaixa && campo.frame.maxY < teclado.frame.minY - 44 },
                          "o campo entre a barra e o teclado: \(campo.frame), \(teclado.frame)")
            campo.typeText(comOChip ? "pia\n" : "pia")
            XCTAssertTrue(comOChip ? chip.waitForExistence(timeout: 30) : campo.esperarTexto("pia"), "com o chip: \(comOChip)")
            notify_post("br.com.custta.falso.apagarRemoto")
            XCTAssertTrue(convite.waitForExistence(timeout: 30), "o convite, com o chip: \(comOChip)")
            continueAfterFailure = true
            XCTAssertTrue(teclado.waitForNonExistence(timeout: 30), "sem o teclado, com o chip: \(comOChip)")
            XCTAssertTrue(vale { app.naFaixa(convite) }, "o convite fora da vista, com o chip: \(comOChip), \(convite.frame)")
            XCTAssertFalse(campo.exists || chip.exists, "a busca fecha junto, com o chip: \(comOChip)")
            XCTAssertFalse(app.buttons["buscarNoRelatorio"].exists, "sem gastos, não há o que buscar, com o chip: \(comOChip)")
            app.terminate()
        }
    }

    /// O filtro na Casa Alphaville: só os tópicos com achados, abertos para a tela e para a voz, com os gastos achados e o resumo deles, e sem
    /// o bloco do fim. Fechado à mão, o tópico fica fechado até o texto mudar. O X devolve a lista como estava.
    @MainActor func testFiltroMostraSoOsAchadosEOXDevolveALista() {
        continueAfterFailure = false
        let app = abrirORelatorio("v1", dados: "analise", argumentos: ["-custta.topicosAbertos", "terreno"])
        let revest = app.elemento("topicoDoRelatorio-revest"), terreno = app.elemento("topicoDoRelatorio-terreno")
        let campo = abrirABusca(app)
        continueAfterFailure = true
        campo.typeText("cerâm")
        campo.esperarTexto("cerâm")
        XCTAssertTrue(app.cabecalho("revest", "aberto").waitForExistence(timeout: 30), "o tópico com achados abre: \(revest.value ?? "")")
        XCTAssertTrue(revest.label.contains(" de "), "“N de M gastos”: \(revest.label)")
        XCTAssertFalse(terreno.exists, "o tópico sem achados sai")
        XCTAssertGreaterThan(gastosAVista(app), 0, "os gastos achados, acima do teclado")
        XCTAssertTrue(noLugar(campo, app), "o campo no lugar: \(campo.frame)")

        campo.typeText("ica\n")
        XCTAssertTrue(app.buttons["chipDaBusca"].waitForExistence(timeout: 30), "o chip")
        tocar(app, meio(revest), ate: app.cabecalho("revest", "fechado"), "o toque fecha o tópico", cena: "a busca do Relatório")
        XCTAssertFalse(app.elemento("fimDoRelatorio").exists, "o fim é da obra inteira, e sai")
        let telhado = app.elemento("topicoDoRelatorio-telhado")
        XCTAssertTrue(app.cabecalho("telhado", "aberto").waitForExistence(timeout: 30), "o de baixo sobe, aberto: \(telhado.value ?? "")")
        XCTAssertTrue(telhado.label.hasPrefix("Telhado, R$\u{a0}18.420,30, 1 de 2 gastos, 2,2%, corrigido R$\u{a0}"), "só dos achados: \(telhado.label)")
        let deVolta = abrirABusca(app)
        XCTAssertEqual(revest.value as? String, "fechado", "abrir o campo com o mesmo texto não muda nada")
        deVolta.typeText(XCUIKeyboardKey.delete.rawValue)
        XCTAssertTrue(app.cabecalho("revest", "aberto").waitForExistence(timeout: 30), "o texto que muda abre de novo")

        tocar(app, meio(app.buttons["buscarNoRelatorio"]), ate: app.elemento("metadadosDoRelatorio"), "o X", cena: "a busca do Relatório")
        app.rolarAte(terreno)
        XCTAssertEqual(terreno.value as? String, "aberto", "o que estava aberto antes da busca")
        app.rolarAte(revest)
        XCTAssertEqual(revest.value as? String, "fechado", "e o que ela abriu fecha")
    }

    // MARK: Ajudantes

    /// Os gastos do Relatório entre a barra e o teclado.
    @MainActor private func gastosAVista(_ app: XCUIApplication) -> Int {
        let teto = app.topoDaFaixa, chao = app.keyboards.firstMatch.frame.minY - 44
        return app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'gastoDoRelatorio-'"))
            .allElementsBoundByIndex.filter { $0.frame.minY > teto && $0.frame.minY < chao }.count
    }

    @MainActor private func meio(_ elemento: XCUIElement) -> XCUICoordinate {
        elemento.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
    }

    /// O alto da peça a 17 pt da barra, embaixo do desfoque dela, e a 25 no iPhone sem recorte. O quadro do chip é a peça inteira; o do
    /// campo é só o do texto, no meio dos 52 pt ou, na maior letra, a 12 pt do alto.
    @MainActor func noLugar(_ peca: XCUIElement, _ app: XCUIApplication, maiorLetra: Bool = false) -> Bool {
        guard peca.exists else { return false }
        let quadro = peca.frame, alto = peca.elementType == .button ? quadro.minY : maiorLetra ? quadro.minY - 12 : quadro.midY - 26
        return abs(alto - app.topoDaFaixa - (app.topoDaFaixa < 82 ? 25 : 17)) <= 1
    }

    /// Um arrasto para cima, acima do teclado, que para no fim, sem impulso. Devolve quanto a lista andou, pelas linhas à vista antes e
    /// depois dele. A pausa cobre a troca do campo e o teclado que desce.
    @MainActor private func subir(_ app: XCUIApplication, _ pontos: CGFloat) throws -> CGFloat {
        let antes = try linhas(app)
        let de = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: app.frame.width - 8, dy: app.frame.height / 2))
        de.press(forDuration: 0.05, thenDragTo: de.withOffset(CGVector(dx: 0, dy: -pontos)), withVelocity: .slow, thenHoldForDuration: 0.3)
        usleep(800_000)
        let depois = try linhas(app)
        let andou = antes.compactMap { id, y in depois[id].map { y - $0 } }.sorted()
        return try XCTUnwrap(andou.isEmpty ? nil : andou[andou.count / 2], "nenhuma linha à vista antes e depois do arrasto")
    }

    /// O alto do título, do total, dos tópicos e dos gastos à vista, pelo identificador, numa leitura só da árvore.
    @MainActor private func linhas(_ app: XCUIApplication) throws -> [String: CGFloat] {
        let tela = app.frame
        var altos: [String: CGFloat] = [:]
        func ler(_ peca: any XCUIElementSnapshot) {
            let id = peca.identifier
            if id.contains("DoRelatorio"), peca.frame.intersects(tela) { altos[id] = peca.frame.minY }
            peca.children.forEach(ler)
        }
        ler(try app.snapshot())
        return altos
    }

    /// Lê a condição até ela valer, por 20 s: na VM, a tela assenta depois.
    @MainActor private func vale(_ condicao: () -> Bool) -> Bool {
        let limite = Date.now.addingTimeInterval(20)
        while !condicao() { if Date.now > limite { return false }; usleep(200_000) }
        return true
    }
}

extension XCTestCase {
    /// Toca na lupa do Relatório e espera o campo com o teclado, sem tocar nele. O laudo e as auditorias também abrem a busca por aqui.
    /// O toque se repete só até a lupa virar o X: daí em diante, outro toque fecharia a busca e esconderia um campo que não veio.
    @MainActor func abrirABusca(_ app: XCUIApplication) -> XCUIElement {
        let lupa = app.buttons["buscarNoRelatorio"], campo = app.textFields["campoDaBusca"]
        XCTAssertTrue(lupa.waitForExistence(timeout: 30), "a lupa na barra")
        XCTAssertEqual(lupa.label, "Buscar gasto ou tópico")
        let fechar = app.buttons.matching(NSPredicate(format: "identifier == 'buscarNoRelatorio' AND label == 'Fechar a busca'")).firstMatch
        tocar(app, lupa.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)), ate: fechar, "a lupa vira o X",
              cena: "a busca do Relatório")
        XCTAssertTrue(campo.waitForExistence(timeout: 30), "o campo")
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 30), "a lupa põe o teclado, sem tocar no campo")
        return campo
    }
}

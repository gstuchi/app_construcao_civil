import XCTest

/* As auditorias de acessibilidade dos Gráficos (2a, tarefa 8, e o gasto por mês, do 2b), na máquina da
   AuditoriaDaAnaliseUITests (`AuditoriaDeTela`), no job dela (`auditoria-etapa4`), como manda a condição 3 do plano do
   marco 2. As da evolução (2c) rodam no auditoria-etapa4-b e no auditoria-etapa4-c (AuditoriaDaEvolucao.swift), com a
   máquina de bloco daqui, o `auditarOBloco`. O contraste é auditado com superfícies sólidas, como no resto do app; a
   leitura sobre o vidro de verdade é o laudo (LeituraDosGraficos.swift). */
extension AuditoriaDaAnaliseUITests {
    /// Escolhe a Estrutura (o 2º pedaço) pelo toque no anel e espera o "Ver gastos". Com Reduzir movimento, o anel abre
    /// pronto, sem a entrada.
    @MainActor private func escolherAEstrutura(_ app: XCUIApplication) {
        let anel = app.elemento("anelDosGraficos")
        tocar(app, pontoDoAnel(anel, grau: meioDaCor(1, coresAoLongoDoAnel(anel, app: app)), raio: 100),
              ate: app.buttons["verGastos"], "o toque escolhe a Estrutura", cena: "auditoria dos Gráficos")
    }

    /// Os Gráficos na maior letra, com a Casa Alphaville (14 tópicos): o alto, com a contagem embaixo do cabeçalho e o anel
    /// sem o meio; a leitura da Estrutura escolhida, embaixo do anel, com o "Ver gastos ›" de 72 pt; e a lista em três linhas
    /// por tópico, em 4 paradas. Também com "Aumentar contraste" e com "Reduzir transparência".
    ///
    /// Nesta letra, as paradas não chegam ao fim da lista, e a auditoria não mede o que a rolagem deixa na tela: ela troca o
    /// tamanho da letra enquanto mede, nos menores o conteúdo fica mais curto que a rolagem, e a tela salta (como na obra,
    /// AuditoriaUITests.swift). Medido em 10/12 nos dois iOS (2b): a 1ª parada deixa o "a vencer" a ~2.380 pt do alto da
    /// tela; depois de cada auditoria com a tela rolada ele está a 2.867 pt, de onde quer que os deslizes o tivessem
    /// deixado, e os dois deslizes seguintes o levam a ~1.500. Com a frase trazida para a faixa antes da auditoria, a letra
    /// fixa e o texto cortado nela passaram nas três opções; na letra padrão, os dois reprovam
    /// (`testGraficosNaLetraPadrao`). O fim da lista é auditado na letra padrão, e o laudo mede a leitura dele na maior
    /// (LeituraDosGraficos.swift).
    @MainActor func testGraficosNoMaiorTamanho() throws {
        for opcao in [[], ["-custta.aumentarContraste", "YES"], solido] {
            let app = abrirApp(conta: "senha", dados: "analise", abrir: "graficos:v1", argumentos: maiorLetra + parado + opcao)
            XCTAssertTrue(app.elemento("anelDosGraficos").waitForExistence(timeout: 10))
            try auditar(app, tiposDeAuditoria)
            escolherAEstrutura(app)
            try auditar(app, tiposDeAuditoria)
            for _ in 0..<4 {
                rolar(app)
                try auditar(app, tiposDeAuditoria)
            }
            app.terminate()
        }
    }

    /// Os Gráficos na letra padrão, onde o anel tem o meio (na letra de acessibilidade ele some, e a leitura vem embaixo): o
    /// alto, com o total no meio; a Estrutura escolhida, com o nome, o valor e o "% da obra" num elemento só e o "Ver gastos ›"
    /// de 44 pt; e o fim da lista, com o "a vencer" na faixa (e o gasto por mês, que cabe na mesma tela). O valor solto no meio
    /// dava "Label not human-readable".
    @MainActor func testGraficosNaLetraPadrao() throws {
        let app = abrirApp(conta: "senha", dados: "analise", abrir: "graficos:v1", argumentos: parado)
        XCTAssertTrue(app.elemento("anelDosGraficos").waitForExistence(timeout: 10))
        try auditar(app, tiposDeAuditoria)
        escolherAEstrutura(app)
        try auditar(app, tiposDeAuditoria)
        rolarAteOAVencer(app)
        try auditar(app, tiposDeAuditoria)
        app.terminate()
    }

    /// Os Gráficos com superfícies sólidas, no escuro e no claro: o alto, a Estrutura escolhida com o "Ver gastos ›" na pílula
    /// verde, e a lista até o "Inclui R$ … a vencer." em âmbar.
    @MainActor func testContrasteDosGraficosNosDoisTemas() throws {
        for tema in temas {
            let app = abrirApp(conta: "senha", dados: "analise", abrir: "graficos:v1",
                               argumentos: ["-custta.tema", tema] + solido + parado)
            XCTAssertTrue(app.elemento("anelDosGraficos").waitForExistence(timeout: 10))
            try auditar(app, [.contrast])
            escolherAEstrutura(app)
            try auditar(app, [.contrast])
            // Uma parada: os dois passos de antes paravam os dois no fim da tela, que era o da lista.
            rolarAteOAVencer(app)
            try auditar(app, [.contrast])
            app.terminate()
        }
    }

    /// A obra sem gastos (a Casa Cotia, a2): a frase e a dica no lugar do anel, na maior letra e, com superfícies sólidas,
    /// nos dois temas.
    @MainActor func testGraficosSemGastos() throws {
        let cenas = [(maiorLetra + parado, tiposDeAuditoria)]
            + temas.map { (["-custta.tema", $0] + solido + parado, XCUIAccessibilityAuditType.contrast) }
        for (argumentos, tipos) in cenas {
            let app = abrirApp(conta: "senha", dados: "analise", abrir: "graficos:a2", argumentos: argumentos)
            XCTAssertTrue(app.elemento("vazioDosGraficos").waitForExistence(timeout: 10))
            try auditar(app, tipos)
            app.terminate()
        }
    }

    /// O gasto por mês na maior letra, na Casa Morumbi (a7), que tem o aviso dos 24 meses; também com "Aumentar contraste" e
    /// com "Reduzir transparência". No deslize, a auditoria não mede o bloco (acima): a tela fica parada por argumento, em
    /// duas posições, porque nesta letra o bloco é mais alto que a tela.
    /// - O alto do bloco, pelo gancho do laudo (`-custta.blocoNoAlto`): o cabeçalho, a leitura e o gráfico inteiros na faixa,
    ///   e o começo do aviso.
    /// - O fim da tela, pela rolagem fixa (`-custta.rolagem 99999`): o aviso e os números.
    /// - A legenda, que só aparece com parcela a vencer, e a Casa Morumbi não tem: o fim da tela da Casa Alphaville (v1).
    ///
    /// Medido em 10/12 nos dois iOS, com letra fixa e texto cortado postos de propósito: o alto pega a leitura e o aviso, e o
    /// fim, o aviso e os rótulos dos números; no deslize, os quatro passavam.
    @MainActor func testGastoPorMesNoMaiorTamanho() throws {
        let fim = ["-custta.rolagem", "99999"]
        let posicoes = [("o alto do bloco", ["-custta.blocoNoAlto", "gastoPorMes"],
                         ["cabecalhoDoGastoPorMes", "leituraDoGastoPorMes", "gastoPorMes"]),
                        ("o fim da tela", fim, ["avisoDos24MesesDoGastoPorMes", "numerosDoGastoPorMes"])]
        // A opção vai no nome da cena: numa queda na CI, o log diz qual das 3 passadas caiu.
        let opcoes = [("", [String]()), (" com Aumentar contraste", ["-custta.aumentarContraste", "YES"]),
                      (" com Reduzir transparência", solido)]
        for (nome, opcao) in opcoes {
            for (cena, posicao, pecas) in posicoes {
                try auditarOBloco("gasto por mês", "maior letra\(nome), \(cena)", maiorLetra + opcao + posicao, pecas: pecas,
                                  tiposDeAuditoria)
            }
        }
        try auditarOBloco("gasto por mês", "maior letra, a legenda", maiorLetra + fim, obra: "v1",
                          pecas: ["legendaDoGastoPorMes", "numerosDoGastoPorMes"], tiposDeAuditoria)
    }

    /// O gasto por mês na letra padrão, na Casa Morumbi: o bloco inteiro cabe no fim da tela, com o aviso dos 24 meses. E o
    /// contraste dele com superfícies sólidas, no escuro e no claro, com o aviso em âmbar. A legenda, que só aparece com
    /// parcela a vencer, e a Casa Morumbi não tem: o fim da tela da Casa Alphaville (v1), na letra padrão e no contraste dos
    /// dois temas, com o quadrado cinza e o hachurado do a vencer.
    @MainActor func testGastoPorMesNaLetraPadrao() throws {
        let fim = ["-custta.rolagem", "99999"]
        let pecas = ["cabecalhoDoGastoPorMes", "leituraDoGastoPorMes", "gastoPorMes", "avisoDos24MesesDoGastoPorMes",
                     "numerosDoGastoPorMes"]
        try auditarOBloco("gasto por mês", "letra padrão", fim, pecas: pecas, tiposDeAuditoria)
        for tema in temas {
            try auditarOBloco("gasto por mês", "contraste no \(tema)", ["-custta.tema", tema] + solido + fim, pecas: pecas,
                              [.contrast])
        }
        let legenda = ["legendaDoGastoPorMes", "numerosDoGastoPorMes"]
        try auditarOBloco("gasto por mês", "letra padrão, a legenda", fim, obra: "v1", pecas: legenda, tiposDeAuditoria)
        for tema in temas {
            try auditarOBloco("gasto por mês", "contraste no \(tema), a legenda", ["-custta.tema", tema] + solido + fim,
                              obra: "v1", pecas: legenda, [.contrast])
        }
    }
}

extension AuditoriaDeTela {
    /// Abre os Gráficos (ou a `tela` pedida) da obra (a Casa Morumbi dos dados da análise, se não vierem outros) com a tela parada na
    /// posição dos argumentos, ou onde os `toques` a deixam, espera as peças pedidas do bloco assentarem inteiras na faixa, audita e
    /// confere que elas ficaram onde estavam: a tela que salta durante a auditoria não foi medida. O nome do bloco ("gasto por mês",
    /// "evolução", "Relatório") vai no log e nas falhas; o `soEm` é o do `auditar`. Mora no protocolo porque serve às três classes: o gasto por mês, aqui; a
    /// evolução, no OutrasAuditoriasDaAnaliseUITests; e o Relatório, no AuditoriasDoRelatorioUITests.
    @MainActor func auditarOBloco(_ bloco: String, _ cena: String, _ argumentos: [String], tela: String = "graficos",
                                  dados: String = "analise", obra: String = "a7", pecas: [String],
                                  _ tipos: XCUIAccessibilityAuditType, soEm: String? = nil,
                                  toques: (@MainActor (XCUIApplication) -> Void)? = nil) throws {
        let app = abrirApp(conta: "senha", dados: dados, abrir: "\(tela):\(obra)", argumentos: parado + argumentos)
        defer { app.terminate() }
        toques?(app)
        let elementos = pecas.map { app.elemento($0) }
        XCTAssertTrue(elementos[0].waitForExistence(timeout: 30), "\(bloco), \(cena): \(pecas[0])")
        // A posição chega depois do primeiro layout, e a tela assenta: as peças paradas em duas leituras seguidas.
        Thread.sleep(forTimeInterval: 2)
        var antes = elementos.map(\.frame)
        for _ in 0..<20 {
            Thread.sleep(forTimeInterval: 0.5)
            let agora = elementos.map(\.frame)
            let parou = agora == antes
            antes = agora
            if parou { break }
        }
        // Para ler na CI, que não guarda o resultado dos testes: onde cada peça ficou.
        let lugares = zip(pecas, antes).map { "\($0) de \($1.minY) a \($1.maxY)" }.joined(separator: ", ")
        // Nas cenas de contraste, as peças ficam inteiras também na faixa que ele cobra, mais estreita que a do `naFaixa`.
        let contraste = tipos.contains(.contrast)
        let faixa = app.faixaDoContraste(borda: borda)
        let (topoDoContraste, fundoDoContraste) = (faixa.lowerBound, faixa.upperBound)
        Swift.print("auditoria | \(bloco), \(cena) | \(lugares), faixa de \(app.topoDaFaixa) a \(app.peDaFaixa)"
                    + (contraste ? ", contraste de \(topoDoContraste) a \(fundoDoContraste)" : ""))
        for (peca, elemento) in zip(pecas, elementos) {
            XCTAssertTrue(app.naFaixa(elemento), "\(bloco), \(cena): \(peca) inteiro na faixa da auditoria")
            if contraste {
                XCTAssertTrue(elemento.frame.minY >= topoDoContraste && elemento.frame.maxY <= fundoDoContraste,
                              "\(bloco), \(cena): \(peca) inteiro na faixa do contraste, "
                                + "de \(topoDoContraste) a \(fundoDoContraste)")
            }
        }
        try auditar(app, tipos, soEm: soEm)
        for (peca, (elemento, quadro)) in zip(pecas, zip(elementos, antes)) {
            XCTAssertEqual(elemento.frame.minY, quadro.minY, accuracy: 0.5,
                           "\(bloco), \(cena): \(peca) no mesmo lugar depois da auditoria")
        }
    }
}

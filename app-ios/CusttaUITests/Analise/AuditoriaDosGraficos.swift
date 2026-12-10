import XCTest

/* As auditorias de acessibilidade dos Gráficos (2a, tarefa 8), na máquina da AuditoriaDaAnaliseUITests (`AuditoriaDeTela`),
   no job dela (`auditoria-etapa4`), como manda a condição 3 do plano do marco 2. O contraste é auditado com superfícies
   sólidas, como no resto do app; a leitura sobre o vidro de verdade é o laudo (LeituraDosGraficos.swift). */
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
}

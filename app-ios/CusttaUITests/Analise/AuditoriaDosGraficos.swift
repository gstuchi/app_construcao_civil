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
    /// por tópico, rolada até o "a vencer". Também com "Aumentar contraste" e com "Reduzir transparência".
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
    /// de 44 pt; e a lista, rolada. O valor solto no meio dava "Label not human-readable".
    @MainActor func testGraficosNaLetraPadrao() throws {
        let app = abrirApp(conta: "senha", dados: "analise", abrir: "graficos:v1", argumentos: parado)
        XCTAssertTrue(app.elemento("anelDosGraficos").waitForExistence(timeout: 10))
        try auditar(app, tiposDeAuditoria)
        escolherAEstrutura(app)
        try auditar(app, tiposDeAuditoria)
        rolar(app)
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
            for _ in 0..<2 {
                rolar(app)
                try auditar(app, [.contrast])
            }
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

import XCTest
import notify

/* A tela dos Gráficos (2a, tarefa 7; mockup, parte1.js:343-354): o título "Gráficos" solto, a cápsula com o nome da obra e
   o bloco "Gastos por tópico", com quantos tópicos no cabeçalho, nos estados do mockup (parte1-est-*): 1 gasto, 1 tópico
   só, tópico pequeno e sem gastos. A obra apagada em outro aparelho tira a tela e a obra do caminho, de volta a Obras. */
extension AnaliseUITests {
    /// O título solto, a cápsula 4 pt abaixo dele (.subtit-w, parte1.css:144) e o bloco 16 pt abaixo dela, com o
    /// cabeçalho 16 pt para dentro (o recuo do bloco): "Gastos por tópico" e, à direita, quantos tópicos.
    @MainActor func testGraficosComOTituloAObraEOBlocoDosTopicos() {
        continueAfterFailure = false
        let app = abrirApp(conta: "senha", dados: "analise", abrir: "graficos:v1", argumentos: ["-custta.reduzirMovimento", "YES"])
        defer { app.terminate() }
        let titulo = app.elemento("tituloDosGraficos"), obra = app.elemento("obraDaAnalise")
        let cabecalho = app.elemento("cabecalhoDoAnel")
        XCTAssertTrue(cabecalho.waitForExistence(timeout: 30), "o bloco dos tópicos")
        XCTAssertEqual(titulo.label, "Gráficos")
        XCTAssertEqual(obra.label, "Casa Alphaville")
        XCTAssertEqual(cabecalho.label, "Gastos por tópico, 14 tópicos")
        let barra = app.navigationBars["Gráficos"], anel = app.elemento("anelDosGraficos")
        XCTAssertEqual(titulo.frame.minY - barra.frame.maxY, 4, accuracy: 1.5, "o título 4 pt abaixo da barra")
        XCTAssertEqual(titulo.frame.minX, 16, accuracy: 1, "o título solto na borda de 16 pt")
        XCTAssertEqual(obra.frame.minY - titulo.frame.maxY, 4, accuracy: 1.5, "a cápsula 4 pt abaixo do título")
        XCTAssertEqual(obra.frame.height, 28, accuracy: 1, "a cápsula baixa do .subtit: 28 pt numa linha")
        XCTAssertEqual(cabecalho.frame.minY - obra.frame.maxY, 32, accuracy: 1.5, "o bloco 16 pt abaixo da cápsula")
        XCTAssertTrue(anel.exists, "o anel")
        // A placa do anel 4 pt abaixo do cabeçalho: a caixa, 8 pt para dentro dela, fica a 12 (os 8 e os 4 do mockup).
        XCTAssertEqual(anel.frame.minY - cabecalho.frame.maxY, 4, accuracy: 1, "o anel 12 pt abaixo do cabeçalho")
        XCTAssertEqual(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'linhaDoAnel-'")).count, 14, "a lista")
    }

    /// Sem gastos (a Casa Cotia): o bloco com o trilho vazio e a frase do site, sem a contagem, o anel e a lista.
    @MainActor func testGraficosSemGastosComOTrilhoVazio() {
        continueAfterFailure = false
        let app = abrirApp(conta: "senha", dados: "analise", abrir: "graficos:a2", argumentos: ["-custta.reduzirMovimento", "YES"])
        defer { app.terminate() }
        let vazio = app.elemento("vazioDosGraficos")
        XCTAssertTrue(vazio.waitForExistence(timeout: 30), "o vazio")
        XCTAssertEqual(vazio.label, "Sem gastos ainda. Lance o primeiro gasto no + e os gráficos aparecem aqui.")
        XCTAssertEqual(app.elemento("obraDaAnalise").label, "Casa Cotia")
        XCTAssertEqual(app.elemento("cabecalhoDoAnel").label, "Gastos por tópico", "sem a contagem")
        XCTAssertFalse(app.elemento("anelDosGraficos").exists, "sem o anel")
        XCTAssertEqual(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'linhaDoAnel-'")).count, 0, "sem a lista")
    }

    /// Os estados com gastos: 1 gasto (o Terreno Granja), 1 tópico só (o Galpão Jundiaí, tudo em Estrutura) e tópicos
    /// pequenos (a Casa Granja Viana, com o fixo "Outros" e Extras abaixo de 1%).
    @MainActor func testGraficosDeUmGastoDeUmTopicoEComTopicoPequeno() {
        for (gancho, contagem, linhas) in [("a3", "1 tópico", ["Terreno, 100%, R$\u{00A0}120.000,00"]),
                                            ("a5", "1 tópico", ["Estrutura, 100%, R$\u{00A0}206.101,40"]),
                                            ("a6", "5 tópicos", ["Terreno, 78%, R$\u{00A0}300.000,00",
                                                                 "Fundação, 17%, R$\u{00A0}64.200,00",
                                                                 "Documentação, 5%, R$\u{00A0}18.500,00",
                                                                 "Outros, menos de 1%, R$\u{00A0}950,00",
                                                                 "Extras, menos de 1%, R$\u{00A0}180,00"])] {
            let app = abrirApp(conta: "senha", dados: "analise", abrir: "graficos:\(gancho)",
                               argumentos: ["-custta.reduzirMovimento", "YES"])
            let cabecalho = app.elemento("cabecalhoDoAnel")
            XCTAssertTrue(cabecalho.waitForExistence(timeout: 30), "\(gancho): o bloco")
            XCTAssertEqual(cabecalho.label, "Gastos por tópico, \(contagem)", gancho)
            XCTAssertTrue(app.elemento("anelDosGraficos").exists, "\(gancho): o anel")
            let achadas = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'linhaDoAnel-'"))
            XCTAssertEqual((0..<achadas.count).map { achadas.element(boundBy: $0).label }, linhas, gancho)
            app.terminate()
        }
    }

    /// A obra apagada em outro aparelho com os Gráficos abertos: a tela e a obra saem do caminho, e volta a lista de Obras.
    @MainActor func testGraficosVoltamParaObrasQuandoOutroAparelhoApagaAObra() {
        let app = abrirApp(conta: "senha", dados: "vitrine", abrir: "graficos:v1", argumentos: ["-custta.reduzirMovimento", "YES"],
                           extra: ["CUSTTA_APAGAR_REMOTO": "v1@0"])
        defer { app.terminate() }
        XCTAssertTrue(app.elemento("anelDosGraficos").waitForExistence(timeout: 30), "os Gráficos")
        notify_post("br.com.custta.falso.apagarRemoto")
        XCTAssertTrue(app.elemento("tituloDosGraficos").waitForNonExistence(timeout: 10), "os Gráficos saíram")
        XCTAssertTrue(app.elemento("obra-v2").waitForExistence(timeout: 5), "de volta à lista de Obras")
        XCTAssertFalse(app.elemento("tituloDaObra").exists, "sem a obra apagada no caminho")
        XCTAssertFalse(app.elemento("obra-v1").exists)
    }
}

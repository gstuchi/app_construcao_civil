import XCTest

/* A leitura dos estados do "Vale a pena?" (etapa 4), na máquina da OutrasLeiturasDaAnaliseUITests (`LaudoDeLeitura`),
   no job dela (laudo-etapa4-d). Saiu do LeituraDaAnaliseUITests sem mudar, com a função de apoio que só ela usa; as
   cenas (`cena`) são as do CenaDoValeAPena.swift. */
extension OutrasLeiturasDaAnaliseUITests {
    /// Os estados do site, no escuro: sem obra elegível, sem preço (o Sobrado Granja Viana não tem venda estimada) e a obra
    /// com menos de 1 mês (o Sobrado Vila Nova: o veredito sem taxa, com a frase do site); e o alto com "Aumentar contraste".
    @MainActor func testLeituraDosEstadosDoValeAPena() {
        let escuro = ["-custta.tema", "escuro"] + piorMomento
        cobrar([
            cena("sem obra", escuro, dados: "vazio", assunto: ["simSemObra", "simNota"]),
            cena("sem preço", escuro, assunto: ["simSemPreco"]) { app in Self.escolherObra(app, "Sobrado Granja Viana") },
            cena("obra com menos de 1 mês", escuro, rolagem: Self.rolagemDoVeredito, assunto: ["simVeredito"]) { app in
                Self.escolherObra(app, "Sobrado Vila Nova")
            },
            cena("com Aumentar contraste", escuro + ["-custta.aumentarContraste", "YES"], assunto: ["simObra", "simPreco", "simNota"]),
        ])
    }

    /// Escolhe uma obra na lista "Obra" e espera a lista fechar.
    @MainActor private static func escolherObra(_ app: XCUIApplication, _ nome: String) {
        app.buttons["simObra"].tap()
        let obra = app.buttons[nome].firstMatch
        XCTAssertTrue(obra.waitForExistence(timeout: 10), "a obra \(nome) na lista")
        obra.tap()
        XCTAssertTrue(app.buttons["simObra"].waitForExistence(timeout: 10))
    }
}

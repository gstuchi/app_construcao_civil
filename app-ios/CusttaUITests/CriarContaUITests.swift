import XCTest

final class CriarContaUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    @MainActor private func abrirCriarConta() -> XCUIApplication {
        let app = abrirApp()
        let link = app.buttons["irParaCriarConta"]
        XCTAssertTrue(link.waitForExistence(timeout: 10))
        link.tap()
        XCTAssertTrue(app.textFields["nome"].waitForExistence(timeout: 5))
        return app
    }

    @MainActor func testChecklistDaSenhaAcompanhaADigitacao() {
        let app = abrirCriarConta()
        // Com os botões de 52 pt do mockup, o checklist começa abaixo da dobra. O `rolarAte` confere e arrasta de novo: no run
        // 47301605952 (#151), o `swipeUp` que estava aqui se perdeu no gate de gestos do SpringBoard, e a tela não rolou.
        let tamanho = app.staticTexts["8 caracteres ou mais: falta"]
        app.rolarAte(tamanho)
        XCTAssertTrue(tamanho.waitForExistence(timeout: 5))
        app.digitar("Casa2026x", em: "senhaCadastro", seguro: true)
        XCTAssertTrue(app.staticTexts["8 caracteres ou mais: ok"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Um número: ok"].exists)
    }

    @MainActor func testValidacaoNaOrdemDoSiteECriacao() {
        let app = abrirCriarConta()
        app.buttons["criarConta"].tap()
        XCTAssertEqual(app.staticTexts["mensagemCadastro"].label, "Digite seu nome.")
        app.digitar("Giovani", em: "nome")
        app.digitar("novo@exemplo.com", em: "emailCadastro")
        app.digitar("Casa2026x", em: "senhaCadastro", seguro: true)
        app.digitar("Outra2026x", em: "confirmacao", seguro: true)
        app.buttons["criarConta"].tap()
        XCTAssertEqual(app.staticTexts["mensagemCadastro"].label, "As senhas não são iguais.")
        let confirmacao = app.secureTextFields["confirmacao"]
        confirmacao.tap()
        app.recusarSenhaForte()
        // Apaga e espera o campo vazio antes de digitar: no meio do apagar, o campo pode mostrar os 9 "•" de "Casa2026x"
        // ("Outra2026x" com um apagar), e a espera por eles voltaria antes da hora.
        confirmacao.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 10))
        confirmacao.esperarTexto("")
        confirmacao.typeText("Casa2026x")
        confirmacao.esperarTexto("Casa2026x", seguro: true)
        app.buttons["criarConta"].tap()
        XCTAssertEqual(app.staticTexts["mensagemCadastro"].label, "Conte como conheceu o Custta.")
        app.buttons["origem"].tap()
        app.buttons["Pesquisa no Google"].tap()
        app.buttons["criarConta"].tap()
        XCTAssertTrue(app.elemento("avisoEmail").waitForExistence(timeout: 10), "conta nova entra no app com o aviso de e-mail")
    }
}

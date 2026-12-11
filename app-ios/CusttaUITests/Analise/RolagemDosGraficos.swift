import XCTest

/* A rolagem das auditorias dos Gráficos (2b, tarefa 3). Com o gasto por mês embaixo do anel, a lista deixou de ser o fim
   da tela. Antes de auditar o fim da lista, a auditoria confere que o "Inclui R$ … a vencer.", o último texto do bloco do
   anel, está inteiro na faixa: abaixo da barra de navegação e 10 pt acima da cápsula de abas. É a folga da cápsula do
   `conferirAssunto` do laudo, sem a borda de 140 pt, que é do print dele e também do filtro de contraste do `auditar`:
   as cenas de contraste do gasto por mês conferem também a faixa do contraste (AuditoriaDosGraficos.swift). A classe da
   auditoria não adota o laudo (`LaudoDeLeitura`), e a conferência fica aqui. */

extension XCUIApplication {
    /// O elemento inteiro entre a barra de navegação e 10 pt acima da cápsula de abas.
    @MainActor func naFaixa(_ elemento: XCUIElement) -> Bool {
        guard elemento.exists else { return false }
        let quadro = elemento.frame
        return quadro.minY >= topoDaFaixa && quadro.maxY <= peDaFaixa
    }

    /// O pé da barra de navegação: o que fica acima está sob ela.
    @MainActor var topoDaFaixa: CGFloat {
        let barra = navigationBars.firstMatch
        return barra.exists ? barra.frame.maxY : 0
    }

    /// 10 pt acima da cápsula de abas, ou o pé da tela sem ela.
    @MainActor var peDaFaixa: CGFloat {
        let capsula = buttons["aba-obras"]
        return capsula.exists ? capsula.frame.minY - 10 : frame.height
    }
}

extension AuditoriaDaAnaliseUITests {
    /// Rola até o "a vencer" entrar na faixa, com os deslizes do `rolar`, e confere que ele chegou, antes da auditoria. É
    /// da letra padrão: nela, um `rolar` basta, e a tela para no fim, com o fim da lista e o gasto por mês inteiro à vista (a
    /// frase a 297 pt do alto, no 18 Pro). As 4 vezes cobrem o deslize que a VM do iOS 26 perde. Quando a evolução entrar
    /// entre os dois blocos (2c), os deslizes passam da frase, a conferência reprova, e a rolagem precisa parar nela.
    @MainActor func rolarAteOAVencer(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let fim = app.elemento("aVencerDoAnel")
        var vezes = 0
        for _ in 0..<4 {
            if app.naFaixa(fim) { break }
            rolar(app)
            vezes += 1
        }
        // Para ler na CI, que não guarda o resultado dos testes: onde a frase ficou e em quantas rolagens.
        Swift.print("rolagem | lista | o \"a vencer\" de \(fim.exists ? "\(fim.frame.minY) a \(fim.frame.maxY)" : "sem elemento"), "
                    + "\(vezes) rolagem(ns), faixa de \(app.topoDaFaixa) a \(app.peDaFaixa)")
        XCTAssertTrue(app.naFaixa(fim), "a lista até o \"a vencer\", na faixa da auditoria", file: file, line: line)
    }
}

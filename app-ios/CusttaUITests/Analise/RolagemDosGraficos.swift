import XCTest

/* A rolagem das auditorias dos Gráficos (2b, tarefa 3; 2c, tarefa 4). Com a evolução e o gasto por mês embaixo do anel,
   a lista deixou de ser o fim da tela. Antes de auditar o fim da lista, a auditoria traz o "Inclui R$ … a vencer.", o
   último texto do bloco do anel, para perto do pé da faixa do contraste e confere que ele está inteiro nas duas faixas:
   - a da auditoria, abaixo da barra de navegação e 10 pt acima da cápsula de abas. É a folga da cápsula do
     `conferirAssunto` do laudo, sem a borda de 140 pt, que é do print dele;
   - a do contraste, que o `auditar` cobra: o achado de fora dela sai calado (`faixaDoContraste`).
   A classe da auditoria não adota o laudo (`LaudoDeLeitura`), e a conferência fica aqui. */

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

    /// A faixa que o contraste do `auditar` cobra: de max(barra, borda) a min(cápsula, tela − borda); o achado de fora dela
    /// sai calado (de 140 a 734 pt no 18 Pro). A conta é a do `topoDoConteudo` e a do `fundoDaTela` do `auditar`
    /// (AuditoriaUITests.swift), sem a folha: se ela mudar lá, muda aqui.
    @MainActor func faixaDoContraste(borda: CGFloat) -> ClosedRange<CGFloat> {
        let abas = (abasDaCapsula + [buttons["botaoMais"]]).filter(\.exists).map(\.frame)
        let fundo = abas.isEmpty ? frame.maxY : min(abas.map(\.minY).min()!, frame.maxY - borda)
        let barra = navigationBars.firstMatch
        let topo = barra.exists ? max(barra.frame.maxY, borda) : 0
        return topo...max(topo, fundo)
    }

    /// Arrasta a tela `distancia` pt para cima (o conteúdo sobe; negativa, desce) pela margem direita, a 8 pt da borda, fora
    /// dos blocos: o arrasto que a VM perde vira toque, e ali ele não acerta a lista nem o anel. O dedo começa longe do pé
    /// (da cápsula de abas), anda no máximo o que cabe entre a barra e o pé, e para antes de soltar: sem inércia, a tela anda
    /// o que o dedo andou.
    @MainActor func arrastarPelaMargem(_ distancia: CGFloat) {
        let (alto, baixo) = (topoDaFaixa + 40, peDaFaixa - 80)
        let passo = min(abs(distancia), max(0, baixo - alto))
        let (de, ate) = distancia > 0 ? (baixo, baixo - passo) : (alto, alto + passo)
        let origem = coordinate(withNormalizedOffset: .zero), x = frame.width - 8
        origem.withOffset(CGVector(dx: x, dy: de))
            .press(forDuration: 0.1, thenDragTo: origem.withOffset(CGVector(dx: x, dy: ate)), withVelocity: .slow,
                   thenHoldForDuration: 0.3)
    }
}

extension AuditoriaDaAnaliseUITests {
    /// Traz o "a vencer" para 20 pt acima do pé da faixa do contraste, arrastando pela margem o que falta, e confere que ele
    /// chegou inteiro às duas faixas, antes da auditoria. É da letra padrão. Com a evolução entre o anel e o gasto por mês
    /// (2c), a tela tem mais o que rolar, e os deslizes de antes (o `rolar`) passavam da frase. Com ela no pé da faixa, o fim
    /// da lista fica acima, à vista. Os 4 arrastos cobrem o que a VM do iOS 26 perde, e os 10 pt de folga, o que o
    /// arrasto perde no começo, antes de a rolagem pegar.
    @MainActor func rolarAteOAVencer(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let fim = app.elemento("aVencerDoAnel")
        let contraste = app.faixaDoContraste(borda: borda)
        let alvo = contraste.upperBound - 20
        var vezes = 0
        for _ in 0..<4 {
            guard fim.exists, abs(fim.frame.maxY - alvo) > 10 else { break }
            app.arrastarPelaMargem(fim.frame.maxY - alvo)
            vezes += 1
        }
        let quadro = fim.exists ? fim.frame : .null
        // Para ler na CI, que não guarda o resultado dos testes: onde a frase ficou e em quantos arrastos.
        Swift.print("rolagem | lista | o \"a vencer\" de \(fim.exists ? "\(quadro.minY) a \(quadro.maxY)" : "sem elemento"), "
                    + "\(vezes) arrasto(s), faixa de \(app.topoDaFaixa) a \(app.peDaFaixa), contraste de \(contraste.lowerBound) a "
                    + "\(contraste.upperBound)")
        XCTAssertTrue(app.naFaixa(fim), "a lista até o \"a vencer\", na faixa da auditoria", file: file, line: line)
        XCTAssertTrue(fim.exists && contraste.contains(quadro.minY) && contraste.contains(quadro.maxY),
                      "o \"a vencer\" inteiro na faixa do contraste", file: file, line: line)
    }
}

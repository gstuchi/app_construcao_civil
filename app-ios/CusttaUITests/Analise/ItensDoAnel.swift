import XCTest

/* O anel dos Gráficos para o VoiceOver (2a, tarefa 7; spec "VoiceOver", `:392-394`): um contêiner com o resumo no rótulo e
   um item por pedaço, na ordem da lista e antes do meio, cada um no quadro do pedaço; os de um tópico são botões (o toque
   duplo abre a folha do tópico), e o "Outros" diz quantos tópicos junta. O XCUITest não dispara o toque duplo do VoiceOver
   (o tap dele é um toque de verdade, que o anel recebe): a ação fica com a guarda Node e o traço de botão. */
extension AnaliseUITests {
    @MainActor func testAnelEUmaListaDeItensComOResumoNoConteiner() throws {
        continueAfterFailure = false
        let app = abrirApp(conta: "senha", dados: "analise", abrir: "graficos:v1", argumentos: ["-custta.reduzirMovimento", "YES"])
        defer { app.terminate() }
        let anel = app.elemento("anelDosGraficos")
        XCTAssertTrue(anel.waitForExistence(timeout: 30), "o anel")
        XCTAssertTrue(anel.label.hasPrefix("Gasto por tópico: R$\u{00A0}842.317,"), anel.label)
        XCTAssertTrue(anel.label.hasSuffix(" em 14 tópicos; o maior é Terreno, 38%"), anel.label)
        // Os itens, na ordem da lista e antes do meio, na ordem da árvore, que é a do VoiceOver: a prioridade do SwiftUI
        // muda a ordem que o XCUITest vê (sem ela, a ordem é a da posição na tela, com o "Outros" primeiro).
        let arvore = try preOrdem(anel.snapshot()).dropFirst().map { $0.identifier.isEmpty ? $0.label : $0.identifier }
        XCTAssertEqual(arvore.filter { $0.hasPrefix("pedacoDoAnel-") }, (0..<7).map { "pedacoDoAnel-\($0)" },
                       "os itens na ordem da lista: \(arvore)")
        XCTAssertLessThan(arvore.firstIndex(of: "pedacoDoAnel-6") ?? .max, arvore.firstIndex(of: "total gasto") ?? .min,
                          "os itens antes do meio: \(arvore)")
        let itens = (0..<7).map { anel.descendants(matching: .any)["pedacoDoAnel-\($0)"] }
        XCTAssertEqual(itens.map { String($0.label.split(separator: ",")[0]) },
                       ["Terreno", "Estrutura", "Cerâmica", "Mão de obra", "Fundação", "Telhado", "Outros · 8 tópicos"])
        XCTAssertTrue(itens[0].label.hasPrefix("Terreno, 38%, R$\u{00A0}319.847,85"), itens[0].label)
        XCTAssertEqual(itens.map { $0.elementType == .button }, Array(repeating: true, count: 6) + [false],
                       "os de um tópico são botões; o Outros, não")
        // Cada item no quadro do pedaço: o meio do traço dele dentro, e o quadro bem menor que a caixa do anel.
        let cores = coresAoLongoDoAnel(anel, app: app), lado = anel.frame.height - 16
        for (i, item) in itens.enumerated() {
            let meio = pontoDoAnel(anel, grau: meioDaCor(i, cores), raio: 100).screenPoint
            XCTAssertTrue(item.frame.contains(meio), "o item \(i) em volta do meio do traço: \(item.frame), \(meio)")
            XCTAssertLessThan(item.frame.width * item.frame.height, 0.6 * lado * lado, "o quadro do item \(i), e não o anel")
        }
        // O quadro é o do traço, na caixa do anel, e não na da placa: o Terreno começa às 12 h, na borda de fora do traço
        // (o raio 100 e meia espessura, 14).
        XCTAssertEqual(itens[0].frame.minY, pontoDoAnel(anel, grau: 0, raio: 114).screenPoint.y, accuracy: 3,
                       "o alto do Terreno na borda de fora do traço")
    }
}

/// Os nós de uma foto da árvore de acessibilidade, em pré-ordem: a ordem em que o VoiceOver passa por eles.
@MainActor private func preOrdem(_ no: XCUIElementSnapshot) -> [XCUIElementSnapshot] { [no] + no.children.flatMap(preOrdem) }

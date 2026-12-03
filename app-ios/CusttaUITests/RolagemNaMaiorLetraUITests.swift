import XCTest

/// Na maior letra, as telas com pilha preguiçosa (`LazyVStack`) rolam até o fim sem travar: a tela Orçamento, a folha do
/// orçamento e as folhas de origem (o A pagar e o detalhe do tópico, que montam a ListaDaOrigem). No iOS 26 da CI, a pilha
/// preguiçosa de Afazeres prendia a thread principal do app no arrasto que chegava ao fim (#134). A guarda é a mesma de
/// `AfazeresUITests.testMaiorLetraRolaAteOFimSemTravar`: arrastar até o último elemento da lista ficar parado. Cada leitura é
/// uma consulta à árvore: com a thread presa, ela esgota o tempo, e o teste cai. Um teste por tela, porque o app travado
/// derruba o que vem depois no mesmo teste.
final class RolagemNaMaiorLetraUITests: XCTestCase {
    private static let maiorLetra = ["-custta.reduzirMovimento", "YES",
                                     "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]

    override func setUp() {
        continueAfterFailure = false
    }

    /// Arrasta (rápido, como o polegar) até `fim`, o último elemento da lista, ficar parado em quatro leituras seguidas. Na
    /// VM do iOS 26 da CI, até dois arrastos seguidos se perdem nos primeiros toques do job, e com três leituras eles davam
    /// verde falso antes do fim. `onde` é o que recebe o arrasto (o app, ou a lista, quando as teclas tomam o meio da tela).
    /// Cada arrasto vai para o log, com o tempo dele: a thread presa aparece como um passo de dezenas de segundos.
    @MainActor private func rolarAteOFim(_ app: XCUIApplication, _ fim: String, _ cena: String, onde: XCUIElement? = nil,
                                         arrastos: Int = 40) {
        let ultimo = app.elemento(fim), alvo = onde ?? app, paradosNoFim = 3
        let inicio = Date()
        var antes: CGFloat = -1, parados = 0, feitos = 0
        for _ in 0..<arrastos {
            let passo = Date()
            alvo.swipeUp(velocity: .fast)
            feitos += 1
            Thread.sleep(forTimeInterval: 1)
            let existe = ultimo.exists
            let agora = existe ? ultimo.frame.maxY : -1
            parados = existe && abs(agora - antes) < 0.5 ? parados + 1 : 0
            antes = agora
            Swift.print(String(format: "sonda-lazy | %@ | arrasto %d | %@ %@ | parados %d | passo %.1f s | %.1f s",
                               cena, feitos, fim, existe ? "maxY \(Int(agora))" : "fora", parados,
                               Date().timeIntervalSince(passo), Date().timeIntervalSince(inicio)))
            if parados == paradosNoFim { break }
        }
        let capsula = app.buttons["aba-obras"]
        let sobra = capsula.exists && capsula.isHittable ? "\(Int(capsula.frame.minY - antes)) pt acima da cápsula" : "sem cápsula à vista"
        Swift.print(String(format: "sonda-lazy | %@ | fim: %@ em %d arrastos, %.1f s | %@", cena, parados == paradosNoFim ? "parado" : "NÃO PAROU",
                           feitos, Date().timeIntervalSince(inicio), sobra))
        XCTAssertEqual(parados, paradosNoFim, "\(cena): a rolagem para no fim")
    }

    // MARK: - As folhas de origem (ListaDaOrigem)

    /// O A pagar da vitrine: três vencimentos em dois meses e a frase do fim.
    @MainActor func testAPagarCurtoRolaAteOFim() {
        let app = abrirApp(conta: "senha", dados: "vitrine", abrir: "obra:v1", folha: "aPagar:v1", argumentos: Self.maiorLetra)
        XCTAssertTrue(app.elemento("resumoDoAPagar").waitForExistence(timeout: 10), "o A pagar")
        rolarAteOFim(app, "ponteDoAPagar", "A pagar curto")
    }

    /// O A pagar do topicoLongo: as 20 diárias a vencer somam-se aos vencimentos.
    @MainActor func testAPagarLongoRolaAteOFim() {
        let app = abrirApp(conta: "senha", dados: "topicoLongo", abrir: "obra:v1", folha: "aPagar:v1", argumentos: Self.maiorLetra)
        XCTAssertTrue(app.elemento("resumoDoAPagar").waitForExistence(timeout: 10), "o A pagar")
        rolarAteOFim(app, "ponteDoAPagar", "A pagar longo")
    }

    /// O detalhe da Cerâmica: 16 peças; o pago mais antigo (g021) é o último.
    @MainActor func testDetalheCurtoRolaAteOFim() {
        let app = abrirApp(conta: "senha", dados: "porTopico", abrir: "orcamento:v1", folha: "topico:v1:revest", argumentos: Self.maiorLetra)
        XCTAssertTrue(app.elemento("resumoDoTopico").waitForExistence(timeout: 10), "o detalhe")
        rolarAteOFim(app, "gasto-g021", "Detalhe curto")
    }

    /// O detalhe da Mão de obra do topicoLongo: 126 linhas; o pago mais antigo (g005) é o último. No Mac, o fim chega no 52º
    /// arrasto: os 40 de sempre não bastam.
    @MainActor func testDetalheLongoRolaAteOFim() {
        let app = abrirApp(conta: "senha", dados: "topicoLongo", abrir: "orcamento:v1", folha: "topico:v1:maoobra", argumentos: Self.maiorLetra)
        XCTAssertTrue(app.elemento("resumoDoTopico").waitForExistence(timeout: 10), "o detalhe")
        rolarAteOFim(app, "gasto-g005", "Detalhe longo", arrastos: 120)
    }

    // MARK: - A folha do orçamento

    /// A folha por tópico com os 71 tópicos do muitosTopicos (filhos diretos da pilha) e o "Tirar orçamento" no fim.
    @MainActor func testFolhaDoOrcamentoLongaRolaAteOFim() {
        let app = abrirApp(conta: "senha", dados: "muitosTopicos", abrir: "orcamento:v1", folha: "orcamento:v1",
                           argumentos: Self.maiorLetra + ["-custta.folha", "topicos"])
        XCTAssertTrue(app.elemento("linhaOrc-terreno").waitForExistence(timeout: 10), "a folha do orçamento")
        rolarAteOFim(app, "tirarOrcamento", "Folha longa", onde: app.elemento("listaDoOrcamento"))
    }

    /// A mesma folha com as teclas abertas na Elétrica: a lista encolhe acima delas, e a folha segura a linha no meio até o
    /// dedo rolar.
    @MainActor func testFolhaDoOrcamentoComAsTeclasRolaAteOFim() {
        let app = abrirApp(conta: "senha", dados: "muitosTopicos", abrir: "orcamento:v1", folha: "orcamento:v1",
                           argumentos: Self.maiorLetra + ["-custta.folha", "teclas:eletrica"])
        XCTAssertTrue(app.elemento("barraDasTeclas-pronto").waitForExistence(timeout: 10), "as teclas abertas")
        rolarAteOFim(app, "tirarOrcamento", "Folha com as teclas", onde: app.elemento("listaDoOrcamento"))
    }

    // MARK: - A tela Orçamento

    /// Por tópico: os 14 tópicos num cartão só (um filho alto da pilha) e o cartão do fora do orçamento no fim.
    @MainActor func testOrcamentoPorTopicoRolaAteOFim() {
        let app = abrirApp(conta: "senha", dados: "porTopico", abrir: "orcamento:v1", argumentos: Self.maiorLetra)
        XCTAssertTrue(app.elemento("cartaoDoOrcamento").waitForExistence(timeout: 10), "a tela Orçamento")
        rolarAteOFim(app, "foraOrc-pintura", "Orçamento por tópico")
    }

    /// No modo total (a vitrine de sempre): o gasto por tópico num cartão só e a dica do lápis no fim.
    @MainActor func testOrcamentoTotalRolaAteOFim() {
        let app = abrirApp(conta: "senha", dados: "vitrine", abrir: "orcamento:v1", argumentos: Self.maiorLetra)
        XCTAssertTrue(app.elemento("cartaoDoOrcamento").waitForExistence(timeout: 10), "a tela Orçamento")
        rolarAteOFim(app, "dicaDoModoTotal", "Orçamento total")
    }
}

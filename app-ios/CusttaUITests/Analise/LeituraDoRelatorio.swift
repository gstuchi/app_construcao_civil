import XCTest

/* O laudo de leitura do Relatório (etapa 4, PR 3a), na máquina do laudo (`LaudoDeLeitura`), no job dele, o laudo-etapa4-d. Cada
   cena mede da peça do `de` até a do `ate` (sem elas, até as bordas da tela); o que passa delas sai da conta e aparece como fora
   (`foraAcimaDe` e `foraAbaixoDe`, LeituraNoVidroUITests.swift).
   As posições foram conferidas nos 402 pt do iOS 26.5 e nos 440 do 27. Quase todas são o fim da lista, onde a última peça acaba
   sempre 132 pt acima do pé da tela; a exceção é a dos metadados na maior letra. Nenhuma muda com o dia: a quebra dos textos com
   data, medida em 1.100 dias seguidos, é sempre a mesma. */
extension OutrasLeiturasDaAnaliseUITests {
    private static let fimDaLista = 99_999
    private static let topicoAberto = ["-custta.topicosAbertos", "estrutura"]

    /// Uma cena do Relatório, nos dados da análise se não vierem outros. Com a `rolagem`, a lista fica parada nela.
    private func cenaDoRelatorio(_ nome: String, _ argumentos: [String], obra: String = "v1", dados: String = "analise",
                                 rolagem: Int? = nil, assunto: [String], de: String? = nil, ate: String? = nil) -> Cena {
        Cena(nome: "relatório, \(nome)", conta: "senha",
             argumentos: argumentos + (rolagem.map { ["-custta.rolagemDoRelatorio", "\($0)"] } ?? []), espera: de ?? assunto[0],
             escopo: "tudo", dados: dados, abrir: "relatorio:\(obra)", rolada: rolagem != nil, assunto: assunto, foraAcimaDe: de,
             foraAbaixoDe: ate)
    }

    /// Na letra padrão, nos dois temas: o alto da Casa Alphaville (a v1), do título ao 2º tópico; o tópico aberto do Galpão
    /// Jundiaí (a a5), com os 7 gastos dele; o fim da v1, com os últimos tópicos e a margem em verde; e a Casa Tamboré 4 (a v3),
    /// vendida no prejuízo, do total aos dois números em âmbar.
    @MainActor func testLeituraDoRelatorio() {
        var cenas: [Cena] = []
        for tema in temas {
            let combo = ["-custta.tema", tema] + piorMomento
            cenas += [
                cenaDoRelatorio("o alto, \(tema)", combo,
                                assunto: ["tituloDoRelatorio", "obraDaAnalise", "metadadosDoRelatorio", "totalDoRelatorio"],
                                ate: "topicoDoRelatorio-estrutura"),
                cenaDoRelatorio("o tópico aberto, \(tema)", combo + Self.topicoAberto, obra: "a5", rolagem: Self.fimDaLista,
                                assunto: ["topicoDoRelatorio-estrutura", "gastoDoRelatorio-t7"], de: "topicoDoRelatorio-estrutura"),
                cenaDoRelatorio("a venda estimada, \(tema)", combo, rolagem: Self.fimDaLista,
                                assunto: ["Margem estimada (estimado − corrigido)"], de: "topicoDoRelatorio-projeto"),
                cenaDoRelatorio("vendida no prejuízo, \(tema)", combo, obra: "v3", dados: "prejuizo", rolagem: Self.fimDaLista,
                                assunto: ["totalDoRelatorio", "Acima do banco (venda − corrigido)"], de: "totalDoRelatorio"),
            ]
        }
        cobrar(cenas)
    }

    /// Na maior letra, nos dois temas, uma peça por cena, que é o que cabe na tela: os metadados; um gasto do tópico aberto, com as
    /// mesmas cores do cabeçalho dele; a venda estimada; e as duas linhas em âmbar da vendida no prejuízo. O título e a cápsula da
    /// obra são os dos Gráficos, medidos nesta letra no laudo deles; o total é opaco, e o par de cores dele não muda com a letra.
    @MainActor func testLeituraDoRelatorioNaMaiorLetra() {
        var cenas: [Cena] = []
        for tema in temas {
            let grande = ["-custta.tema", tema] + piorMomento + maiorLetra
            cenas += [
                cenaDoRelatorio("na maior letra, os metadados, \(tema)", grande, rolagem: 121, assunto: ["metadadosDoRelatorio"],
                                de: "metadadosDoRelatorio", ate: "metadadosDoRelatorio"),
                cenaDoRelatorio("na maior letra, um gasto, \(tema)", grande + Self.topicoAberto, obra: "a5", rolagem: Self.fimDaLista,
                                assunto: ["gastoDoRelatorio-t7"], de: "gastoDoRelatorio-t7"),
                cenaDoRelatorio("na maior letra, a venda estimada, \(tema)", grande, rolagem: Self.fimDaLista,
                                assunto: ["Margem estimada (estimado − corrigido)"], de: "fimDoRelatorio"),
                cenaDoRelatorio("na maior letra, o prejuízo, \(tema)", grande, obra: "v3", dados: "prejuizo", rolagem: Self.fimDaLista,
                                assunto: ["Lucro bruto (venda − gasto)", "Acima do banco (venda − corrigido)"], de: "fimDoRelatorio"),
            ]
        }
        cobrar(cenas)
    }

    /// O chip da busca (PR 3a2), texto sobre o vidro, nos dois temas. No Galpão Jundiaí (a a5), que cabe na tela: a lista não rola, e o chip fica
    /// abaixo da borda de rolagem, que o laudo não mede. O campo tem as cores do da obra, medido no laudo dela.
    @MainActor func testLeituraDaBuscaDoRelatorio() {
        cobrar(temas.map { tema in
            Cena(nome: "relatório, o chip da busca, \(tema)", conta: "senha", argumentos: ["-custta.tema", tema] + piorMomento,
                 espera: "topicoDoRelatorio-estrutura", escopo: "tudo", dados: "analise", abrir: "relatorio:a5", toques: { app in
                     self.abrirABusca(app).typeText("ceramica\n")
                     XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 30), "o teclado fechado")
                 }, assunto: ["chipDaBusca"])
        })
    }

    /// O convite da obra sem gastos (a a2), texto sobre o vidro do bloco, na letra padrão e no escuro, como o vazio dos Gráficos.
    @MainActor func testLeituraDoRelatorioSemGastos() {
        cobrar([Cena(nome: "relatório, sem gastos", conta: "senha", argumentos: ["-custta.tema", "escuro"] + piorMomento,
                     espera: "vazioDoRelatorio", escopo: "tudo", dados: "analise", abrir: "relatorio:a2", assunto: ["vazioDoRelatorio"])])
    }
}

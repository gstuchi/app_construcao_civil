import XCTest

/* O laudo de leitura do gasto por mês (2b), na classe do laudo dos Gráficos, no job dela (o laudo-etapa4-b). As cenas
   param pelo bloco, e não por pt: o gancho do laudo (`-custta.blocoNoAlto gastoPorMes`, GanchoDoBloco.swift) segura o alto
   do bloco a 140 pt do alto da tela, onde começa a faixa medida das cenas roladas. Na letra padrão, o bloco é mais baixo que
   a tela, e a rolagem para no fim, com ele inteiro. A borda de 140 corta então o pé do bloco de cima, e a parte de baixo do
   texto cortado fica no degradê da borda de rolagem: com a evolução acima (2c), as cenas ficam no mesmo lugar, e o
   "R$ 500 mil" do eixo dela dava 4,41:1 na legenda da v1. Por isso as cenas medem só o bloco delas: o que fica acima do
   cabeçalho sai da conta e aparece como fora (`foraAcimaDe`, LeituraNoVidroUITests.swift). O pé do bloco de cima é medido no
   laudo dele: o do anel, nas cenas "lista" (nos dois temas) e "na maior letra, lista" do laudo dos Gráficos
   (LeituraDosGraficos.swift); o da evolução, no laudo dela (2c).
   Na maior letra, o bloco é mais alto que a tela: duas posições, como na auditoria (AuditoriaDosGraficos.swift). */
extension LeituraDosGraficosUITests {
    /// O bloco da Casa Morumbi (a7, 24 meses): o cabeçalho, a leitura do mês, o gráfico, o aviso dos 24 meses, em âmbar, e os
    /// números.
    private static let blocoDoGastoPorMes = ["cabecalhoDoGastoPorMes", "leituraDoGastoPorMes", "gastoPorMes",
                                             "avisoDos24MesesDoGastoPorMes", "numerosDoGastoPorMes"]
    private static let gastoPorMesNoAlto = ["-custta.blocoNoAlto", "gastoPorMes"]

    /// Uma cena do gasto por mês, rolada: os 140 pt de cima ficam de fora, como em toda cena rolada.
    private func cenaDoGastoPorMes(_ nome: String, _ argumentos: [String], obra: String = "a7", assunto: [String]) -> Cena {
        Cena(nome: "gráficos, gasto por mês, \(nome)", conta: "senha", argumentos: argumentos, espera: "gastoPorMes",
             escopo: "tudo", dados: "analise", abrir: "graficos:\(obra)", rolada: true, assunto: assunto,
             foraAcimaDe: "cabecalhoDoGastoPorMes")
    }

    /// Na letra padrão, o bloco inteiro: a Casa Morumbi nos dois temas, no Transparente e no Fosco; e a legenda, que só
    /// aparece com meses depois do de referência, no Transparente, o pior caso das cenas do 2a: no escuro, a da Casa
    /// Alphaville (v1), com "A vencer"; no claro, a da mesma casa vendida (a1), com "Depois da venda". O token é o mesmo.
    @MainActor func testLeituraDoGastoPorMes() {
        var cenas: [Cena] = []
        for tema in temas {
            let combo = ["-custta.tema", tema] + piorMomento + Self.gastoPorMesNoAlto
            let (legenda, obra) = tema == "escuro" ? ("legenda", "v1") : ("legenda da vendida", "a1")
            cenas += [
                cenaDoGastoPorMes("\(tema), Transparente", combo, assunto: Self.blocoDoGastoPorMes),
                cenaDoGastoPorMes("\(tema), Fosco", combo + ["-custta.vidro", "fosco"], assunto: Self.blocoDoGastoPorMes),
                cenaDoGastoPorMes("\(legenda), \(tema)", combo, obra: obra, assunto: ["legendaDoGastoPorMes", "numerosDoGastoPorMes"]),
            ]
        }
        cobrar(cenas)
    }

    /// Na maior letra, no escuro, na Casa Morumbi: o alto do bloco, pelo gancho (o cabeçalho, a leitura e o gráfico), e o fim
    /// da tela, pela rolagem fixa (o aviso e os números).
    @MainActor func testLeituraDoGastoPorMesNaMaiorLetra() {
        let grande = ["-custta.tema", "escuro"] + piorMomento + maiorLetra
        cobrar([
            cenaDoGastoPorMes("na maior letra, o alto do bloco", grande + Self.gastoPorMesNoAlto,
                              assunto: ["cabecalhoDoGastoPorMes", "leituraDoGastoPorMes", "gastoPorMes"]),
            cenaDoGastoPorMes("na maior letra, o fim da tela", grande + ["-custta.rolagem", "99999"],
                              assunto: ["avisoDos24MesesDoGastoPorMes", "numerosDoGastoPorMes"]),
        ])
    }
}

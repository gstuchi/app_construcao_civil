import XCTest

/* O laudo de leitura do Relatório (etapa 4, PR 3a), na máquina do laudo (`LaudoDeLeitura`), no job dele, o laudo-etapa4-d. */
extension OutrasLeiturasDaAnaliseUITests {
    /// O convite da obra sem gastos (a a2), texto sobre o vidro do bloco, na letra padrão e no escuro, como o vazio dos Gráficos.
    @MainActor func testLeituraDoRelatorioSemGastos() {
        cobrar([Cena(nome: "relatório, sem gastos", conta: "senha", argumentos: ["-custta.tema", "escuro"] + piorMomento,
                     espera: "vazioDoRelatorio", escopo: "tudo", dados: "analise", abrir: "relatorio:a2", assunto: ["vazioDoRelatorio"])])
    }
}

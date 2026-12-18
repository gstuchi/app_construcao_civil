import XCTest

/* As auditorias de acessibilidade da evolução (2c), na máquina das auditorias (`AuditoriaDeTela`), em dois jobs: a da
   letra padrão na AuditoriasDoRelatorioUITests (`auditoria-etapa4-c`), que ela abre desde o PR só de CI do marco 3, e a
   da maior letra na OutrasAuditoriasDaAnaliseUITests (`auditoria-etapa4-b`). Por que cada uma está onde está, no
   cabeçalho de cada classe. A máquina de bloco, o `auditarOBloco`, é a do gasto por mês (AuditoriaDosGraficos.swift). O
   contraste é auditado com superfícies sólidas, como no resto do app; a leitura sobre o vidro de verdade é o laudo. */
extension AuditoriasDoRelatorioUITests {
    /// A evolução na letra padrão (2c), parada pelo gancho do laudo com o alto do bloco a 140 pt, onde ela cabe inteira: na
    /// Casa Morumbi (a7), com o aviso dos 24 meses, e na Casa Alphaville (v1), com a frase do que ficou fora (as parcelas a
    /// vencer). E o contraste das duas com superfícies sólidas, no escuro e no claro, com o aviso e a frase em âmbar.
    @MainActor func testEvolucaoNaLetraPadrao() throws {
        let noAlto = ["-custta.blocoNoAlto", "evolucao"]
        let comum = ["cabecalhoDaEvolucao", "leituraDaEvolucao", "evolucao", "legendaDaEvolucao"]
        for (obra, pecas) in [("a7", comum + ["avisoDos24MesesDaEvolucao"]), ("v1", comum + ["foraDaEvolucao"])] {
            try auditarOBloco("evolução", "letra padrão, \(obra)", noAlto, obra: obra, pecas: pecas, tiposDeAuditoria)
            for tema in temas {
                try auditarOBloco("evolução", "contraste no \(tema), \(obra)", ["-custta.tema", tema] + solido + noAlto,
                                  obra: obra, pecas: pecas, [.contrast])
            }
        }
    }
}

extension OutrasAuditoriasDaAnaliseUITests {
    /// A evolução na maior letra, em que o bloco é mais alto que a tela: como no gasto por mês, a tela fica parada por
    /// argumento, em duas posições.
    /// - O alto do bloco, pelo gancho do laudo (`-custta.blocoNoAlto`): o cabeçalho e a leitura inteiros na faixa. O gráfico
    ///   não cabe junto: na sonda de 14/12, ele ia de 683 a 913 pt, e a faixa acaba em 784.
    /// - O pé do bloco, pela rolagem fixa (`-custta.rolagem`): o gráfico, a legenda e o aviso dos 24 meses, na Casa Morumbi
    ///   (a7), de 166 a 734 pt; e a legenda e a frase do que ficou fora, na Casa Alphaville (v1), de 259 a 641 pt. As
    ///   rolagens saem da sonda, que deu o mesmo no iOS 27 e no 26.5, com 50 pt de folga, no mínimo, de cada lado da faixa
    ///   (de 116 a 784). Se o bloco, ou o que vem antes dele, mudar de altura, a peça sai da faixa, e a cena cai dizendo onde
    ///   ela ficou.
    /// Na Casa Morumbi, as duas posições também com "Aumentar contraste" e com "Reduzir transparência". E a evolução vazia
    /// da Casa Atibaia (a10, só gastos depois de hoje), pelo gancho: o cabeçalho, o "Sem gastos ainda." e a frase do que
    /// ficou fora, inteiros na faixa (de 162 a 651 pt no laudo de 14/12). Nenhuma outra auditoria vê o vazio na AX5.
    @MainActor func testEvolucaoNoMaiorTamanho() throws {
        let noAlto = ["-custta.blocoNoAlto", "evolucao"], alto = ["cabecalhoDaEvolucao", "leituraDaEvolucao"]
        let pe = ["-custta.rolagem", "3478"], noPe = ["evolucao", "legendaDaEvolucao", "avisoDos24MesesDaEvolucao"]
        // A opção vai no nome da cena: numa queda na CI, o log diz qual das 3 passadas caiu.
        let opcoes = [("", [String]()), (" com Aumentar contraste", ["-custta.aumentarContraste", "YES"]),
                      (" com Reduzir transparência", solido)]
        for (nome, opcao) in opcoes {
            try auditarOBloco("evolução", "maior letra\(nome), o alto do bloco", maiorLetra + opcao + noAlto, pecas: alto,
                              tiposDeAuditoria)
            try auditarOBloco("evolução", "maior letra\(nome), o pé do bloco", maiorLetra + opcao + pe, pecas: noPe,
                              tiposDeAuditoria)
        }
        try auditarOBloco("evolução", "maior letra, o pé do bloco, v1", maiorLetra + ["-custta.rolagem", "4152"], obra: "v1",
                          pecas: ["legendaDaEvolucao", "foraDaEvolucao"], tiposDeAuditoria)
        try auditarOBloco("evolução", "maior letra, a evolução vazia, a10", maiorLetra + noAlto, obra: "a10",
                          pecas: ["cabecalhoDaEvolucao", "vazioDaEvolucao", "foraDaEvolucao"], tiposDeAuditoria)
    }
}

import XCTest

/* O laudo de leitura da evolução da obra (2c), na classe do laudo da análise, no job dela (o laudo-etapa4), como pede o plano
   do marco 2 (linha 5479). A evolução é o 1º bloco do meio medido no laudo: tem o anel em cima e o gasto por mês embaixo. As
   cenas medem só ela: o que fica acima da 1ª peça medida e abaixo da última, 8 pt além de cada uma, sai da conta e aparece
   como fora (`foraAcimaDe` e `foraAbaixoDe`, LeituraNoVidroUITests.swift). Os blocos vizinhos são medidos nos laudos deles.
   Sem o corte de baixo, na letra padrão, um texto do eixo do gasto por mês cruzaria a borda de baixo, em 734 pt.
   As posições saem da sonda de 14/12, iguais no iOS 27 e no 26.5, e os cortes, das linhas do laudo (a tabela arredonda, o
   log trunca):
   - na letra padrão, o gancho (`-custta.blocoNoAlto evolucao`) põe o cabeçalho em ~156 pt, e o bloco inteiro cabe, com o
     corte de cima em ~148 e o de baixo em ~515 na a7 e em ~533 na v1 e na a1;
   - na maior letra, o bloco é mais alto que a tela. O alto (o cabeçalho e a leitura) vem pelo gancho, com os cortes em
     ~153,7 e em ~680,7. Os dois pés vêm pela rolagem fixa. O da a7 (o gráfico, a legenda e o aviso), na 3489, põe o
     gráfico em ~154,7 e os cortes em ~146,7 e em ~731. O da v1 é só o fora, na 4152, a rolagem da auditoria, com os
     cortes em ~424 e em ~649: o corte da legenda cairia a 2,7 pt dos meses do eixo. A legenda, na maior letra, fica medida
     no pé da a7.
   A janela do pé da a7 vai da 3487 à 3493, com o gráfico de ~156,7 a ~150,7 pt. Abaixo dela, o corte de baixo cai na
   faixa de baixo, e a cena reprova (na 3478, a da auditoria, ele cai em 742). Acima, o gráfico sobe a menos de 150 pt, e
   da 3496 em diante o corte de cima chega aos 140 e some calado (o ponto cego do `foraAcimaDe`, anotado para o
   Orquestrador): a cena passa a medir o rabo do degradê da borda. A 3489 fica mais perto da ponta que reprova:
   sobram 3 pt até ela e 7 até o corte de cima sumir.
   As folgas mais justas, da letra mais perto até o corte, são estruturais e iguais nos dois iOS, todas 1,7 pt ou mais além
   da guarda, que é de 2 pt: ~3,7 pt no corte de cima do pé da a7, até a última linha da leitura; ~4,3 pt no corte de baixo
   do alto, até o rótulo do alto do eixo; e ~4,7 pt no corte de cima do fora da v1, até a legenda. Se o espaço entre a
   leitura e o gráfico mudar, a guarda reprova. Só código move os pés: se o anel ou o alto da evolução mudar de altura,
   rode a sonda de novo. */
extension LeituraDaAnaliseUITests {
    private static let evolucaoNoAlto = ["-custta.blocoNoAlto", "evolucao"]
    private static let pecasDaEvolucao = ["cabecalhoDaEvolucao", "leituraDaEvolucao", "evolucao", "legendaDaEvolucao"]

    /// Uma cena da evolução, rolada, medida da 1ª peça à última: elas são o assunto e dão os dois cortes. Espera o gráfico
    /// ou, na evolução vazia, o vazio.
    private func cenaDaEvolucao(_ nome: String, _ argumentos: [String], obra: String, pecas: [String],
                                espera: String = "evolucao") -> Cena {
        Cena(nome: "gráficos, evolução, \(nome)", conta: "senha", argumentos: argumentos, espera: espera, escopo: "tudo",
             dados: "analise", abrir: "graficos:\(obra)", rolada: true, assunto: pecas, foraAcimaDe: pecas.first,
             foraAbaixoDe: pecas.last)
    }

    /// A evolução vazia da Casa Atibaia (a10, só gastos depois de hoje): o cabeçalho, o vazio e o fora, pelo gancho.
    private static let pecasDaVazia = ["cabecalhoDaEvolucao", "vazioDaEvolucao", "foraDaEvolucao"]

    /// Na letra padrão, o bloco inteiro, nos dois temas. A Casa Morumbi (a7, 30 meses, com o aviso dos 24 meses em âmbar)
    /// vai no Transparente e no Fosco. A Casa Alphaville (v1), com o fora a vencer, ela vendida (a1), com "até a venda" e
    /// o fora depois da venda, e a Casa Atibaia (a10), com a evolução vazia e o fora a vencer, vão no Transparente. O
    /// fora é o mesmo âmbar do aviso.
    @MainActor func testLeituraDaEvolucao() {
        var cenas: [Cena] = []
        for tema in temas {
            let combo = ["-custta.tema", tema] + piorMomento + Self.evolucaoNoAlto
            let comAviso = Self.pecasDaEvolucao + ["avisoDos24MesesDaEvolucao"]
            let comFora = Self.pecasDaEvolucao + ["foraDaEvolucao"]
            cenas += [
                cenaDaEvolucao("\(tema), a7, Transparente", combo, obra: "a7", pecas: comAviso),
                cenaDaEvolucao("\(tema), a7, Fosco", combo + ["-custta.vidro", "fosco"], obra: "a7", pecas: comAviso),
                cenaDaEvolucao("\(tema), v1, Transparente", combo, obra: "v1", pecas: comFora),
                cenaDaEvolucao("\(tema), a1, Transparente", combo, obra: "a1", pecas: comFora),
                cenaDaEvolucao("\(tema), a10, vazia, Transparente", combo, obra: "a10", pecas: Self.pecasDaVazia,
                               espera: "vazioDaEvolucao"),
            ]
        }
        cobrar(cenas)
    }

    /// Na maior letra, no escuro: o alto, pelo gancho, e os dois pés, pela rolagem fixa.
    @MainActor func testLeituraDaEvolucaoNaMaiorLetra() {
        let grande = ["-custta.tema", "escuro"] + piorMomento + maiorLetra
        cobrar([
            cenaDaEvolucao("na maior letra, o alto", grande + Self.evolucaoNoAlto, obra: "a7",
                           pecas: ["cabecalhoDaEvolucao", "leituraDaEvolucao"]),
            cenaDaEvolucao("na maior letra, o pé da a7", grande + ["-custta.rolagem", "3489"], obra: "a7",
                           pecas: ["evolucao", "legendaDaEvolucao", "avisoDos24MesesDaEvolucao"]),
            cenaDaEvolucao("na maior letra, o fora da v1", grande + ["-custta.rolagem", "4152"], obra: "v1",
                           pecas: ["foraDaEvolucao"]),
        ])
    }
}

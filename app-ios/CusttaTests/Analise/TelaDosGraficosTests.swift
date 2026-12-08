import Testing
@testable import Custta
import CusttaNucleo

/* O que a tela dos Gráficos monta do dado (2a, tarefa 7): o resumo do anel para o VoiceOver, com o maior tópico mesmo
   quando ele é o fixo "Outros", que no anel vai para o cinza. */
struct TelaDosGraficosTests {
    /// Os tópicos de uma obra com um gasto de cada valor, do maior para o menor (o `gastoPorTopico`).
    private func porTopico(_ topicos: [(String, Double)]) -> [GastoDoTopico] {
        let gastos: [ValorJSON] = topicos.enumerated().map { i, t in
            .objeto(["id": .texto("g\(i)"), "valor": .numero(t.1), "topico": .texto(t.0), "descricao": .texto(""),
                     "data": .texto("2026-02-01"), "pagamento": .texto("pix")])
        }
        let estado = Estado.de(.objeto(["obras": .lista([.objeto([
            "id": .texto("o"), "nome": .texto("Casa"), "fase": .texto("construcao"), "dataInicio": .texto("2026-01-01"),
            "gastos": .lista(gastos)])])]))
        return gastoPorTopico(estado.obras[0])
    }

    /// O maior do resumo é o maior tópico, o 1º do `gastoPorTopico` (spec `:392`, "o maior é Terreno, 38%"). Com o fixo
    /// "Outros" como maior, é ele, e não o tópico do 1º pedaço, que é o maior colorido.
    @Test func oMaiorDoResumoEOMaiorTopicoMesmoQuandoEOFixoOutros() {
        let topicos = mapaDeTopicos([])
        let comOutros = porTopico([("outros", 400), ("terreno", 350), ("estrutura", 250)])
        #expect(pedacosDoAnel(comOutros)[0].topicos.map(\.id) == ["terreno"], "o 1º pedaço é o do maior colorido")
        #expect(resumoDoAnelNaTela(comOutros, topicos: topicos)
                == "Gasto por tópico: R$\u{00A0}1.000,00 em 3 tópicos; o maior é Outros, 40%")
        #expect(resumoDoAnelNaTela(porTopico([("terreno", 600), ("estrutura", 400)]), topicos: topicos)
                == "Gasto por tópico: R$\u{00A0}1.000,00 em 2 tópicos; o maior é Terreno, 60%")
        #expect(resumoDoAnelNaTela([], topicos: topicos) == "")
    }
}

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

    /// O pedaço escolhido segue o tópico dele com dado novo (spec, "Dado novo"): no lugar novo, se o tópico continua com
    /// pedaço próprio; o "Outros" segue o "Outros"; sem pedaço próprio (o tópico sumiu, ou caiu para o "Outros"), nenhum.
    @Test func oPedacoEscolhidoSegueOTopicoComDadoNovo() {
        let antes = pedacosDoAnel(porTopico([("terreno", 500), ("estrutura", 300), ("revest", 200)]))
        let trocou = pedacosDoAnel(porTopico([("terreno", 500), ("revest", 400), ("estrutura", 300)]))
        #expect(pedacoQueSegue(1, antes: antes, depois: trocou) == 2, "a Estrutura caiu para o 3º")
        #expect(pedacoQueSegue(2, antes: antes, depois: trocou) == 1, "a Cerâmica subiu para o 2º")
        #expect(pedacoQueSegue(0, antes: antes, depois: trocou) == 0)
        #expect(pedacoQueSegue(nil, antes: antes, depois: trocou) == nil)
        #expect(pedacoQueSegue(9, antes: antes, depois: trocou) == nil, "fora dos pedaços")
        let semCeramica = pedacosDoAnel(porTopico([("terreno", 500), ("estrutura", 300)]))
        #expect(pedacoQueSegue(2, antes: antes, depois: semCeramica) == nil, "a Cerâmica sumiu")
        // O fixo "Outros" sozinho tem pedaço próprio, cinza e no fim, e segue pelo tópico.
        let comFixo = pedacosDoAnel(porTopico([("terreno", 500), ("outros", 400), ("estrutura", 300)]))
        #expect(!comFixo[2].outros && comFixo[2].topicos.map(\.id) == ["outros"])
        #expect(pedacoQueSegue(2, antes: comFixo, depois: pedacosDoAnel(porTopico([("outros", 600), ("terreno", 500)]))) == 1)
        // Com 9 tópicos, os 6 maiores e o "Outros" com 3, o 7º pedaço. O t4 cai para o fim: o t5 sobe para o 5º pedaço, o
        // "Outros" continua o 7º, e o t4, agora dentro dele, fica sem pedaço próprio.
        let nove = (0..<9).map { ("t\($0)", Double(900 - 10 * $0)) }
        var t4NoFim = nove
        t4NoFim[4].1 = 1
        let antes9 = pedacosDoAnel(porTopico(nove)), depois9 = pedacosDoAnel(porTopico(t4NoFim))
        #expect(antes9[6].outros && depois9[6].outros)
        #expect(pedacoQueSegue(5, antes: antes9, depois: depois9) == 4, "o t5 no lugar do t4")
        #expect(pedacoQueSegue(6, antes: antes9, depois: depois9) == 6, "o Outros segue o Outros")
        #expect(pedacoQueSegue(4, antes: antes9, depois: depois9) == nil, "o t4 entrou no Outros")
        // O t5 cai só um pouco, para o 1º do "Outros": ele não tem mais pedaço próprio, e o "Outros", que começa por ele, não
        // é o pedaço dele.
        var t5NoOutros = nove
        t5NoOutros[5].1 = 835
        let comT5NoOutros = pedacosDoAnel(porTopico(t5NoOutros))
        #expect(comT5NoOutros[6].outros && comT5NoOutros[6].topicos.first?.id == "t5")
        #expect(pedacoQueSegue(5, antes: antes9, depois: comT5NoOutros) == nil, "o t5 é o 1º do Outros, sem pedaço próprio")
    }

    /// O que o VoiceOver ouve com dado novo e a tela à vista: o resumo novo do anel; sem gastos, a frase do vazio.
    @Test func oAvisoDoDadoNovoEOResumoOuOVazio() {
        let topicos = mapaDeTopicos([]), gastos = porTopico([("terreno", 600), ("estrutura", 400)])
        #expect(avisoDoDadoNovo(gastos, topicos: topicos)
                == "Gasto por tópico: R$\u{00A0}1.000,00 em 2 tópicos; o maior é Terreno, 60%")
        #expect(avisoDoDadoNovo([], topicos: topicos) == "Sem gastos ainda.")
    }
}

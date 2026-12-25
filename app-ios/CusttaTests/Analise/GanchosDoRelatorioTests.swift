import Foundation
import Testing
import CusttaNucleo
@testable import Custta

/* O tópico gigante da S4 (`-custta.topicoGigante <N>`, etapa 4, PR 3a), a medida feita à mão no iPhone. Nenhum teste de tela abre com
   ele: a conta fica provada aqui, na obra de 566 gastos (`CUSTTA_DADOS=pesada`), em que o tópico de mais gastos é a Cerâmica, com 76. */
struct GanchosDoRelatorioTests {
    private let obra: Obra

    init() throws {
        let dia = Date(timeIntervalSince1970: 1_798_124_400)   // 24 de dezembro de 2026, 15h UTC
        obra = try #require(Estado.de(DadosDeExemplo.vitrinePesada(hoje: dia)).obras.first { $0.id == "v1" })
    }

    private func relatorio(_ obra: Obra) -> RelatorioDaObra { relatorioObra(obra, hoje: "2026-12-24", taxa: 1) }

    /// Com 300, a Cerâmica fica com 300, por data, e os outros tópicos com os 266 que sobram. Os totais somam os gastos na ordem do
    /// documento, sem olhar o tópico: saem iguais, e não só ao centavo.
    @Test func oTopicoGiganteTemOsGastosPedidosEOTotalNaoMuda() throws {
        let antes = relatorio(obra), depois = relatorio(obra.comTopicoGigante(300))
        #expect(antes.grupos.map(\.itens.count).max() == 76, "o maior, sem o gancho")
        let gigante = try #require(depois.grupos.first { $0.topico == "revest" })
        let datas = gigante.itens.map(\.gasto.data)
        #expect(datas.count == 300)
        #expect(datas == datas.sorted(), "por data")
        #expect(depois.grupos.filter { $0.topico != "revest" }.reduce(0) { $0 + $1.itens.count } == 266)
        #expect(depois.totalBruto == antes.totalBruto)
        #expect(depois.totalCorrigido == antes.totalCorrigido)
    }

    /// Com todos os gastos da obra, ou com mais do que ela tem, sobra um tópico só.
    @Test(arguments: [566, 1000]) func comTodosOsGastosSobraUmTopicoSo(_ n: Int) {
        let grupos = relatorio(obra.comTopicoGigante(n)).grupos
        #expect(grupos.map(\.topico) == ["revest"])
        #expect(grupos.first?.itens.count == 566)
    }

    /// O gancho junta, nunca tira: sem o argumento (zero) e com menos gastos do que o maior já tem, a obra sai igual.
    @Test(arguments: [0, 50, 76]) func comMenosDoQueOMaiorAObraSaiIgual(_ n: Int) {
        #expect(obra.comTopicoGigante(n) == obra)
    }

    /// Recebe o tópico de mais gastos e, no empate, o que aparece primeiro. Os outros entram na ordem do documento, e do gasto que
    /// entra só o tópico muda.
    @Test func entramOsPrimeirosDoDocumentoESoOTopicoMuda() {
        var pequena = obra
        pequena.gastos = zip(obra.gastos, ["pintura", "terreno", "eletrica", "terreno", "pintura"]).map { g, topico in
            var g = g
            g.topico = topico
            return g
        }
        let depois = pequena.comTopicoGigante(4)
        #expect(depois.gastos.map(\.topico) == ["pintura", "pintura", "pintura", "terreno", "pintura"])
        func semTopico(_ obra: Obra) -> Obra {
            var obra = obra
            for i in obra.gastos.indices { obra.gastos[i].topico = "" }
            return obra
        }
        #expect(semTopico(depois) == semTopico(pequena))
    }

    /// O argumento chega como texto. Sem ele, zero.
    @Test func oArgumentoDizQuantos() throws {
        let nome = "GanchosDoRelatorioTests"
        let padroes = try #require(UserDefaults(suiteName: nome))
        defer { padroes.removePersistentDomain(forName: nome) }
        #expect(topicoGiganteDoTeste(em: padroes) == 0)
        padroes.set("300", forKey: "custta.topicoGigante")
        #expect(topicoGiganteDoTeste(em: padroes) == 300)
    }
}

import Observation
import SwiftUI
import Testing
import UIKit
@testable import Custta
import CusttaNucleo

/* A série da evolução sai uma vez por dado novo, e não a cada mês escolhido (o conserto da medida de quadros do 2c, #170,
   "A medida de quadros"): na obra pesada, a `serieEvolucao` refeita a cada mês novo do arrasto passava do quadro. O bloco
   de verdade entra numa janela, com o mês escolhido num estado que a peça não lê, como na tela. A conta da série vem pela
   Environment, definida uma vez na raiz da janela, e conta as chamadas. O mês troca pela voz (o passo do elemento
   ajustável, como no VozDaEvolucaoTests), e a leitura nova na árvore prova que o bloco se refez. */
@MainActor
struct SerieDaEvolucaoTests {
    /// O que a peça lê: a obra e um toque, que refaz o body dela com a obra igual, como um estado novo refaz a tela.
    @Observable final class Dados {
        var obra: Obra
        var toque = 0
        init(_ obra: Obra) { self.obra = obra }
    }

    /// Quantas vezes a conta da série rodou, e quantas o body da peça.
    final class Contagem {
        var series = 0
        var corposDaPeca = 0
    }

    /// O bloco com o mês escolhido num estado que a peça não lê, como o da tela. A paleta, a letra padrão e a conta da série
    /// entram na raiz da janela, acima da peça, como no app: um body novo da peça não as define de novo.
    private struct Peca: View {
        let dados: Dados
        let contagem: Contagem
        @State private var escolhido: String?

        var body: some View {
            let _ = dados.toque
            let _ = contagem.corposDaPeca += 1
            BlocoDaEvolucao(obra: dados.obra, taxa: 1, hoje: "2026-04-20", escolhido: $escolhido)
        }
    }

    private func gasto(_ data: String, _ valor: Double) -> ValorJSON {
        .objeto(["id": .texto("g\(data)"), "valor": .numero(valor), "topico": .texto("mao_obra"), "descricao": .texto(""),
                 "data": .texto(data), "pagamento": .texto("pix")])
    }

    private func obra(_ gastos: [ValorJSON]) -> Obra {
        Obra(arvore: ["id": .texto("o1"), "nome": .texto("Casa"), "fase": .texto("construcao"),
                      "dataInicio": .texto("2026-01-10"), "gastos": .lista(gastos)])
    }

    @Test func umaVezPorDadoNovoENaoACadaMes() async throws {
        let desligar = try ligarAAutomacao()
        defer { desligar() }

        // Janeiro a abril de 2026, até hoje, 20 de abril: 4 pontos, cada um com a sua leitura. Sem escolha, o aceso é abril.
        let antes = obra([gasto("2026-01-15", 1000), gasto("2026-02-10", 2500.5), gasto("2026-04-05", 400)])
        let serie = serieEvolucao(antes, taxa: 1, hoje: "2026-04-20")
        let falado = serie.indices.map { leituraDaEvolucao(serie, indice: $0, vendida: false).falado }
        #expect(falado.count == 4 && Set(falado).count == 4)

        let contagem = Contagem(), dados = Dados(antes)
        let contar = ContaDaSerieDaEvolucao { obra, taxa, hoje in
            contagem.series += 1
            return serieEvolucao(obra, taxa: taxa, hoje: hoje)
        }
        let janela = try janelaCom(Peca(dados: dados, contagem: contagem).environment(\.serieDaEvolucao, contar)
            .environment(\.paleta, Paleta()).dynamicTypeSize(.large))
        defer { janela.isHidden = true }
        let raiz = try #require(janela.rootViewController?.view)

        // O 1º valor na árvore, e a tela assentada: o que o layout do começo pedir da conta entra antes da régua.
        var no = try await noComValor(raiz, "evolucao", falado[3])
        try await Task.sleep(for: .milliseconds(300))
        let primeiras = contagem.series, corposNaAbertura = contagem.corposDaPeca
        #expect(primeiras >= 1)

        // (a) O mês: três passos para trás, de abril a janeiro, cada um com a leitura nova na árvore. A série não se refaz.
        for esperado in [2, 1, 0] {
            no.accessibilityDecrement()
            no = try await noComValor(raiz, "evolucao", falado[esperado])
        }
        try await Task.sleep(for: .milliseconds(300))
        #expect(contagem.series == primeiras,
                "a série se refez \(contagem.series - primeiras) vezes em 3 meses novos, sem dado novo")

        // (c) Bodies novos da peça, com a obra igual, como estados novos da tela (um gasto de outra obra, um eco do
        // sync). Depois do mês novo, o 1º refaz a série uma vez: o binding chega ao bloco com o mês novo, e o SwiftUI
        // compara o valor dele. Os seguintes não a refazem, mas só depois que o SwiftUI monta a comparação do tipo da
        // casca, numa fila de fundo de prioridade baixa. Até lá, ele compara os bytes da casca, e cada body novo a refaz:
        // foi o 1 e 1 da CI até o #174, que o mesmo binário não repetiu no #175. O Mac o repete com a fila presa, e a
        // sonda do run 50109596059 o mostrou na CI, sem a comparação da casca montada até o fim do teste.
        // Por isso o toque se repete até um não refazer a série, com prazo, e todos vão para o log.
        func toque() async throws -> Int {
            let corpos = contagem.corposDaPeca, antes = contagem.series
            dados.toque += 1
            var espera = 0
            while contagem.corposDaPeca == corpos && espera < 50 {
                try await Task.sleep(for: .milliseconds(100))
                espera += 1
            }
            try #require(contagem.corposDaPeca > corpos, "o body da peça não se refez com o toque")
            try await Task.sleep(for: .milliseconds(300))
            return contagem.series - antes
        }
        let seriesAntesDaC = contagem.series, corposAntesDaC = contagem.corposDaPeca
        let prazo = ContinuousClock.now + .seconds(60)
        var toques = [try await toque()]
        while toques.last != 0 && ContinuousClock.now < prazo { toques.append(try await toque()) }
        let antesDaEspera = contagem.series
        try await Task.sleep(for: .milliseconds(500))
        let tarde = contagem.series - antesDaEspera

        // (b) O dado novo: um gasto a mais em janeiro, o mês aceso. A série se refaz, e a leitura de janeiro traz o valor novo.
        let depois = obra([gasto("2026-01-15", 1000), gasto("2026-01-20", 500), gasto("2026-02-10", 2500.5),
                           gasto("2026-04-05", 400)])
        let lida = leituraDaEvolucao(serieEvolucao(depois, taxa: 1, hoje: "2026-04-20"), indice: 0, vendida: false).falado
        #expect(lida != falado[0])
        let antesDoDado = contagem.series
        dados.obra = depois
        let novo = try await noComValor(raiz, "evolucao", lida)
        #expect(novo.accessibilityValue == lida, "a leitura de janeiro ficou velha: a série não se refez com o dado novo")
        #expect(contagem.series > antesDoDado, "um dado novo não refez a série")

        // O teto, da (c) ao fim da (b): no máximo uma série por body novo da peça. Ele pega o dobro, a casca pedindo a
        // série duas vezes por body: a (b) refaz o bloco em toda leitura, e por isso o dobro aparece também quando a (c)
        // já não refaz. O refazer a cada mês é a (a), e o refazer a cada body da tela, a (c). A linha vai ao stderr, que
        // não fica em buffer: ela chega ao log da CI mesmo se o app for encerrado no fim.
        try await Task.sleep(for: .milliseconds(500))
        let dadoNovo = contagem.series - antesDoDado
        let soma = contagem.series - seriesAntesDaC, corpos = contagem.corposDaPeca - corposAntesDaC
        let medida = "série da evolução | abertura \(primeiras) em \(corposNaAbertura) bodies | (c) toques \(toques)"
            + " | tarde \(tarde) | (b) dado novo \(dadoNovo) | soma \(soma) em \(corpos) bodies novos"
        FileHandle.standardError.write(Data((medida + "\n").utf8))
        #expect(toques.last == 0, "todo body novo da peça refez a série, por 60 s: \(medida)")
        #expect(soma <= corpos, "mais de uma série por body novo da peça: \(medida)")
    }
}

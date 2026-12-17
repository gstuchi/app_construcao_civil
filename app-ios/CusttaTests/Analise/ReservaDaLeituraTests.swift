import Observation
import SwiftUI
import Testing
import UIKit
@testable import Custta
import CusttaNucleo

/* A reserva de altura da leitura dos gráficos de mês, na letra de acessibilidade (decisão do Giovani de 14/12, PR
   próprio depois do 2c): a leitura ocupa a altura da mais alta da série, com o texto no alto, e o gráfico embaixo não
   anda quando o mês aceso muda. Na maior letra, o mês por extenso e os valores quebram em mais ou menos linhas conforme
   o mês, e o gráfico andava sob o dedo no arrasto (52 pt entre outubro e novembro de 2026 na Casa Alphaville, no
   protótipo do Verniz). Os dois blocos de verdade entram numa janela de 402 pt, a largura do iPhone 18 Pro, com a
   margem da tela, e o mês aceso vem de um estado do teste, por nome, sem arrasto e sem depender do dia: a obra e o hoje
   são fixos. */
@MainActor
struct ReservaDaLeituraTests {
    /// O mês aceso de cada gráfico, que o teste troca, como o estado da tela dos Gráficos.
    @Observable final class Escolha {
        var evolucao: String?
        var gastoPorMes: String?
    }

    /// Os dois gráficos de mês como na tela dos Gráficos: um embaixo do outro, com 12 pt entre eles e a margem da tela.
    private struct Graficos: View {
        let obra: Obra
        let hoje: String
        @Bindable var escolha: Escolha

        var body: some View {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    BlocoDaEvolucao(obra: obra, taxa: 1, hoje: hoje, escolhido: $escolha.evolucao)
                    BlocoDoGastoPorMes(obra: obra, hoje: hoje, escolhido: $escolha.gastoPorMes)
                }
                .padding(.horizontal, Grade.externa)
            }
        }
    }

    private static let hoje = "2026-11-20"

    private func gasto(_ data: String, _ valor: Double) -> ValorJSON {
        .objeto(["id": .texto("g\(data)"), "valor": .numero(valor), "topico": .texto("mao_obra"),
                 "descricao": .texto(""), "data": .texto(data), "pagamento": .texto("pix")])
    }

    /// De janeiro a novembro de 2026, com hoje em novembro. Maio tem o nome curto e o valor pequeno ("maio de 2026", R$
    /// 500,00), e novembro, o nome longo com o acréscimo ("novembro de 2026 · até hoje", "… · este mês") e o valor de
    /// milhão: na maior letra, as duas leituras quebram em números de linhas diferentes.
    private func obra() -> Obra {
        Obra(arvore: ["id": .texto("o1"), "nome": .texto("Casa"), "fase": .texto("construcao"),
                      "dataInicio": .texto("2026-01-10"),
                      "gastos": .lista([gasto("2026-01-15", 1000), gasto("2026-03-10", 2500.5),
                                        gasto("2026-05-12", 500), gasto("2026-08-20", 30000),
                                        gasto("2026-11-05", 1_234_567.89)])])
    }

    /// Os dois gráficos na janela de 402 pt, na letra dada, com a automação de acessibilidade já ligada.
    private func janela(_ escolha: Escolha, letra: DynamicTypeSize) throws -> UIWindow {
        try janelaCom(Graficos(obra: obra(), hoje: Self.hoje, escolha: escolha).environment(\.paleta, Paleta())
            .dynamicTypeSize(letra))
    }

    /// O nó `identificador` da árvore e o quadro dele, na tela.
    private func quadro(_ raiz: UIView, _ identificador: String) throws -> CGRect {
        try #require(nosDaArvore(raiz).first { textoDoNo($0, "accessibilityIdentifier") == identificador },
                     "\(identificador) na árvore de acessibilidade").accessibilityFrame
    }

    /// O que o teste lê de um gráfico com um mês aceso, a partir do alto do cabeçalho do bloco, que não muda com o mês:
    /// a altura da leitura, que segue a natural do mês (a voz dela fica fora da reserva), o alto dela e o alto do
    /// gráfico. Pelo cabeçalho, e não pela tela, o gasto por mês não anda junto com a evolução acima dele.
    struct Medida: Equatable {
        let leitura: CGFloat
        let alto: CGFloat
        let grafico: CGFloat
    }

    struct Medidas: Equatable {
        let evolucao: Medida
        let gastoPorMes: Medida
    }

    private func medidas(_ raiz: UIView) throws -> Medidas {
        func medida(_ cabecalho: String, _ leitura: String, _ grafico: String) throws -> Medida {
            let (c, l, g) = (try quadro(raiz, cabecalho), try quadro(raiz, leitura), try quadro(raiz, grafico))
            return Medida(leitura: l.height, alto: l.minY - c.minY, grafico: g.minY - c.minY)
        }
        return Medidas(evolucao: try medida("cabecalhoDaEvolucao", "leituraDaEvolucao", "evolucao"),
                       gastoPorMes: try medida("cabecalhoDoGastoPorMes", "leituraDoGastoPorMes", "gastoPorMes"))
    }

    /// As medidas com a tela assentada: a altura reservada chega num 2º passe (a medida das leituras escondidas, depois
    /// o estado), e a VM da CI é lenta. Elas valem quando duas leituras seguidas, a 100 ms uma da outra, dão o mesmo.
    private func assentadas(_ raiz: UIView) async throws -> Medidas {
        var antes = try medidas(raiz)
        for _ in 0..<50 {
            try await Task.sleep(for: .milliseconds(100))
            let agora = try medidas(raiz)
            if agora == antes { return agora }
            antes = agora
        }
        Issue.record("a tela não assentou em 5 s")
        return antes
    }

    /// Acende o mês nos dois gráficos e mede, com a tela assentada. A voz não ganha as leituras dos outros meses:
    /// nenhum nó da árvore começa com o nome de um mês que não é o aceso (o "Maior, …" dos números do gasto por mês
    /// começa com "Maior"). A varredura dentro do processo pode não descer aos filhos de um elemento combinado, como o
    /// XCUITest desce: ela é o 1º filtro, e a prova da voz é o teste de tela, com as auditorias.
    private func medir(_ raiz: UIView, _ escolha: Escolha, _ mes: String) async throws -> Medidas {
        let obra = obra(), serie = serieEvolucao(obra, taxa: 1, hoje: Self.hoje), mensal = serieMensal(obra.gastos)
        let referencia = mesDeReferencia(obra, hoje: Self.hoje)
        let i = try #require(serie.firstIndex { $0.mes == mes }), j = try #require(mensal.firstIndex { $0.mes == mes })
        escolha.evolucao = mes
        escolha.gastoPorMes = mes
        _ = try await noComValor(raiz, "evolucao", leituraDaEvolucao(serie, indice: i, vendida: false).falado)
        _ = try await noComValor(raiz, "gastoPorMes",
                                 leituraDoGastoPorMes(mensal[j], referencia: referencia, vendida: false).falado)
        let medidas = try await assentadas(raiz)
        let outros = Set(serie.map(\.mes) + mensal.map(\.mes)).subtracting([mes]).map(mesPorExtenso)
        let vazados = nosDaArvore(raiz).flatMap { [$0.accessibilityLabel, $0.accessibilityValue].compactMap { $0 } }
            .filter { texto in outros.contains { texto.hasPrefix($0) } }
        #expect(vazados.isEmpty, "com \(mes) aceso, a voz tem a leitura de outro mês: \(vazados)")
        return medidas
    }

    private func linha(_ cena: String, _ maio: Medidas, _ novembro: Medidas) -> String {
        func bloco(_ nome: String, _ a: Medida, _ b: Medida) -> String {
            "\(nome): leitura \(a.leitura) e \(b.leitura), alto dela \(a.alto) e \(b.alto), gráfico \(a.grafico) e"
                + " \(b.grafico)"
        }
        return "reserva da leitura, \(cena) | maio e novembro, do alto do cabeçalho | "
            + bloco("evolução", maio.evolucao, novembro.evolucao) + " | "
            + bloco("gasto por mês", maio.gastoPorMes, novembro.gastoPorMes)
    }

    /// Na maior letra, as leituras de maio e de novembro têm alturas diferentes, e, com qualquer um dos dois aceso, o
    /// texto da leitura começa no mesmo lugar, e o gráfico também, nos dois blocos.
    @Test func oGraficoNaoAndaComOMesNaMaiorLetra() async throws {
        let desligar = try ligarAAutomacao()
        defer { desligar() }
        let escolha = Escolha()
        let janela = try janela(escolha, letra: .accessibility5)
        defer { janela.isHidden = true }
        let raiz = try #require(janela.rootViewController?.view)

        let maio = try await medir(raiz, escolha, "2026-05"), novembro = try await medir(raiz, escolha, "2026-11")
        let linha = linha("maior letra, 402 pt", maio, novembro)
        FileHandle.standardError.write(Data((linha + "\n").utf8))
        // A condição do teste: as leituras dos dois meses com alturas diferentes.
        #expect(abs(maio.evolucao.leitura - novembro.evolucao.leitura) > 1, "\(linha)")
        #expect(abs(maio.gastoPorMes.leitura - novembro.gastoPorMes.leitura) > 1, "\(linha)")
        // A régua: o texto no alto da reserva, e o gráfico no mesmo lugar.
        #expect(abs(maio.evolucao.alto - novembro.evolucao.alto) < 0.5, "a leitura da evolução saiu do alto: \(linha)")
        #expect(abs(maio.evolucao.grafico - novembro.evolucao.grafico) < 0.5, "a evolução andou: \(linha)")
        #expect(abs(maio.gastoPorMes.alto - novembro.gastoPorMes.alto) < 0.5,
                "a leitura do gasto por mês saiu do alto: \(linha)")
        #expect(abs(maio.gastoPorMes.grafico - novembro.gastoPorMes.grafico) < 0.5, "o gasto por mês andou: \(linha)")
    }

    /// Quantas vezes a reserva montou as leituras escondidas, por gráfico.
    final class Contagem {
        var evolucao = 0
        var gastoPorMes = 0
    }

    /// As leituras escondidas da reserva saem uma vez por dado novo, e não a cada mês aceso: refazer as leituras de
    /// todos os meses (11 aqui, mais de 30 na obra pesada) a cada mês novo do arrasto pesaria no quadro, como a série
    /// da evolução pesava (SerieDaEvolucaoTests). A conta vem pela Environment, definida uma vez na raiz da janela, e é
    /// chamada logo antes de cada leitura escondida: o SwiftUI pode pular o body de um filho com a entrada igual, e uma
    /// conta nele não veria o desperdício. A régua: numa rodada de 3 meses novos, nenhuma leitura escondida refeita.
    ///
    /// A rodada se repete até uma passar na régua, com prazo de 60 s: o SwiftUI monta a comparação de cada tipo numa
    /// fila de fundo, de prioridade baixa, e, até ela ficar pronta, compara a vista por bytes, sem o `==`. As primeiras
    /// rodadas podem refazer tudo, mais ainda com a máquina ocupada (33 e 33 na CI do #174, run 49708326661,
    /// tentativa 1). Com as leituras no body do bloco, toda rodada dá 3 voltas, e o teste cai no fim do prazo.
    @Test func asLeiturasEscondidasNaoSeRefazemACadaMes() async throws {
        let desligar = try ligarAAutomacao()
        defer { desligar() }
        let obra = obra(), serie = serieEvolucao(obra, taxa: 1, hoje: Self.hoje), mensal = serieMensal(obra.gastos)
        let referencia = mesDeReferencia(obra, hoje: Self.hoje)
        let escolha = Escolha(), contagem = Contagem()
        let conta = ContaDaReserva { grafico in
            if grafico == "evolucao" { contagem.evolucao += 1 } else { contagem.gastoPorMes += 1 }
        }
        let janela = try janelaCom(Graficos(obra: obra, hoje: Self.hoje, escolha: escolha)
            .environment(\.contaDaReserva, conta).environment(\.paleta, Paleta()).dynamicTypeSize(.accessibility5))
        defer { janela.isHidden = true }
        let raiz = try #require(janela.rootViewController?.view)

        // A abertura, com novembro aceso nos dois (o último ponto e o mês de referência), e a tela assentada.
        let (ultimo, ultimoMes) = (try #require(serie.indices.last), try #require(mensal.indices.last))
        _ = try await noComValor(raiz, "evolucao", leituraDaEvolucao(serie, indice: ultimo, vendida: false).falado)
        _ = try await noComValor(raiz, "gastoPorMes",
                                 leituraDoGastoPorMes(mensal[ultimoMes], referencia: referencia, vendida: false).falado)
        _ = try await assentadas(raiz)
        let abertura = (evolucao: contagem.evolucao, gastoPorMes: contagem.gastoPorMes)

        // Rodadas de três meses novos, até uma passar na régua. Cada mês espera a leitura nova na árvore e a tela
        // assentada, e é diferente do anterior, também na virada da rodada.
        let meses = ["2026-05", "2026-08", "2026-03"]
        let relogio = ContinuousClock(), prazo = relogio.now + .seconds(60)
        var novos = (evolucao: Int.max, gastoPorMes: Int.max), rodadas: [String] = []
        while novos != (0, 0), relogio.now < prazo {
            let antes = (evolucao: contagem.evolucao, gastoPorMes: contagem.gastoPorMes)
            for mes in meses { _ = try await medir(raiz, escolha, mes) }
            novos = (contagem.evolucao - antes.evolucao, contagem.gastoPorMes - antes.gastoPorMes)
            rodadas.append("\(novos.evolucao) e \(novos.gastoPorMes)")
        }
        let linha = "leituras escondidas da reserva | abertura: evolução \(abertura.evolucao) e gasto por mês"
            + " \(abertura.gastoPorMes), com \(serie.count) e \(mensal.count) meses | em \(meses.count) meses novos:"
            + " evolução \(novos.evolucao) e gasto por mês \(novos.gastoPorMes) | rodadas: "
            + rodadas.joined(separator: ", ")
        FileHandle.standardError.write(Data((linha + "\n").utf8))
        #expect(abertura.evolucao >= serie.count && abertura.gastoPorMes >= mensal.count,
                "a reserva não montou as leituras escondidas na abertura: \(linha)")
        #expect(novos.evolucao == 0, "as leituras escondidas da evolução se refazem a cada mês: \(linha)")
        #expect(novos.gastoPorMes == 0, "as leituras escondidas do gasto por mês se refazem a cada mês: \(linha)")
    }
}

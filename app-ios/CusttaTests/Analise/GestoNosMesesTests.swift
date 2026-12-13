import Testing
import SwiftUI
@testable import Custta
import CusttaNucleo

/* O toque e o arrasto nos gráficos de mês (etapa 4, PR 2b, tarefa 5): o mês sob o dedo, com o miolo deslocado pela calha;
   quando o arrasto começa; e o mês aceso, que segue o mês escolhido (AAAA-MM) quando a série muda. O gesto na tela está em
   CusttaUITests/Analise/GestoNoGastoPorMes.swift. */
@MainActor
struct GestoNosMesesTests {
    /// 21 colunas de 12 pt, com o miolo a 64 pt da esquerda da base (a calha), numa base de 324 pt.
    private let miolo = CGRect(x: 64, y: 10, width: 252, height: 153)

    /// No gasto por mês, o dedo escolhe a coluna em que está, a contar da borda do miolo, e não da base. Na calha, vale o
    /// primeiro mês; depois do miolo, o último.
    @Test func mesSobODedoNasColunas() {
        let mes = { (x: Double) in mesSobODedo(x: x, miolo: self.miolo, meses: 21, disposicao: .colunas) }
        #expect(mes(64.1) == 0 && mes(75.9) == 0 && mes(76.1) == 1, "a 1ª coluna começa na borda do miolo")
        #expect(mes(303.9) == 19 && mes(304.1) == 20, "a última coluna")
        #expect(mes(0) == 0 && mes(63.9) == 0, "na calha, o primeiro mês")
        #expect(mes(316.5) == 20 && mes(324) == 20, "depois do miolo, o último")
    }

    /// Na evolução, o dedo escolhe o ponto mais perto: 21 pontos de 12 em 12 pt, de ponta a ponta do miolo.
    @Test func mesSobODedoNosPontos() {
        let pontos = CGRect(x: 64, y: 10, width: 240, height: 153)
        let mes = { (x: Double) in mesSobODedo(x: x, miolo: pontos, meses: 21, disposicao: .pontos) }
        #expect(mes(64) == 0 && mes(69.9) == 0 && mes(70.1) == 1 && mes(81.9) == 1 && mes(82.1) == 2)
        #expect(mes(297.9) == 19 && mes(298.1) == 20)
        #expect(mes(0) == 0 && mes(400) == 20, "preso às pontas")
    }

    /// O arrasto só começa com o dedo mais na horizontal que na vertical (mais de 1,2 vez).
    @Test func arrastoSoComecaNaHorizontal() {
        let comeca = { (dx: CGFloat, dy: CGFloat) in arrastoNosMesesComeca(velocidade: CGPoint(x: dx, y: dy)) }
        #expect(comeca(300, 0) && comeca(-300, 0), "para a direita e para a esquerda")
        #expect(!comeca(0, 300) && !comeca(0, -300), "na vertical, a tela rola")
        #expect(comeca(130, 100) && comeca(-130, -100), "1,3 de inclinação começa")
        #expect(!comeca(110, 100) && !comeca(110, -100), "1,1 não: a rolagem fica com o gesto")
    }

    /// O mês aceso é o escolhido, guardado pelo AAAA-MM. Com a série maior no começo (um gasto antigo que chega de outro
    /// aparelho), ele segue no mesmo mês, em outro índice. Sem escolha, ou com o mês fora da série, vale o padrão do núcleo:
    /// o mês de referência.
    @Test func mesAcesoSegueOMesEscolhido() {
        let serie = serieDe(["2026-01-05", "2026-03-05", "2026-04-05", "2026-06-05"])
        #expect(serie.map(\.mes) == ["2026-01", "2026-02", "2026-03", "2026-04", "2026-05", "2026-06"])
        #expect(mesAceso(serie, escolhido: nil, referencia: "2026-04") == 3, "sem escolha, o mês de referência")
        #expect(mesAceso(serie, escolhido: "2026-02", referencia: "2026-04") == 1)
        let maior = serieDe(["2025-11-20", "2026-01-05", "2026-03-05", "2026-04-05", "2026-06-05"])
        #expect(maior.count == 8 && mesAceso(maior, escolhido: "2026-02", referencia: "2026-04") == 3,
                "o mesmo mês, em outro índice")
        #expect(mesAceso(serie, escolhido: "2025-11", referencia: "2026-04") == 3, "fora da série, o padrão")
        #expect(mesAceso([], escolhido: "2026-02", referencia: "2026-04") == nil, "sem série, nenhum")
    }

    // MARK: Auxiliares

    /// A série dos gastos de 100 nas datas dadas, com os meses vazios do meio em zero.
    private func serieDe(_ datas: [String]) -> [PontoMensal] {
        let gastos = datas.enumerated().map { i, data in
            ValorJSON.objeto(["id": .texto("g\(i)"), "valor": .numero(100), "topico": .texto("t"), "descricao": .texto(""),
                              "data": .texto(data), "pagamento": .texto("pix")])
        }
        let obra = Obra(arvore: ["id": .texto("o"), "nome": .texto("Casa"), "fase": .texto("construcao"),
                                 "dataInicio": .texto("2025-01-01"), "gastos": .lista(gastos)])
        return serieMensal(obra.gastos)
    }
}

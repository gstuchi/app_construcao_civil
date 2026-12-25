import Foundation
import Observation
import CusttaNucleo

/* O que o Relatório guarda enquanto está na tela, e o que ele faz quando chega um dado novo (etapa 4, PRs 3a e 3a2). */

/// Como um tópico está na lista. Aberto não quer dizer montado: abrir tudo o que a busca acha montaria centenas de gastos de uma vez, e a List
/// segue montando os de fora da tela (sonda S5).
enum AberturaDoTopico: Equatable {
    case fechado
    /// Aberto para a seta e para a voz, com os gastos por montar até chegar à tela.
    case esperando
    /// Com os gastos. Só os que a pessoa abriu com o toque aparecem aos poucos.
    case montado(aosPoucos: Bool)

    var aberto: Bool { self != .fechado }
}

/// Mora no `@State` da tela e some com ela, também na troca de aba, que a desmonta.
@MainActor @Observable final class EstadoDoRelatorio {
    /// Os tópicos que a pessoa abriu fora da busca, pelo id. O que ela fecha durante a busca não mexe neles.
    private(set) var abertos: Set<String>
    /// Com a busca, os tópicos com achados, todos abertos; sem ela, nil.
    private(set) var achados: [TopicoDoRelatorio]?
    /// Os que a pessoa fechou durante a busca. Valem até o filtro mudar, como os dois de baixo.
    private var fechados: Set<String> = []
    /// Os que têm os gastos na lista. Entre uma mudança do filtro e outra, só cresce: um dado novo não desmonta o que se lê.
    private var montados: Set<String>
    private var tocado: String?
    /// A obra inteira, para o filtro.
    @ObservationIgnored private var topicos: [TopicoDoRelatorio] = []
    @ObservationIgnored private var total = 0.0
    /// Aparado e sem acento; vazio, a busca sem texto ou fechada.
    @ObservationIgnored private(set) var filtro = ""
    /// Os que chegaram à tela e esperam os gastos.
    @ObservationIgnored private var pedidos: Set<String> = []

    init(abertos: Set<String> = []) {
        self.abertos = abertos
        montados = abertos
    }

    func abertura(_ topico: String) -> AberturaDoTopico {
        guard achados == nil ? abertos.contains(topico) : !fechados.contains(topico) else { return .fechado }
        return montados.contains(topico) ? .montado(aosPoucos: topico == tocado) : .esperando
    }

    /// O toque da pessoa no cabeçalho. O que ele abre monta na hora, de qualquer tamanho.
    func alternar(_ topico: String) {
        if achados == nil { abertos.formSymmetricDifference([topico]) } else { fechados.formSymmetricDifference([topico]) }
        guard abertura(topico).aberto else { return }
        tocado = topico
        montados.insert(topico)
    }

    /// Todo tópico com achados abre, ou, sem filtro, os que estavam abertos antes da busca. Montam os do alto; os outros, quando chegarem à
    /// tela.
    func filtrar(_ novo: String) {
        filtro = novo
        achados = novo.isEmpty ? nil : achadosDoRelatorio(topicos, filtro: novo, total: total)
        (fechados, montados, tocado, pedidos) = ([], [], nil, [])
        montar { _ in true }
    }

    /// O tópico chegou à tela. Os que pedem na mesma volta da thread principal montam juntos na seguinte; quem não coube pede de novo.
    func pedir(_ topico: String) {
        guard abertura(topico) == .esperando else { return }
        if pedidos.isEmpty {
            DispatchQueue.main.async {
                let daVez = self.pedidos
                self.pedidos = []
                self.montar(daVez.contains)
            }
        }
        pedidos.insert(topico)
    }

    /// De cima para baixo, só até somar 30 gastos: cada um custa uns 2 ms à thread principal, e o filtro muda a cada letra.
    private func montar(_ daVez: (String) -> Bool) {
        var soma = 0
        for topico in achados ?? topicos where soma < 30 && abertura(topico.id) == .esperando && daVez(topico.id) {
            montados.insert(topico.id)
            soma += topico.gastos.count
        }
    }

    /// Os tópicos da obra, na abertura e a cada dado novo. O que a obra não tem mais sai dos abertos: se voltar, volta fechado. Sem nenhum a
    /// tirar, não mexe neles, e a List não se atualiza outra vez.
    func receber(_ novos: [TopicoDoRelatorio], total: Double) {
        (topicos, self.total) = (novos, total)
        let restam = abertos.intersection(novos.map(\.id))
        if restam != abertos { abertos = restam }
        if achados != nil { achados = achadosDoRelatorio(novos, filtro: filtro, total: total) }
    }
}

/// O que a tela faz com um relatório novo.
struct RespostaAoDadoNovo: Equatable {
    /// Levar a lista ao convite.
    var rolar = false
    /// Levar o foco do VoiceOver ao convite, que é o aviso de que os gastos acabaram.
    var focar = false
    /// O que o VoiceOver ouve.
    var falar: String?
}

/// Sem o último gasto, a lista vai ao convite, com ou sem folha por cima. Com gastos, o VoiceOver ouve o total novo, só se a frase
/// mudou. O foco e a fala, só sem folha por cima, como nos Gráficos.
func respostaAoDadoNovo(_ antes: RelatorioDaObra, _ depois: RelatorioDaObra, comFolha: Bool) -> RespostaAoDadoNovo {
    guard !depois.grupos.isEmpty else {
        let acabaram = !antes.grupos.isEmpty
        return RespostaAoDadoNovo(rolar: acabaram, focar: acabaram && !comFolha)
    }
    let resumo = resumoFalado(depois)
    return RespostaAoDadoNovo(falar: comFolha || resumo == resumoFalado(antes) ? nil : resumo)
}

/// "Total da obra, R$ 842.317,45, 46 gastos, corrigido R$ 926.847,69", na ordem da fala dos tópicos.
private func resumoFalado(_ relatorio: RelatorioDaObra) -> String {
    let gastos = relatorio.grupos.reduce(0) { $0 + $1.itens.count }
    return "Total da obra, \(moeda(relatorio.totalBruto)), \(contagemDeGastos(gastos)), corrigido \(moeda(relatorio.totalCorrigido))"
}

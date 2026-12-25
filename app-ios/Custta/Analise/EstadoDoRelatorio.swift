import Observation
import CusttaNucleo

/* O que o Relatório guarda enquanto está na tela, e o que ele faz quando chega um dado novo (etapa 4, PR 3a). */

/// Mora no `@State` da tela e some com ela, também na troca de aba, que a desmonta.
@MainActor @Observable final class EstadoDoRelatorio {
    /// Os tópicos abertos, pelo id.
    private(set) var abertos: Set<String>

    init(abertos: Set<String> = []) { self.abertos = abertos }

    func alternar(_ topico: String) { abertos.formSymmetricDifference([topico]) }

    /// Tira dos abertos o tópico que o relatório não tem mais: se ele voltar, volta fechado. Sem nenhum a tirar, não mexe em nada, e a
    /// List não se atualiza outra vez.
    func podar(_ relatorio: RelatorioDaObra) {
        let restam = abertos.intersection(relatorio.grupos.map(\.topico))
        if restam != abertos { abertos = restam }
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

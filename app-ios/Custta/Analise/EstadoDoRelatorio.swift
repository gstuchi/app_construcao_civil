import Observation
import CusttaNucleo

/* O que o Relatório guarda enquanto está na tela (etapa 4, PR 3a). */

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

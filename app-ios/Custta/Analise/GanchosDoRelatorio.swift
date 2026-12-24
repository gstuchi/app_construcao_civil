#if DEBUG
import SwiftUI

/* Os ganchos de Debug do Relatório (etapa 4, PR 3a): só com o argumento do teste. */

/// Os tópicos que a tela já abre abertos (`-custta.topicosAbertos terreno,revest`).
var topicosAbertosDoTeste: Set<String> {
    Set((UserDefaults.standard.string(forKey: "custta.topicosAbertos") ?? "").split(separator: ",").map(String.init))
}

extension View {
    /// A posição segurada na List do Relatório (`-custta.rolagemDoRelatorio <y>`), pela âncora da List da obra
    /// (RolagemFixaDaLista). A âncora vale uma vez por abertura do app, e a obra, que abre por baixo, gastaria o `-custta.rolagem`:
    /// o argumento do Relatório só vira o dela quando esta tela monta. Fica no domínio dos argumentos, que não vai ao disco.
    func rolagemFixaDoRelatorio() -> some View {
        let padroes = UserDefaults.standard
        var argumentos = padroes.volatileDomain(forName: UserDefaults.argumentDomain)
        if argumentos["custta.rolagem"] == nil, let y = argumentos["custta.rolagemDoRelatorio"] {
            argumentos["custta.rolagem"] = y
            padroes.setVolatileDomain(argumentos, forName: UserDefaults.argumentDomain)
        }
        return rolagemFixaDaLista()
    }
}
#endif

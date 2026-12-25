#if DEBUG
import SwiftUI
import CusttaNucleo

/* Os ganchos de Debug do Relatório (etapa 4, PR 3a): só com o argumento do teste. */

/// Os tópicos que a tela já abre abertos (`-custta.topicosAbertos terreno,revest`).
var topicosAbertosDoTeste: Set<String> {
    Set((UserDefaults.standard.string(forKey: "custta.topicosAbertos") ?? "").split(separator: ",").map(String.init))
}

/// Quantos gastos o tópico gigante tem (`-custta.topicoGigante <N>`); zero, sem o argumento.
func topicoGiganteDoTeste(em padroes: UserDefaults = .standard) -> Int { padroes.integer(forKey: "custta.topicoGigante") }

extension Obra {
    /// A obra com N gastos num tópico só, para a S4: a medida à mão, no iPhone, de uma célula da List com 150, 300 e 566 gastos. Nenhum
    /// teste de tela abre com ele. Recebe o tópico de mais gastos (no empate, o que aparece primeiro), e os dos outros entram na ordem do
    /// documento até dar N. Só junta, nunca tira: com N até o tamanho desse tópico, a obra sai igual; com mais do que ela tem, sobra um só.
    func comTopicoGigante(_ n: Int) -> Obra {
        var contagem: [(topico: String, gastos: Int)] = []
        for g in gastos {
            if let i = contagem.firstIndex(where: { $0.topico == g.topico }) { contagem[i].gastos += 1 } else { contagem.append((g.topico, 1)) }
        }
        guard let maior = contagem.max(by: { $0.gastos < $1.gastos }), n > maior.gastos else { return self }
        var obra = self, faltam = n - maior.gastos
        for i in gastos.indices where faltam > 0 && gastos[i].topico != maior.topico {
            obra.gastos[i].topico = maior.topico
            faltam -= 1
        }
        return obra
    }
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

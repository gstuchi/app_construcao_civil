import SwiftUI
import CusttaNucleo

/* A costura das telas da análise (etapa 4) com o resto do app: elas moram nesta pasta e chegam ao app só por aqui (spec da
   etapa 4, "Telas"). Gráficos e Relatório são empurrados no caminho de Obras, sobre a obra, como a tela Orçamento
   (`RotaDeObras.analise`), e o + da cápsula lança gasto nessa obra (confirmação 6). Os Gráficos abrem pelo bloco dos gastos
   por tópico da obra (a porta, 2c); o Relatório ganha a porta com a fileira de portas do 3b, e até lá só a abertura de
   Debug chega a ele (`CUSTTA_ABRIR=graficos:<id>` e `relatorio:<id>`, no PrincipalView, que abre as duas). Os Gráficos já
   são a tela de verdade (`TelaDosGraficos`, 2a); o Relatório é uma tela provisória, que a de verdade troca no
   `DestinoDaAnalise` no 3a. O "Vale a pena?" não passa por aqui: é uma aba, que chega no 4a com a cápsula de três abas. */

/// Uma tela da análise de uma obra, empurrada no caminho de Obras.
enum TelaDaAnalise: Hashable, Sendable {
    case graficos(String)
    case relatorio(String)

    /// A obra da tela: o + da cápsula lança gasto nela, como na tela Orçamento.
    var obraId: String {
        switch self {
        case .graficos(let id), .relatorio(let id): return id
        }
    }

    /// O título da barra.
    var titulo: String {
        switch self {
        case .graficos: return "Gráficos"
        case .relatorio: return "Relatório"
        }
    }
}

/// Para onde cada tela da análise leva no caminho de Obras: a única peça que as telas de verdade trocam fora delas. Os
/// Gráficos são a tela de verdade desde o 2a; o Relatório, a provisória até o 3a. Sem a obra (apagada aqui ou em outro
/// aparelho), a tela e a obra saem do caminho, de volta a Obras, como na tela Orçamento (`OrcamentoView.swift:31`).
struct DestinoDaAnalise: View {
    let tela: TelaDaAnalise
    @Binding var caminho: [RotaDeObras]
    @Environment(ModeloApp.self) private var modelo

    var body: some View {
        Group {
            if modelo.sincronizador.estado.obras.contains(where: { $0.id == tela.obraId }) {
                switch tela {
                case .graficos(let id): TelaDosGraficos(obraId: id)
                case .relatorio: TelaProvisoriaDaAnalise(tela: tela)
                }
            } else if !modelo.sincronizador.dadosCarregados {
                ProgressView()                               // aberta antes de os dados chegarem
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Color.clear.onAppear { caminho.removeAll { $0.obraId == tela.obraId } }
            }
        }
        // Saiu do caminho (voltou, ou a obra sumiu): o próximo empurrão roda a entrada de novo.
        .onDisappear { if !caminho.contains(.analise(tela)) { EntradasDaAnalise.rodadas.remove(tela) } }
    }
}

/// As telas da análise que já rodaram a entrada do anel e continuam no caminho. Só a aba escolhida fica montada
/// (PrincipalView): voltar de outra aba recria a tela, sem empurrão, e o `@State` dela não lembra a entrada. Vive enquanto o
/// app está aberto; a tela sai daqui quando sai do caminho.
@MainActor enum EntradasDaAnalise {
    static var rodadas: Set<TelaDaAnalise> = []
}

/// A tela provisória do Relatório, só pela abertura de Debug: o título na barra e o nome da obra, até a tela de verdade
/// trocar esta no `DestinoDaAnalise` (3a).
struct TelaProvisoriaDaAnalise: View {
    let tela: TelaDaAnalise
    @Environment(ModeloApp.self) private var modelo
    @Environment(\.paleta) private var paleta

    var body: some View {
        let obra = modelo.sincronizador.estado.obras.first { $0.id == tela.obraId }
        ScrollView {
            Text(obra?.nome ?? "")
                .font(.title3.weight(.semibold))
                .foregroundStyle(paleta.cor(.texto))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16)
                .accessibilityIdentifier("obraDaAnalise")
        }
        .containerBackground(.clear, for: .navigation)
        .navigationTitle(tela.titulo)
        .navigationBarTitleDisplayMode(.inline)
    }
}

#if DEBUG
extension TelaDaAnalise {
    /// A tela do gancho de abertura dos testes de tela, do laudo e da conferência visual: `graficos:<id>` ou `relatorio:<id>`;
    /// nil para as outras aberturas (`obra:`, `orcamento:`, `afazeres:`) e sem o id.
    init?(gancho: String) {
        let partes = gancho.split(separator: ":", maxSplits: 1).map(String.init)
        guard partes.count == 2, !partes[1].isEmpty else { return nil }
        switch partes[0] {
        case "graficos": self = .graficos(partes[1])
        case "relatorio": self = .relatorio(partes[1])
        default: return nil
        }
    }
}
#endif

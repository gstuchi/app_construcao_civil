import SwiftUI
import CusttaNucleo

/// As linhas do vazio, centradas: a frase do site e, 2 pt abaixo, a dica do app, que na vendida não vem (parte1.css:238-240). São
/// as do vazio dos Gráficos, embaixo do trilho, e as do convite do Relatório, que tem ainda o ícone, 8 pt acima da frase. O ícone
/// sai na letra de acessibilidade, como no `CartaoDeEstado`.
///
/// O elemento do VoiceOver é de quem usa, com a `voz` daqui: nos Gráficos, o anel dele contorna as linhas; no Relatório, o bloco.
struct LinhasDoVazio: View {
    var icone: String? = nil
    let dica: String?
    @Environment(\.paleta) private var paleta
    @Environment(\.vidro) private var vidro
    @Environment(\.dynamicTypeSize) private var letra

    /// O que o VoiceOver lê no lugar das linhas.
    var voz: String { [gastoVazioDosGraficos, dica].compactMap { $0 }.joined(separator: " ") }

    var body: some View {
        VStack(spacing: 2) {
            if let icone, !letra.isAccessibilitySize {
                Image(decorative: icone)
                    .resizable().frame(width: 34, height: 34)
                    .foregroundStyle(paleta.cor(vidro.secundario))
                    .padding(.bottom, 6)            // com os 2 da pilha, 8 até a frase
            }
            Text(gastoVazioDosGraficos)
                .font(.body.weight(.semibold))
                .foregroundStyle(paleta.cor(.texto))
            if let dica {
                Text(dica)
                    .font(.subheadline)
                    .foregroundStyle(paleta.cor(vidro.secundario))
            }
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity)
        .padding(EdgeInsets(top: 14, leading: 4, bottom: 6, trailing: 4))
    }
}

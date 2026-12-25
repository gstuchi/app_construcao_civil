import SwiftUI

/// A cápsula com o nome da obra embaixo do título (o `.subtit` do mockup, parte1.css:145-146): o vidro do conteúdo, que
/// abraça o nome, em subheadline no secundário do vidro, com o texto a 34 pt da borda; 28 pt de altura numa linha e o raio
/// dela (a pílula), e recuo de 10 e raio de 32 na letra de acessibilidade. O nome que quebra não perde o canto. Não é a
/// `CapsulaDeMetadados` da obra (o `.ob-meta`, com 10 e 12 de recuo em cima e embaixo): esta é mais baixa.
struct CapsulaDaObra: View {
    let nome: String
    @Environment(\.paleta) private var paleta
    @Environment(\.vidro) private var vidro
    @Environment(\.dynamicTypeSize) private var letra

    var body: some View {
        let grande = letra.isAccessibilitySize
        Text(nome)
            .font(.subheadline)
            .foregroundStyle(paleta.cor(vidro.secundario))
            .fixedSize(horizontal: false, vertical: true)
            // 5, e não os 4 do CSS: a linha de 20 do `--sh` tem 1 pt de entrelinha em cima e embaixo, que o Text não tem (na
            // letra de acessibilidade, a linha de 58 é a da letra).
            .padding(.vertical, grande ? 10 : 5)
            .padding(.horizontal, Grade.recuo)
            .superficie(.conteudo, em: .rect(cornerRadius: grande ? 32 : 14))
            // Um elemento com o quadro da cápsula, e não só o do texto.
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("obraDaAnalise")
    }
}

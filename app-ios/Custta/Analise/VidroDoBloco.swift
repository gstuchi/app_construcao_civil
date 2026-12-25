import SwiftUI

/* O vidro de um bloco que pode ficar muito mais alto que a tela (etapa 4, PR 3a): um tópico aberto com dezenas de gastos. No iOS 26.5,
   com o fundo parado, o vidro de mais de 8.192 px de altura, o maior tamanho de textura do simulador, não aparece: o bloco ficava
   sem ele ao rolar, com Reduzir movimento ligado e nos prints. Por isso o vidro tem um tamanho máximo e acompanha a tela por dentro
   do bloco. Os cantos só aparecem onde o bloco começa e acaba, e não há emenda. */

/// Quanto do bloco o vidro cobre, e onde ele começa, contado do alto do bloco.
enum FaixaDoVidro {
    /// Cobre a tela mais alta (956 pt) com sobra dos dois lados, e em 3x são 5.700 px.
    static let maior: CGFloat = 1_900
    /// O quanto, no mínimo, fica fora da tela a ponta do vidro que não é a do bloco.
    static let folga: CGFloat = 300
    /// O vidro anda aos degraus: na maioria dos quadros da rolagem, nada muda nele.
    static let passo: CGFloat = 300

    static func altura(doBloco altura: CGFloat) -> CGFloat { min(altura, maior) }

    /// `alto` é o lugar do alto do bloco na tela, negativo quando ele já passou do alto dela.
    static func inicio(noBlocoDe altura: CGFloat, alto: CGFloat) -> CGFloat {
        let sobra = altura - self.altura(doBloco: altura)
        return min(max(0, ((-alto - folga) / passo).rounded(.down) * passo), sobra)
    }
}

struct VidroDoBloco: View {
    @Environment(\.dynamicTypeSize) private var letra

    var body: some View {
        GeometryReader { bloco in
            let altura = bloco.size.height
            Color.clear
                .frame(height: FaixaDoVidro.altura(doBloco: altura))
                .superficie(.conteudo, em: RoundedRectangle(cornerRadius: Grade.raioDoBloco(letra)))
                .visualEffect { vidro, lugar in
                    vidro.offset(y: FaixaDoVidro.inicio(noBlocoDe: altura, alto: lugar.frame(in: .global).minY))
                }
        }
    }
}

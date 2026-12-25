import UIKit

/* Provoca numa lista o laço de rolagem do gancho antigo da rolagem fixa (24/11, o -56), para os testes provarem que o app o lê no
   próprio log. A letra da janela troca, a lista repõe a rolagem a cada volta do passe de layout, e o aviso (KVO) a desfaz de dentro
   do passe. Com o aviso puxando sempre para o mesmo ponto, a lista não tem célula nova para montar e a briga acaba em duas voltas;
   puxando para dois pontos alternados, cada volta monta outras células, e ela não acaba. O UIKit a corta em 100 voltas, escreve a
   frase no log e o app segue vivo. (O outro tipo de laço, o da linha que se mede diferente a cada volta, derruba o app em 100
   voltas.) */
@MainActor
enum ProvocadorDoLaco {
    /// Fora da função: o aviso é uma closure @Sendable, e ela não pode mudar uma variável capturada.
    private static var puxando = false
    private static var ajustes = 0

    struct Provocacao {
        /// Os ajustes do aviso em cada troca de letra. A volta tem 2: uma troca sem laço fica em torno de 20, e uma com laço, em
        /// torno de 200.
        var ajustes: [Int] = []
        var lacos: Int { ajustes.filter { $0 >= 150 }.count }
    }

    /// Troca a letra até a lista entrar em laço. O laço depende da geometria: cada par de trocas muda o lugar da lista (perto do
    /// alto ou no meio), e depois a distância entre os dois pontos.
    static func provocar(na lista: UICollectionView) async -> Provocacao {
        var feita = Provocacao()
        guard let janela = lista.window else { return feita }
        let comeco = lista.contentOffset
        for i in 0..<12 where feita.lacos == 0 {
            let distancia = [260.0, 500, 900][i / 4]
            let sobra = max(0, lista.contentSize.height - lista.bounds.height - distancia)
            let alto = i / 2 % 2 == 0 ? min(441, sobra) : sobra / 2
            feita.ajustes.append(await trocar(janela, lista, i % 2 == 0 ? .accessibilityLarge : .large, alto, distancia))
        }
        // A cena segue de onde estava: sem a letra trocada e na mesma rolagem.
        janela.traitOverrides.remove(UITraitPreferredContentSizeCategory.self)
        // A lista mede as linhas de novo e desfaz a rolagem devolvida cedo demais: repete até ela ficar.
        for _ in 0..<20 {
            try? await Task.sleep(for: .milliseconds(100))
            lista.setContentOffset(comeco, animated: false)
            try? await Task.sleep(for: .milliseconds(100))
            if abs(lista.contentOffset.y - comeco.y) < 1 { break }
        }
        return feita
    }

    private static func trocar(_ janela: UIWindow, _ lista: UICollectionView, _ letra: UIContentSizeCategory, _ alto: Double,
                               _ distancia: Double) async -> Int {
        lista.setContentOffset(CGPoint(x: 0, y: alto), animated: false)
        lista.layoutIfNeeded()
        ajustes = 0
        let aviso = lista.observe(\.contentOffset, options: [.new]) { rolada, _ in
            MainActor.assumeIsolated {
                guard !puxando, ajustes < 1000 else { return }
                puxando = true
                rolada.contentOffset.y = alto + Double((ajustes / 2) % 2) * distancia
                ajustes += 1
                puxando = false
            }
        }
        janela.traitOverrides.preferredContentSizeCategory = letra
        // O SwiftUI refaz a lista no quadro seguinte.
        try? await Task.sleep(for: .milliseconds(400))
        aviso.invalidate()
        return ajustes
    }
}

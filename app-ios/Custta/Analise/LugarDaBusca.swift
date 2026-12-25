import SwiftUI
import UIKit

/* O lugar da lista com a busca do Relatório aberta (etapa 4, PR 3a2): o campo ou o chip logo abaixo da barra, para os achados ficarem acima
   do teclado. Quem anda é a rolagem do UIKit: o scrollTo da List não rola uma linha que já está na tela. A `PonteDaRolagem`, da obra, não
   serve aqui: ela também segura a linha do alto quando a letra muda. */
@MainActor final class LugarDaBusca {
    /// A linha da busca, a de baixo do título.
    private static let linha = IndexPath(item: 1, section: 0)
    private weak var lista: UICollectionView?
    private var alvo: CGFloat?
    private var comODedo = false

    /// A List, achada por uma vista de dentro dela.
    func conhecer(_ marca: UIView) {
        var vista = marca.superview
        while let atual = vista, !(atual is UICollectionView) { vista = atual.superview }
        if let lista = vista as? UICollectionView { self.lista = lista }
    }

    /// O vão entre a barra e o campo ou o chip: 14 pt, fora do desfoque dela. O véu da borda (`BordaDeRolagem`) vai até 140 pt da tela, e no
    /// iPhone sem recorte a barra acaba em 74: ali o vão é de 22, para o texto passar de 4,5:1 também com Reduzir transparência.
    var vao: CGFloat { max(14, 96 - (lista?.adjustedContentInset.top ?? 96)) }

    /// Leva a linha a 3 pt da barra, ou o mais perto disso que o fim da lista deixa. Com a linha fora da vista, vai de uma vez. Devolve se
    /// ela já está lá: chamada a cada quadro, só anda de novo se o alvo mudou ou se a rolagem parou antes dele.
    @discardableResult func levar(animado: Bool) -> Bool {
        guard let lista, let quadro = lista.layoutAttributesForItem(at: Self.linha)?.frame else { return false }
        let y = deslocamento(levando: quadro.offsetBy(dx: 0, dy: -3), a: 0, recuoDeCima: lista.adjustedContentInset.top,
                             recuoDeBaixo: lista.adjustedContentInset.bottom, altura: lista.bounds.height, conteudo: lista.contentSize.height)
        if abs(lista.contentOffset.y - y) <= 0.5 { return true }
        if !(lista.isScrollAnimating && alvo == y) { rolar(lista, y, animado) }
        return false
    }

    /// O alto da lista, com a busca fechada.
    func irAoAlto(animado: Bool) {
        if let lista { rolar(lista, -lista.adjustedContentInset.top, animado) }
    }

    private func rolar(_ lista: UICollectionView, _ y: CGFloat, _ animado: Bool) {
        alvo = y
        let aVista = (lista.layoutAttributesForItem(at: Self.linha)?.frame.maxY ?? 0) > lista.contentOffset.y + lista.adjustedContentInset.top
        lista.setContentOffset(CGPoint(x: lista.contentOffset.x, y: y), animated: animado && aVista)
    }

    // MARK: O dedo na lista

    /// O dedo arrasta a lista agora. A que ainda desliza depois dele não conta: levá-la ao lugar a para ali.
    private(set) var arrastando = false

    func mudou(_ fase: ScrollPhase) {
        arrastando = fase == .interacting
        comODedo = arrastando || fase == .tracking || fase == .decelerating
    }

    /// O campo andou: o teclado fecha com ele meia tela além da tela, a regra da busca da obra. Só com o dedo na lista: quando os dados
    /// mudam, o campo pula sem ninguém rolar.
    func fechaOTeclado(_ campo: CGRect) -> Bool {
        guard comODedo, let janela = lista?.window?.bounds else { return false }
        return ObraView.campoForaDaJanela(campo, janela: janela)
    }
}

/// A marca no fundo da linha da busca, uma vista vazia: apresenta a List ao lugar. Ela também deixa o anel do VoiceOver do tamanho da peça,
/// e não da linha inteira.
struct MarcaDoLugar: UIViewRepresentable {
    let lugar: LugarDaBusca

    final class Vista: UIView {
        weak var lugar: LugarDaBusca?
        override func didMoveToWindow() {
            super.didMoveToWindow()
            if window != nil { lugar?.conhecer(self) }
        }
    }

    func makeUIView(context: Context) -> Vista {
        let vista = Vista()
        vista.isUserInteractionEnabled = false
        vista.lugar = lugar
        return vista
    }

    func updateUIView(_ uiView: Vista, context: Context) {}
}

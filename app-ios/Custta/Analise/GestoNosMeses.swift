import SwiftUI
import UIKit
import CusttaNucleo

/* O toque e o arrasto nos gráficos de mês (etapa 4, PR 2b, tarefa 5; spec, "Toque e arrasto nos meses"; mockup,
   `ligarGrafico`, parte1.js:206-243). O gráfico inteiro é o alvo, com os valores do eixo e a linha dos meses. O dedo escolhe
   o mês da coluna em que está (na evolução, o ponto mais perto), preso ao primeiro e ao último.
   - O toque escolhe o mês.
   - O arrasto só assume quando o dedo anda na horizontal, por `UIGestureRecognizerRepresentable`, como o
     `ArrastoParaApagar`. Assim a tela rola quando o dedo começa no gráfico e anda na vertical, e o voltar pela borda segue
     com o sistema. A sonda S1 provou os três na CI do iOS 26, antes de a tela existir (plano do marco 2, "Sondas na CI do
     iOS 26"). Ao contrário do `ArrastoParaApagar`, ele não guarda os 20 pt da borda esquerda: o gráfico fica dentro do
     bloco, longe da borda, e o toque que começa nela não chega a ele.
   - Durante o arrasto, o fundo para, como na rolagem (`PausasDoFundo.mudou`).
   - Durante o arrasto, o gesto segue com as closures de quando ele começou: o SwiftUI só entrega o `ArrastoNosMeses` novo
     entre um gesto e outro (medido no iOS 26.5 e no 27). Quem recebe o mês lê o estado na hora da chamada, e não o valor
     que o `body` guardou na closure.
   A vibração de seleção a cada mês novo fica com o bloco, que sabe qual é o mês aceso. */

/// O mês sob o dedo, com `x` no espaço da base e o miolo medido nela. No gasto por mês, é a coluna que contém o dedo; na
/// evolução, o ponto mais perto (`mesNaColuna` e `mesNoPonto`, do núcleo). Na calha e depois do miolo, vale o primeiro e o
/// último mês.
func mesSobODedo(x: Double, miolo: CGRect, meses: Int, disposicao: DisposicaoDosMeses) -> Int {
    switch disposicao {
    case .colunas: mesNaColuna(x: x, inicio: miolo.minX, largura: miolo.width, meses: meses)
    case .pontos: mesNoPonto(x: x, inicio: miolo.minX, largura: miolo.width, meses: meses)
    }
}

/// O arrasto nos meses só começa com o dedo andando mais na horizontal que na vertical (|dx| > 1,2·|dy|, como o
/// `ArrastoParaApagar`).
func arrastoNosMesesComeca(velocidade: CGPoint) -> Bool {
    abs(velocidade.x) > abs(velocidade.y) * 1.2
}

/// O pan do UIKit dos gráficos de mês. Avisa quando o arrasto começa e quando termina e, entre os dois, devolve o x do dedo
/// no espaço da view do gesto.
struct ArrastoNosMeses: UIGestureRecognizerRepresentable {
    let comecou: () -> Void
    let mudou: (CGFloat) -> Void
    let terminou: () -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordenador { Coordenador() }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.delegate = context.coordinator
        return pan
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {
        switch recognizer.state {
        case .began:
            comecou()
            mudou(context.converter.localLocation.x)
        case .changed: mudou(context.converter.localLocation.x)
        case .ended, .cancelled: terminou()
        default: break
        }
    }

    @MainActor final class Coordenador: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard let pan = gestureRecognizer as? UIPanGestureRecognizer else { return false }
            return arrastoNosMesesComeca(velocidade: pan.velocity(in: pan.view))
        }
    }
}

/// O toque e o arrasto sobre a view inteira: `escolher` recebe o x do dedo no espaço dela. Sem `escolher`, não há gesto.
struct GestoNosMeses: ViewModifier {
    let escolher: ((CGFloat) -> Void)?
    @Environment(\.pausasDoFundo) private var pausas

    func body(content: Content) -> some View {
        if let escolher {
            content
                .contentShape(Rectangle())
                .onTapGesture(coordinateSpace: .local) { escolher($0.x) }
                // O fundo para no começo do arrasto e volta no fim, como na rolagem.
                .gesture(ArrastoNosMeses(comecou: { pausas?.mudou(.interacting) }, mudou: escolher,
                                         terminou: { pausas?.mudou(.idle) }))
        } else {
            content
        }
    }
}

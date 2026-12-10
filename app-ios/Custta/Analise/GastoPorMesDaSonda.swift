import SwiftUI
import UIKit
import CusttaNucleo

/* Sonda S1 do 2b (plano do marco 2, "Sondas na CI do iOS 26"), só no ramo `proto/`: um gasto por mês provisório no fim dos
   Gráficos, com o gesto do spec (`:384-388`). O toque escolhe o mês. O arrasto só assume quando o dedo anda na horizontal,
   por `UIGestureRecognizerRepresentable`, como o `ArrastoParaApagar`, e fora dos 20 pt da borda esquerda. Cada mês novo
   vibra, e o fundo para durante o arrasto.

   A sonda prova três coisas na VM do iOS 26:
   - a tela rola quando o dedo começa no gráfico e anda na vertical;
   - o arrasto para a direita troca o mês e não vira o voltar do sistema, que no iOS 26 também começa no meio da tela;
   - o voltar pela borda, na altura do gráfico, segue funcionando.
   O desenho não é o do mockup: só as colunas, para o dedo ter onde cair. */

/// O gasto por mês da sonda: uma coluna por mês da `serieMensal`, o mês escolhido aceso, o valor dele acima.
struct GastoPorMesDaSonda: View {
    let serie: [PontoMensal]
    @Binding var escolhido: Int?
    @Environment(\.pausasDoFundo) private var pausas
    @State private var largura: CGFloat = 0

    var body: some View {
        let mes = min(escolhido ?? serie.count - 1, serie.count - 1)
        let maior = max(serie.map(\.total).max() ?? 1, 1)
        VStack(alignment: .leading, spacing: 8) {
            Text("\(serie[mes].mes) · \(moeda(serie[mes].total))")
                .font(.footnote.monospaced())
            HStack(alignment: .bottom, spacing: 2) {
                ForEach(serie.indices, id: \.self) { i in
                    Rectangle()
                        .fill(i == mes ? Color.green : Color.gray.opacity(0.4))
                        .frame(maxWidth: .infinity)
                        .frame(height: max(2, 160 * serie[i].total / maior))
                }
            }
            .frame(height: 160, alignment: .bottom)
            .contentShape(Rectangle())
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { largura = $0 }
            .onTapGesture(coordinateSpace: .local) { escolher($0.x) }
            .gesture(ArrastoNosMeses(mudou: { x in
                pausas?.mudou(.interacting)
                escolher(x)
            }, terminou: {
                pausas?.mudou(.idle)
            }))
            .sensoryFeedback(.selection, trigger: escolhido)
            .accessibilityElement()
            .accessibilityLabel("Gasto por mês")
            .accessibilityValue("\(mes) de \(serie.count): \(serie[mes].mes)")
            .accessibilityIdentifier("gastoPorMes")
        }
    }

    private func escolher(_ x: CGFloat) {
        let i = mesNaColuna(x: Double(x), inicio: 0, largura: Double(largura), meses: serie.count)
        if i != escolhido { escolhido = i }
    }
}

/// O pan do UIKit dos gráficos de mês: começa só num arrasto mais horizontal que vertical (|dx| > 1,2·|dy|, como o
/// `ArrastoParaApagar`) e fora dos 20 pt da borda esquerda (o voltar do sistema). Vertical fica com a rolagem. Devolve o x
/// do dedo no espaço do gráfico.
struct ArrastoNosMeses: UIGestureRecognizerRepresentable {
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
        case .began, .changed: mudou(context.converter.localLocation.x)
        case .ended, .cancelled, .failed: terminou()
        default: break
        }
    }

    @MainActor final class Coordenador: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard let pan = gestureRecognizer as? UIPanGestureRecognizer else { return false }
            if let janela = pan.view?.window, pan.location(in: janela).x < 20 { return false }
            let v = pan.velocity(in: pan.view)
            return abs(v.x) > abs(v.y) * 1.2
        }
    }
}

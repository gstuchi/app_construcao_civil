#if DEBUG
import SwiftUI

/* O gancho do laudo que para uma cena dos Gráficos pelo bloco, e não por pt (conselho de 09/12, 4ª decisão). Com o
   `-custta.blocoNoAlto <bloco>`, a tela rola até o bloco pedido e o segura com o alto dele a 140 pt do alto da tela, onde
   começa a faixa medida das cenas roladas. Com a evolução acima do gasto por mês (2c), a cena do mês fica no mesmo
   lugar. Se o conteúdo acaba antes (o gasto por mês é o último bloco, e na letra padrão é mais baixo que a tela), a
   rolagem para no fim, com o bloco inteiro à vista.
   Como a rolagem fixa do teste (`RolagemFixaDoTeste`, Componentes.swift), ele segura a rolagem até alguém arrastar, e só
   existe com o argumento e sem folha na cena, como a `rolagemFixaSemFolha`: no iOS 26, rolar a tela atrás de uma folha
   parou a thread principal de 14 a 21 s. Não vai junto com o `-custta.rolagem`: cada um poria o seu `.scrollPosition`. */

/// O bloco que o laudo pede no alto; nil sem o argumento ou com folha na cena.
let blocoNoAltoDoTeste: String? = ProcessInfo.processInfo.environment["CUSTTA_FOLHA"] == nil
    ? UserDefaults.standard.string(forKey: "custta.blocoNoAlto") : nil

/// Onde o alto do bloco pedido fica, em pontos a partir do alto da tela: o começo da faixa medida do laudo.
let altoDaFaixaDoLaudo: CGFloat = 140

/// O espaço de coordenadas da pilha dos Gráficos, em que o alto de um bloco não muda com a rolagem.
let pilhaDosGraficos = "pilhaDosGraficos"

extension View {
    /// Mede o alto do bloco na pilha, se ele for o pedido pelo laudo.
    @ViewBuilder func blocoDoLaudo(_ nome: String, alto: Binding<CGFloat?>) -> some View {
        if blocoNoAltoDoTeste == nome {
            onGeometryChange(for: CGFloat.self) { $0.frame(in: .named(pilhaDosGraficos)).minY } action: { alto.wrappedValue = $0 }
        } else {
            self
        }
    }

    /// Rola até o bloco pedido e o segura no alto; sem o argumento, nada (a tela fica como em Release).
    @ViewBuilder func blocoNoAltoDoLaudo(_ alto: CGFloat?) -> some View {
        if blocoNoAltoDoTeste != nil { modifier(BlocoNoAlto(alto: alto)) } else { self }
    }
}

/// O que o gancho lê da rolagem: onde ela está (a rolagem mais o recuo de cima, como na `RolagemFixaDoTeste`), o recuo de
/// cima, que é o da barra, e a altura do conteúdo.
private struct MedidaDaRolagem: Equatable {
    var rolagem: CGFloat
    var recuo: CGFloat
    var altura: CGFloat
}

/// A rolagem que segura o bloco no alto. A pedida é a que põe o alto dele a 140 pt do alto da tela; quando o conteúdo acaba
/// antes, a rolagem para no fim.
private struct BlocoNoAlto: ViewModifier {
    let alto: CGFloat?
    @State private var posicao = ScrollPosition(edge: .top)
    @State private var recuo: CGFloat = 0
    @State private var segurando = true

    /// A rolagem que põe o alto do bloco nos 140 pt, com o recuo de cima dado; nil antes de o bloco ser medido.
    private func pedida(recuo: CGFloat) -> CGFloat? { alto.map { max(0, $0 + recuo - altoDaFaixaDoLaudo) } }

    func body(content: Content) -> some View {
        content
            .scrollPosition($posicao)
            // A pedida nova (o bloco medido, a barra, a letra, os dados que chegam): vai até ela 0,3 s depois, como a
            // `RolagemFixaDoTeste`, que espera a tela assentar antes do primeiro `scrollTo`.
            .task(id: pedida(recuo: recuo)) {
                guard let pedida = pedida(recuo: recuo), segurando else { return }
                try? await Task.sleep(for: .milliseconds(300))
                guard !Task.isCancelled, segurando else { return }
                posicao.scrollTo(y: pedida)
            }
            // A rolagem que sai da pedida volta, e o conteúdo que cresce depois (a rolagem tinha parado no fim do conteúdo
            // curto) leva a ela de novo. Parada no fim, antes da pedida, a rolagem não muda mais, e o gancho sossega.
            .onScrollGeometryChange(for: MedidaDaRolagem.self) {
                MedidaDaRolagem(rolagem: $0.contentOffset.y + $0.contentInsets.top, recuo: $0.contentInsets.top,
                                altura: $0.contentSize.height)
            } action: { antes, agora in
                recuo = agora.recuo
                guard segurando, let pedida = pedida(recuo: agora.recuo) else { return }
                if agora.altura != antes.altura || abs(agora.rolagem - pedida) > 0.5 { posicao.scrollTo(y: pedida) }
            }
            .onScrollPhaseChange { _, fase in if fase == .interacting { segurando = false } }
    }
}

/// O mês que o teste de tela da reserva de altura acende nos dois gráficos de mês ao abrir os Gráficos
/// (`-custta.mesAceso AAAA-MM`), sem arrasto: o XCUIElement não tem `increment()` no iOS, e o arrasto perde toques na
/// VM lenta do iOS 26.5. Nil sem o argumento.
let mesAcesoPeloTeste: String? = UserDefaults.standard.string(forKey: "custta.mesAceso")

extension View {
    /// Acende o mês do teste nos dois gráficos ao abrir a tela; sem o argumento, nada.
    func acendeOMesDoTeste(evolucao: Binding<String?>, gastoPorMes: Binding<String?>) -> some View {
        onAppear {
            guard let mes = mesAcesoPeloTeste else { return }
            evolucao.wrappedValue = mes
            gastoPorMes.wrappedValue = mes
        }
    }
}
#endif

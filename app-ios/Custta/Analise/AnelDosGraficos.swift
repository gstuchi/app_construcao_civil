import SwiftUI
import CusttaNucleo

/* O anel dos Gráficos (spec da etapa 4, "Gráficos"; mockup, parte1.js:69-87), desenhado em Shape: o trilho embaixo (o
   texto a 14%, conselho de 08/12) e, por cima, cada pedaço, na ordem dos arcos do núcleo, com o aro atrás da ponta. O
   pedaço é um traço de pontas redondas que monta no anterior: a ponta de trás cobre o fim dele, e o aro (um disco na cor
   do separador, 2,5 pt maior que a ponta, desenhado antes do pedaço) deixa um crescente entre os dois. A medida é a do
   mockup numa caixa de 240 pt (raio 100, traço 28), escalada para a caixa da tela; os arcos e os pisos vêm do núcleo,
   nessa medida. */

/// A circunferência do meio do traço na caixa de 240 pt: a medida em que o núcleo dá os pisos dos arcos.
let circunferenciaDoAnel = 2 * Double.pi * 100

/// O traço de um pedaço, em frações da volta a partir do topo, no sentido do relógio: do centro da ponta de trás ao da
/// ponta da frente (cada ponta passa meia espessura do centro). O pedaço sozinho é o anel inteiro, sem ponta e sem aro.
struct TracoDoPedaco: Equatable {
    /// O índice do pedaço na lista do núcleo.
    let pedaco: Int
    let inicio: Double
    let comprimento: Double
    let inteiro: Bool
}

/// Os traços do anel, na ordem em que se desenham (cada um por cima do anterior), só dos pedaços com arco: a ponta de trás
/// de cada um fica meia espessura depois do começo do arco dele, e a da frente, meia espessura depois do fim, embaixo da
/// ponta do seguinte; a do último fecha no topo, rente à do primeiro (parte1.js:77-80). O piso do último é a espessura
/// (núcleo), e ele nunca passa do topo.
func tracosDoAnel(_ arcos: [ArcoDoPedaco]) -> [TracoDoPedaco] {
    let cheios = arcos.indices.filter { arcos[$0].fim > arcos[$0].inicio }
    if cheios.count == 1 { return [TracoDoPedaco(pedaco: cheios[0], inicio: 0, comprimento: 1, inteiro: true)] }
    let ponta = espessuraDoAnel / 2 / circunferenciaDoAnel
    return cheios.map { i in
        let inicio = arcos[i].inicio + ponta, fim = i == cheios.last ? 1 - ponta : arcos[i].fim + ponta
        return TracoDoPedaco(pedaco: i, inicio: inicio, comprimento: max(0, fim - inicio), inteiro: false)
    }
}

/// A medida do anel numa caixa: a do mockup (caixa de 240 pt, raio 100, traço 28, aro 2,5 além da ponta), escalada pelo
/// lado menor, com o centro no da caixa.
private struct MedidaDoAnel {
    let centro: CGPoint
    let escala: Double

    init(_ rect: CGRect) {
        centro = CGPoint(x: rect.midX, y: rect.midY)
        escala = min(rect.width, rect.height) / 240
    }

    var raio: Double { 100 * escala }
    var meiaEspessura: Double { espessuraDoAnel / 2 * escala }
    var raioDoAro: Double { (espessuraDoAnel / 2 + 2.5) * escala }

    /// O ângulo de uma fração da volta, a partir do topo: na tela, com y para baixo, o ângulo cresce no sentido do relógio.
    static func angulo(_ fracao: Double) -> Double { -Double.pi / 2 + 2 * Double.pi * fracao }

    /// O ponto numa fração da volta e num raio.
    func ponto(_ fracao: Double, raio: Double) -> CGPoint {
        let angulo = Self.angulo(fracao)
        return CGPoint(x: centro.x + raio * cos(angulo), y: centro.y + raio * sin(angulo))
    }
}

/// A forma de um pedaço: o traço de pontas redondas como área (o arco engrossado, com meio disco em cada ponta), para
/// pintar e para furar o trilho com a mesma borda; o traço de comprimento zero é um disco. Inteiro, é o anel todo.
struct FormaDoPedaco: Shape {
    let inicio: Double
    let comprimento: Double
    let inteiro: Bool

    init(_ traco: TracoDoPedaco) {
        inicio = traco.inicio
        comprimento = traco.comprimento
        inteiro = traco.inteiro
    }

    /// O anel inteiro: o trilho e o pedaço sozinho.
    static let anel = FormaDoPedaco(TracoDoPedaco(pedaco: 0, inicio: 0, comprimento: 1, inteiro: true))

    func path(in rect: CGRect) -> Path {
        let m = MedidaDoAnel(rect), meia = m.meiaEspessura
        var p = Path()
        if inteiro {
            // A borda de fora no sentido do relógio e a de dentro ao contrário: o miolo fica vazio na regra do não zero.
            let topo = Angle.radians(MedidaDoAnel.angulo(0))
            p.move(to: m.ponto(0, raio: m.raio + meia))
            p.addRelativeArc(center: m.centro, radius: m.raio + meia, startAngle: topo, delta: .radians(2 * .pi))
            p.closeSubpath()
            p.move(to: m.ponto(0, raio: m.raio - meia))
            p.addRelativeArc(center: m.centro, radius: m.raio - meia, startAngle: topo, delta: .radians(-2 * .pi))
            p.closeSubpath()
            return p
        }
        let fim = inicio + comprimento
        let a = MedidaDoAnel.angulo(inicio), b = MedidaDoAnel.angulo(fim)
        // A borda de fora até o fim, a ponta da frente (para a frente, no sentido do relógio), a borda de dentro de volta e a
        // ponta de trás.
        p.move(to: m.ponto(inicio, raio: m.raio + meia))
        p.addRelativeArc(center: m.centro, radius: m.raio + meia, startAngle: .radians(a), delta: .radians(b - a))
        p.addRelativeArc(center: m.ponto(fim, raio: m.raio), radius: meia, startAngle: .radians(b), delta: .radians(.pi))
        p.addRelativeArc(center: m.centro, radius: m.raio - meia, startAngle: .radians(b), delta: .radians(a - b))
        p.addRelativeArc(center: m.ponto(inicio, raio: m.raio), radius: meia, startAngle: .radians(a + .pi), delta: .radians(.pi))
        p.closeSubpath()
        return p
    }
}

/// O aro atrás da ponta de trás de um pedaço (parte1.js:83): um disco 2,5 pt maior que a ponta, na cor do separador,
/// desenhado antes do pedaço; à vista, sobra um crescente sobre o pedaço anterior.
struct AroDaPonta: Shape {
    let inicio: Double

    func path(in rect: CGRect) -> Path {
        let m = MedidaDoAnel(rect), centro = m.ponto(inicio, raio: m.raio), r = m.raioDoAro
        return Path(ellipseIn: CGRect(x: centro.x - r, y: centro.y - r, width: 2 * r, height: 2 * r))
    }
}

/// O trilho: o anel inteiro, embaixo dos pedaços. No modo de marcas apagadas (laudo, só Debug), furado pela forma deles: no
/// print sem marcas, o fundo de cada pedaço é a placa, e não o trilho (conselho de 08/12). Sem furo, o círculo inteiro.
struct TrilhoDoAnel: Shape {
    let furos: [TracoDoPedaco]

    func path(in rect: CGRect) -> Path {
        furos.reduce(FormaDoPedaco.anel.path(in: rect)) { $0.subtracting(FormaDoPedaco($1).path(in: rect)) }
    }
}

/// O anel desenhado: o trilho e, por cima, o aro e o pedaço de cada traço, na ordem do núcleo, nas cores do anel. Ocupa a
/// caixa quadrada que recebe (a tarefa 3 põe a placa, o meio e o tamanho). No modo de marcas apagadas, a tinta dos pedaços
/// some e o trilho fura; o aro fica nos dois prints.
struct AnelDePedacos: View {
    let pedacos: [PedacoDoAnel]
    @Environment(\.paleta) private var paleta
    #if DEBUG
    @Environment(\.marcasApagadas) private var apagadas
    #else
    private let apagadas = false
    #endif

    var body: some View {
        let tracos = tracosDoAnel(arcosDoAnel(pedacos, circunferencia: circunferenciaDoAnel))
        ZStack {
            // O texto a 14%, como o trilho da barra do orçamento e o da faixa do "Vale a pena?".
            TrilhoDoAnel(furos: apagadas ? tracos : []).fill(paleta.cor(.texto).opacity(0.14))
            ForEach(tracos, id: \.pedaco) { traco in
                if !traco.inteiro {
                    AroDaPonta(inicio: traco.inicio).fill(paleta.cor(.anelSeparador))
                }
                FormaDoPedaco(traco).fill(paleta.cor(corDoPedaco(pedacos[traco.pedaco])).opacity(apagadas ? 0 : 1))
            }
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

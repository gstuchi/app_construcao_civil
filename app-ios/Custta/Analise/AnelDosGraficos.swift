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

/// O anel parado dos Gráficos (tarefa 3): a placa atrás, um disco 8 pt maior que a caixa (parte1.css:353), para as cores
/// ficarem a 3:1 com a aurora; o anel; e, no meio, o total gasto e quantos tópicos (o `meioDoAnel` do núcleo). 240 pt; na
/// letra de acessibilidade, 300, sem o meio, que não cabe no furo (a leitura do pedaço escolhido vem embaixo, na tarefa 5).
/// Onde não cabe com 6 pt de folga de cada lado da placa (375 pt de tela na letra máxima), o maior que cabe: 279, perto dos
/// 280 do mockup, que também deixa a placa longe da grade. Centrado na largura. A caixa inclui a placa: na tela, o anel do
/// mockup fica 4 pt abaixo do título e 14 acima da lista, medidos sem ela (parte1.css:244).
struct AnelParado: View {
    let pedacos: [PedacoDoAnel]
    @Environment(\.paleta) private var paleta
    @Environment(\.dynamicTypeSize) private var letra

    var body: some View {
        let grande = letra.isAccessibilitySize
        let total = pedacos.reduce(0) { $0 + $1.bruto }, topicos = pedacos.reduce(0) { $0 + $1.topicos.count }
        ZStack {
            AnelDePedacos(pedacos: pedacos)
            if !grande { MeioDoAnelParado(meio: meioDoAnel(total: total, topicos: topicos)) }
        }
        .padding(8)
        // A placa (o tom chapado do `placa()`, sem desfoque), em disco.
        .background(paleta.cor(.placa), in: Circle())
        .aspectRatio(1, contentMode: .fit)
        .frame(maxWidth: (grande ? 300 : 240) + 16)
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity)
    }
}

/// O meio do anel parado: "total gasto", o total curto e quantos tópicos, centrados, com 38 pt de recuo dos lados
/// (parte1.css:246-249). O rótulo e a contagem crescem com a letra, sem limite de linhas (cabem numa até a maior letra fora
/// da de acessibilidade, em que o meio some); o total encolhe para caber, como o `cabe` do mockup.
private struct MeioDoAnelParado: View {
    let meio: MeioDoAnel
    @Environment(\.paleta) private var paleta
    @Environment(\.vidro) private var vidro

    var body: some View {
        VStack(spacing: 0) {
            Text(meio.rotulo).font(.footnote.weight(.medium)).foregroundStyle(paleta.cor(vidro.secundario))
            ValorDoMeioDoAnel(texto: meio.valor)
            Text(meio.detalhe).font(.footnote).foregroundStyle(paleta.cor(vidro.secundario))
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, 38)
    }
}

/// O sinal e o resto do total curto do meio ("R$ 842 mil" dá "" e "842 mil"; "R$ 1,38 mi", "" e "1,38 mi"), sem partir
/// na vírgula: no total curto ela é a decimal do "mil" ou do "mi", e abaixo de mil o mockup também mostra os centavos no
/// tamanho do número (parte1.js:386). O `partesDoValor` do número mono faria de ",38 mi" centavos. Nil sem "R$".
func partesDoTotalCurto(_ texto: String) -> (sinal: String, resto: String)? {
    guard let rs = texto.range(of: "R$") else { return nil }
    return (String(texto[..<rs.lowerBound]), texto[rs.upperBound...].trimmingCharacters(in: .whitespaces))
}

/// O dinheiro do meio do anel no número mono do bloco (22 pt; 40 na letra máxima): o total curto, e na tarefa 5 o valor do
/// pedaço escolhido. O R$ menor, na linha do número, como o `textoMono` do `ValorEmDinheiro`, e o resto inteiro no tamanho
/// do número. Numa linha, encolhe até o R$ chegar a 11 pt, como o dinheiro do app (a guarda de texto cortado o aceita).
private struct ValorDoMeioDoAnel: View {
    let texto: String
    @Environment(\.paleta) private var paleta
    @Environment(\.dynamicTypeSize) private var letra

    var body: some View {
        let medidas = TamanhoDoNumero.bloco.medidas(corpo: corpoDoTexto(letra))
        let fonte = { (tamanho: CGFloat) in Font.system(size: tamanho, weight: .semibold, design: .monospaced) }
        let partes = partesDoTotalCurto(texto)
        let sinal = Text(partes?.sinal ?? "").font(fonte(medidas.numero))
        let moeda = partes == nil ? Text("") : Text("\(Text("R"))\(Text("$").kerning(0.22 * medidas.moeda))").font(fonte(medidas.moeda))
        let resto = Text(partes?.resto ?? texto).font(fonte(medidas.numero)).tracking(-0.035 * medidas.numero)
        Text("\(sinal)\(moeda)\(resto)")
            .foregroundStyle(paleta.cor(.texto))
            .lineLimit(1)
            .minimumScaleFactor(medidas.fatorMinimo)
            .accessibilityLabel(texto)
    }
}

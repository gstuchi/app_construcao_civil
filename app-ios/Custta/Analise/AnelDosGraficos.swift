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
    /// Meia espessura de um traço de `espessura` pt na caixa de 240 (28; o escolhido pelo toque, 34), na escala.
    func meia(_ espessura: Double) -> Double { espessura / 2 * escala }
    /// O raio do aro atrás da ponta de um traço de `espessura` pt: 2,5 pt além da ponta.
    func raioDoAro(_ espessura: Double) -> Double { (espessura / 2 + 2.5) * escala }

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
    /// A espessura do traço na caixa de 240 pt: 28; o escolhido pelo toque, 34. Anima com o toque.
    var espessura: Double

    init(_ traco: TracoDoPedaco, espessura: Double = espessuraDoAnel) {
        inicio = traco.inicio
        comprimento = traco.comprimento
        inteiro = traco.inteiro
        self.espessura = espessura
    }

    var animatableData: Double {
        get { espessura }
        set { espessura = newValue }
    }

    /// O anel inteiro: o trilho e o pedaço sozinho.
    static let anel = FormaDoPedaco(TracoDoPedaco(pedaco: 0, inicio: 0, comprimento: 1, inteiro: true))

    func path(in rect: CGRect) -> Path {
        let m = MedidaDoAnel(rect), meia = m.meia(espessura)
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
    /// A espessura do traço do pedaço: o aro passa 2,5 pt da ponta dele (19,5 no escolhido, parte1.css:269). Anima com ele.
    var espessura = espessuraDoAnel

    var animatableData: Double {
        get { espessura }
        set { espessura = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let m = MedidaDoAnel(rect), centro = m.ponto(inicio, raio: m.raio), r = m.raioDoAro(espessura)
        return Path(ellipseIn: CGRect(x: centro.x - r, y: centro.y - r, width: 2 * r, height: 2 * r))
    }
}

/// O trilho: o anel inteiro, embaixo dos pedaços. No modo de marcas apagadas (laudo, só Debug), furado pela forma deles: no
/// print sem marcas, o fundo de cada pedaço é a placa, e não o trilho (conselho de 08/12). Sem furo, o círculo inteiro.
struct TrilhoDoAnel: Shape {
    let furos: [FormaDoPedaco]

    func path(in rect: CGRect) -> Path {
        furos.reduce(FormaDoPedaco.anel.path(in: rect)) { $0.subtracting($1.path(in: rect)) }
    }
}

/// A entrada do anel (spec da etapa 4, "Entrada"; mockup, parte1.js:89-95): cada pedaço sai do topo e gira no sentido do
/// relógio até o lugar dele, em 1,2 s, na curva (0, 0, .58, 1), 0,1 s depois do anterior. A opacidade sobe só no 1º quarto,
/// na mesma curva (a do CSS vale entre dois quadros-chave). Antes da vez dele, o pedaço fica no topo, apagado.
enum EntradaDoAnel {
    static let duracao = 1.2
    static let passo = 0.1
    static let curva = CurvaBezier(x1: 0, y1: 0, x2: 0.58, y2: 1)

    /// O giro do pedaço de `ordem` (na ordem do desenho) no instante `t` da entrada, em segundos: 0 no topo, 1 no lugar.
    static func giro(_ ordem: Int, em t: Double) -> Double { curva.y((t - passo * Double(ordem)) / duracao) }

    /// A opacidade dele no instante `t`: de 0 a 1 no 1º quarto do giro.
    static func opacidade(_ ordem: Int, em t: Double) -> Double { curva.y((t - passo * Double(ordem)) / (duracao / 4)) }

    /// Quando acaba a entrada de `pedacos` pedaços: no fim do giro do último.
    static func fim(_ pedacos: Int) -> Double { passo * Double(max(0, pedacos - 1)) + duracao }
}

/// Um pedaço (o aro e a forma) na entrada: girado de volta para o topo pelo que falta do giro, em torno do centro do anel,
/// e com a opacidade no conjunto, como no grupo do mockup (o aro fica escondido atrás da ponta). Parado, nada muda.
private struct GiroDaEntrada: ViewModifier {
    /// Onde a ponta de trás assenta, em fração da volta a partir do topo.
    let inicio: Double
    let giro: Double
    let opacidade: Double

    func body(content: Content) -> some View {
        let girado = content.rotationEffect(.degrees(-360 * inicio * (1 - giro)))
        if opacidade < 1 {
            girado.compositingGroup().opacity(opacidade)
        } else {
            girado
        }
    }
}

/// O anel desenhado: o trilho e, por cima, o aro e o pedaço de cada traço, na ordem do núcleo, nas cores do anel. Ocupa a
/// caixa quadrada que recebe (a tarefa 3 põe a placa, o meio e o tamanho). No modo de marcas apagadas, a tinta dos pedaços
/// some e o trilho fura; o aro fica nos dois prints. Com `instante`, o anel no instante da entrada, em segundos; o anel
/// inteiro (um pedaço só) não tem entrada, como no mockup, que não gira o círculo. Com `escolhido` (o toque C, tarefa 5), o
/// pedaço escolhido engrossa (34 pt, com o aro de 19,5) e vem à frente com o aro, por `zIndex`; os outros apagam pela cor.
struct AnelDePedacos: View {
    let pedacos: [PedacoDoAnel]
    var instante: Double? = nil
    var escolhido: Int? = nil
    @Environment(\.paleta) private var paleta
    #if DEBUG
    @Environment(\.marcasApagadas) private var apagadas
    #else
    private let apagadas = false
    #endif

    var body: some View {
        let tracos = tracosDoAnel(arcosDoAnel(pedacos, circunferencia: circunferenciaDoAnel))
        let t = tracos.count > 1 ? instante : nil
        // Só vale o escolhido que tem traço (o de bruto zero, ou o que sumiu com dado novo, conta como nenhum).
        let escolhido = tracos.contains { $0.pedaco == self.escolhido } ? self.escolhido : nil
        // O escolhido engrossa 3 pt de cada lado: 34 pt (parte1.js:82).
        let espessura = { (traco: TracoDoPedaco) in traco.pedaco == escolhido ? espessuraDoAnel + 6 : espessuraDoAnel }
        ZStack {
            // O texto a 14%, como o trilho da barra do orçamento e o da faixa do "Vale a pena?".
            TrilhoDoAnel(furos: apagadas ? tracos.map { FormaDoPedaco($0, espessura: espessura($0)) } : [])
                .fill(paleta.cor(.texto).opacity(0.14))
            ForEach(Array(tracos.enumerated()), id: \.element.pedaco) { ordem, traco in
                ZStack {
                    if !traco.inteiro {
                        AroDaPonta(inicio: traco.inicio, espessura: espessura(traco)).fill(paleta.cor(.anelSeparador))
                    }
                    FormaDoPedaco(traco, espessura: espessura(traco))
                        .fill(cor(traco, escolhido: escolhido).opacity(apagadas ? 0 : 1))
                }
                .modifier(GiroDaEntrada(inicio: traco.inicio, giro: t.map { EntradaDoAnel.giro(ordem, em: $0) } ?? 1,
                                        opacidade: t.map { EntradaDoAnel.opacidade(ordem, em: $0) } ?? 1))
                // O escolhido vem à frente com o aro (parte1.js:381, spec "Anel"): a ponta da frente dele cobre o seguinte.
                .zIndex(traco.pedaco == escolhido ? 1 : 0)
            }
        }
        .aspectRatio(1, contentMode: .fit)
    }

    /// A cor de um pedaço: a dele; com outro escolhido, apagada pela cor, 26% dela e 74% do `AnelApagado`, opaca, como o
    /// `color-mix(in srgb, …)` do mockup (parte1.css:268; spec "Anel": `Color.mix`, sem `opacity` nem filtro no grupo).
    private func cor(_ traco: TracoDoPedaco, escolhido: Int?) -> Color {
        let cor = paleta.cor(corDoPedaco(pedacos[traco.pedaco]))
        guard let escolhido, escolhido != traco.pedaco else { return cor }
        return cor.mix(with: paleta.cor(.anelApagado), by: 0.74, in: .device)
    }
}

/// A folga da placa em volta da caixa do anel, de cada lado (parte1.css:353).
let folgaDaPlaca = 8.0

/// O pedaço sob o dedo, num toque na placa de `lado` pt (a caixa do anel e a folga dela): na faixa de toque, 44 pt no raio
/// em volta do meio do traço (spec, "Anel"; na caixa de 240, de 78 a 122 do centro, com o traço de 86 a 114), na escala da
/// caixa, o pedaço do ângulo (o `pedacoNoAnel` do núcleo). Fora da faixa, nenhum: no furo fica o "Ver gastos".
func pedacoSobODedo(_ ponto: CGPoint, lado: Double, arcos: [ArcoDoPedaco]) -> Int? {
    let escala = (lado - 2 * folgaDaPlaca) / 240, x = ponto.x - lado / 2, y = ponto.y - lado / 2
    guard abs((x * x + y * y).squareRoot() - 100 * escala) <= 22 * max(1, escala) else { return nil }
    return pedacoNoAnel(x: x, y: y, arcos: arcos)
}

/// A animação do toque: a do mockup, na cor e na espessura (`transition: stroke-width .2s ease-out, stroke .2s ease-out`,
/// parte1.css:262); com Reduzir movimento, nenhuma: o pedaço só engrossa e os outros só apagam (spec, "Reduzir movimento").
func animacaoDoToque(_ opcoes: OpcoesDoAparelho) -> Animation? { opcoes.reduzirMovimento ? nil : .easeOut(duration: 0.2) }

/// O meio do anel na tela: o do pedaço escolhido (o nome dele, o do tópico ou "Outros · N tópicos", com o "Ver gastos" fora
/// do "Outros"), ou o total. O escolhido que não existe mais, ou ficou sem gasto (dado novo), conta como nenhum.
func meioDoAnelNaTela(_ pedacos: [PedacoDoAnel], topicos: [String: Topico], escolhido: Int?) -> MeioDoAnel {
    let total = pedacos.reduce(0) { $0 + $1.bruto }
    guard let i = escolhido, pedacos.indices.contains(i), pedacos[i].bruto > 0 else {
        return meioDoAnel(total: total, topicos: pedacos.reduce(0) { $0 + $1.topicos.count })
    }
    return meioDoAnel(pedaco: pedacos[i], nome: nomeDoPedaco(pedacos[i], topicos: topicos), total: total)
}

/// O resumo do anel para o VoiceOver, no rótulo do contêiner (spec `:392`): o total, quantos tópicos e o maior tópico, que é
/// o 1º do `gastoPorTopico`, e não o do 1º pedaço: o fixo "Outros" vai sempre para o cinza, no fim do anel, mas, quando é o
/// maior tópico, é ele o maior ("o maior é Outros, 40%").
func resumoDoAnelNaTela(_ gastos: [GastoDoTopico], topicos: [String: Topico]) -> String {
    guard let maior = gastos.first else { return "" }
    return resumoFaladoDoAnel(total: gastos.reduce(0) { $0 + $1.bruto }, topicos: gastos.count,
                              maior: topicos[maior.id]?.nome ?? maior.id, brutoDoMaior: maior.bruto)
}

/// Os itens do anel para o VoiceOver (spec da etapa 4, "VoiceOver"; a lista de itens do Croqui, parte1.html:91): um por
/// pedaço com traço, na ordem da lista, no quadro do pedaço, com o `itemFaladoDoAnel` ("Terreno, 38%, R$ 319.847,85"). O
/// toque duplo abre a folha do tópico, como a linha da lista; o "Outros" diz quantos tópicos junta e não abre nada (o
/// caminho para eles são as linhas cinzas). Vêm antes do meio e do "Ver gastos". O dedo continua escolhendo o pedaço sob
/// ele: os itens estão dentro do anel, que recebe o toque também sobre eles (o `.onTapGesture` do `AnelParado`).
///
/// A ordem da lista vai em grupos de três. O SwiftUI compara a prioridade só pelo sinal da parte inteira (medido no iOS
/// 27: 3, 2 e 1 empatam, e 0,5 vale 0) e, entre iguais, ordena pela posição na tela, que poria o "Outros", no alto à
/// esquerda, antes do Terreno. Os grupos, com 1, 0 e -1, e os itens de cada um, também com 1, 0 e -1, dão nove lugares
/// para os até 7 pedaços (os 6 maiores e o "Outros"). O iOS 26.5 segue a ordem das vistas, que já é a da lista; a CI, no
/// iOS 26, não pega a ordem do 27, que fica numa guarda do Node.
private struct ItensDoAnel: View {
    let pedacos: [PedacoDoAnel]
    let topicos: [String: Topico]
    let abrir: (PedacoDoAnel) -> Void

    var body: some View {
        GeometryReader { geometria in
            let caixa = CGRect(origin: .zero, size: geometria.size), total = pedacos.reduce(0) { $0 + $1.bruto }
            let tracos = tracosDoAnel(arcosDoAnel(pedacos, circunferencia: circunferenciaDoAnel)).sorted { $0.pedaco < $1.pedaco }
            let grupos = stride(from: 0, to: tracos.count, by: 3).map { Array(tracos[$0 ..< min($0 + 3, tracos.count)]) }
            ForEach(grupos.indices, id: \.self) { n in
                ZStack {
                    ForEach(grupos[n].indices, id: \.self) { k in
                        item(grupos[n][k], caixa: caixa, total: total).accessibilitySortPriority(Double(1 - k))
                    }
                }
                .accessibilityElement(children: .contain)
                .accessibilitySortPriority(Double(1 - n))
            }
        }
        // Um contêiner só dos itens, para os grupos não se misturarem ao meio (a ordem contra ele vem do `AnelParado`).
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("itensDoAnel")
    }

    /// O item de um pedaço, no quadro do traço dele.
    private func item(_ traco: TracoDoPedaco, caixa: CGRect, total: Double) -> some View {
        let pedaco = pedacos[traco.pedaco], quadro = FormaDoPedaco(traco).path(in: caixa).boundingRect
        return Color.clear
            .frame(width: quadro.width, height: quadro.height)
            .position(x: quadro.midX, y: quadro.midY)
            .accessibilityElement()
            .accessibilityLabel(itemFaladoDoAnel(pedaco: pedaco, nome: nomeDoPedaco(pedaco, topicos: topicos), total: total))
            .modifier(AcaoDoItemDoAnel(abrir: pedaco.outros ? nil : { abrir(pedaco) }))
            .accessibilityIdentifier("pedacoDoAnel-\(traco.pedaco)")
    }
}

/// O toque duplo de um item do anel: abre a folha do tópico, como botão; o "Outros", sem ação, fica só o texto.
private struct AcaoDoItemDoAnel: ViewModifier {
    let abrir: (() -> Void)?

    func body(content: Content) -> some View {
        if let abrir {
            content.accessibilityAddTraits(.isButton).accessibilityAction(.default, abrir)
        } else {
            content
        }
    }
}

/// O anel parado dos Gráficos (tarefa 3): a placa atrás, um disco 8 pt maior que a caixa (parte1.css:353), para as cores
/// ficarem a 3:1 com a aurora; o anel; e, no meio, o total gasto e quantos tópicos (o `meioDoAnel` do núcleo). 240 pt; na
/// letra de acessibilidade, 300, sem o meio, que não cabe no furo (a leitura do pedaço escolhido vem embaixo, na tarefa 5).
/// Onde não cabe com 6 pt de folga de cada lado da placa (375 pt de tela na letra máxima), o maior que cabe: 279, perto dos
/// 280 do mockup, que também deixa a placa longe da grade. Centrado na largura. A caixa inclui a placa: na tela, o anel do
/// mockup fica 4 pt abaixo do título e 14 acima da lista, medidos sem ela (parte1.css:244).
///
/// A entrada (tarefa 4) roda desde o instante em `entrada`, que a tela guarda (ela começa quando a tela é empurrada, e o
/// anel que nasce com dado novo não gira); a entrada põe nil quando acaba, e um toque no anel a encerra. Segue o fundo
/// (`animaFundo`): com Reduzir movimento, Pouca Energia ou calor, o anel aparece pronto. O meio não entra girando.
///
/// O toque C (tarefa 5): um toque na faixa do traço escolhe o pedaço (`escolhido`, que a tela guarda: a lista acende a linha
/// dele), e o meio mostra o dele, com o "Ver gastos ›"; o 2º toque no mesmo pedaço solta, e num outro troca. Um toque
/// durante a entrada só a encerra: o pedaço sob o dedo ainda não chegou ao lugar dele.
struct AnelParado: View {
    let pedacos: [PedacoDoAnel]
    /// Os tópicos da pessoa, para o nome do pedaço escolhido.
    let topicos: [String: Topico]
    @Binding var entrada: Date?
    @Binding var escolhido: Int?
    /// O "Ver gastos ›" do escolhido: abre a folha do tópico.
    let verGastos: (PedacoDoAnel) -> Void
    /// O lado da placa, para achar o pedaço sob o dedo.
    @State private var lado = 0.0
    @Environment(\.paleta) private var paleta
    @Environment(\.opcoes) private var opcoes
    @Environment(\.dynamicTypeSize) private var letra
    #if DEBUG
    /// `-custta.entradaLenta <n>`: a entrada n vezes mais lenta, para o teste de tela fotografar e tocar no meio dela.
    @AppStorage("custta.entradaLenta") private var lenta = 1.0
    #else
    private let lenta = 1.0
    #endif

    init(pedacos: [PedacoDoAnel], topicos: [String: Topico] = [:], entrada: Binding<Date?> = .constant(nil),
         escolhido: Binding<Int?> = .constant(nil), verGastos: @escaping (PedacoDoAnel) -> Void = { _ in }) {
        self.pedacos = pedacos
        self.topicos = topicos
        _entrada = entrada
        _escolhido = escolhido
        self.verGastos = verGastos
    }

    var body: some View {
        let grande = letra.isAccessibilitySize, lentidao = lenta > 0 ? lenta : 1
        let arcos = arcosDoAnel(pedacos, circunferencia: circunferenciaDoAnel), tracos = tracosDoAnel(arcos).count
        let inicio = opcoes.animaFundo && tracos > 1 ? entrada : nil, fim = EntradaDoAnel.fim(tracos)
        TimelineView(.animation(minimumInterval: nil, paused: inicio == nil)) { contexto in
            let t = inicio.map { contexto.date.timeIntervalSince($0) / lentidao }
            ZStack {
                AnelDePedacos(pedacos: pedacos, instante: t, escolhido: escolhido)
                // Os itens do VoiceOver, um por pedaço, no quadro dele (tarefa 7), na caixa do anel e antes do meio na ordem
                // das vistas: o iOS 26.5 segue essa ordem, e não a prioridade (num overlay, ou depois do meio, com prioridade
                // 1, o meio vinha primeiro); o 27 vai pela posição, que também põe os itens primeiro (começam no alto do anel).
                ItensDoAnel(pedacos: pedacos, topicos: topicos, abrir: verGastos)
                if !grande {
                    MeioDoAnelParado(meio: meioDoAnelNaTela(pedacos, topicos: topicos, escolhido: escolhido)) {
                        if let i = escolhido, pedacos.indices.contains(i) { verGastos(pedacos[i]) }
                    }
                }
            }
            // Também quando o anel nasce depois do fim (a entrada que ficou sem dono): o relógio para no 1º quadro.
            .onChange(of: t.map { $0 >= fim } ?? false, initial: true) { _, acabou in if acabou { entrada = nil } }
        }
        .padding(folgaDaPlaca)
        // A placa (o tom chapado do `placa()`, sem desfoque), em disco.
        .background(paleta.cor(.placa), in: Circle())
        .contentShape(Circle())
        .onTapGesture(coordinateSpace: .local) { ponto in
            // Durante a entrada, o toque só a encerra (pelo relógio: a entrada que ficou sem dono não come o toque).
            if let inicio, Date.now.timeIntervalSince(inicio) / lentidao < fim {
                entrada = nil
                return
            }
            guard let i = pedacoSobODedo(ponto, lado: lado, arcos: arcos) else { return }
            // O 2º toque no mesmo pedaço solta; num outro, troca (parte1.js:391).
            withAnimation(animacaoDoToque(opcoes)) { escolhido = escolhido == i ? nil : i }
        }
        .onGeometryChange(for: Double.self) { $0.size.width } action: { lado = $0 }
        .aspectRatio(1, contentMode: .fit)
        .frame(maxWidth: (grande ? 300 : 240) + 16)
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity)
    }
}

/// O meio do anel parado: "total gasto", o total curto e quantos tópicos, centrados, com 38 pt de recuo dos lados
/// (parte1.css:246-249); com um pedaço escolhido, o nome dele, o valor sem centavos, o "% da obra" e, fora do "Outros", o
/// "Ver gastos ›" (parte1.js:388-389). O rótulo fica numa linha, com reticências (o `NomeDoMeioDoAnel`): o nome do pedaço
/// em mais linhas cairia no traço. A contagem, ou o "% da obra", cresce com a letra, sem limite de linhas (cabe numa até a
/// maior letra fora da de acessibilidade, em que o meio some); o total encolhe para caber, como o `cabe` do mockup.
private struct MeioDoAnelParado: View {
    let meio: MeioDoAnel
    let verGastos: () -> Void
    @Environment(\.paleta) private var paleta
    @Environment(\.vidro) private var vidro

    var body: some View {
        VStack(spacing: 0) {
            // O rótulo, o valor e o detalhe num elemento só, como a leitura da letra máxima (LeituraDoAnel): o valor solto
            // dava "Label not human-readable" na auditoria de descrição (AuditoriaDosGraficos.swift). A voz diz o valor
            // inteiro, com centavos, e o "<1%" por extenso (o `falado` do núcleo).
            VStack(spacing: 0) {
                NomeDoMeioDoAnel(texto: meio.rotulo)
                ValorDoMeioDoAnel(texto: meio.valor)
                Text(meio.detalhe).font(.footnote).foregroundStyle(paleta.cor(vidro.secundario))
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel(meio.falado)
            // 4 pt abaixo do "% da obra" (parte1.css:250).
            if meio.verGastos { BotaoVerGastos(grande: false, acao: verGastos).padding(.top, 4) }
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, 38)
    }
}

/// O rótulo do meio do anel (o nome do pedaço escolhido, ou "total gasto"): numa linha, com reticências, como o `.cr` do
/// mockup (parte1.css:247), em até 128 pt, para ficar dentro do furo até a maior letra fora da de acessibilidade. Os 128 pt
/// vêm da xxxL, em que a corda do furo na altura do nome mede 132,5, e valem para todas as letras; o corte começa na xL.
/// Pela largura natural dos 21 tópicos padrão e do "Outros · N tópicos": na L, nenhum sai cortado (o maior, o "Aluguel de
/// máquina", tem 122 pt); na xL, ele (138) e o "Outros · 12 tópicos" (132); na xxL, também o "Materiais básicos" (136), o
/// "Outros · 2 tópicos" e o "Outros · 8 tópicos" (139); na xxxL, também o "Documentação" (132) e o "Esq. de alumínio"
/// (141), 7 ao todo. O nome inteiro está na linha acesa da lista e na voz.
private struct NomeDoMeioDoAnel: View {
    let texto: String
    @Environment(\.paleta) private var paleta
    @Environment(\.vidro) private var vidro

    var body: some View {
        Text(texto).font(.footnote.weight(.medium)).foregroundStyle(paleta.cor(vidro.secundario))
            .lineLimit(1).frame(maxWidth: 128)
    }
}

/// O sinal e o resto do total curto do meio ("R$ 842 mil" dá "" e "842 mil"; "R$ 1,38 mi", "" e "1,38 mi"), sem partir
/// na vírgula: no total curto ela é a decimal do "mil" ou do "mi", e abaixo de mil o mockup também mostra os centavos no
/// tamanho do número (parte1.js:386). O `partesDoValor` do número mono faria de ",38 mi" centavos. Nil sem "R$".
func partesDoTotalCurto(_ texto: String) -> (sinal: String, resto: String)? {
    guard let rs = texto.range(of: "R$") else { return nil }
    return (String(texto[..<rs.lowerBound]), texto[rs.upperBound...].trimmingCharacters(in: .whitespaces))
}

/// O dinheiro do meio do anel no número mono do bloco (22 pt; 40 na letra máxima): o total curto, ou o valor do pedaço
/// escolhido; na leitura da letra de acessibilidade, no número grande (o `num grande` do mockup, parte1.js:384). O R$
/// menor, na linha do número, como o `textoMono` do `ValorEmDinheiro`, e o resto inteiro no tamanho do número. Numa linha,
/// encolhe até o R$ chegar a 11 pt, como o dinheiro do app (a guarda de texto cortado o aceita).
private struct ValorDoMeioDoAnel: View {
    let texto: String
    var tamanho = TamanhoDoNumero.bloco
    @Environment(\.paleta) private var paleta
    @Environment(\.dynamicTypeSize) private var letra

    var body: some View {
        let medidas = tamanho.medidas(corpo: corpoDoTexto(letra))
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

/// O "Ver gastos ›" do pedaço escolhido, que abre a folha do tópico (parte1.css:250-253; na letra de acessibilidade,
/// :336-337): o texto do destaque sobre o fundo verde (o `--destaque-texto` e o `--destaque-suave` do mockup, nos valores do
/// `DestaqueTexto` e do `PositivoFundo`). No meio do anel, a pílula do mockup (3 × 10 pt de folga, na letra da nota), com
/// 44 pt de toque na altura: a área passa da pílula em cima e embaixo, sem mudar o desenho. Na leitura da letra de
/// acessibilidade, o botão de 72 pt, com o raio de uma linha (em duas, a cápsula comeria o canto).
struct BotaoVerGastos: View {
    let grande: Bool
    let acao: () -> Void
    @Environment(\.paleta) private var paleta
    @Environment(\.dynamicTypeSize) private var letra

    var body: some View {
        // A folga que leva a pílula aos 44 pt de toque: a altura dela é a linha da nota e 3 pt em cima e embaixo.
        let folga = grande ? 0 : max(0, ((44 - fonteDoTexto(.footnote, letra).lineHeight - 6) / 2).rounded(.up))
        let forma = RoundedRectangle(cornerRadius: grande ? 36 : 999)
        Button(action: acao) {
            HStack(spacing: grande ? 4 : 2) {
                Text("Ver gastos")
                Image(systemName: "chevron.right")
                    .font((grande ? Font.body : .caption).weight(.semibold))
                    .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                    .accessibilityHidden(true)
                    .foraDoLaudo()
            }
            .font((grande ? Font.subheadline : .footnote).weight(.semibold))
            .foregroundStyle(paleta.cor(.destaqueTexto))
            .padding(.horizontal, grande ? 26 : 10)
            .padding(.vertical, 3)
            .frame(minHeight: grande ? 72 : nil)
            .background(paleta.cor(.positivoFundo), in: forma)
            .padding(.vertical, folga)
            .contentShape(forma)
        }
        .buttonStyle(.plain)
        .padding(.vertical, -folga)
        .accessibilityIdentifier("verGastos")
    }
}

/// A leitura do pedaço escolhido embaixo do anel, só na letra de acessibilidade, em que o meio some (parte1.css:332-337,
/// quadro "graf-ax-402-toque"): o nome, o valor sem centavos no número grande, o "% da obra" e, fora do "Outros", o "Ver
/// gastos ›" de 72 pt. Sem escolha, nada. Fica 12 pt abaixo da caixa do anel, 4 abaixo da placa, e a lista vem 14 pt
/// abaixo dela (o `margin: -2px 0 14px`, parte1.css:244 e :333; a lista põe 6).
struct LeituraDoAnel: View {
    let pedacos: [PedacoDoAnel]
    let topicos: [String: Topico]
    let escolhido: Int?
    let verGastos: (PedacoDoAnel) -> Void
    @Environment(\.paleta) private var paleta
    @Environment(\.vidro) private var vidro
    @Environment(\.dynamicTypeSize) private var letra

    var body: some View {
        if letra.isAccessibilitySize, let i = escolhido, pedacos.indices.contains(i), pedacos[i].bruto > 0 {
            let meio = meioDoAnelNaTela(pedacos, topicos: topicos, escolhido: i)
            VStack(spacing: 0) {
                // O nome, o valor e o "% da obra" num elemento só, como o rótulo e o número dos blocos da obra: o valor solto
                // dava "Label not human-readable" na auditoria da letra máxima (AuditoriaDosGraficos.swift). A voz é a do
                // meio do anel, com o valor inteiro. O "Ver gastos ›" fica botão à parte.
                VStack(spacing: 0) {
                    Text(meio.rotulo).font(.subheadline.weight(.semibold)).foregroundStyle(paleta.cor(.texto))
                    ValorDoMeioDoAnel(texto: meio.valor, tamanho: .grande)
                    Text(meio.detalhe).font(.subheadline).foregroundStyle(paleta.cor(vidro.secundario))
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel(meio.falado)
                if meio.verGastos { BotaoVerGastos(grande: true) { verGastos(pedacos[i]) }.padding(.top, 6) }
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.top, 4)
            .padding(.bottom, 8)
        }
    }
}

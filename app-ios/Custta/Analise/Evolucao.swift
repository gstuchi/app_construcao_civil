import SwiftUI
import CusttaNucleo

/* A evolução da obra (etapa 4, PR 2c, tarefa 4; mockup aprovado, parte 1, `evoHtml`, parte1.js:146-173; spec `:66` e
   `:70`). O bloco fica entre o anel e o gasto por mês e tem, de cima para baixo:
   - o título "Evolução da obra";
   - sem gasto até hoje (ou até a venda), o vazio do mockup, "Sem gastos ainda.", no lugar da leitura, do gráfico e da
     legenda (`evolucaoSemGasto`, do núcleo; parte1.js:354 e parte1.css:238);
   - a leitura do mês aceso (`leituraDaEvolucao`, do núcleo): o mês por extenso, com " · até hoje" no último ponto (" · até
     a venda", na vendida); o gasto até o fim do mês no número grande, com centavos; e, embaixo, a amostra tracejada e o
     "no banco já seria", com o corrigido e os centavos (parte1.js:216-218);
   - o gráfico sobre a base (tarefa 2 do 2b), com os meses em pontos de ponta a ponta. O toque e o arrasto escolhem o
     mês do ponto mais perto do dedo, como no gasto por mês, e o VoiceOver ouve o gráfico como um elemento ajustável, com
     o descritor das duas linhas;
   - a legenda das duas linhas;
   - a frase em âmbar do que ficou fora: as parcelas a vencer, ou o que tem data depois da venda (spec `:70`);
   - o aviso dos 24 meses, com a série cortada.
   As marcas seguem a conta do mockup (parte1.js:155-168):
   - a área do gasto, com o degradê do verde do destaque, de 38% no escuro (22% no claro) até 0 na base;
   - a linha do banco, tracejada, de 2,2 pt (5 e 6), no `SecundarioTransparente` (o `LinhaBanco` do mockup, spec `:130`);
   - a linha do gasto, de 3 pt, no destaque (o `--linha-gasto` do mockup é o `Destaque` do app);
   - no mês aceso, a cruz no eixo e os pontos: o halo de 9 pt de raio, o ponto do gasto de 5 e o do banco de 4,5, com o
     aro no fundo.
   As linhas são curvas suaves pelos pontos, como o `suave` do mockup, com a tangente monótona de Steffen nos meses do
   meio (`curvaSuave`): a série acumulada só sobe, e a curva também, sem dobrar nos meses. Com um mês só, a linha vai reta
   de ponta a ponta, na altura dele, e o mês fica no meio (spec `:152`). A linha para em hoje, ou na venda, como o site
   (`serieEvolucao`, do núcleo). */

/// O mês aceso da evolução (o índice na série): o escolhido, enquanto ele está na série; senão, o último ponto, o de hoje ou
/// o da venda (parte1.js:154). A escolha fica guardada pelo mês (AAAA-MM), como no gasto por mês (G4).
func mesAcesoDaEvolucao(_ serie: [PontoEvolucao], escolhido: String?) -> Int? {
    serie.isEmpty ? nil : serie.firstIndex { $0.mes == escolhido } ?? serie.count - 1
}

/// O x do ponto `i` no miolo de `largura` pt: o primeiro na borda esquerda e o último na direita (`GeometriaDaBase.x`, na
/// disposição em pontos). Um ponto só fica no meio.
func xDoPonto(_ i: Int, pontos: Int, largura: Double) -> Double {
    pontos > 1 ? largura * Double(i) / Double(pontos - 1) : largura / 2
}

/// O y de um valor no miolo de `altura` pt, com o topo da escala no alto e o zero na base.
func yDoValor(_ valor: Double, altura: Double, topo: Double) -> Double {
    altura * (1 - min(1, max(0, valor) / max(topo, 1)))
}

/// Os pontos de uma linha no miolo, com a origem no canto de cima à esquerda. Com um valor só, a linha vai de ponta a ponta
/// na altura dele, como o mockup, que repete o ponto (parte1.js:148).
func pontosDaLinha(_ valores: [Double], largura: Double, altura: Double, topo: Double) -> [CGPoint] {
    let linha = valores.count == 1 ? [valores[0], valores[0]] : valores
    return linha.indices.map { i in
        CGPoint(x: xDoPonto(i, pontos: linha.count, largura: largura), y: yDoValor(linha[i], altura: altura, topo: topo))
    }
}

/// A curva suave do mockup (`suave`, parte1.js:102-109) com a tangente monótona de Steffen nos meses do meio (a do
/// `d3.curveMonotoneX`): de um ponto ao seguinte, uma Bézier cúbica com as alças a 1/3 do trecho, na tangente do mês.
/// Quando os meses vizinhos sobem parecido (até 3 vezes um do outro), a tangente é a do mockup, a média das duas subidas,
/// e as alças ficam onde o `suave` as põe; senão, ela encolhe, e zera no mês em que a obra para. Assim a curva não passa
/// do trecho (a do mockup subia além do mês seguinte quando a obra estacionava, e descia abaixo de zero quando ela começava
/// zerada) e não dobra no mês, porque a tangente é a mesma dos dois lados (#170, "Decisão técnica"). Nas pontas fica a
/// alça do mockup, a 1/6 da reta do trecho (spec `:152`).
func curvaSuave(_ p: [CGPoint]) -> Path {
    var caminho = Path()
    guard let primeiro = p.first else { return caminho }
    caminho.move(to: primeiro)
    /// A tangente de Steffen no mês do meio `i`: (sinal(s0) + sinal(s1)) × min(|s0|, |s1|, |m| / 2), com s0 e s1 as
    /// subidas dos dois trechos e m a média delas, pesada pelo comprimento do outro trecho.
    func tangente(_ i: Int) -> CGFloat {
        let (a, b, c) = (p[i - 1], p[i], p[i + 1])
        let (h0, h1) = (b.x - a.x, c.x - b.x)
        let (s0, s1) = ((b.y - a.y) / h0, (c.y - b.y) / h1)
        let media = (s0 * h1 + s1 * h0) / (h0 + h1)
        let sinal = { (s: CGFloat) -> CGFloat in s < 0 ? -1 : 1 }
        return (sinal(s0) + sinal(s1)) * min(abs(s0), abs(s1), abs(media) / 2)
    }
    for i in 0..<(p.count - 1) {
        let (b, c) = (p[i], p[i + 1]), terco = (c.x - b.x) / 3
        let saida = i == 0 ? CGPoint(x: b.x + (c.x - b.x) / 6, y: b.y + (c.y - b.y) / 6)
            : CGPoint(x: b.x + terco, y: b.y + tangente(i) * terco)
        let chegada = i + 2 == p.count ? CGPoint(x: c.x - (c.x - b.x) / 6, y: c.y - (c.y - b.y) / 6)
            : CGPoint(x: c.x - terco, y: c.y - tangente(i + 1) * terco)
        caminho.addCurve(to: c, control1: saida, control2: chegada)
    }
    return caminho
}

/// As marcas da evolução no miolo: a área e a linha do gasto, a linha do banco e, no mês aceso, a cruz e os pontos. Os
/// valores de cada linha vêm um por mês, na ordem da série.
struct MarcasDaEvolucao: View {
    let gasto: [Double]
    let banco: [Double]
    let topo: Double
    let aceso: Int?
    @Environment(\.paleta) private var paleta
    @Environment(\.colorScheme) private var esquema
    #if DEBUG
    @Environment(\.marcasApagadas) private var apagadas
    #else
    private let apagadas = false
    #endif

    var body: some View {
        GeometryReader { caixa in
            let (w, h) = (caixa.size.width, caixa.size.height)
            let linhaDoGasto = pontosDaLinha(gasto, largura: w, altura: h, topo: topo)
            let linhaDoBanco = pontosDaLinha(banco, largura: w, altura: h, topo: topo)
            let destaque = paleta.cor(.destaque), corDoBanco = paleta.cor(.secundarioTransparente)
            // No laudo das marcas (só Debug), saem só as duas linhas e os pontos do mês aceso: a área, a cruz e o halo ficam
            // nos dois prints, como o fundo delas (`CusttaUITests/Analise/MarcasDaEvolucao.swift`; spec da etapa 4, `:397`).
            let marca = apagadas ? 0.0 : 1.0
            ZStack(alignment: .topLeading) {
                area(linhaDoGasto, altura: h, cor: destaque)
                curvaSuave(linhaDoBanco).stroke(corDoBanco, style: StrokeStyle(lineWidth: 2.2, lineCap: .round, dash: [5, 6]))
                    .opacity(marca)
                curvaSuave(linhaDoGasto).stroke(destaque, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                    .opacity(marca)
                if let i = aceso, gasto.indices.contains(i), banco.indices.contains(i) {
                    let x = xDoPonto(i, pontos: gasto.count, largura: w)
                    let yGasto = yDoValor(gasto[i], altura: h, topo: topo)
                    let yBanco = yDoValor(banco[i], altura: h, topo: topo)
                    // A cruz, do alto do miolo à base, na cor do eixo (parte1.js:162).
                    Path { p in
                        p.move(to: CGPoint(x: x, y: 0))
                        p.addLine(to: CGPoint(x: x, y: h))
                    }
                    .stroke(paleta.cor(.eixoGrafico), lineWidth: 1.5)
                    // O halo e o ponto do gasto, com o aro de 2 pt no fundo, e o ponto do banco, vazado (parte1.js:163-164).
                    Circle().fill(destaque.opacity(0.22)).frame(width: 18, height: 18).position(x: x, y: yGasto)
                    Circle().fill(destaque).overlay { Circle().stroke(paleta.cor(.fundo), lineWidth: 2) }
                        .frame(width: 10, height: 10).position(x: x, y: yGasto).opacity(marca)
                    Circle().fill(paleta.cor(.fundo)).overlay { Circle().stroke(corDoBanco, lineWidth: 2) }
                        .frame(width: 9, height: 9).position(x: x, y: yBanco).opacity(marca)
                }
            }
        }
    }

    /// A área sob a linha do gasto, até a base, com o degradê do alto dela à base (o `linearGradient` do mockup, que vai do
    /// alto ao pé da área, parte1.js:157).
    private func area(_ gasto: [CGPoint], altura: Double, cor: Color) -> some View {
        var caminho = curvaSuave(gasto)
        if let primeiro = gasto.first, let ultimo = gasto.last {
            caminho.addLine(to: CGPoint(x: ultimo.x, y: altura))
            caminho.addLine(to: CGPoint(x: primeiro.x, y: altura))
            caminho.closeSubpath()
        }
        let alto = altura > 0 ? caminho.boundingRect.minY / altura : 0
        let forca = esquema == .dark ? 0.38 : 0.22
        return caminho.fill(LinearGradient(colors: [cor.opacity(forca), cor.opacity(0)],
                                           startPoint: UnitPoint(x: 0.5, y: alto), endPoint: .bottom))
    }
}

/// A amostra de uma linha, de 18 pt: a cheia do gasto, de 3 pt e canto redondo, ou a tracejada do banco, de 2 pt
/// (`.leg-graf i` e `.leitura .sw`, parte1.css:289-298). O `dashed` de 2 px do mockup sai, no print aprovado, em dois
/// traços de 6 pt com 6 de vão (parte1-graf-evo.png).
struct AmostraDaLinha: View {
    let tracejada: Bool
    @Environment(\.paleta) private var paleta

    var body: some View {
        Group {
            if tracejada {
                Path { p in
                    p.move(to: CGPoint(x: 0, y: 1))
                    p.addLine(to: CGPoint(x: 18, y: 1))
                }
                .stroke(paleta.cor(.secundarioTransparente), style: StrokeStyle(lineWidth: 2, dash: [6, 6]))
                .frame(width: 18, height: 2)
            } else {
                Capsule().fill(paleta.cor(.destaque)).frame(width: 18, height: 3)
            }
        }
        .accessibilityHidden(true)
    }
}

/// A legenda das duas linhas (.leg-graf, parte1.css:295-298; parte1.js:169): "Gasto", com a linha cheia, e "Corrigido pelo
/// banco", com a tracejada, na nota e no secundário do vidro, com 16 pt entre os dois e 6 entre a amostra e o nome; sem
/// caber numa linha, um embaixo do outro, com 6 pt (`LinhaOuPilha`).
struct LegendaDaEvolucao: View {
    @Environment(\.paleta) private var paleta
    @Environment(\.vidro) private var vidro

    var body: some View {
        LinhaOuPilha(espaco: 16, entreLinhas: 6) { itens }
        .font(.footnote)
        .foregroundStyle(paleta.cor(vidro.secundario))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("legendaDaEvolucao")
    }

    @ViewBuilder private var itens: some View {
        item(legendaDaEvolucao[0], tracejada: false)
        item(legendaDaEvolucao[1], tracejada: true)
    }

    private func item(_ nome: String, tracejada: Bool) -> some View {
        HStack(spacing: 6) {
            AmostraDaLinha(tracejada: tracejada)
            Text(nome).fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// Os itens numa linha, com `espaco` entre eles, ou, sem caber na largura, um embaixo do outro, com `entreLinhas`, alinhados
/// à esquerda: o que o `ViewThatFits` com uma HStack e uma VStack faz, mas com as mesmas vistas nas duas disposições. Com o
/// `ViewThatFits`, a auditoria de tipo dinâmico reprova os textos da legenda na letra padrão ("partially unsupported"):
/// quando ela cresce a letra, a linha sai e a pilha entra com outros textos. Só a HStack, ou este layout, passa.
struct LinhaOuPilha: Layout {
    let espaco: CGFloat
    let entreLinhas: CGFloat
    /// Na linha, a sobra da largura vai entre os itens, e o último fica na borda direita (o space-between do .cab-bloco,
    /// parte1.css:170): a linha ocupa a largura proposta. A pilha não muda.
    var separar = false

    /// Os tamanhos ideais dos itens, se eles cabem numa linha na largura proposta; senão, nil.
    private func linha(_ proposta: ProposedViewSize, _ itens: Subviews) -> [CGSize]? {
        let tamanhos = itens.map { $0.sizeThatFits(.unspecified) }
        let largura = tamanhos.map(\.width).reduce(0, +) + espaco * CGFloat(max(0, itens.count - 1))
        return largura <= (proposta.width ?? .infinity) ? tamanhos : nil
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        if let tamanhos = linha(proposal, subviews) {
            let soma = tamanhos.map(\.width).reduce(0, +) + espaco * CGFloat(max(0, tamanhos.count - 1))
            let proposta = proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? soma
            return CGSize(width: separar ? max(soma, proposta) : soma, height: tamanhos.map(\.height).max() ?? 0)
        }
        let tamanhos = subviews.map { $0.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil)) }
        return CGSize(width: tamanhos.map(\.width).max() ?? 0,
                      height: tamanhos.map(\.height).reduce(0, +) + entreLinhas * CGFloat(max(0, tamanhos.count - 1)))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        if let tamanhos = linha(proposal, subviews) {
            // Na linha, cada item no meio da altura dela, como na HStack; com `separar`, a sobra entre eles.
            let alto = tamanhos.map(\.height).max() ?? 0
            let soma = tamanhos.map(\.width).reduce(0, +) + espaco * CGFloat(max(0, tamanhos.count - 1))
            let sobra = separar && tamanhos.count > 1 ? max(0, bounds.width - soma) / CGFloat(tamanhos.count - 1) : 0
            var x = bounds.minX
            for (item, tamanho) in zip(subviews, tamanhos) {
                item.place(at: CGPoint(x: x, y: bounds.minY + (alto - tamanho.height) / 2), proposal: ProposedViewSize(tamanho))
                x += tamanho.width + espaco + sobra
            }
        } else {
            var y = bounds.minY
            for item in subviews {
                let tamanho = item.sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
                item.place(at: CGPoint(x: bounds.minX, y: y), proposal: ProposedViewSize(width: bounds.width, height: tamanho.height))
                y += tamanho.height + entreLinhas
            }
        }
    }
}

/// A conta da série da evolução: no app, a do núcleo, e só o SerieDaEvolucaoTests a troca, para contar quantas vezes ela
/// roda. Ela vai numa struct, como o `PedidoDeFechar`. Com o closure solto, o `@Entry` avisa que quem lê a chave pode se
/// refazer a cada body novo de quem a define, já que closure não se compara, e o teste mediu mais: com ele definido uma
/// só vez, na raiz da janela, o bloco fazia 3 séries ao abrir, e com a struct, 1. O app não define a chave, e o teste a
/// define uma vez, na raiz.
struct ContaDaSerieDaEvolucao {
    let calcular: (Obra, Double, String) -> [PontoEvolucao]
    func callAsFunction(_ obra: Obra, _ taxa: Double, _ hoje: String) -> [PontoEvolucao] { calcular(obra, taxa, hoje) }
}

extension EnvironmentValues {
    /// A conta da série (`ContaDaSerieDaEvolucao`). Ela vem pela Environment, e não pelo init do bloco, para o app não
    /// ganhar um parâmetro que só o teste usa. Guardada no bloco também serviria: a sonda M5 do #170 a guardou, com o
    /// mesmo closure a cada body, e o SerieDaEvolucaoTests não caiu.
    @Entry var serieDaEvolucao = ContaDaSerieDaEvolucao { serieEvolucao($0, taxa: $1, hoje: $2) }
}

/// O bloco "Evolução da obra" de uma obra com gasto (parte1.js:146-173 e :354).
///
/// Esta casca existe para a série sair uma vez por dado novo, e não a cada mês escolhido: o body dela calcula só o que
/// depende dos dados e não lê o mês, e um mês novo refaz só o conteúdo (`ConteudoDaEvolucao`). Com a série no body que
/// lia o mês, a obra pesada (566 gastos) perdia de 263 a 293 quadros em 10 arrastos, com 18 a 19 ms de `serieEvolucao`
/// em média (Debug) a cada mês novo (#170, "A medida de quadros"). O SerieDaEvolucaoTests prende isso: não junte as
/// duas de novo.
struct BlocoDaEvolucao: View {
    let obra: Obra
    /// A taxa mensal do banco (a da config), que corrige o gasto na linha tracejada.
    let taxa: Double
    let hoje: String
    /// O mês escolhido (AAAA-MM), que mora na tela e zera ao sair, como o do gasto por mês; nil, o último ponto. A
    /// casca só o passa ao conteúdo, sem ler. Depois de um mês novo, o 1º body da tela ainda refaz a casca uma vez (o
    /// binding chega com o valor novo, e o SwiftUI o compara), e os seguintes, nenhuma. Isso depois que o SwiftUI monta
    /// a comparação do tipo da casca, numa fila de fundo de prioridade baixa: até lá, ele compara os bytes, e cada body
    /// novo da tela refaz a casca e a série. Na CI, essa fila já levou mais que um toque (o 1 e 1 do
    /// SerieDaEvolucaoTests, que a sonda do run 50109596059 mostrou sem a comparação da casca até o fim do teste) e
    /// segundos (as rodadas do ReservaDaLeituraTests no #175).
    @Binding var escolhido: String?
    /// A conta da série (a da Environment; no app, a do núcleo).
    @Environment(\.serieDaEvolucao) private var serieDaObra

    var body: some View {
        ConteudoDaEvolucao(serie: serieDaObra(obra, taxa, hoje), vendida: obra.fase == .vendida,
                           semGasto: evolucaoSemGasto(obra, hoje: hoje), fora: fraseForaDaEvolucao(obra, hoje: hoje),
                           cortada: evolucaoFoiCortada(obra, hoje: hoje), escolhido: $escolhido)
    }
}

/// O conteúdo do bloco da evolução, com os dados que a casca (`BlocoDaEvolucao`) calculou: o mês escolhido refaz só
/// este body.
private struct ConteudoDaEvolucao: View {
    let serie: [PontoEvolucao]
    let vendida: Bool
    /// Sem gasto até hoje, ou até a venda (`evolucaoSemGasto`): o vazio do mockup.
    let semGasto: Bool
    /// A frase do que ficou fora do gráfico (`fraseForaDaEvolucao`), em âmbar.
    let fora: String?
    /// A série passou dos 24 meses (`evolucaoFoiCortada`): o aviso, em âmbar.
    let cortada: Bool
    @Binding var escolhido: String?
    @Environment(\.paleta) private var paleta
    @Environment(\.vidro) private var vidro
    @Environment(\.dynamicTypeSize) private var letra

    var body: some View {
        let aceso = mesAcesoDaEvolucao(serie, escolhido: escolhido)
        let escala = escalaDosGraficos(serie.map { max($0.bruto, $0.corrigido) }.max() ?? 0, letra: letra)
        // Só um mês novo troca a escolha: o dedo parado no mês aceso não vibra de novo. O mês aceso se lê do binding na
        // hora da chamada, e não do `aceso` deste `body`: durante o arrasto, o gesto segue com a closure de quando ele
        // começou (GestoNosMeses.swift), e com o `aceso` dela o dedo que voltava ao mês do começo deixava aceso o vizinho.
        // A série segue a do começo do arrasto até soltar, como no gasto por mês: um dado novo no meio dele não muda a grade
        // do dedo. A escolha vai pelo AAAA-MM, o índice tem guarda, e um mês que a série nova não tem cai no último ponto
        // (`mesAcesoDaEvolucao`): o pior caso é um mês trocado por um instante (aceito pela Lupa; #170, "Decisão técnica").
        let escolher: (Int) -> Void = { mes in
            guard serie.indices.contains(mes) else { return }
            if mes != mesAcesoDaEvolucao(serie, escolhido: escolhido) { escolhido = serie[mes].mes }
        }
        BlocoDeVidro {
            CabecalhoDosGraficos(titulo: tituloDaEvolucao, identificador: "cabecalhoDaEvolucao")
            if semGasto {
                // O .vazio do mockup: no meio, no subtítulo e no secundário do vidro, com 14 pt em cima e 6 embaixo. A frase
                // do que ficou fora vem embaixo, como na obra com gráfico.
                Text(gastoVazioDosGraficos)
                    .font(.subheadline)
                    .foregroundStyle(paleta.cor(vidro.secundario))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
                    .padding(EdgeInsets(top: 14, leading: 4, bottom: 6, trailing: 4))
                    .accessibilityIdentifier("vazioDaEvolucao")
            } else if let aceso {
                let leitura = leituraDaEvolucao(serie, indice: aceso, vendida: vendida)
                LeituraDaEvolucao(leitura: leitura)
                    .reservaDaLeitura(letra) {
                        LeiturasDaEvolucaoNaReserva(serie: serie, vendida: vendida).equatable()
                    }
                    .padding(.bottom, 10)
                BaseDoGrafico(meses: serie.map(\.mes), escala: escala, disposicao: .pontos, escolhido: aceso,
                              aoEscolher: escolher) {
                    MarcasDaEvolucao(gasto: serie.map(\.bruto), banco: serie.map(\.corrigido), topo: escala.topo, aceso: aceso)
                }
                // Cada mês novo dá uma vibração de seleção (spec, "Toque e arrasto nos meses").
                .sensoryFeedback(.selection, trigger: escolhido)
                // Para o VoiceOver, o gráfico é um elemento só, ajustável, com o título, a leitura e o descritor das duas
                // linhas, e os rótulos dos eixos ficam fora da árvore, pela representação sem filhos, como no gasto por mês
                // (GastoPorMes.swift).
                .accessibilityRepresentation {
                    Color.clear
                        .accessibilityElement()
                        .accessibilityLabel(tituloDaEvolucao)
                        .accessibilityValue(leitura.falado)
                        .accessibilityIdentifier("evolucao")
                        // Deslizar para cima é o mês seguinte, e para baixo, o anterior, presos às pontas da série.
                        .accessibilityAdjustableAction { direcao in
                            guard let passo = passoDoAjustavel(direcao) else { return }
                            escolher(mesDepoisDoPasso(aceso, passo: passo, meses: serie.count))
                        }
                        .accessibilityChartDescriptor(DescritorDoGrafico(dados: descritorDaEvolucao(
                            serie, vendida: vendida, escala: escala)))
                }
                LegendaDaEvolucao().padding(.top, 8)
            }
            if let fora {
                notaEmAmbar(fora, identificador: "foraDaEvolucao")
            }
            if cortada {
                notaEmAmbar(avisoDos24Meses, identificador: "avisoDos24MesesDaEvolucao")
            }
        }
    }

    /// Uma nota em âmbar embaixo do gráfico, 10 pt abaixo do que vem antes (.nota-fora, parte1.css:305).
    private func notaEmAmbar(_ texto: String, identificador: String) -> some View {
        Text(texto)
            .font(.footnote)
            .foregroundStyle(paleta.cor(.alertaNoVidro))
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier(identificador)
            .padding(.top, 10)
    }
}

/// As leituras de todos os meses da evolução, escondidas, para a reserva de altura medir a mais alta. Ela se compara
/// pela série e pela venda (`.equatable()`): um mês aceso novo refaz o body do bloco, e não o dela, e as leituras de
/// todos os meses não se refazem a cada mês do arrasto (ReservaDaLeituraTests).
private struct LeiturasDaEvolucaoNaReserva: View, Equatable {
    let serie: [PontoEvolucao]
    let vendida: Bool
    #if DEBUG
    @Environment(\.contaDaReserva) private var contaDaReserva
    #endif

    nonisolated static func == (a: Self, b: Self) -> Bool { a.serie == b.serie && a.vendida == b.vendida }

    var body: some View {
        ForEach(serie.indices, id: \.self) { i in
            #if DEBUG
            let _ = contaDaReserva?.contar("evolucao")
            #endif
            TextoDaLeituraDaEvolucao(leitura: leituraDaEvolucao(serie, indice: i, vendida: vendida))
        }
    }
}

/// A leitura da evolução, 10 pt acima do gráfico (.leitura, parte1.css:286-289): o mês na nota, de peso médio; o gasto no
/// número grande, com o R$ e os centavos menores; e, 2 pt abaixo, a amostra tracejada e o "no banco já seria", no
/// subtítulo e no secundário do vidro, com o corrigido em mono, na cor do texto (parte1.js:216-218).
private struct LeituraDaEvolucao: View {
    let leitura: LeituraDoMes

    var body: some View {
        TextoDaLeituraDaEvolucao(leitura: leitura)
            // A voz, sem o "·" da tela, com as duas séries pelo nome: "outubro de 2026, até hoje, gasto R$ 777.000,00,
            // no banco já seria R$ 812.345,67".
            .accessibilityElement(children: .combine)
            .accessibilityLabel(leitura.falado)
            .accessibilityIdentifier("leituraDaEvolucao")
    }
}

/// O texto da leitura da evolução, sem a voz. A leitura à vista o põe dentro do elemento da voz, e a reserva de altura,
/// sem nada em volta: as leituras escondidas dos outros meses não entram na árvore como elemento, rótulo nem
/// identificador.
private struct TextoDaLeituraDaEvolucao: View {
    let leitura: LeituraDoMes
    @Environment(\.paleta) private var paleta
    @Environment(\.vidro) private var vidro
    @Environment(\.dynamicTypeSize) private var letra

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(leitura.rotulo)
                .font(.footnote.weight(.medium))
                .foregroundStyle(paleta.cor(vidro.secundario))
                .fixedSize(horizontal: false, vertical: true)
            ValorEmDinheiro(leitura.valor, mono: .grande)
            if let noBanco = leitura.noBanco {
                let fonte = fonteDoSubtitulo(letra)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    AmostraDaLinha(tracejada: true)
                        // No meio da altura do x da frase, como o `vertical-align: middle` do mockup (parte1.css:289).
                        .alignmentGuide(.firstTextBaseline) { d in d.height / 2 + fonte.xHeight / 2 }
                    let numero = ValorEmDinheiro(noBanco, mono: .linha).textoMono(medidasNoSubtitulo(fonte.pointSize),
                                                                                cor: paleta.cor(.texto))
                    Text("no banco já seria \(numero)")
                        .font(.subheadline)
                        .foregroundStyle(paleta.cor(vidro.secundario))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

/// A fonte do subtítulo no tamanho de letra dado.
func fonteDoSubtitulo(_ letra: DynamicTypeSize) -> UIFont {
    UIFont.preferredFont(forTextStyle: .subheadline,
                         compatibleWith: UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(letra)))
}

/// O número dentro de uma frase no subtítulo (o `.leitura .sub .num` do mockup, parte1.css:150-152 e :288): os dígitos no
/// tamanho da frase, e o R$ e os centavos em 58% e 62% dele, nunca abaixo de 11 pt (salvo a frase menor que isso). Na
/// frase, o número não encolhe.
func medidasNoSubtitulo(_ tamanho: CGFloat) -> MedidasDoNumero {
    let menor = { (fracao: CGFloat) in max(fracao * tamanho, min(tamanho, 11)) }
    return MedidasDoNumero(numero: tamanho, moeda: menor(0.58), centavos: menor(0.62), fatorMinimo: 1)
}

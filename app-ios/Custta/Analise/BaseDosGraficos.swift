import SwiftUI
import UIKit
import CusttaNucleo

/* A base dos dois gráficos de mês, a evolução e o gasto por mês (etapa 4, PR 2b, tarefa 2). Ela tem a placa, a grade
   pontilhada, os valores do eixo Y à esquerda e os meses fixos embaixo. As marcas, as barras e as linhas, vão por cima, no
   miolo. A conta é a do mockup (parte1.js:110-140: `geomSerie`, `placa`, `eixoY` e `rotuloMes`).
   - Todo texto é `Text`, e nunca vai desenhado num `Canvas`; a guarda Node está em tests/app-ios.test.cjs (spec "Texto
     sempre em view").
   - Os rótulos param em 19 pt: são a letra do rodapé (13 pt na letra padrão), parada no xxxLarge.
   - O mês escolhido ganha o rótulo dele, em negrito e na cor do texto (`.eixo-x.sel`, parte1.css:293), se não for um fixo.
   - Um mês que chegaria a menos de 8 pt de outro some (`rotulosQueAparecem`). Fica o escolhido, depois o primeiro e o
     último, depois os do meio: o fixo colado no escolhido some, como no mockup (parte1.js:229-233).
   - Quando os rótulos param nos 19 pt, do xxxLarge em diante, a base fica grande (`baseGrande`): a grade passa a 2
     linhas, os meses fixos a 3 e o gráfico vai de 190 a 230 pt de altura (spec `:477`: "param em 19 pt, com 2 linhas e 3
     meses"; parte1.js:112). Com 4 meses em 19 pt, os do meio encostariam já em 334 pt.
   - Os rótulos ficam fora da árvore de acessibilidade. O gráfico é um elemento ajustável só (tarefa 6), e o VoiceOver
     chega aos eixos pelo descritor.
   - O toque e o arrasto são da base inteira (tarefa 5; GestoNosMeses.swift): a base mede o miolo e diz o mês sob o dedo. */

/// O nome do espaço da base, em que ela mede o miolo: o mesmo do dedo no gesto.
private let espacoDaBase = "baseDoGrafico"

/// Como os meses se espalham no miolo.
enum DisposicaoDosMeses: Equatable {
    /// Em colunas iguais, com o mês no meio da sua: o gasto por mês (parte1.js:178).
    case colunas
    /// Em pontos de ponta a ponta: o primeiro na borda esquerda do miolo e o último na direita, como na evolução
    /// (parte1.js:151). Um ponto só fica no meio.
    case pontos
}

/// A geometria da base, em pontos, com a origem no canto de cima à esquerda. É conta pura: o `EixosDoGrafico` passa a
/// medida do maior valor.
struct GeometriaDaBase: Equatable {
    /// A folga à direita do miolo e a de cima dele (parte1.js:126).
    static let direita = 8.0, topo = 10.0
    let largura: Double
    let altura: Double
    /// O corpo da letra dos rótulos: 13 pt na letra padrão, 19 na parada.
    let corpo: Double
    let divisoes: Int
    let meses: Int
    let disposicao: DisposicaoDosMeses
    /// A calha do eixo Y: o maior valor mais 10, arredondado para cima.
    let calha: Double

    init(largura: Double, altura: Double, corpo: Double, divisoes: Int, meses: Int, disposicao: DisposicaoDosMeses,
         maiorValor: Double) {
        (self.largura, self.altura, self.corpo, self.divisoes) = (largura, altura, corpo, max(1, divisoes))
        (self.meses, self.disposicao, calha) = (max(1, meses), disposicao, (maiorValor + 10).rounded(.up))
    }

    /// O zero do eixo Y. Embaixo dele fica a linha dos meses, com o corpo mais 14 de altura.
    var base: Double { altura - corpo - 14 }
    /// Onde as marcas ficam: da calha até 8 pt antes da direita, e do topo até a base.
    var miolo: CGRect { CGRect(x: calha, y: Self.topo, width: largura - calha - Self.direita, height: base - Self.topo) }
    /// A placa vai de 6 pt antes da calha até a borda direita, e do alto até 8 pt abaixo da base (parte1.js:131).
    var placa: CGRect { CGRect(x: calha - 6, y: 0, width: largura - calha + 6, height: base + 8) }

    /// A altura da linha `n` da grade, de 1 (a primeira acima do zero) a `divisoes` (o topo da escala).
    func yDaLinha(_ n: Int) -> Double { Self.topo + (base - Self.topo) * (1 - Double(n) / Double(divisoes)) }

    /// O meio da coluna do mês `i`, ou o ponto dele.
    func x(_ i: Int) -> Double {
        let w = largura - calha - Self.direita
        switch disposicao {
        case .colunas: return calha + w / Double(meses) * (Double(i) + 0.5)
        case .pontos: return meses > 1 ? calha + w * Double(i) / Double(meses - 1) : calha + w / 2
        }
    }

    /// Onde começa o rótulo do mês `i`, com `larguraDoRotulo` pt. Ele fica centrado no mês; se passasse da borda do
    /// miolo, encosta nela (parte1.js:137-139).
    func inicioDoMes(_ i: Int, larguraDoRotulo: Double) -> Double {
        let meio = x(i), meia = larguraDoRotulo / 2
        if meio - meia < calha { return calha }
        if meio + meia > largura - Self.direita { return largura - Self.direita - larguraDoRotulo }
        return meio - meia
    }

    /// A linha de base do texto do valor da linha `n`: 0,36 do corpo abaixo dela, o meio da letra na linha (parte1.js:134).
    func baseDoValor(_ n: Int) -> Double { yDaLinha(n) + corpo * 0.36 }
    /// A linha de base do texto dos meses: 6 pt acima do fim (parte1.js:140).
    var baseDoMes: Double { altura - 6 }
}

/// A escala de um gráfico de mês: a régua redonda do maior valor, em 4 divisões, ou em 2 com a base grande (spec `:477`:
/// "param em 19 pt, com 2 linhas e 3 meses"; parte1.js:112). O bloco do gráfico a pede aqui, com a letra dele: a base
/// decide os 3 meses e a altura sozinha, mas a escala vem de fora, porque as marcas também usam o topo dela.
func escalaDosGraficos(_ maior: Double, letra: DynamicTypeSize) -> EscalaDoEixo {
    escalaRedonda(maior, divisoes: baseGrande(letra) ? 2 : 4)
}

/// Os rótulos de mês que aparecem. Cada um fica a 8 pt ou mais de todo outro que aparece, o vão que o mockup deixa entre o
/// mês escolhido e os fixos (parte1.js:229-233). Na disputa, ganha quem vem antes em `prioridade`: o primeiro e o último,
/// depois os do meio, da esquerda para a direita. Na maior letra de um iPhone de 375 pt, os três meses de uma série com
/// ano em todos não cabem, e o do meio some.
func rotulosQueAparecem(_ faixas: [ClosedRange<Double>], prioridade: [Int]) -> Set<Int> {
    var dentro: [Int] = []
    for i in prioridade where dentro.allSatisfy({ faixas[i].lowerBound >= faixas[$0].upperBound + 8
                                                    || faixas[$0].lowerBound >= faixas[i].upperBound + 8 }) {
        dentro.append(i)
    }
    return Set(dentro)
}

/// O papel de cada peça na base: diz ao `EixosDoGrafico` onde pôr a peça.
enum PecaDaBase: Equatable {
    case placa, miolo
    /// O valor da linha `n` da grade, de 1 a `divisoes`.
    case valor(Int)
    /// O rótulo do mês `i` da série; `escolhido`, o do mês aceso.
    case mes(Int, escolhido: Bool = false)
}

private struct PecaDaBaseChave: LayoutValueKey { static let defaultValue = PecaDaBase.miolo }

extension View {
    func pecaDaBase(_ peca: PecaDaBase) -> some View { layoutValue(key: PecaDaBaseChave.self, value: peca) }
}

/// Põe cada peça onde a `GeometriaDaBase` manda, com a calha do tamanho do maior valor medido. Os textos se alinham pela
/// linha de base, como os `<text>` do mockup. O mês que encostaria em outro (`rotulosQueAparecem`) recebe a proposta de
/// largura zero, e com ela o rótulo some.
struct EixosDoGrafico: Layout {
    let corpo: Double
    let divisoes: Int
    let meses: Int
    let disposicao: DisposicaoDosMeses

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions(by: CGSize(width: 334, height: 190))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let valores = subviews.filter { if case .valor = $0[PecaDaBaseChave.self] { true } else { false } }
        let g = GeometriaDaBase(largura: bounds.width, altura: bounds.height, corpo: corpo, divisoes: divisoes, meses: meses,
                                disposicao: disposicao,
                                maiorValor: valores.map { $0.sizeThatFits(.unspecified).width }.max() ?? 0)
        // Os meses, na ordem da série: a peça de cada um (k), o índice do mês (i) e a faixa que o rótulo ocupa.
        var meses: [(k: Int, i: Int, escolhido: Bool)] = []
        for k in subviews.indices {
            if case .mes(let i, let escolhido) = subviews[k][PecaDaBaseChave.self] { meses.append((k, i, escolhido)) }
        }
        meses.sort { $0.i < $1.i }
        let faixas = meses.map { m -> ClosedRange<Double> in
            let largura = subviews[m.k].sizeThatFits(.unspecified).width, inicio = g.inicioDoMes(m.i, larguraDoRotulo: largura)
            return inicio...(inicio + largura)
        }
        // Na disputa do vão de 8 pt, ganha o escolhido, depois o primeiro e o último, depois os do meio.
        let escolhidos = meses.indices.filter { meses[$0].escolhido }
        let pontas = (meses.count > 1 ? [0, meses.count - 1] : Array(meses.indices)).filter { !escolhidos.contains($0) }
        let meio = meses.indices.filter { !escolhidos.contains($0) && !pontas.contains($0) }
        let aparecem = rotulosQueAparecem(faixas, prioridade: escolhidos + pontas + meio)
        let escondidos = Set(meses.indices.filter { !aparecem.contains($0) }.map { meses[$0].k })
        for (k, peca) in zip(subviews.indices, subviews) {
            let d = peca.dimensions(in: .unspecified)
            let canto: CGPoint, proposta: ProposedViewSize
            switch peca[PecaDaBaseChave.self] {
            case .placa: (canto, proposta) = (g.placa.origin, ProposedViewSize(g.placa.size))
            case .miolo: (canto, proposta) = (g.miolo.origin, ProposedViewSize(g.miolo.size))
            case .valor(let n):
                (canto, proposta) = (CGPoint(x: g.calha - 10 - d.width, y: g.baseDoValor(n) - d[.firstTextBaseline]), .unspecified)
            case .mes(let i, _):
                (canto, proposta) = (CGPoint(x: g.inicioDoMes(i, larguraDoRotulo: d.width), y: g.baseDoMes - d[.firstTextBaseline]),
                                     escondidos.contains(k) ? ProposedViewSize(width: 0, height: 0) : .unspecified)
            }
            peca.place(at: CGPoint(x: bounds.minX + canto.x, y: bounds.minY + canto.y), proposal: proposta)
        }
    }
}

/// A base de um gráfico de mês: a placa, a grade, os valores e os meses fixos (o primeiro, o último e os do meio, por
/// igual: `rotulosDoEixoX`), mais o do mês escolhido. As marcas vêm por cima, no miolo, desenhadas pelo gráfico.
struct BaseDoGrafico<Marcas: View>: View {
    let meses: [String]
    let escala: EscalaDoEixo
    let disposicao: DisposicaoDosMeses
    /// O mês aceso (o índice na série), com o rótulo em negrito.
    var escolhido: Int? = nil
    /// O toque e o arrasto (tarefa 5): recebe o mês sob o dedo, o índice na série. Sem ele, a base não tem gesto.
    var aoEscolher: ((Int) -> Void)? = nil
    @ViewBuilder let marcas: Marcas
    @Environment(\.paleta) private var paleta
    @Environment(\.vidro) private var vidro
    @Environment(\.dynamicTypeSize) private var letra
    /// O miolo no espaço da base. É medido, e não calculado: a calha depende da largura do maior valor do eixo.
    @State private var miolo = CGRect.zero

    var body: some View {
        let grande = baseGrande(letra)
        EixosDoGrafico(corpo: corpoDoEixo(letra), divisoes: escala.divisoes, meses: meses.count, disposicao: disposicao) {
            RoundedRectangle(cornerRadius: 12, style: .circular).fill(paleta.cor(.placa)).pecaDaBase(.placa)
            ZStack {
                GradeDoGrafico(divisoes: escala.divisoes)
                    .stroke(paleta.cor(.gradeGrafico), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [1, 5]))
                    .opacity(gradeApagadaNoLaudo ? 0 : 1)
                marcas
            }
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(espacoDaBase)) } action: { miolo = $0 }
            .pecaDaBase(.miolo)
            ForEach(Array(escala.rotulos.enumerated()), id: \.offset) { n, texto in
                rotulo(texto).pecaDaBase(.valor(n + 1))
            }
            ForEach(rotulosDosMeses(grande), id: \.indice) { r in
                // Sem largura proposta, sobra o vazio: é assim que o `EixosDoGrafico` esconde o mês que encostaria em outro.
                ViewThatFits(in: .horizontal) {
                    rotulo(r.texto, escolhido: r.indice == escolhido)
                    Color.clear.frame(width: 0, height: 0)
                }
                .pecaDaBase(.mes(r.indice, escolhido: r.indice == escolhido))
            }
        }
        .frame(height: grande ? 230 : 190)
        .coordinateSpace(.named(espacoDaBase))
        .modifier(GestoNosMeses(escolher: escolherPeloDedo))
    }

    /// Do x do dedo, no espaço da base, ao mês sob ele; nil sem quem receba a escolha.
    private var escolherPeloDedo: ((CGFloat) -> Void)? {
        guard let aoEscolher else { return nil }
        return { x in aoEscolher(mesSobODedo(x: x, miolo: miolo, meses: meses.count, disposicao: disposicao)) }
    }

    /// Os rótulos dos meses: os fixos e, se o escolhido não for um deles, o dele (`rotuloDoMes`, com o ano só em janeiro).
    private func rotulosDosMeses(_ grande: Bool) -> [(indice: Int, texto: String)] {
        let fixos = rotulosDoEixoX(meses, quantos: grande ? 3 : 4)
        var rotulos = fixos.map { (indice: $0.indice, texto: $0.texto) }
        if let e = escolhido, meses.indices.contains(e), !fixos.contains(where: { $0.indice == e }) {
            rotulos.append((indice: e, texto: rotuloDoMes(meses, indice: e, fixos: fixos)))
        }
        return rotulos
    }

    private func rotulo(_ texto: String, escolhido: Bool = false) -> some View {
        Text(texto)
            .font(escolhido ? .footnote.monospacedDigit().bold() : .footnote.monospacedDigit())
            .foregroundStyle(paleta.cor(escolhido ? .texto : vidro.secundario))
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .fixedSize()
            .accessibilityHidden(true)
    }
}

#if DEBUG
/// O laudo das marcas (spec da etapa 4, "Laudo das marcas"; só Debug): com `-custta.gradeApagada YES`, a grade e a linha
/// da base saem dos dois prints, e o fundo de cada barra é a placa, como o de cada pedaço do anel. Sem o argumento, e no
/// Release, as duas ficam.
let gradeApagadaNoLaudo = UserDefaults.standard.bool(forKey: "custta.gradeApagada")
#else
let gradeApagadaNoLaudo = false
#endif

/// As linhas pontilhadas da grade, uma por divisão da escala. A de cima fica no topo do miolo, e não há linha no zero
/// (parte1.js:133).
struct GradeDoGrafico: Shape {
    let divisoes: Int

    func path(in rect: CGRect) -> Path {
        let n = max(1, divisoes)
        return Path { p in
            for linha in 1...n {
                let y = rect.minY + rect.height * (1 - Double(linha) / Double(n))
                p.move(to: CGPoint(x: rect.minX, y: y))
                p.addLine(to: CGPoint(x: rect.maxX, y: y))
            }
        }
    }
}

/// A base grande do mockup (`EIXO`, parte1.js:112): 2 linhas de grade, 3 meses fixos e 230 pt de altura. Ela começa
/// quando os rótulos param nos 19 pt, no xxxLarge, e não só na letra de acessibilidade.
func baseGrande(_ letra: DynamicTypeSize) -> Bool { letra >= .xxxLarge }

/// O corpo dos rótulos do eixo na letra de agora: o do rodapé (13 pt na padrão), parado no xxxLarge (19 pt).
func corpoDoEixo(_ letra: DynamicTypeSize) -> Double {
    let tracos = UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(min(letra, .xxxLarge)))
    return UIFont.preferredFont(forTextStyle: .footnote, compatibleWith: tracos).pointSize
}

/// A reserva de altura da leitura de um gráfico de mês na letra de acessibilidade (decisão do Giovani de 14/12): a
/// leitura ocupa sempre a altura da mais alta da série, com o texto no alto, e o gráfico embaixo não anda quando o mês
/// aceso muda. Na maior letra, o mês por extenso e os valores quebram em mais ou menos linhas conforme o mês, e o
/// gráfico andava sob o dedo no arrasto (52 pt entre outubro e novembro de 2026 na Casa Alphaville, nos dois gráficos).
/// As leituras de todos os meses ficam no fundo, na largura toda, escondidas e fora da voz, só para dar a altura. Fora
/// da letra de acessibilidade, nada muda: sem fundo, sem altura mínima e sem largura nova. O conteúdo fica com a mesma
/// identidade nas duas, e a letra pode mudar com a tela aberta.
private struct ReservaDaLeitura<Todas: View>: ViewModifier {
    let ativa: Bool
    let todas: Todas
    @State private var altura: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .frame(maxWidth: ativa ? .infinity : nil, minHeight: ativa ? altura : nil, alignment: .topLeading)
            .background(alignment: .topLeading) {
                if ativa {
                    ZStack(alignment: .topLeading) { todas }
                        .fixedSize(horizontal: false, vertical: true)
                        .hidden()
                        .accessibilityHidden(true)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { altura = $0 }
                }
            }
    }
}

extension View {
    /// Reserva para a leitura a altura da mais alta entre `todas`, na letra de acessibilidade.
    func reservaDaLeitura<Todas: View>(_ letra: DynamicTypeSize, @ViewBuilder todas: () -> Todas) -> some View {
        modifier(ReservaDaLeitura(ativa: letra.isAccessibilitySize, todas: todas()))
    }
}

#if DEBUG
/// Quem conta as leituras escondidas da reserva, por gráfico ("evolucao" ou "gastoPorMes"): no app, ninguém, e só o
/// ReservaDaLeituraTests a define, para contar quantas vezes elas se refazem. Só em Debug, como os ganchos do laudo, e
/// numa struct, como a `ContaDaSerieDaEvolucao`.
struct ContaDaReserva {
    let contar: (String) -> Void
}

extension EnvironmentValues {
    /// A conta das leituras escondidas da reserva (`ContaDaReserva`); nil no app.
    @Entry var contaDaReserva: ContaDaReserva? = nil
}
#endif

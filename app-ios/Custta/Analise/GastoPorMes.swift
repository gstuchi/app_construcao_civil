import SwiftUI
import CusttaNucleo

/* O gasto por mês (etapa 4, PR 2b, tarefa 3; mockup aprovado, parte 1, `mesHtml`, parte1.js:175-233). O bloco tem, de cima
   para baixo:
   - o título "Gasto por mês";
   - a leitura do mês aceso: o mês por extenso, com " · este mês" ou " · a vencer", e o valor com centavos no número grande
     (`din(p.total)`, parte1.js:227; o corte dos centavos do spec `:496` vale só para a lista e o meio do anel);
   - as barras sobre a base (tarefa 2), com o rótulo do mês aceso em negrito;
   - a legenda, só com mês a vencer na série;
   - o aviso dos 24 meses, com a série cortada;
   - a média, o maior e os meses, curtos ("R$ 52 mil"), como o `curto` do mockup.
   As barras seguem a conta do mockup (parte1.js:179-198):
   - a barra tem 62% da coluna, até 26 pt, com os cantos de cima em curva de até 4 pt;
   - o mês zerado é um traço de 2 pt na base, de canto 1;
   - o mês a vencer vai hachurado (1 pt a cada 5, a 45°: o `pattern` do mockup traça 2 pt na borda do ladrilho de 5,
     que corta a metade, parte1.js:196; o print aprovado mostra 1) e contornado em tracejado de 1,5 pt (3 e 2);
   - o mês aceso vai no verde do destaque; o aceso a vencer guarda a hachura e ganha o contorno verde; o aceso zerado fica
     no traço cinza, como no mockup (lá, a regra `.zero` vem depois da `.on` e ganha dela, parte1.js:197).
   Há uma camada por estado (spec, "Gráficos de mês"): as pagas, as zeradas, as a vencer e a acesa. O mês aceso é o que o
   toque ou o arrasto escolheu (tarefa 5; o gesto é da base, GestoNosMeses.swift) e, sem escolha, o padrão do núcleo
   (`mesPadraoDoGastoPorMes`). Para o VoiceOver, o gráfico é um elemento ajustável só, com o descritor
   (DescritorDoGrafico.swift): o passo dele escolhe o mês como o dedo. */

/// O mês aceso do gasto por mês (o índice na série): o escolhido, enquanto ele está na série; senão, o padrão do núcleo. A
/// escolha fica guardada pelo mês (AAAA-MM), e não pelo índice: com dado novo, ou quando a janela dos 24 meses anda, o
/// índice apontaria para outro mês (spec `:237`: a mudança de outro aparelho não perde a seleção).
func mesAceso(_ serie: [PontoMensal], escolhido: String?, referencia: String) -> Int? {
    serie.firstIndex { $0.mes == escolhido } ?? mesPadraoDoGastoPorMes(serie, referencia: referencia)
}

/// As barras no miolo da base, com a origem no canto de cima à esquerda dele.
struct ColunasDoMes: Equatable {
    let largura: Double
    let altura: Double
    let meses: Int
    /// O topo da escala: o valor que chega ao alto do miolo.
    let topo: Double

    var coluna: Double { largura / Double(max(1, meses)) }
    /// A largura da barra: 62% da coluna, até 26 pt (parte1.js:179).
    var barra: Double { min(26, coluna * 0.62) }

    /// O retângulo da barra do mês `i`, centrada na coluna, como o mês da base (`GeometriaDaBase.x`). O mês zerado vira um
    /// traço de 2 pt na base.
    func retangulo(_ i: Int, valor: Double) -> CGRect {
        let x = coluna * (Double(i) + 0.5) - barra / 2
        guard valor > 0 else { return CGRect(x: x, y: altura - 2, width: barra, height: 2) }
        let h = altura * min(1, valor / max(topo, 1))
        return CGRect(x: x, y: altura - h, width: barra, height: h)
    }
}

/// Barras de topo redondo numa forma só, uma camada por estado (parte1.js:184-185). Cada barra sobe da base, e os cantos
/// de cima são curvas de até 4 pt (o raio não passa da metade da barra nem da altura dela). A zerada é um traço de canto 1.
struct FormaDasBarras: Shape {
    let barras: [CGRect]
    var zeradas = false

    func path(in rect: CGRect) -> Path {
        var p = Path()
        for r in barras {
            if zeradas {
                p.addRoundedRect(in: r, cornerSize: CGSize(width: 1, height: 1))
                continue
            }
            let raio = min(4, r.width / 2, r.height)
            p.move(to: CGPoint(x: r.minX, y: r.maxY))
            p.addLine(to: CGPoint(x: r.minX, y: r.minY + raio))
            p.addQuadCurve(to: CGPoint(x: r.minX + raio, y: r.minY), control: CGPoint(x: r.minX, y: r.minY))
            p.addLine(to: CGPoint(x: r.maxX - raio, y: r.minY))
            p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.minY + raio), control: CGPoint(x: r.maxX, y: r.minY))
            p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
            p.closeSubpath()
        }
        return p
    }
}

/// O que uma barra é: zerada, a vencer (depois do mês de referência) ou paga.
enum EstadoDaBarra { case paga, zerada, aVencer }

/// O estado da barra de um mês da série. O mês zerado é sempre o traço, mesmo a vencer (parte1.js:188). O a vencer é o do
/// núcleo (`mesAVencer`, spec `:218`): o mockup só o marca com o mês de referência dentro da série (`atual >= 0`).
func estadoDaBarra(_ ponto: PontoMensal, referencia: String) -> EstadoDaBarra {
    ponto.total <= 0 ? .zerada : mesAVencer(ponto.mes, referencia: referencia) ? .aVencer : .paga
}

/// As marcas do gasto por mês no miolo: a linha da base e as barras, uma camada por estado.
struct BarrasDoMes: View {
    let serie: [PontoMensal]
    let referencia: String
    let topo: Double
    let aceso: Int?
    @Environment(\.paleta) private var paleta
    #if DEBUG
    @Environment(\.marcasApagadas) private var apagadas
    #else
    private let apagadas = false
    #endif

    var body: some View {
        GeometryReader { caixa in
            let colunas = ColunasDoMes(largura: caixa.size.width, altura: caixa.size.height, meses: serie.count, topo: topo)
            let barras = serie.indices.map { colunas.retangulo($0, valor: serie[$0].total) }
            let estados = serie.map { estadoDaBarra($0, referencia: referencia) }
            // O aceso zerado fica com as zeradas, no traço cinza.
            let acesa = aceso.flatMap { serie.indices.contains($0) && estados[$0] != .zerada ? $0 : nil }
            let de = { (e: EstadoDaBarra) in serie.indices.filter { $0 != acesa && estados[$0] == e }.map { barras[$0] } }
            let tracejado = StrokeStyle(lineWidth: 1.5, dash: [3, 2])
            ZStack {
                // A linha da base, sob as barras, na cor do eixo (parte1.js:198).
                Path { p in
                    p.move(to: CGPoint(x: 0, y: caixa.size.height))
                    p.addLine(to: CGPoint(x: caixa.size.width, y: caixa.size.height))
                }
                .stroke(paleta.cor(.eixoGrafico), lineWidth: 1.5)
                .opacity(gradeApagadaNoLaudo ? 0 : 1)
                Group {
                    FormaDasBarras(barras: de(.paga)).fill(paleta.cor(.barraApagada))
                    FormaDasBarras(barras: de(.zerada), zeradas: true).fill(paleta.cor(.barraApagada))
                    hachurada(de(.aVencer), contorno: paleta.cor(.barraApagada), estilo: tracejado)
                    if let acesa {
                        if estados[acesa] == .aVencer {
                            hachurada([barras[acesa]], contorno: paleta.cor(.destaque), estilo: tracejado)
                        } else {
                            FormaDasBarras(barras: [barras[acesa]]).fill(paleta.cor(.destaque))
                        }
                    }
                }
                .opacity(apagadas ? 0 : 1)
            }
        }
    }

    /// A barra a vencer: a hachura de 1 pt a cada 5 na cor da barra (o `pattern` do mockup, com a linha de 2 cortada pelo
    /// ladrilho), recortada pela forma, e o contorno tracejado de 1,5 pt (3 e 2).
    private func hachurada(_ barras: [CGRect], contorno: Color, estilo: StrokeStyle) -> some View {
        let forma = FormaDasBarras(barras: barras)
        return ZStack {
            Hachura(traco: 1, passo: 5).fill(paleta.cor(.barraApagada)).clipShape(forma)
            forma.stroke(contorno, style: estilo)
        }
    }
}

/// O bloco "Gasto por mês" de uma obra com gasto (parte1.js:175-205 e :355).
struct BlocoDoGastoPorMes: View {
    let obra: Obra
    let hoje: String
    /// O mês escolhido pelo toque ou pelo arrasto (AAAA-MM), que mora na tela e zera ao sair (spec `:236`); nil, o padrão.
    @Binding var escolhido: String?
    @Environment(\.paleta) private var paleta
    @Environment(\.vidro) private var vidro
    @Environment(\.dynamicTypeSize) private var letra

    var body: some View {
        let serie = serieMensal(obra.gastos), referencia = mesDeReferencia(obra, hoje: hoje)
        let vendida = obra.fase == .vendida
        let aceso = mesAceso(serie, escolhido: escolhido, referencia: referencia)
        // Só um mês novo troca a escolha: o dedo parado no mês aceso não vibra de novo. O mês aceso se lê do binding na
        // hora da chamada, e não do `aceso` deste `body`: durante o arrasto, o gesto segue com a closure de quando ele
        // começou (GestoNosMeses.swift), e com o `aceso` dela o dedo que voltava ao mês do começo deixava aceso o vizinho.
        let escolher: (Int) -> Void = { mes in
            guard serie.indices.contains(mes) else { return }
            if mes != mesAceso(serie, escolhido: escolhido, referencia: referencia) { escolhido = serie[mes].mes }
        }
        let escala = escalaDosGraficos(serie.map(\.total).max() ?? 0, letra: letra)
        let leitura = aceso.map { leituraDoGastoPorMes(serie[$0], referencia: referencia, vendida: vendida) }
        let resumo = resumoDosMeses(obra, hoje: hoje)
        BlocoDeVidro {
            CabecalhoDosGraficos(titulo: tituloDoGastoPorMes, identificador: "cabecalhoDoGastoPorMes")
            if let leitura {
                // A leitura, 10 pt acima do gráfico (.leitura, parte1.css:286-287): o mês na nota, de peso médio, e o valor no
                // número grande, com o R$ e os centavos menores (spec `:42`).
                TextoDaLeituraDoMes(rotulo: leitura.rotulo, valor: leitura.valor)
                    // A voz, sem o "·" da tela: "outubro de 2026, R$ 29.905,40, este mês". Ela vem antes da reserva, e
                    // as leituras escondidas dos outros meses ficam fora do elemento combinado.
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(leitura.falado)
                    .accessibilityIdentifier("leituraDoGastoPorMes")
                    .reservaDaLeitura(letra) {
                        LeiturasDoGastoPorMesNaReserva(serie: serie, referencia: referencia, vendida: vendida)
                            .equatable()
                    }
                    .padding(.bottom, 10)
            }
            BaseDoGrafico(meses: serie.map(\.mes), escala: escala, disposicao: .colunas, escolhido: aceso,
                          aoEscolher: escolher) {
                BarrasDoMes(serie: serie, referencia: referencia, topo: escala.topo, aceso: aceso)
            }
            // Cada mês novo dá uma vibração de seleção (spec, "Toque e arrasto nos meses").
            .sensoryFeedback(.selection, trigger: escolhido)
            // Para o VoiceOver, o gráfico é um elemento só, ajustável, com o título e a leitura, e os rótulos dos eixos
            // ficam fora da árvore. O elemento vem de uma representação sem filhos: um `.accessibilityElement` posto
            // sobre a base, com `.ignore` ou `.contain`, devolve à árvore do XCUITest e da auditoria os rótulos escondidos
            // (sonda de 09/12 no iOS 26.5: os 8 rótulos voltavam com `.ignore`, e a auditoria os reprovava pelo tipo
            // dinâmico).
            .accessibilityRepresentation {
                Color.clear
                    .accessibilityElement()
                    .accessibilityLabel(tituloDoGastoPorMes)
                    .accessibilityValue(leitura?.falado ?? "")
                    .accessibilityIdentifier("gastoPorMes")
                    // Deslizar para cima é o mês seguinte, e para baixo, o anterior, presos às pontas da série.
                    .accessibilityAdjustableAction { direcao in
                        guard let aceso, let passo = passoDoAjustavel(direcao) else { return }
                        escolher(mesDepoisDoPasso(aceso, passo: passo, meses: serie.count))
                    }
                    .accessibilityChartDescriptor(DescritorDoGrafico(dados: descritorDoGastoPorMes(
                        serie, resumo: resumo, referencia: referencia, vendida: vendida, escala: escala)))
            }
            if serie.contains(where: { mesAVencer($0.mes, referencia: referencia) }) {
                LegendaDoGastoPorMes(vendida: vendida).padding(.top, 8)
            }
            if gastoPorMesFoiCortado(obra.gastos) {
                Text(avisoDos24Meses)
                    .font(.footnote)
                    .foregroundStyle(paleta.cor(.alertaNoVidro))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("avisoDos24MesesDoGastoPorMes")
                    .padding(.top, 10)
            }
            NumerosDoGastoPorMes(numeros: resumo.numeros)
                .padding(.top, 14)
        }
    }
}

/// As leituras de todos os meses do gasto por mês, escondidas, para a reserva de altura medir a mais alta. Ela se
/// compara pela série, pela referência e pela venda (`.equatable()`): um mês aceso novo refaz o body do bloco, e não o
/// dela (ReservaDaLeituraTests). A série sai de novo a cada body do bloco, e por isso a comparação é pelos valores.
private struct LeiturasDoGastoPorMesNaReserva: View, Equatable {
    let serie: [PontoMensal]
    let referencia: String
    let vendida: Bool
    #if DEBUG
    @Environment(\.contaDaReserva) private var contaDaReserva
    #endif

    nonisolated static func == (a: Self, b: Self) -> Bool {
        a.serie == b.serie && a.referencia == b.referencia && a.vendida == b.vendida
    }

    var body: some View {
        ForEach(serie.indices, id: \.self) { i in
            #if DEBUG
            let _ = contaDaReserva?.contar("gastoPorMes")
            #endif
            let leitura = leituraDoGastoPorMes(serie[i], referencia: referencia, vendida: vendida)
            TextoDaLeituraDoMes(rotulo: leitura.rotulo, valor: leitura.valor)
        }
    }
}

/// O texto da leitura do gasto por mês, sem a voz: o mês na nota, de peso médio, e o valor no número grande. A leitura
/// à vista o põe dentro do elemento da voz, e a reserva de altura, sem nada em volta.
private struct TextoDaLeituraDoMes: View {
    let rotulo: String
    let valor: String
    @Environment(\.paleta) private var paleta
    @Environment(\.vidro) private var vidro

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(rotulo)
                .font(.footnote.weight(.medium))
                .foregroundStyle(paleta.cor(vidro.secundario))
                .fixedSize(horizontal: false, vertical: true)
            ValorEmDinheiro(valor, mono: .grande)
        }
    }
}

/// A legenda das barras (.leg-graf, parte1.css:295-300): o quadrado cheio do pago e o hachurado do a vencer, de 12 pt e
/// canto 3, na nota e no secundário do vidro, com 16 pt entre os dois e 6 entre o quadrado e o nome; sem caber numa linha,
/// um embaixo do outro, com 6 pt.
struct LegendaDoGastoPorMes: View {
    let vendida: Bool
    @Environment(\.paleta) private var paleta
    @Environment(\.vidro) private var vidro

    var body: some View {
        let nomes = legendaDoGastoPorMes(vendida: vendida)
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 16) { pago(nomes[0]); aVencer(nomes[1]) }
            VStack(alignment: .leading, spacing: 6) { pago(nomes[0]); aVencer(nomes[1]) }
        }
        .font(.footnote)
        .foregroundStyle(paleta.cor(vidro.secundario))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("legendaDoGastoPorMes")
    }

    private var canto: RoundedRectangle { RoundedRectangle(cornerRadius: 3, style: .circular) }

    private func pago(_ nome: String) -> some View {
        item(nome) { canto.fill(paleta.cor(.barraApagada)) }
    }

    private func aVencer(_ nome: String) -> some View {
        item(nome) {
            ZStack {
                Hachura(traco: 1.5, passo: 4).fill(paleta.cor(.barraApagada)).clipShape(canto)
                canto.strokeBorder(paleta.cor(.barraApagada), style: StrokeStyle(lineWidth: 1.5, dash: [3, 2]))
            }
        }
    }

    private func item<Amostra: View>(_ nome: String, @ViewBuilder amostra: () -> Amostra) -> some View {
        HStack(spacing: 6) {
            amostra().frame(width: 12, height: 12).accessibilityHidden(true)
            Text(nome).fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// A média, o maior e os meses embaixo das barras (.stats, parte1.css:301-304): três colunas iguais, com 8 pt entre elas, ou
/// uma embaixo da outra na letra de acessibilidade, com 10; 12 pt abaixo de um fio da grade. O valor vai no `NumeroCurto`.
struct NumerosDoGastoPorMes: View {
    let numeros: [NumeroDoResumo]
    @Environment(\.paleta) private var paleta
    @Environment(\.vidro) private var vidro
    @Environment(\.dynamicTypeSize) private var letra

    var body: some View {
        let layout = letra.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 8))
        layout {
            ForEach(numeros, id: \.rotulo) { numero in
                VStack(alignment: .leading, spacing: 2) {
                    Text(numero.rotulo)
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(paleta.cor(vidro.secundario))
                        .fixedSize(horizontal: false, vertical: true)
                    NumeroCurto(texto: numero.valor)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                // Um elemento por número, com o rótulo e o valor; o maior diz o mês por extenso e com o ano, que a tela
                // abrevia ("Maior · jun/24" seria lido com a barra).
                .accessibilityElement(children: .combine)
                .accessibilityLabel(numero.falado)
            }
        }
        .padding(.top, 12)
        .overlay(alignment: .top) { Rectangle().fill(paleta.cor(.gradeGrafico)).frame(height: 1) }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("numerosDoGastoPorMes")
    }
}

/// Um número curto do resumo ("R$ 52 mil", "R$ 1,38 mi", "14"): mono no tamanho da linha (17 pt; 34 na letra máxima), com o
/// R$ no tamanho do número, como o `curto` do mockup, sem a divisão em centavos do `ValorEmDinheiro`, que tomaria o ",38 mi"
/// por centavos. Numa linha, encolhe até 11 pt para caber na coluna, como o `.cabe` do mockup (parte1.js:399-404): partido
/// em duas linhas, "R$ 777" e "mil", se lê errado.
struct NumeroCurto: View {
    let texto: String
    @Environment(\.paleta) private var paleta
    @Environment(\.dynamicTypeSize) private var letra

    var body: some View {
        let tamanho = TamanhoDoNumero.linha.medidas(corpo: corpoDoTexto(letra)).numero
        Text(texto)
            .font(.system(size: tamanho, weight: .semibold, design: .monospaced))
            .tracking(-0.035 * tamanho)
            .foregroundStyle(paleta.cor(.texto))
            .lineLimit(1)
            .minimumScaleFactor(min(1, 11 / tamanho))
    }
}

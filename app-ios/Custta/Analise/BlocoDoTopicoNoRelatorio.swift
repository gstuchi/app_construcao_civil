import SwiftUI
import CusttaNucleo

/* O bloco de um tópico no Relatório (etapa 4, PR 3a; mockup parte2.js, `telaRelatorio`, e parte2.css:8-25): o cabeçalho, com o
   nome, o bruto, o ponto na cor do anel, "2 gastos · 38,0%", o corrigido e a seta, abre e fecha os gastos do tópico. */

/// O vidro é um fundo à parte, como no `CartaoDaLista` da obra: com ele no próprio conteúdo, no iOS 27, o bloco que cresce leva
/// junto o quadro do cabeçalho no VoiceOver.
///
/// A altura troca na hora, e só os gastos aparecem aos poucos (no iOS 26 a List não roda a transição, e eles entram de uma vez).
/// A List dá à célula a altura final na hora: com a do bloco animada, ele crescia do meio da célula, o cabeçalho tocado pulava
/// ~75 pt para baixo e voltava, por cima dos gastos, e ao fechar o bloco cobria os vizinhos.
///
/// Só o bloco lê como o tópico está: abrir ou montar um não refaz a lista.
struct BlocoDoTopicoNoRelatorio: View {
    let topico: TopicoDoRelatorio
    let estado: EstadoDoRelatorio
    @Environment(\.opcoes) private var opcoes

    var body: some View {
        let abertura = estado.abertura(topico.id)
        VStack(spacing: 0) {
            CabecalhoDoTopicoNoRelatorio(topico: topico, aberto: abertura.aberto) { estado.alternar(topico.id) }
            switch abertura {
            case .fechado: EmptyView()
            case .esperando: VezDoTopico(topico: topico.id, estado: estado)
            case .montado(let aosPoucos):
                GastosDoTopicoNoRelatorio(gastos: topico.gastos, topico: topico.topico)
                    .transition(!aosPoucos || opcoes.reduzirMovimento ? .identity
                                    : .asymmetric(insertion: .opacity.animation(.easeOut(duration: 0.2)), removal: .identity))
            }
        }
        .background { VidroDoBloco() }
    }
}

/// No lugar dos gastos que ainda não montaram: pede a vez a cada quadro, até caber. O onAppear da linha não basta: a que segue à vista quando os
/// dados mudam não ganha outro, e a que chega junto com outras pode não caber na mesma volta. Espera o primeiro aviso da posição para pedir: o
/// `task` sozinho pedia também pelas células que a List guarda fora da tela.
private struct VezDoTopico: View {
    let topico: String
    let estado: EstadoDoRelatorio
    @State private var chegou = false

    var body: some View {
        Color.clear
            .frame(height: 0)
            .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { _ in chegou = true }
            .task(id: chegou) {
                while chegou, !Task.isCancelled {
                    estado.pedir(topico)
                    try? await Task.sleep(for: .milliseconds(16))
                }
            }
    }
}

/// O recuo de cima do cabeçalho e o de baixo do bloco: 12 pt; na letra de acessibilidade, o da grade.
private func recuoDoTopico(_ letra: DynamicTypeSize) -> CGFloat { letra.isAccessibilitySize ? Grade.recuoVertical(letra) : 12 }

/// O cabeçalho, um botão: fechado, é o bloco inteiro; aberto, a faixa de cima dele. O recuo fica dentro do rótulo, para o toque e
/// o anel do VoiceOver irem até a borda.
private struct CabecalhoDoTopicoNoRelatorio: View {
    let topico: TopicoDoRelatorio
    let aberto: Bool
    let alternar: () -> Void
    @Environment(\.paleta) private var paleta
    @Environment(\.vidro) private var vidro
    @Environment(\.dynamicTypeSize) private var letra

    var body: some View {
        // "2 gastos, 38,0%": na fala, a vírgula no lugar do "·", como no "A vencer" da obra.
        let parte = porcentoFalado(topico.linha).replacingOccurrences(of: " · ", with: ", ")
        Button(action: alternar) {
            HStack(spacing: 10) {
                AltoDoTopicoNoRelatorio(nome: topico.nome, linha: topico.linha, cor: topico.cor, bruto: topico.bruto, corrigido: topico.corrigido)
                Image(systemName: aberto ? "chevron.up" : "chevron.down")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(paleta.cor(vidro.secundario))
                    // A seta das linhas que abrem: para no AX2 e ocupa 18 pt na maior letra.
                    .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                    .frame(width: letra.isAccessibilitySize ? 18 : 14)
                    .accessibilityHidden(true)
                    .foraDoLaudo()
            }
            .padding(.vertical, recuoDoTopico(letra))
            .padding(.horizontal, Grade.recuo)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(topico.nome), \(moeda(topico.bruto)), \(parte), corrigido \(moeda(topico.corrigido))")
        .accessibilityInputLabels([topico.nome])
        .accessibilityValue(aberto ? "aberto" : "fechado")
        .accessibilityHint(aberto ? "Fecha os gastos" : "Mostra os gastos")
        .accessibilityIdentifier("topicoDoRelatorio-\(topico.id)")
    }
}

/// Os gastos do tópico aberto, com uma linha fina em cima de cada um.
private struct GastosDoTopicoNoRelatorio: View {
    let gastos: [ItemDoRelatorio]
    let topico: Topico
    @Environment(\.dynamicTypeSize) private var letra

    var body: some View {
        VStack(spacing: 0) {
            ForEach(gastos, id: \.gasto.id) { item in
                LinhaFina()
                GastoNoRelatorio(item: item, topico: topico)
            }
        }
        .padding(.horizontal, Grade.recuo)
        .padding(.bottom, recuoDoTopico(letra))
    }
}

/// Um gasto: a descrição (sem ela, o nome do tópico), com a parcela, e o valor; a data e o corrigido. Para o VoiceOver, um elemento
/// só, com o dinheiro no valor, como a linha de gasto da obra.
struct GastoNoRelatorio: View {
    let item: ItemDoRelatorio
    let topico: Topico
    @Environment(\.paleta) private var paleta
    @Environment(\.vidro) private var vidro

    var body: some View {
        let linha = linhaDeGasto(item.gasto, topicos: [topico.id: topico], comTopico: false, comPagamento: false)
        DuasLinhasNoRelatorio(titulo: linha.titulo, fonte: .subheadline.weight(.medium), valor: item.gasto.valor, corrigido: item.corrigido) {
            Text(linha.data)
                .font(.subheadline)
                .foregroundStyle(paleta.cor(vidro.secundario))
        }
        .padding(.vertical, 12.5)            // com a linha fina, os 69 pt por gasto do mockup
        .alturaDaLetra()
        .accessibilityElement(children: .combine)
        .accessibilityLabel(linha.rotulo)
        .accessibilityValue("\(linha.valorFalado), corrigido \(moeda(item.corrigido))")
        .accessibilityIdentifier("gastoDoRelatorio-\(item.gasto.id)")
    }
}

/// Um tópico do Relatório: os gastos e as somas dele, o nome, a cor do pedaço dele no anel e a linha "2 gastos · 38,0%". Na busca, os gastos, as
/// somas e a linha, "1 de 2 gastos · 0,5%", são só dos achados.
struct TopicoDoRelatorio: Equatable, Identifiable {
    let topico: Topico
    let cor: Token
    let gastos: [ItemDoRelatorio]
    let bruto: Double
    let corrigido: Double
    let linha: String
    var id: String { topico.id }
    var nome: String { topico.nome }
}

/// Os tópicos na ordem do relatório. A cor é a do anel (spec :480), e não a da posição na lista, como no mockup: as seis dos
/// maiores comuns, e o cinza no fixo "Outros", mesmo quando é o maior, e nos comuns do 7º em diante.
func topicosDoRelatorio(_ relatorio: RelatorioDaObra, de obra: Obra, proprios: [TopicoProprio]) -> [TopicoDoRelatorio] {
    var cores: [String: Token] = [:]
    for pedaco in pedacosDoAnel(gastoPorTopico(obra)) {
        for topico in pedaco.topicos { cores[topico.id] = corDoPedaco(pedaco) }
    }
    return relatorio.grupos.map { grupo in
        TopicoDoRelatorio(topico: topicoDoDetalhe(grupo.topico, proprios: proprios), cor: cores[grupo.topico] ?? .graficoOutros,
                          gastos: grupo.itens, bruto: grupo.bruto, corrigido: grupo.corrigido,
                          linha: linhaDoTopicoNoRelatorio(grupo.itens.count, bruto: grupo.bruto, total: relatorio.totalBruto))
    }
}

/// Os tópicos com achados, na ordem e com a cor de antes. A parte é a dos achados no total da obra.
func achadosDoRelatorio(_ topicos: [TopicoDoRelatorio], filtro: String, total: Double) -> [TopicoDoRelatorio] {
    topicos.compactMap { topico in
        let ids = Set(filtraGastos(topico.gastos.map(\.gasto), topicos: [topico.id: topico.topico], filtro: FiltroGastos(texto: filtro)).map(\.id))
        if ids.isEmpty { return nil }
        let gastos = topico.gastos.filter { ids.contains($0.gasto.id) }
        let soma = somaSelecao(gastos, totalBruto: total)
        return TopicoDoRelatorio(topico: topico.topico, cor: topico.cor, gastos: gastos, bruto: soma.bruto, corrigido: soma.corrigido,
                                 linha: linhaDoTopicoNoRelatorio(gastos.count, de: topico.gastos.count, bruto: soma.bruto, total: total))
    }
}

/// O alto do bloco: as duas linhas, com 48 pt no mínimo, e o ponto na cor do anel antes do "2 gastos".
struct AltoDoTopicoNoRelatorio: View {
    let nome: String
    let linha: String
    let cor: Token
    let bruto: Double
    let corrigido: Double
    @Environment(\.paleta) private var paleta
    @Environment(\.vidro) private var vidro
    @Environment(\.dynamicTypeSize) private var letra

    var body: some View {
        let grande = letra.isAccessibilitySize
        DuasLinhasNoRelatorio(titulo: nome, fonte: .body.weight(.semibold), valor: bruto, corrigido: corrigido) {
            HStack(alignment: grande ? .top : .center, spacing: 6) {
                // Na letra de acessibilidade, o ponto da lista do anel: 20 pt, na altura da 1ª linha do texto.
                Circle().fill(paleta.cor(cor)).frame(width: grande ? 20 : 12, height: grande ? 20 : 12)
                    .padding(.top, grande ? max(0, (fonteDoSubtitulo(letra).lineHeight - 20) / 2) : 0)
                    .accessibilityHidden(true)
                // Quando quebra, o "·" fica no fim da linha, como no mockup, e não no começo da de baixo.
                Text(linha.replacingOccurrences(of: " ·", with: "\u{a0}·"))
                    .font(.subheadline)
                    .foregroundStyle(paleta.cor(vidro.secundario))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(minHeight: 48)
        .alturaDaLetra()
    }
}

/// Duas linhas com o número de cada uma à direita, inteiro: o alto do tópico e cada gasto dele. Na 1ª, quem quebra é o título; na
/// 2ª, sem os dois textos caberem lado a lado, o corrigido desce, à direita. Na letra de acessibilidade, tudo numa coluna.
private struct DuasLinhasNoRelatorio<Embaixo: View>: View {
    let titulo: String
    let fonte: Font
    let valor: Double
    let corrigido: Double
    @ViewBuilder let embaixo: Embaixo
    @Environment(\.paleta) private var paleta
    @Environment(\.dynamicTypeSize) private var letra

    var body: some View {
        let grande = letra.isAccessibilitySize
        let coluna = AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
        let primeira = grande ? coluna : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 10))
        // A LinhaOuPilha, e não o ViewThatFits, que a auditoria de tipo dinâmico reprova quando a letra cresce.
        let segunda = grande ? coluna : AnyLayout(LinhaOuPilha(espaco: 10, entreLinhas: 6, separar: true))
        VStack(alignment: .leading, spacing: 5) {
            primeira {
                Text(titulo)
                    .font(fonte)
                    .foregroundStyle(paleta.cor(.texto))
                    .fixedSize(horizontal: false, vertical: true)
                    // O mínimo zero, como na LinhaDeValorNoRelatorio.
                    .frame(minWidth: grande ? nil : 0, maxWidth: grande ? nil : .infinity, alignment: .leading)
                ValorEmDinheiro(moeda(valor), mono: .linha)
                    .layoutPriority(1)
            }
            segunda {
                embaixo
                CorrigidoNoRelatorio(valor: moeda(corrigido))
                    .frame(maxWidth: .infinity, alignment: grande ? .leading : .trailing)
            }
        }
    }
}

/// "corrigido R$ 366.186,16", com o número no tamanho da frase (parte2.css:16). O número é um texto à parte, para encolher numa
/// linha só até o R$ chegar a 11 pt, como o `.cabe` do mockup: dentro da frase, o de R$ 1 milhão quebrava no meio dos dígitos
/// na maior letra, onde ele vai embaixo da palavra.
struct CorrigidoNoRelatorio: View {
    let valor: String
    @Environment(\.paleta) private var paleta
    @Environment(\.vidro) private var vidro
    @Environment(\.dynamicTypeSize) private var letra

    var body: some View {
        let medidas = medidasNoSubtitulo(fonteDoSubtitulo(letra).pointSize)
        let layout = letra.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
                                               : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 4))
        layout {
            Text("corrigido")
                .font(.subheadline)
                .foregroundStyle(paleta.cor(vidro.secundario))
            ValorEmDinheiro(valor, mono: .linha).textoMono(medidas, cor: paleta.cor(.texto))
                .lineLimit(1)
                .minimumScaleFactor(min(1, 11 / medidas.moeda))
                .accessibilityLabel(valor)
        }
    }
}

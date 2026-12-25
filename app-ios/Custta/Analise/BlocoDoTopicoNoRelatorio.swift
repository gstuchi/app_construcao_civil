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
struct BlocoDoTopicoNoRelatorio: View {
    let topico: TopicoDoRelatorio
    let aberto: Bool
    let alternar: () -> Void
    @Environment(\.opcoes) private var opcoes
    @Environment(\.dynamicTypeSize) private var letra

    var body: some View {
        VStack(spacing: 0) {
            CabecalhoDoTopicoNoRelatorio(topico: topico, aberto: aberto, alternar: alternar)
            if aberto {
                GastosDoTopicoNoRelatorio(grupo: topico.grupo, topico: topico.topico)
                    .transition(opcoes.reduzirMovimento ? .identity
                                    : .asymmetric(insertion: .opacity.animation(.easeOut(duration: 0.2)), removal: .identity))
            }
        }
        .background { Color.clear.superficie(.conteudo, em: RoundedRectangle(cornerRadius: Grade.raioDoBloco(letra))) }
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
        let grupo = topico.grupo
        // "2 gastos, 38,0%": na fala, a vírgula no lugar do "·", como no "A vencer" da obra.
        let parte = porcentoFalado(topico.linha).replacingOccurrences(of: " · ", with: ", ")
        Button(action: alternar) {
            HStack(spacing: 10) {
                AltoDoTopicoNoRelatorio(nome: topico.nome, linha: topico.linha, cor: topico.cor, bruto: grupo.bruto, corrigido: grupo.corrigido)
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
        .accessibilityLabel("\(topico.nome), \(moeda(grupo.bruto)), \(parte), corrigido \(moeda(grupo.corrigido))")
        .accessibilityInputLabels([topico.nome])
        .accessibilityValue(aberto ? "aberto" : "fechado")
        .accessibilityHint(aberto ? "Fecha os gastos" : "Mostra os gastos")
        .accessibilityIdentifier("topicoDoRelatorio-\(topico.id)")
    }
}

/// Os gastos do tópico aberto, com uma linha fina em cima de cada um.
private struct GastosDoTopicoNoRelatorio: View {
    let grupo: GrupoDoRelatorio
    let topico: Topico
    @Environment(\.dynamicTypeSize) private var letra

    var body: some View {
        VStack(spacing: 0) {
            ForEach(grupo.itens, id: \.gasto.id) { item in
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

/// Um tópico do Relatório: os gastos e as somas dele, o nome, a cor do pedaço dele no anel e a linha "2 gastos · 38,0%".
struct TopicoDoRelatorio: Equatable, Identifiable {
    let grupo: GrupoDoRelatorio
    let topico: Topico
    let cor: Token
    let linha: String
    var id: String { grupo.topico }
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
        TopicoDoRelatorio(grupo: grupo, topico: topicoDoDetalhe(grupo.topico, proprios: proprios),
                          cor: cores[grupo.topico] ?? .graficoOutros,
                          linha: linhaDoTopicoNoRelatorio(grupo.itens.count, bruto: grupo.bruto, total: relatorio.totalBruto))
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

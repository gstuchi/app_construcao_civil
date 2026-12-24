import SwiftUI
import CusttaNucleo

/* O bloco de um tópico no Relatório (etapa 4, PR 3a; mockup parte2.js, `telaRelatorio`, e parte2.css:8-21), fechado: o nome e o
   bruto; embaixo, o ponto na cor do anel, "2 gastos · 38,0%" e o corrigido. */
struct BlocoDoTopicoNoRelatorio: View {
    let topico: TopicoDoRelatorio
    @Environment(\.dynamicTypeSize) private var letra

    var body: some View {
        BlocoDeVidro(recuoVertical: letra.isAccessibilitySize ? nil : 12) {
            AltoDoTopicoNoRelatorio(nome: topico.nome, linha: topico.linha, cor: topico.cor, bruto: topico.grupo.bruto,
                                    corrigido: topico.grupo.corrigido)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("topicoDoRelatorio-\(topico.id)")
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

/// As duas linhas do alto do bloco, com 48 pt no mínimo. Em cada uma, o número à direita, inteiro: na 1ª, quem quebra é o nome;
/// na 2ª, sem os dois textos caberem lado a lado, o corrigido desce, à direita. Na letra de acessibilidade, tudo numa coluna.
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
        let coluna = AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
        let primeira = grande ? coluna : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 10))
        // A LinhaOuPilha, e não o ViewThatFits, que a auditoria de tipo dinâmico reprova quando a letra cresce.
        let segunda = grande ? coluna : AnyLayout(LinhaOuPilha(espaco: 10, entreLinhas: 6, separar: true))
        VStack(alignment: .leading, spacing: 5) {
            primeira {
                Text(nome)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(paleta.cor(.texto))
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: grande ? nil : .infinity, alignment: .leading)
                ValorEmDinheiro(moeda(bruto), mono: .linha)
                    .layoutPriority(1)
            }
            segunda {
                HStack(alignment: grande ? .top : .center, spacing: 6) {
                    // Na letra de acessibilidade, o ponto da lista do anel: 20 pt, na altura da 1ª linha do texto.
                    Circle().fill(paleta.cor(cor)).frame(width: grande ? 20 : 12, height: grande ? 20 : 12)
                        .padding(.top, grande ? max(0, (fonteDoSubtitulo(letra).lineHeight - 20) / 2) : 0)
                        .accessibilityHidden(true)
                    Text(linha)
                        .font(.subheadline)
                        .foregroundStyle(paleta.cor(vidro.secundario))
                        .fixedSize(horizontal: false, vertical: true)
                }
                CorrigidoNoRelatorio(valor: moeda(corrigido))
                    .frame(maxWidth: .infinity, alignment: grande ? .leading : .trailing)
            }
        }
        .frame(minHeight: 48)
        .alturaDaLetra()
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

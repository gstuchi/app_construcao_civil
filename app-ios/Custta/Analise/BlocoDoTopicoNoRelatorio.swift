import SwiftUI
import CusttaNucleo

/* O bloco de um tópico no Relatório (etapa 4, PR 3a; mockup parte2.js, `telaRelatorio`, e parte2.css:8-21), fechado: o nome e o
   bruto; embaixo, "2 gastos · 38,0%" e o corrigido. O ponto na cor do anel, a seta e os gastos chegam na tarefa 2. */
struct BlocoDoTopicoNoRelatorio: View {
    let grupo: GrupoDoRelatorio
    let nome: String
    /// O bruto da obra, para a parte do tópico.
    let totalDaObra: Double
    @Environment(\.dynamicTypeSize) private var letra

    var body: some View {
        BlocoDeVidro(recuoVertical: letra.isAccessibilitySize ? nil : 12) {
            AltoDoTopicoNoRelatorio(nome: nome,
                                    linha: linhaDoTopicoNoRelatorio(grupo.itens.count, bruto: grupo.bruto, total: totalDaObra),
                                    bruto: grupo.bruto, corrigido: grupo.corrigido)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("topicoDoRelatorio-\(grupo.topico)")
    }
}

/// As duas linhas do alto do bloco, com 48 pt no mínimo. Em cada uma, o número à direita, inteiro: na 1ª, quem quebra é o nome;
/// na 2ª, sem os dois textos caberem lado a lado, o corrigido desce, à direita. Na letra de acessibilidade, tudo numa coluna.
struct AltoDoTopicoNoRelatorio: View {
    let nome: String
    let linha: String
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
                Text(linha)
                    .font(.subheadline)
                    .foregroundStyle(paleta.cor(vidro.secundario))
                    .fixedSize(horizontal: false, vertical: true)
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

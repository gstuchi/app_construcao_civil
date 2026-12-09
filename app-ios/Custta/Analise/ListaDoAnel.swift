import SwiftUI
import CusttaNucleo

/* A lista "Gastos por tópico" dos Gráficos, embaixo do anel (2a, tarefa 6; parte1.js:347-349, parte1.css:271-285 e :305):
   uma linha por tópico, na ordem do `gastoPorTopico`, com a bolinha da cor do pedaço do anel em que ele está (o cinza nos
   que o "Outros" junta), o nome, o "% da obra", o valor sem centavos e a seta. A linha abre a folha do tópico, como a do
   Orçamento (`OrcamentoView.swift:105`). A linha do pedaço escolhido no anel acende, no compasso do toque (o toque C, tarefa
   5); no "Outros", acendem as dele: o caminho para os tópicos que ele junta são as linhas cinzas (spec :65). Na letra de
   acessibilidade, o nome, o % e o valor em três linhas, com a seta no meio da altura. */

/// Uma linha da lista: o tópico, o pedaço do anel em que ele está (o índice, para acender, e a cor da bolinha), o nome, o
/// "% da obra" e o valor sem centavos; e o que o VoiceOver diz, com o valor inteiro (spec :477 e :495).
struct LinhaDaListaDoAnel: Equatable, Identifiable {
    let id: String
    let pedaco: Int
    let cor: Token
    let nome: String
    let porcento: String
    let valor: String
    let falado: String
}

/// As linhas da lista, uma por tópico, na ordem do `gastoPorTopico` (do maior para o menor; o fixo "Outros" fica no lugar
/// dele, no cinza, mesmo quando é o maior). O nome vem do catálogo da pessoa; o tópico que o app não conhece aparece pelo id,
/// como na linha do gasto.
func linhasDaListaDoAnel(_ gastos: [GastoDoTopico], pedacos: [PedacoDoAnel], topicos: [String: Topico]) -> [LinhaDaListaDoAnel] {
    let total = gastos.reduce(0) { $0 + $1.bruto }
    return gastos.compactMap { g in
        guard let i = pedacos.firstIndex(where: { $0.topicos.contains { $0.id == g.id } }) else { return nil }
        let nome = topicos[g.id]?.nome ?? g.id, porcento = porcentoDoTopico(g.bruto, total: total)
        return LinhaDaListaDoAnel(id: g.id, pedaco: i, cor: corDoPedaco(pedacos[i]), nome: nome, porcento: porcento,
                                  valor: moedaSemCentavos(g.bruto),
                                  falado: "\(nome), \(porcentoFalado(porcento)), \(moeda(g.bruto))")
    }
}

/// A lista: sangra 8 pt para os lados do bloco, e cada linha volta com 8 de recuo (parte1.css:271-272), para o fundo da
/// linha acesa passar do texto.
struct ListaDoAnel: View {
    let linhas: [LinhaDaListaDoAnel]
    let escolhido: Int?
    let abrir: (String) -> Void

    var body: some View {
        VStack(spacing: 0) {
            ForEach(linhas) { linha in
                LinhaDoAnel(linha: linha, acesa: linha.pedaco == escolhido) { abrir(linha.id) }
            }
        }
        .padding(.horizontal, -8)
    }
}

/// Uma linha: 48 pt ou mais, com a bolinha de 12, o nome no corpo, o % no mono de 14 em secundário, o valor no mono da
/// linha e a seta do Orçamento (para no AX2 e ocupa 18 pt na maior letra e 9 na padrão). Na letra de acessibilidade, a
/// bolinha de 20 na altura da 1ª linha do nome, o % e o valor embaixo dele, no mono de 30, e a seta no meio. A linha acesa
/// tem o fundo do ícone da folha dos Gráficos do mockup (o `--icone-bg` da parte1.css:63 e :89, o texto a 10% no escuro e a
/// 7% no claro; a identidade-base.css tem 8% e 6%, mas o parte1.html só carrega a parte1.css), no raio de 12.
private struct LinhaDoAnel: View {
    let linha: LinhaDaListaDoAnel
    let acesa: Bool
    let abrir: () -> Void
    @Environment(\.paleta) private var paleta
    @Environment(\.vidro) private var vidro
    @Environment(\.colorScheme) private var tema
    @Environment(\.dynamicTypeSize) private var letra

    var body: some View {
        let grande = letra.isAccessibilitySize, forma = RoundedRectangle(cornerRadius: 12)
        Button(action: abrir) {
            HStack(spacing: grande ? 14 : 10) {
                if grande {
                    HStack(alignment: .top, spacing: 14) {
                        bolinha(20).padding(.top, max(0, (fonteDoTexto(.body, letra).lineHeight - 20) / 2))
                        VStack(alignment: .leading, spacing: 2) { nome; porcento; valor }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    bolinha(12)
                    nome.frame(maxWidth: .infinity, alignment: .leading)
                    porcento.frame(minWidth: 42, alignment: .trailing)
                    valor.frame(minWidth: 92, alignment: .trailing)
                }
                Image(systemName: "chevron.right")
                    .font(.body.weight(.semibold))
                    // A seta da linha do Orçamento: para no AX2 e ocupa 18 pt na maior letra e 9 na padrão.
                    .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                    .frame(width: grande ? 18 : 9)
                    .foregroundStyle(paleta.cor(vidro.secundario))
                    .accessibilityHidden(true)
                    .foraDoLaudo()
            }
            .padding(.horizontal, 8)
            .padding(.vertical, grande ? 14 : 2)
            .frame(minHeight: 48)
            .background(acesa ? paleta.cor(.texto).opacity(tema == .dark ? 0.10 : 0.07) : .clear, in: forma)
            .contentShape(forma)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(linha.falado)
        .accessibilityInputLabels([linha.nome])
        .accessibilityIdentifier("linhaDoAnel-\(linha.id)")
    }

    private func bolinha(_ lado: CGFloat) -> some View {
        Circle().fill(paleta.cor(linha.cor)).frame(width: lado, height: lado).accessibilityHidden(true)
    }

    private var nome: some View {
        Text(linha.nome).font(.body).foregroundStyle(paleta.cor(.texto)).fixedSize(horizontal: false, vertical: true)
    }

    /// O % no mono de 14 pt (30 na letra máxima), em secundário (parte1.css:276 e :283).
    private var porcento: some View {
        Text(linha.porcento)
            .font(.system(size: crescendoComALetra(de: 14, ate: 30, corpo: corpoDoTexto(letra)), weight: .semibold,
                          design: .monospaced))
            .foregroundStyle(paleta.cor(vidro.secundario))
    }

    /// O valor no mono da linha: 17 pt, 30 na letra máxima (o `--n-ax` da lista, parte1.css:284).
    private var valor: some View {
        ValorEmDinheiro(linha.valor, mono: .miudo)
    }
}

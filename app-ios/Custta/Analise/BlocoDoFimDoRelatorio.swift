import SwiftUI
import CusttaNucleo

/* As linhas de rótulo e valor do Relatório (etapa 4, PR 3a; mockup parte2.js, `telaRelatorio`, e parte2.css:36-46): as duas do
   sólido e as do bloco do fim. Os números vêm do núcleo (`relatorioObra` e `fimRelatorio`), e os textos são os do site. */

/// Uma linha do sólido ou do fim. No sólido, a tinta dele toma o lugar da cor.
struct LinhaDoRelatorio: Equatable, Sendable {
    let rotulo: String
    let valor: String
    var cor: Token = .texto
}

/// As duas linhas do sólido, embaixo do total bruto. "Até a venda" segue a venda, como a frase da cápsula de metadados
/// (`linhaCorrecao`) e o site, e não a fase. A correção nunca é negativa: o gasto depois do fim fica pelo valor.
func linhasDoTotal(bruto: Double, corrigido: Double, ateAVenda: Bool) -> [LinhaDoRelatorio] {
    [LinhaDoRelatorio(rotulo: ateAVenda ? "Corrigido até a venda" : "Corrigido pelo banco", valor: moeda(corrigido)),
     LinhaDoRelatorio(rotulo: "Correção", valor: comSinal(corrigido - bruto))]
}

/// As linhas do fim: a venda e os dois lucros, ou a venda estimada e a margem. O que sobra vai no verde dos números e o que
/// falta em âmbar, nunca em vermelho (spec, "Obra vendida"), cada um pelo sinal dele.
func linhasDoFim(_ fim: FimDoRelatorio) -> [LinhaDoRelatorio] {
    func sobra(_ rotulo: String, _ valor: Double) -> LinhaDoRelatorio {
        LinhaDoRelatorio(rotulo: rotulo, valor: valor < 0 ? comSinal(valor) : moeda(valor),
                         cor: valor < 0 ? .alertaNoVidro : .positivoNoVidro)
    }
    switch fim {
    case .venda(let valor, let data, let lucroBruto, let acimaDoBanco):
        return [LinhaDoRelatorio(rotulo: "Venda em \(dataCurta(data))", valor: moeda(valor)),
                sobra("Lucro bruto (venda − gasto)", lucroBruto),
                sobra("Acima do banco (venda − corrigido)", acimaDoBanco)]
    case .estimada(let valor, let margem):
        return [LinhaDoRelatorio(rotulo: "Venda estimada", valor: moeda(valor)),
                sobra("Margem estimada (estimado − corrigido)", margem)]
    }
}

/// O rótulo e, à direita, o valor em mono, na mesma linha de base; na letra de acessibilidade, o valor embaixo do rótulo. O
/// valor pega a largura dele primeiro, e quem quebra é o rótulo: na letra padrão, o número mono já está no menor tamanho, e
/// sem a prioridade sairia com reticências. O texto que quebra arredonda a largura para cima: sem o mínimo zero, a linha passava
/// 1/3 de ponto da que recebe, e o vidro do bloco saía 1 pixel maior de cada lado que o dos vizinhos.
struct LinhaDeValorNoRelatorio: View {
    let linha: LinhaDoRelatorio
    var fonte = Font.subheadline
    /// O respiro em cima e embaixo do texto.
    var recuo: CGFloat = 10
    var alturaMinima: CGFloat? = nil
    @Environment(\.paleta) private var paleta
    @Environment(\.vidro) private var vidro
    @Environment(\.tintaDoBloco) private var tinta
    @Environment(\.dynamicTypeSize) private var letra

    var body: some View {
        let grande = letra.isAccessibilitySize
        let layout = grande ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
                            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 8))
        layout {
            // O espaço antes do "−" não quebra: "(venda − gasto)" partia ali, e a linha de baixo começava pelo sinal. A fala é a mesma.
            Text(linha.rotulo.replacingOccurrences(of: " −", with: "\u{a0}−"))
                .accessibilityLabel(linha.rotulo)
                .font(fonte)
                .foregroundStyle(paleta.cor(tinta ?? vidro.secundario))
                .fixedSize(horizontal: false, vertical: true)
                .frame(minWidth: grande ? nil : 0, maxWidth: grande ? nil : .infinity, alignment: .leading)
            ValorEmDinheiro(linha.valor, mono: .linha, cor: linha.cor)
                .layoutPriority(1)
        }
        .padding(.vertical, recuo)
        .frame(minHeight: alturaMinima, alignment: .top)
        .alturaDaLetra()
    }
}

extension View {
    /// A peça na altura do texto dela, seja qual for a proposta. O número mono encolhe para caber, e também pela altura: a pilha do
    /// bloco reparte por igual a altura da linha da List, e, na maior letra, os números do sólido saíam com 19 pt no lugar de 34.
    func alturaDaLetra() -> some View { fixedSize(horizontal: false, vertical: true) }
}

/// O bloco do fim, um elemento só para o VoiceOver, nas medidas do quadro aprovado: o rótulo no corpo do texto e as linhas com 56 pt
/// no mínimo, com o texto a 10 do alto dela (14 na letra de acessibilidade).
struct BlocoDoFimDoRelatorio: View {
    let fim: FimDoRelatorio
    @Environment(\.dynamicTypeSize) private var letra

    var body: some View {
        BlocoDeVidro {
            ForEach(Array(linhasDoFim(fim).enumerated()), id: \.offset) { i, linha in
                if i > 0 { LinhaFina() }
                LinhaDeValorNoRelatorio(linha: linha, fonte: .body, recuo: letra.isAccessibilitySize ? 14 : 10, alturaMinima: 56)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("fimDoRelatorio")
    }
}

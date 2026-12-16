import SwiftUI
import CusttaNucleo

/* A tela dos Gráficos (etapa 4, PR 2a, tarefa 7; mockup aprovado, parte 1, `telaGraficos`, parte1.js:343-354): o título
   "Gráficos" solto em mono, a cápsula com o nome da obra e o bloco "Gastos por tópico", com quantos tópicos no cabeçalho, o
   anel, a leitura do pedaço escolhido (só na letra de acessibilidade), a lista e as parcelas a vencer. Sem gastos, o bloco
   traz o trilho vazio e a frase do site (`vazioGraficos`, parte1.js:338-342), que só se alcança apagando o último gasto pela
   folha do tópico. Embaixo, a "Evolução da obra" (2c, tarefa 4; Evolucao.swift) e o "Gasto por mês" (2b, tarefa 3;
   GastoPorMes.swift); o "Exportar PDF" entra no marco 3. A porta é o bloco dos gastos por tópico da obra (2c); a abertura
   de Debug também chega aqui. */

/// A tela dos Gráficos de uma obra, empurrada sobre ela no caminho de Obras (pelo `DestinoDaAnalise`, que a tira do caminho
/// quando a obra some).
///
/// A entrada do anel (tarefa 4) começa quando a tela é empurrada, na 1ª vez que ela aparece, se a obra tem gastos; não roda
/// ao voltar da folha, de outra aba (`EntradasDaAnalise`) nem com dado novo (spec :382). Por isso a tela guarda o instante,
/// e não o anel. O pedaço escolhido pelo toque (tarefa 5) também mora aqui, como o mês escolhido de cada gráfico de mês (spec
/// `:235`), e zera ao sair.
struct TelaDosGraficos: View {
    let obraId: String
    @Environment(ModeloApp.self) private var modelo
    @Environment(\.opcoes) private var opcoes
    @Environment(Folhas.self) private var folhas
    @State private var barra = BarraDaObra()
    @State private var entradaDoAnel: Date?
    @State private var pedacoEscolhido: Int?
    /// O mês escolhido na evolução (AAAA-MM); nil, o último ponto.
    @State private var mesDaEvolucao: String?
    /// O mês escolhido no gasto por mês (AAAA-MM); nil, o padrão.
    @State private var mesDoGastoPorMes: String?
    #if DEBUG
    /// O alto do bloco que o laudo pede no alto (`-custta.blocoNoAlto`), na pilha; nil sem o argumento.
    @State private var altoDoBlocoNoLaudo: CGFloat?
    #endif

    var body: some View {
        let estado = modelo.sincronizador.estado
        let obra = estado.obras.first { $0.id == obraId }
        let gastos = obra.map(gastoPorTopico) ?? [], topicos = mapaDeTopicos(estado.config.topicosProprios)
        let hoje = dataLocalISO(.now, fuso: .current)
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                // O título solto 4 pt abaixo da barra, e a cápsula com o nome da obra 4 pt abaixo dele e 16 acima do bloco
                // (.tit-grande e .subtit-w, parte1.css:143-144).
                TituloMono(texto: "Gráficos", identificador: "tituloDosGraficos")
                    .padding(.top, 4)
                    #if DEBUG
                    // No laudo do Fosco, o título fica nos dois prints: o vidro da cápsula, 4 pt abaixo, refrata as letras dele.
                    .modifier(TituloNoLaudo())
                    #endif
                CapsulaDaObra(nome: obra?.nome ?? "")
                    .padding(.top, 4)
                Group {
                    if let obra, !gastos.isEmpty {
                        // Os blocos com 12 pt entre eles (a margem de baixo do .bloco, parte1.css:165).
                        VStack(alignment: .leading, spacing: 12) {
                            BlocoDoAnel(obra: obra, gastos: gastos, topicos: topicos, entrada: $entradaDoAnel,
                                        escolhido: $pedacoEscolhido) {
                                folhas.aberta = .topico(obraId: obraId, topicoId: $0)
                            }
                            BlocoDaEvolucao(obra: obra, taxa: estado.config.taxaMensal, hoje: hoje, escolhido: $mesDaEvolucao)
                                #if DEBUG
                                .blocoDoLaudo("evolucao", alto: $altoDoBlocoNoLaudo)
                                #endif
                            BlocoDoGastoPorMes(obra: obra, hoje: hoje, escolhido: $mesDoGastoPorMes)
                                #if DEBUG
                                .blocoDoLaudo("gastoPorMes", alto: $altoDoBlocoNoLaudo)
                                #endif
                        }
                    } else {
                        VazioDosGraficos()
                    }
                }
                .padding(.top, 16)
            }
            #if DEBUG
            .coordinateSpace(.named(pilhaDosGraficos))
            #endif
            .padding(.horizontal, Grade.externa)
            .espacoDoFimDaPilha()
        }
        .scrollIndicators(.hidden)
        // O fim do bloco à vista acima da cápsula de abas, como na tela Orçamento: espaço dentro da pilha, e não margem da
        // rolagem, que no iOS 26.5 devolvia a lista longa ao topo na maior letra (#139).
        .fimDaPilhaAcimaDaCapsula(ar: 48)
        .tituloPequenoAoRolar(barra)
        // O laudo de leitura mede a lista e a leitura do pedaço escolhido com a tela parada numa rolagem dada (tarefa 8), como
        // na tela Orçamento, que também abre folha por cima: só com o argumento do teste e sem folha na cena.
        #if DEBUG
        .rolagemFixaSemFolha()
        #endif
        // As cenas dos gráficos de mês no laudo param pelo bloco, e não por pt (conselho de 09/12): a evolução, que entrou
        // acima do gasto por mês no 2c, não mexe nas cenas dele. Num `#if` à parte, para a guarda da rolagem fixa seguir
        // conferindo o dela.
        #if DEBUG
        .blocoNoAltoDoLaudo(altoDoBlocoNoLaudo)
        #endif
        // O mês aceso do teste de tela da reserva de altura (`-custta.mesAceso`), sem arrasto.
        #if DEBUG
        .acendeOMesDoTeste(evolucao: $mesDaEvolucao, gastoPorMes: $mesDoGastoPorMes)
        #endif
        .background { LeitorDaLetra(barra: barra) }
        .pausaOFundoAoRolar()
        .bordaDeRolagem(abas: true)
        .containerBackground(.clear, for: .navigation)
        .navigationTitle("Gráficos")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) { TituloDaBarraDaObra(barra: barra, nome: "Gráficos", mono: true) }
            ToolbarItem(placement: .topBarTrailing) { IndicadorDeSincronizacao() }
                .sharedBackgroundVisibility(.hidden)
        }
        .onAppear {
            guard EntradasDaAnalise.rodadas.insert(.graficos(obraId)).inserted else { return }
            if opcoes.animaFundo, !gastos.isEmpty { entradaDoAnel = .now }
        }
        // Dado novo (de outro aparelho, ou da folha do tópico): o anel troca sem girar, e o pedaço escolhido segue o tópico
        // dele, que pode ter mudado de lugar. Com a tela à vista (sem folha por cima), o VoiceOver ouve o resumo novo, além
        // da troca no anel, como pede a HIG (spec, "VoiceOver", "Dado novo").
        .onChange(of: gastos) { antes, depois in
            pedacoEscolhido = pedacoQueSegue(pedacoEscolhido, antes: pedacosDoAnel(antes), depois: pedacosDoAnel(depois))
            if folhas.aberta == nil { AccessibilityNotification.Announcement(avisoDoDadoNovo(depois, topicos: topicos)).post() }
        }
    }
}

/// O pedaço escolhido depois de um dado novo: o do mesmo tópico, se ele continua com pedaço próprio; o "Outros", se era o
/// "Outros" e ele continua; senão, nenhum. O índice velho apontaria para outro tópico quando a ordem muda.
func pedacoQueSegue(_ escolhido: Int?, antes: [PedacoDoAnel], depois: [PedacoDoAnel]) -> Int? {
    guard let i = escolhido, antes.indices.contains(i) else { return nil }
    if antes[i].outros { return depois.firstIndex { $0.outros } }
    guard let id = antes[i].topicos.first?.id else { return nil }
    return depois.firstIndex { !$0.outros && $0.topicos.first?.id == id }
}

/// O que o VoiceOver ouve com dado novo e a tela à vista: o resumo novo do anel; sem gastos, a frase do vazio.
func avisoDoDadoNovo(_ gastos: [GastoDoTopico], topicos: [String: Topico]) -> String {
    gastos.isEmpty ? gastoVazioDosGraficos : resumoDoAnelNaTela(gastos, topicos: topicos)
}

/// O bloco "Gastos por tópico" de uma obra com gastos: o cabeçalho com quantos tópicos, o anel, a leitura do pedaço
/// escolhido (só na letra de acessibilidade), a lista, que abre a folha do tópico, e as parcelas a vencer em âmbar.
private struct BlocoDoAnel: View {
    let obra: Obra
    /// Os tópicos da obra, do maior para o menor (o `gastoPorTopico`).
    let gastos: [GastoDoTopico]
    let topicos: [String: Topico]
    @Binding var entrada: Date?
    @Binding var escolhido: Int?
    /// Abre a folha do tópico (o id), como a linha do Orçamento (`OrcamentoView.swift:105`).
    let abrir: (String) -> Void
    @Environment(\.paleta) private var paleta

    var body: some View {
        let pedacos = pedacosDoAnel(gastos)
        // O "Ver gastos ›" abre a folha do tópico do pedaço, como a linha da lista.
        let verGastos = { (pedaco: PedacoDoAnel) in if let topico = pedaco.topicos.first { abrir(topico.id) } }
        BlocoDeVidro {
            CabecalhoDosGraficos(titulo: "Gastos por tópico", contagem: contagemDeTopicos(gastos.count),
                                 identificador: "cabecalhoDoAnel")
            // Para o VoiceOver, um contêiner com o resumo no rótulo e um item por pedaço, e o "Ver gastos" ao alcance dele e
            // do Controle por Voz (spec `:392-394`).
            AnelParado(pedacos: pedacos, topicos: topicos, entrada: $entrada, escolhido: $escolhido, verGastos: verGastos)
                .accessibilityElement(children: .contain)
                .accessibilityLabel(resumoDoAnelNaTela(gastos, topicos: topicos))
                .accessibilityIdentifier("anelDosGraficos")
                // A caixa do anel 12 pt abaixo do cabeçalho (os 8 dele e os 4 do `.donut-caixa`, parte1.css:244): a placa,
                // 8 pt maior que a caixa, sobe 4 sobre o recuo de baixo do cabeçalho.
                .padding(.top, -4)
            LeituraDoAnel(pedacos: pedacos, topicos: topicos, escolhido: escolhido, verGastos: verGastos)
            // A lista, 6 pt abaixo da placa: a margem de 14 da caixa do anel do mockup (parte1.css:244), que passa 8 da caixa.
            ListaDoAnel(linhas: linhasDaListaDoAnel(gastos, pedacos: pedacos, topicos: topicos), escolhido: escolhido,
                        abrir: abrir)
                .padding(.top, 6)
            // As parcelas a vencer que o anel inclui, em âmbar, 12 pt abaixo da lista (parte1.js:349).
            if let frase = fraseAVencerDoAnel(obra, hoje: dataLocalISO(.now, fuso: .current)) {
                Text(frase)
                    .font(.footnote)
                    .foregroundStyle(paleta.cor(.alertaNoVidro))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("aVencerDoAnel")
                    .padding(.top, 12)
            }
        }
    }
}

/// A cápsula com o nome da obra embaixo do título (o `.subtit` do mockup, parte1.css:145-146): o vidro do conteúdo, que
/// abraça o nome, em subheadline no secundário do vidro, com o texto a 34 pt da borda; 28 pt de altura numa linha e o raio
/// dela (a pílula), e recuo de 10 e raio de 32 na letra de acessibilidade. O nome que quebra não perde o canto. Não é a
/// `CapsulaDeMetadados` da obra (o `.ob-meta`, com 10 e 12 de recuo em cima e embaixo): esta é mais baixa.
private struct CapsulaDaObra: View {
    let nome: String
    @Environment(\.paleta) private var paleta
    @Environment(\.vidro) private var vidro
    @Environment(\.dynamicTypeSize) private var letra

    var body: some View {
        let grande = letra.isAccessibilitySize
        Text(nome)
            .font(.subheadline)
            .foregroundStyle(paleta.cor(vidro.secundario))
            .fixedSize(horizontal: false, vertical: true)
            // 5, e não os 4 do CSS: a linha de 20 do `--sh` tem 1 pt de entrelinha em cima e embaixo, que o Text não tem (na
            // letra de acessibilidade, a linha de 58 é a da letra).
            .padding(.vertical, grande ? 10 : 5)
            .padding(.horizontal, Grade.recuo)
            .superficie(.conteudo, em: .rect(cornerRadius: grande ? 32 : 14))
            // Um elemento com o quadro da cápsula, e não só o do texto.
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("obraDaAnalise")
    }
}

/// O alto de um bloco dos Gráficos: o título e, à direita, a contagem, se houver ("14 tópicos", no bloco do anel com gastos;
/// o `.cab-bloco` do mockup, parte1.css:170-171); na letra de acessibilidade, a contagem embaixo do título (:331). Um
/// cabeçalho só para o VoiceOver.
struct CabecalhoDosGraficos: View {
    let titulo: String
    var contagem: String? = nil
    let identificador: String
    @Environment(\.paleta) private var paleta
    @Environment(\.vidro) private var vidro
    @Environment(\.dynamicTypeSize) private var letra

    var body: some View {
        let grande = letra.isAccessibilitySize
        let layout = grande ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 10))
        layout {
            Text(titulo)
                .font(.body.weight(.semibold))
                .foregroundStyle(paleta.cor(.texto))
                .frame(maxWidth: grande ? nil : .infinity, alignment: .leading)
            if let contagem {
                Text(contagem)
                    .font(.subheadline)
                    .foregroundStyle(paleta.cor(vidro.secundario))
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        .accessibilityIdentifier(identificador)
        .padding(.bottom, 8)
    }
}

/// Sem gastos (parte1.js:338-342; parte1.css:238-240 e :307): o bloco com o trilho vazio, de 200 pt, e embaixo a frase do
/// site e o convite do app, centrados. O trilho é o do anel (o texto a 14%), sem a placa, como no mockup: não há marca a ler.
private struct VazioDosGraficos: View {
    @Environment(\.paleta) private var paleta
    @Environment(\.vidro) private var vidro

    var body: some View {
        BlocoDeVidro {
            CabecalhoDosGraficos(titulo: "Gastos por tópico", identificador: "cabecalhoDoAnel")
            TrilhoDoAnel(furos: [])
                .fill(paleta.cor(.texto).opacity(0.14))
                .frame(width: 200, height: 200)
                .frame(maxWidth: .infinity)
                .padding(.top, 6)
                .padding(.bottom, 10)
                .accessibilityHidden(true)
            VStack(spacing: 2) {
                Text(gastoVazioDosGraficos)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(paleta.cor(.texto))
                Text(dicaDoVazioDosGraficos)
                    .font(.subheadline)
                    .foregroundStyle(paleta.cor(vidro.secundario))
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
            .padding(EdgeInsets(top: 14, leading: 4, bottom: 6, trailing: 4))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(gastoVazioDosGraficos + " " + dicaDoVazioDosGraficos)
            .accessibilityIdentifier("vazioDosGraficos")
        }
    }
}

#if DEBUG
/// O texto desenhado como é: por cima do `TextoApagado` da raiz (`Vidro.swift`), vale o renderer de dentro.
struct TextoInteiro: TextRenderer {
    func draw(layout: Text.Layout, in context: inout GraphicsContext) {
        for linha in layout { context.draw(linha) }
    }
}

/// Com `-custta.tituloNoLaudo YES`, o título dos Gráficos fica nos dois prints do laudo, o normal e o apagado. No Fosco, o
/// vidro da cápsula com o nome da obra, 4 pt abaixo dele, refrata as letras do título até dentro dela (iOS 27): com o título
/// apagado, o fundo das palavras da cápsula mudava. O título se mede nas cenas sem o argumento, as do Transparente, com o
/// mesmo fundo. Fica aqui, e não junto do `ApagaTexto`: peça de `Identidade/` levaria o PR ao portão `tudo`.
struct TituloNoLaudo: ViewModifier {
    private static let ativo = UserDefaults.standard.bool(forKey: "custta.tituloNoLaudo")

    func body(content: Content) -> some View {
        if Self.ativo { content.textRenderer(TextoInteiro()) } else { content }
    }
}
#endif

import SwiftUI
import CusttaNucleo

/* O Relatório da obra (etapa 4, PR 3a; mockup aprovado, parte 2, `telaRelatorio`): o título solto em mono, a cápsula com o nome
   da obra, a de metadados, com a regra da correção, o total da obra no sólido, um bloco por tópico, do maior bruto para o menor,
   que abre com os gastos dele, e o fim, com a venda e a margem. Sem gastos, o convite toma o lugar do total, dos tópicos e do fim.
   Os números e a ordem são os do `relatorioObra`. Só a abertura de Debug chega aqui (`CUSTTA_ABRIR=relatorio:<id>`): a porta
   entra no 3b. */

/// O Relatório de uma obra, empurrado sobre ela no caminho de Obras pelo `DestinoDaAnalise`, que o tira do caminho quando a obra
/// some.
///
/// Só ela faz as contas da obra, uma vez por dado novo: abrir e fechar um tópico só refaz a `ListaDoRelatorio`.
struct TelaDoRelatorio: View {
    let obraId: String
    @Environment(ModeloApp.self) private var modelo
    #if DEBUG
    @State private var estado = EstadoDoRelatorio(abertos: topicosAbertosDoTeste)
    #else
    @State private var estado = EstadoDoRelatorio()
    #endif

    var body: some View {
        let dados = modelo.sincronizador.estado
        if let obra = dados.obras.first(where: { $0.id == obraId }) {
            #if DEBUG
            let obra = obra.comTopicoGigante(topicoGiganteDoTeste())
            #endif
            let hoje = dataLocalISO(.now, fuso: .current), taxa = dados.config.taxaMensal
            let relatorio = relatorioObra(obra, hoje: hoje, taxa: taxa)
            ListaDoRelatorio(obra: obra, hoje: hoje, taxa: taxa, relatorio: relatorio,
                             topicos: topicosDoRelatorio(relatorio, de: obra, proprios: dados.config.topicosProprios),
                             fim: fimRelatorio(obra, hoje: hoje, taxa: taxa), estado: estado)
        }
    }
}

/// O Relatório numa List, uma peça por linha, como a obra: no iOS 26, a LazyVStack entrava em laço de layout ao arrastar na maior
/// letra (#99). O arranjo é o da `ObraView`, e a cena da sonda S1 vigia o laço e a parada na tela de verdade (RolagemDoRelatorio).
private struct ListaDoRelatorio: View {
    let obra: Obra
    let hoje: String
    let taxa: Double
    let relatorio: RelatorioDaObra
    let topicos: [TopicoDoRelatorio]
    let fim: FimDoRelatorio?
    let estado: EstadoDoRelatorio
    private static let convite = "convite"
    @Environment(Folhas.self) private var folhas
    @State private var barra = BarraDaObra()
    /// A lista entrega a busca à lupa da barra e à linha embaixo do título, e não lê nada dela.
    @State private var busca = BuscaDoRelatorio()
    @State private var lugar = LugarDaBusca()
    @AccessibilityFocusState private var focoNoConvite: Bool

    var body: some View {
        ScrollViewReader { leitor in
            lista.onChange(of: relatorio) { antes, depois in responder(antes, depois, leitor) }
        }
    }

    private func responder(_ antes: RelatorioDaObra, _ depois: RelatorioDaObra, _ leitor: ScrollViewProxy) {
        estado.podar(depois)
        if depois.grupos.isEmpty { busca.fechar() }
        let resposta = respostaAoDadoNovo(antes, depois, comFolha: folhas.aberta != nil)
        // Quando o último gasto sai, as linhas de cima voltam à altura estimada e a List corre até o alto: na maior letra, o convite
        // ficaria abaixo da dobra. Sem a âncora, ele pararia atrás da cápsula de abas; com ela, a List vai no máximo ao fim, que já
        // tem a folga. Aqui, e nunca numa Task: uma volta da fila depois, com o app ocupado, a lista fica no alto.
        if resposta.rolar { leitor.scrollTo(Self.convite, anchor: .top) }
        // O foco espera a lista chegar, como na lista da obra. Nesse meio segundo, a pessoa pode ter aberto o +.
        if resposta.focar {
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(500))
                if folhas.aberta == nil { focoNoConvite = true }
            }
        }
        if let resumo = resposta.falar { AccessibilityNotification.Announcement(resumo).post() }
    }

    private var lista: some View {
        List {
            Group {
                // O título, 4 pt abaixo da barra, e a cápsula da obra, 4 abaixo dele, numa linha só: o halo do título desce por
                // cima da linha de baixo, e aqui a cápsula fica sempre na frente dele. Até a de metadados, 16 pt.
                VStack(alignment: .leading, spacing: 4) {
                    TituloMono(texto: "Relatório", identificador: "tituloDoRelatorio")
                        #if DEBUG
                        .rolagemFixaDoRelatorio()
                        #endif
                    CapsulaDaObra(nome: obra.nome)
                }
                .padding(.vertical, 4)
                LinhaDaBusca(busca: busca, lugar: lugar) { MetadadosDoRelatorio(obra: obra, hoje: hoje, taxa: taxa) }
                Section {
                    if relatorio.grupos.isEmpty {
                        ConviteDoRelatorio(fase: obra.fase)
                            .accessibilityFocused($focoNoConvite)
                            .id(Self.convite)
                    } else {
                        TotalDoRelatorio(relatorio: relatorio, gastos: obra.gastos.count, ateAVenda: obra.venda != nil)
                        ForEach(topicos) { topico in
                            BlocoDoTopicoNoRelatorio(topico: topico, aberto: estado.abertos.contains(topico.id)) {
                                estado.alternar(topico.id)
                            }
                        }
                        if let fim { BlocoDoFimDoRelatorio(fim: fim) }
                    }
                }
                .listSectionSpacing(Grade.entreBlocos)
            }
            .linhaDaListaDaObra()
        }
        .listStyle(.plain)
        .listRowSpacing(Grade.entreBlocos)
        .environment(\.defaultMinListRowHeight, 0)
        .scrollContentBackground(.hidden)
        .contentMargins(.horizontal, Grade.externa, for: .scrollContent)
        .fimAcimaDaCapsula(ar: 48)
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .onScrollPhaseChange { _, fase in
            lugar.mudou(fase)
            if fase == .interacting { busca.abriu() }
        }
        .tituloPequenoAoRolar(barra)
        .background { LeitorDaLetra(barra: barra) }
        .pausaOFundoAoRolar()
        .bordaDeRolagem(abas: true)
        .containerBackground(.clear, for: .navigation)
        .navigationTitle("Relatório")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) { TituloDaBarraDaObra(barra: barra, nome: "Relatório", mono: true) }
            ToolbarItem(placement: .topBarTrailing) { IndicadorDeSincronizacao() }
                .sharedBackgroundVisibility(.hidden)
            if !relatorio.grupos.isEmpty {
                ToolbarItem(placement: .topBarTrailing) { LupaDaBarra(busca: busca, lugar: lugar) }
                    .sharedBackgroundVisibility(.hidden)
            }
        }
        // Com o argumento dos testes, o app conta no próprio log os laços de layout da List.
        #if DEBUG
        .onAppear { GuardaDoLaco.ligar() }
        #endif
    }
}

/// A cápsula de metadados, um elemento só para o VoiceOver: a fase, desde quando, e a regra da correção.
struct MetadadosDoRelatorio: View {
    let obra: Obra
    let hoje: String
    let taxa: Double

    var body: some View {
        CapsulaDeMetadados {
            EtiquetaDeFase(fase: obra.fase, grande: true)
            Text(textoDoInicio(obra, hoje: hoje))
            // A frase leva a cápsula até a largura dos blocos: o texto que quebra fica só com a da linha mais longa.
            Text(linhaCorrecao(obra, hoje: hoje, taxa: taxa))
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("metadadosDoRelatorio")
    }
}

/// Sem gastos, o convite no lugar do total, dos tópicos e do fim (parte2-relatorio-sem-gastos.html): um bloco sem cabeçalho e um
/// elemento só para o VoiceOver.
struct ConviteDoRelatorio: View {
    let fase: Fase

    var linhas: LinhasDoVazio { LinhasDoVazio(icone: "Icones/notas", dica: dicaDoVazioDoRelatorio(fase)) }

    var body: some View {
        BlocoDeVidro { linhas }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(linhas.voz)
            .accessibilityIdentifier("vazioDoRelatorio")
    }
}

/// O total da obra, o sólido da tela, um elemento só para o VoiceOver: o bruto e, embaixo, o corrigido e a correção, entre fios
/// na tinta do bloco (parte2.css:36-40).
private struct TotalDoRelatorio: View {
    let relatorio: RelatorioDaObra
    let gastos: Int
    let ateAVenda: Bool
    @Environment(\.paleta) private var paleta

    var body: some View {
        let linhas = linhasDoTotal(bruto: relatorio.totalBruto, corrigido: relatorio.totalCorrigido, ateAVenda: ateAVenda)
        BlocoSolido {
            CabecalhoDoBloco(rotulo: "Total da obra") { EtiquetaDoSolido(texto: contagemDeGastos(gastos)) }
            // Do número ao fio, a distância medida no quadro aprovado: no CSS, a caixa da linha do número é mais alta que ela.
            ValorEmDinheiro(moeda(relatorio.totalBruto), mono: .principal)
                .padding(.bottom, 18)
            ForEach(Array(linhas.enumerated()), id: \.offset) { i, linha in
                paleta.cor(.tintaSobreDestaque).opacity(i == 0 ? 0.18 : 0.12).frame(height: 1)
                LinhaDeValorNoRelatorio(linha: linha)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("totalDoRelatorio")
    }
}

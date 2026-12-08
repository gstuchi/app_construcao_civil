import SwiftUI
import CusttaNucleo

/* A costura das telas da análise (etapa 4) com o resto do app: elas moram nesta pasta e chegam ao app só por aqui (spec da
   etapa 4, "Telas"). Gráficos e Relatório são empurrados no caminho de Obras, sobre a obra, como a tela Orçamento
   (`RotaDeObras.analise`), e o + da cápsula lança gasto nessa obra (confirmação 6). Ainda não há porta: até o PR que completa
   cada destino (a barra empilhada da obra no 2b, a fileira de portas no 3b), só a abertura de Debug chega a elas
   (`CUSTTA_ABRIR=graficos:<id>` e `relatorio:<id>`, no PrincipalView), e cada uma é uma tela provisória, que a de verdade
   troca no `DestinoDaAnalise` (os Gráficos no 2a, o Relatório no 3a). O "Vale a pena?" não passa por aqui: é uma aba, que
   chega no 4a com a cápsula de três abas. */

/// Uma tela da análise de uma obra, empurrada no caminho de Obras.
enum TelaDaAnalise: Hashable, Sendable {
    case graficos(String)
    case relatorio(String)

    /// A obra da tela: o + da cápsula lança gasto nela, como na tela Orçamento.
    var obraId: String {
        switch self {
        case .graficos(let id), .relatorio(let id): return id
        }
    }

    /// O título da barra.
    var titulo: String {
        switch self {
        case .graficos: return "Gráficos"
        case .relatorio: return "Relatório"
        }
    }
}

/// Para onde cada tela da análise leva no caminho de Obras: a única peça que as telas de verdade trocam fora delas.
struct DestinoDaAnalise: View {
    let tela: TelaDaAnalise
    @Binding var caminho: [RotaDeObras]

    var body: some View {
        TelaProvisoriaDaAnalise(tela: tela)
            // Saiu do caminho (voltou, ou a obra sumiu): o próximo empurrão roda a entrada de novo.
            .onDisappear { if !caminho.contains(.analise(tela)) { EntradasDaAnalise.rodadas.remove(tela) } }
    }
}

/// As telas da análise que já rodaram a entrada do anel e continuam no caminho. Só a aba escolhida fica montada
/// (PrincipalView): voltar de outra aba recria a tela, sem empurrão, e o `@State` dela não lembra a entrada. Vive enquanto o
/// app está aberto; a tela sai daqui quando sai do caminho.
@MainActor enum EntradasDaAnalise {
    static var rodadas: Set<TelaDaAnalise> = []
}

/// A tela provisória, só pela abertura de Debug: o título na barra e o nome da obra; nos Gráficos de uma obra com gastos, o
/// bloco "Gastos por tópico" com o anel parado (2a, tarefa 3) e a lista (tarefa 6), até a tela de verdade trocar esta no
/// `DestinoDaAnalise` (tarefa 7). O anel é um contêiner, com o meio e o "Ver gastos" ao alcance do VoiceOver; a lista de
/// itens dele chega na tarefa 7.
///
/// A entrada do anel (tarefa 4) começa quando a tela é empurrada, na 1ª vez que ela aparece, se o anel já está nela; não
/// roda ao voltar da folha, de outra aba (`EntradasDaAnalise`) nem com dado novo (spec :382). Por isso a tela guarda o
/// instante, e não o anel.
struct TelaProvisoriaDaAnalise: View {
    let tela: TelaDaAnalise
    @Environment(ModeloApp.self) private var modelo
    @Environment(\.paleta) private var paleta
    @Environment(\.opcoes) private var opcoes
    @Environment(Folhas.self) private var folhas
    @State private var entradaDoAnel: Date?
    /// O pedaço do anel escolhido pelo toque (tarefa 5): mora na tela, como o mês escolhido (spec `:235`), e zera ao sair.
    @State private var pedacoEscolhido: Int?

    /// A obra, os tópicos dela do maior para o menor e os pedaços do anel, nos Gráficos de uma obra com gastos; nil sem anel.
    private var anelDaTela: (obra: Obra, gastos: [GastoDoTopico], pedacos: [PedacoDoAnel])? {
        guard case .graficos = tela, let obra = modelo.sincronizador.estado.obras.first(where: { $0.id == tela.obraId }),
              !obra.gastos.isEmpty else { return nil }
        let gastos = gastoPorTopico(obra)
        return (obra, gastos, pedacosDoAnel(gastos))
    }

    var body: some View {
        let obra = modelo.sincronizador.estado.obras.first { $0.id == tela.obraId }
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(obra?.nome ?? "")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(paleta.cor(.texto))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .accessibilityIdentifier("obraDaAnalise")
                if let anel = anelDaTela {
                    let pedacos = anel.pedacos, topicos = mapaDeTopicos(modelo.sincronizador.estado.config.topicosProprios)
                    // O "Ver gastos ›" abre a folha do tópico do pedaço, como a linha do Orçamento (OrcamentoView.swift:105).
                    let verGastos = { (pedaco: PedacoDoAnel) in
                        if let topico = pedaco.topicos.first { folhas.aberta = .topico(obraId: tela.obraId, topicoId: topico.id) }
                    }
                    BlocoDeVidro {
                        Text("Gastos por tópico").font(.body.weight(.semibold)).foregroundStyle(paleta.cor(.texto))
                            .padding(.bottom, 8)
                        // O contêiner deixa o "Ver gastos" ao alcance do VoiceOver e do Controle por Voz (spec `:394`); a
                        // lista de itens do anel vem na tarefa 7.
                        AnelParado(pedacos: pedacos, topicos: topicos, entrada: $entradaDoAnel, escolhido: $pedacoEscolhido,
                                   verGastos: verGastos)
                            .accessibilityElement(children: .contain)
                            .accessibilityLabel("Gastos por tópico")
                            .accessibilityIdentifier("anelDosGraficos")
                        LeituraDoAnel(pedacos: pedacos, topicos: topicos, escolhido: pedacoEscolhido, verGastos: verGastos)
                        // A lista, 6 pt abaixo da placa: a margem de 14 da caixa do anel do mockup (parte1.css:244), que passa
                        // 8 da caixa. A linha abre a folha do tópico (tarefa 6).
                        ListaDoAnel(linhas: linhasDaListaDoAnel(anel.gastos, pedacos: pedacos, topicos: topicos),
                                    escolhido: pedacoEscolhido) { folhas.aberta = .topico(obraId: tela.obraId, topicoId: $0) }
                            .padding(.top, 6)
                        // As parcelas a vencer que o anel inclui, em âmbar, 12 pt abaixo da lista (parte1.js:349).
                        if let frase = fraseAVencerDoAnel(anel.obra, hoje: dataLocalISO(.now, fuso: .current)) {
                            Text(frase)
                                .font(.footnote)
                                .foregroundStyle(paleta.cor(.alertaNoVidro))
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.top, 12)
                        }
                    }
                    .padding(.horizontal, 16)
                }
            }
        }
        .containerBackground(.clear, for: .navigation)
        .navigationTitle(tela.titulo)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            guard EntradasDaAnalise.rodadas.insert(tela).inserted else { return }
            if opcoes.animaFundo, anelDaTela != nil { entradaDoAnel = .now }
        }
    }
}

#if DEBUG
extension TelaDaAnalise {
    /// A tela do gancho de abertura dos testes de tela, do laudo e da conferência visual: `graficos:<id>` ou `relatorio:<id>`;
    /// nil para as outras aberturas (`obra:`, `orcamento:`, `afazeres:`) e sem o id.
    init?(gancho: String) {
        let partes = gancho.split(separator: ":", maxSplits: 1).map(String.init)
        guard partes.count == 2, !partes[1].isEmpty else { return nil }
        switch partes[0] {
        case "graficos": self = .graficos(partes[1])
        case "relatorio": self = .relatorio(partes[1])
        default: return nil
        }
    }
}
#endif

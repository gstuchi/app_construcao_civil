import SwiftUI
import CusttaNucleo

/* O app por dentro: as abas (Obras, "Vale a pena?" e Ajustes) com a cápsula de abas
   própria, e a barra de cada tela com a sincronização e o sair do topo, em vidro, como no site. Sair pede
   confirmação pelo alerta do sistema (decisão do Giovani). Só a aba escolhida fica montada: o TabView do
   sistema pinta um fundo opaco por trás das abas no iOS 26 (esconderia a aurora), e uma aba só escondida
   continuaria na árvore do VoiceOver pela barra de navegação. Por isso o caminho dentro de Obras mora aqui:
   quem vai a Ajustes e volta encontra a obra que tinha aberto. */
struct PrincipalView: View {
    @State private var aba = PrincipalView.abaInicial
    @State private var caminhoDeObras = PrincipalView.caminhoInicial
    /// Os campos do "Vale a pena?": moram aqui, e não na tela da aba, que sai da árvore quando a pessoa troca de aba. Assim
    /// duram enquanto o app está aberto (spec da etapa 4, "Dados e estado").
    @State private var simulador = PrincipalView.simuladorInicial
    /// As teclas do preço do "Vale a pena?" estão abertas, e a cápsula de abas sai (mockup da etapa 4, `sim-teclado`).
    @State private var teclasDoPreco = false
    @State private var folhas = Folhas()
    /// O + da lista avisou em vez de abrir "Nova obra": o teto de obras ou os dados ainda não vistos.
    @State private var avisoDoMais: AvisoDoMais?
    /// Do topo da cápsula de abas à borda de baixo da tela, medida (a cápsula e os 22 até a borda).
    @State private var alturaDaCapsula: CGFloat = 0
    @Environment(ModeloApp.self) private var modelo
    @Environment(\.opcoes) private var opcoes
    @Environment(\.paleta) private var paleta

    var body: some View {
        Group {
            switch aba {
            case .obras: ObrasView(caminho: $caminhoDeObras)
            case .valeAPena: ValeAPenaView(campos: $simulador, teclasAbertas: $teclasDoPreco)
            case .ajustes: AjustesView()
            }
        }
        .environment(folhas)
        // As listas das abas terminam acima da cápsula por esta medida (fimAcimaDaCapsula): a altura da barra não chega
        // à rolagem de dentro do NavigationStack pela área segura.
        .environment(\.alturaDaCapsula, alturaDaCapsula)
        // Barra própria: o que rola por baixo dela passa pela borda suave de cada tela (BordaDeRolagem).
        .safeAreaBar(edge: .bottom, spacing: 0) {
            // As teclas do preço tomam o lugar da cápsula; elas são da tela da aba, que as põe na área segura da rolagem.
            if !(aba == .valeAPena && teclasDoPreco) {
                CapsulaDeAbas(escolhida: $aba, mais: acaoDoMais)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { alturaDaCapsula = $0 }
            }
        }
        // Fora do "Vale a pena?" não há teclas do preço: quem volta a ela encontra a cápsula.
        .onChange(of: aba) { teclasDoPreco = false }
        .sheet(item: $folhas.aberta, onDismiss: folhas.fechou) { qual in
            Group {
                switch qual {
                case .novoGasto(let obraId): FolhaDoGasto(obraId: obraId, gastoId: nil)
                case .editarGasto(let obraId, let gastoId): FolhaDoGasto(obraId: obraId, gastoId: gastoId)
                case .gastoDeVendida(let vendidaId):
                    // Vem marcada a primeira aberta da lista de obras (a que começou mais recente), não a primeira do
                    // documento, como no site (em geral a mais antiga).
                    if let destino = obrasAbertas(modelo.sincronizador.estado.obras).first {
                        FolhaDoGasto(obraId: destino.id, gastoId: nil, vendida: vendidaId)
                    } else {
                        Color.clear.onAppear { folhas.fechar() }
                    }
                case .novaObra: FolhaDaObra(obraId: nil)
                case .editarObra(let obraId): FolhaDaObra(obraId: obraId)
                case .venda(let obraId): FolhaDaVenda(obraId: obraId)
                case .orcamento(let obraId): FolhaDoOrcamento(obraId: obraId)
                case .aPagar(let obraId): FolhaDoAPagar(obraId: obraId)
                case .topico(let obraId, let topicoId): FolhaDoTopico(obraId: obraId, topicoId: topicoId)
                }
            }
            .environment(folhas)
        }
        // Com a folha aberta o fundo para: ela cobre quase tudo, e cada quadro da aurora refaria o desfoque dela.
        .pausaOFundo(enquanto: folhas.aberta != nil)
        .onChange(of: folhas.navegacao) { _, pedido in if let pedido { navegar(pedido.navegacao) } }
        .modifier(AvisosDoPrincipal(avisoDoMais: $avisoDoMais, folhaAberta: folhas.aberta != nil))
        #if DEBUG
        .task { await abrirFolhaDoGancho() }
        .task { await empurrarDoGancho() }
        // Teste de tela: quantas pontes de fechamento estão vivas (abrir e fechar a folha não pode deixar nenhuma).
        .overlay(alignment: .topLeading) {
            if UserDefaults.standard.bool(forKey: "custta.contarPontes") {
                TimelineView(.periodic(from: .now, by: 0.5)) { _ in
                    Text("pontes \(ControladorDaPonte.vivas)").font(.caption2).accessibilityIdentifier("pontesVivas")
                }
            }
        }
        #endif
        // A cápsula se mede da borda da tela, como a barra de abas do sistema, e não acompanha o teclado: ao
        // entrar com ele aberto, o teclado da entrada ainda está fechando quando esta tela aparece, e a barra
        // nascia em cima dele, no meio da tela, e saltava. Nas telas das abas, o teclado do sistema só aparece na busca da
        // obra; o preço do "Vale a pena?" usa as teclas do app, e não ele.
        .ignoresSafeArea(edges: .bottom)
    }
}

extension PrincipalView {
    /// O + da cápsula, como o do site: na lista, "Nova obra"; dentro de uma obra (e no orçamento e nos afazeres dela), lança
    /// gasto nela. Obra vendida não recebe gasto novo: o + abre a folha do gasto com a linha "Obra", para escolher entre as
    /// abertas; sem nenhuma aberta, cria obra. No "Vale a pena?" e em Ajustes, some.
    private var acaoDoMais: AcaoDoMais? {
        guard aba == .obras else { return nil }
        let obras = modelo.sincronizador.estado.obras
        guard let id = caminhoDeObras.last?.obraId else { return AcaoDoMais(rotulo: "Nova obra", acao: pedirNovaObra) }
        guard let obra = obras.first(where: { $0.id == id }) else { return nil }
        if obra.fase != .vendida { return AcaoDoMais(rotulo: "Lançar gasto") { folhas.aberta = .novoGasto(obraId: id) } }
        if obrasAbertas(obras).isEmpty { return AcaoDoMais(rotulo: "Nova obra", acao: pedirNovaObra) }
        return AcaoDoMais(rotulo: "Lançar gasto") { folhas.aberta = .gastoDeVendida(vendidaId: id) }
    }

    /// "Nova obra" avisa antes de abrir: sem os dados vistos, o "Carregando suas obras" do site; com o teto cheio, o
    /// "Limite de 300 obras" (a obra a mais faria toda gravação seguinte ser recusada).
    private func pedirNovaObra() {
        let sinc = modelo.sincronizador
        if !sinc.dadosCarregados { avisoDoMais = .naoCarregado(modelo.mensagemDeNaoCarregado); return }
        if let aviso = avisoLimiteDeObras(sinc.estado.obras.count) { avisoDoMais = .limite(aviso); return }
        folhas.aberta = .novaObra
    }

    /// O que uma folha pediu para Obras depois de gravar.
    private func navegar(_ n: Folhas.Navegacao) {
        switch n {
        case .entrar(let id):
            aba = .obras
            caminhoDeObras = [.obra(id)]
        case .trocar(let id):
            var semAnimacao = Transaction()
            semAnimacao.disablesAnimations = true
            withTransaction(semAnimacao) { caminhoDeObras = [.obra(id)] }
        case .sairDoOrcamento(let id):
            caminhoDeObras.removeAll { $0 == .orcamento(id) }
        case .apagar(let id):
            caminhoDeObras.removeAll()
            // Depois do voltar do sistema, a linha sai da lista com a animação do apagar gasto.
            Task { @MainActor in
                #if DEBUG
                await esperarOAvisoDoTesteParaApagarObra()
                #endif
                try? await Task.sleep(for: .milliseconds(opcoes.reduzirMovimento ? 100 : 500))
                let resultado = withAnimation(opcoes.reduzirMovimento ? nil : .snappy(duration: 0.35)) {
                    modelo.gravar { $0.apagandoObra(id) }
                }
                if resultado == .naoCarregado { avisoDoMais = .naoCarregado(modelo.mensagemDeNaoCarregado) }
            }
        }
    }

    #if DEBUG
    /// Testes de tela, laudo e conferência visual: `CUSTTA_FOLHA` abre uma folha quando os dados chegam (`novaObra`,
    /// `editarObra:<id>`, `venda:<id>`, `gastoDeVendida:<id>`, `novoGasto:<id>`, `orcamento:<id>`, `aPagar:<id>`,
    /// `topico:<obra>:<tópico>`). Sem ele, com `CUSTTA_ABRIR=obra:<id>`,
    /// `-custta.folha <passo>` abre a folha do gasto novo já no passo (valor, detalhes, cartao, topicos, repetido) e
    /// `-custta.folha editar:<gasto>`, a edição.
    private func abrirFolhaDoGancho() async {
        let pedido = ProcessInfo.processInfo.environment["CUSTTA_FOLHA"]
        let passo = UserDefaults.standard.string(forKey: "custta.folha")
        guard pedido != nil || passo != nil else { return }
        for _ in 0..<50 where !modelo.sincronizador.dadosCarregados { try? await Task.sleep(for: .milliseconds(100)) }
        try? await Task.sleep(for: .milliseconds(300))
        if let pedido {
            let partes = pedido.split(separator: ":", maxSplits: 1).map(String.init)
            let id = partes.count > 1 ? partes[1] : ""
            switch partes[0] {
            case "novaObra": folhas.aberta = .novaObra
            case "editarObra": folhas.aberta = .editarObra(obraId: id)
            case "venda": folhas.aberta = .venda(obraId: id)
            case "gastoDeVendida": folhas.aberta = .gastoDeVendida(vendidaId: id)
            case "novoGasto": folhas.aberta = .novoGasto(obraId: id)
            case "orcamento": folhas.aberta = .orcamento(obraId: id)
            case "aPagar": folhas.aberta = .aPagar(obraId: id)
            case "topico":
                // topico:<obra>:<tópico>: o segundo corte separa a obra do tópico.
                let ids = id.split(separator: ":", maxSplits: 1).map(String.init)
                if ids.count == 2 { folhas.aberta = .topico(obraId: ids[0], topicoId: ids[1]) }
            default: break
            }
        } else if let passo, let obraId = caminhoDeObras.last?.obraId {
            folhas.aberta = passo.hasPrefix("editar:") ? .editarGasto(obraId: obraId, gastoId: String(passo.dropFirst(7)))
                                                       : .novoGasto(obraId: obraId)
        }
    }

    /// `CUSTTA_ABRIR=afazeres:<id>`, `graficos:<id>` e `relatorio:<id>`: a obra abre pelo caminho inicial, e a tela é empurrada
    /// sobre ela quando os dados chegam, como num toque na linha ou na porta. Empurrados junto com a obra na abertura, o título
    /// grande "Afazeres" nascia recolhido.
    private func empurrarDoGancho() async {
        guard let rota = Self.empurradaDoGancho else { return }
        for _ in 0..<50 {
            guard !modelo.sincronizador.dadosCarregados else { break }
            try? await Task.sleep(for: .milliseconds(100))
        }
        try? await Task.sleep(for: .milliseconds(300))
        caminhoDeObras.append(rota)
    }

    /// A tela que o `CUSTTA_ABRIR` empurra sobre a obra: os afazeres ou uma tela da análise (o leitor mora em Custta/Analise).
    private static var empurradaDoGancho: RotaDeObras? {
        guard let abrir = ProcessInfo.processInfo.environment["CUSTTA_ABRIR"] else { return nil }
        if abrir.hasPrefix("afazeres:") { return .afazeres(String(abrir.dropFirst(9))) }
        return TelaDaAnalise(gancho: abrir).map { .analise($0) }
    }
    #endif

    /// Os campos com que o "Vale a pena?" abre: os do núcleo, com os meses em 0. Em Debug, `-custta.simMeses <n>` já abre
    /// com os meses andados, para o teste de tela chegar ao limite de 120 sem 120 toques, e `-custta.simPreco <reais>`, com
    /// o preço digitado, para o laudo fotografar a venda abaixo do banco sem tocar nas teclas.
    static var simuladorInicial: CamposDoSimulador {
        var campos = CamposDoSimulador()
        #if DEBUG
        campos.andarMeses(UserDefaults.standard.integer(forKey: "custta.simMeses"))
        let preco = UserDefaults.standard.double(forKey: "custta.simPreco")
        if preco > 0 { campos.precoDigitado = preco }
        #endif
        return campos
    }

    /// A aba em que o app abre: Obras. Em Debug, `CUSTTA_ABRIR=aba:<nome>` abre noutra (`aba:ajustes`), para os testes de
    /// tela, o laudo de leitura e a conferência visual chegarem a uma aba sem tocar na cápsula.
    static var abaInicial: Aba {
        #if DEBUG
        return aba(doGancho: ProcessInfo.processInfo.environment["CUSTTA_ABRIR"])
        #else
        return .obras
        #endif
    }

    #if DEBUG
    /// A aba do gancho de abertura: `aba:<nome>`; com qualquer outro gancho, ou sem ele, Obras.
    static func aba(doGancho abrir: String?) -> Aba {
        guard let abrir, abrir.hasPrefix("aba:") else { return .obras }
        return Aba(rawValue: String(abrir.dropFirst(4))) ?? .obras
    }
    #endif

    /// O caminho com que Obras abre: vazio; em Debug, `CUSTTA_ABRIR=obra:<id>` abre a obra direto,
    /// `CUSTTA_ABRIR=orcamento:<id>`, a tela Orçamento dela (testes de tela, laudo de leitura e conferência visual), e
    /// `afazeres:<id>`, `graficos:<id>` e `relatorio:<id>`, a obra, com a tela empurrada depois.
    static var caminhoInicial: [RotaDeObras] {
        #if DEBUG
        if let abrir = ProcessInfo.processInfo.environment["CUSTTA_ABRIR"] {
            if abrir.hasPrefix("obra:") { return [.obra(String(abrir.dropFirst(5)))] }
            if let empurrada = empurradaDoGancho { return [.obra(empurrada.obraId)] }
        }
        if let abrir = ProcessInfo.processInfo.environment["CUSTTA_ABRIR"], abrir.hasPrefix("orcamento:") {
            let id = String(abrir.dropFirst(10))
            return [.obra(id), .orcamento(id)]
        }
        #endif
        return []
    }
}

/// O aviso do + da lista no lugar de "Nova obra", e o do apagar obra que não gravou (ele grava em Obras, depois de a
/// folha descer).
enum AvisoDoMais: Equatable {
    case limite(AvisoDeLimite)
    case naoCarregado(String)

    var titulo: String {
        switch self {
        case .limite(let a): return a.titulo
        case .naoCarregado(let texto): return texto
        }
    }

    var mensagem: String? {
        switch self {
        case .limite(let a): return a.texto
        case .naoCarregado: return nil
        }
    }
}

/// Os alertas do app por cima das abas: o aviso do + e o "Não salvou" (uma vez por erro, com "Tentar de novo"). Cada um
/// num fundo vazio, com os botões na cor do texto, como o "Sair da conta?". Os dois esperam a folha aberta descer: no iOS
/// 27 o alerta da raiz derruba a folha, e o aviso do apagar obra chega meio segundo depois de voltar à lista, quando o +
/// já pode ter aberto "Nova obra".
private struct AvisosDoPrincipal: ViewModifier {
    @Binding var avisoDoMais: AvisoDoMais?
    let folhaAberta: Bool
    @Environment(ModeloApp.self) private var modelo
    @Environment(\.paleta) private var paleta

    func body(content: Content) -> some View {
        let gravacao = modelo.alertaDeGravacao
        content
            .background {
                Color.clear
                    .alert(avisoDoMais?.titulo ?? "", isPresented: Binding(get: { avisoDoMais != nil && !folhaAberta },
                                                                          set: { if !$0 { avisoDoMais = nil } })) {
                        Button("OK", role: .cancel) {}
                    } message: {
                        if let m = avisoDoMais?.mensagem { Text(m) }
                    }
                    .tint(paleta.cor(.texto))
            }
            .alertaDeNaoSalvou(quando: !folhaAberta)
            .pausaOFundo(enquanto: !folhaAberta && (avisoDoMais != nil || gravacao != nil))
    }
}

extension View {
    /// O "Não salvou" (uma vez por erro, com "Tentar de novo"), quando `mostrar` deixa: na raiz, só com a folha fechada;
    /// numa folha de origem, que não desce no "Salvar", dentro dela e sem outro alerta à vista.
    func alertaDeNaoSalvou(quando mostrar: Bool) -> some View { modifier(AlertaDeNaoSalvou(mostrar: mostrar)) }
}

/// O alerta do "Não salvou" num fundo vazio, com os botões na cor do texto, como o "Sair da conta?".
private struct AlertaDeNaoSalvou: ViewModifier {
    let mostrar: Bool
    @Environment(ModeloApp.self) private var modelo
    @Environment(\.paleta) private var paleta

    func body(content: Content) -> some View {
        let gravacao = modelo.alertaDeGravacao
        content
            .background {
                Color.clear
                    .alert(gravacao?.titulo ?? "", isPresented: Binding(get: { gravacao != nil && mostrar },
                                                                         set: { if !$0 { modelo.fecharAlertaDeGravacao() } })) {
                        Button("OK", role: .cancel) {}
                        Button("Tentar de novo") { modelo.tentarDeNovo() }
                    } message: {
                        Text(gravacao?.mensagem ?? "")
                    }
                    .tint(paleta.cor(.texto))
            }
    }
}

/// Sincronização e sair, no canto da barra de Obras e de Ajustes.
struct BarraDoApp: ToolbarContent {
    @Binding var confirmarSaida: Bool

    var body: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) { IndicadorDeSincronizacao() }
            .sharedBackgroundVisibility(.hidden)
        ToolbarItem(placement: .topBarTrailing) { BotaoSairDoTopo(confirmar: $confirmarSaida) }
            .sharedBackgroundVisibility(.hidden)
    }
}

/// O indicador de sincronização do site: some em dia; tocar no erro tenta de novo. Nos erros, o rótulo
/// fica na cor do texto e só o ponto em vermelho (no site o vermelho não fechava o contraste).
struct IndicadorDeSincronizacao: View {
    @Environment(ModeloApp.self) private var modelo
    @Environment(\.paleta) private var paleta

    var body: some View {
        if let i = indicador(modelo.sincronizador.estadoSinc) {
            Button {
                if i.erro { modelo.tentarDeNovo() }
            } label: {
                HStack(spacing: 7) {
                    if i.girando { ProgressView().controlSize(.mini) }
                    else { Circle().fill(paleta.cor(i.erro ? .erroNoVidro : .texto)).frame(width: 8, height: 8).opacity(i.erro ? 1 : 0.75) }
                    // Na barra da obra, ao lado do lápis, a barra oferecia uns 2 pt a menos do que o rótulo pede e cortava
                    // "Sem conex…": o rótulo fica na largura dele.
                    Text(i.rotulo).font(.footnote.weight(.semibold)).lineLimit(1).fixedSize()
                }
                .foregroundStyle(paleta.cor(.texto))
                .padding(.horizontal, 14)
                .frame(minHeight: 44)
                .superficie(.navegacao, em: .capsule)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(i.rotulo)
            .accessibilityHint(i.dica)
            .accessibilityIdentifier("indicadorSincronizacao")
        }
    }
}

/// O sair do topo, mantido como no site: círculo de vidro com o ícone de saída, na cor do texto nos dois
/// temas (decisão do Giovani em 09/10: na cor da marca, no claro, caía para 2,5:1 quando o "Já confirmei"
/// passava por baixo).
struct BotaoSairDoTopo: View {
    @Binding var confirmar: Bool
    @Environment(\.paleta) private var paleta

    var body: some View {
        Button { confirmar = true } label: {
            Image(decorative: "Icones/sair")
                .resizable()
                .frame(width: 22, height: 22)
                .foregroundStyle(paleta.cor(.texto))
                .frame(width: 44, height: 44)
                .superficie(.navegacao, em: .circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Sair da conta")
        .accessibilityIdentifier("sairTopo")
    }
}

extension View {
    /// "Sair da conta?" pelo alerta do sistema; sem rede (ou se não der), explica num segundo alerta.
    func confirmaSaida(_ confirmar: Binding<Bool>) -> some View { modifier(ConfirmacaoDeSaida(confirmar: confirmar)) }
}

private struct ConfirmacaoDeSaida: ViewModifier {
    @Binding var confirmar: Bool
    @Environment(ModeloApp.self) private var modelo
    @State private var erro: String?
    @Environment(\.paleta) private var paleta

    func body(content: Content) -> some View {
        content
            // Os alertas ficam num fundo vazio para o tint valer só neles: os botões na cor do texto, como no mockup
            // v3 (na cápsula do alerta, a Marca fica em 2,5:1 e o LinkNoVidro, em 4,46:1 no escuro azul). O "Sair"
            // destrutivo fica no vermelho do sistema, que não segue o tint: o padrão da Apple (decisão de 11/10).
            .background {
                Color.clear
                    .alert("Sair da conta?", isPresented: $confirmar) {
                        Button("Cancelar", role: .cancel) {}
                        Button("Sair", role: .destructive) {
                            Task { erro = await modelo.sair() }
                        }
                    }
                    .alert(erro ?? "", isPresented: Binding(get: { erro != nil }, set: { if !$0 { erro = nil } })) {
                        Button("OK", role: .cancel) {}
                    }
                    .tint(paleta.cor(.texto))
            }
            .pausaOFundo(enquanto: confirmar || erro != nil)
    }
}

extension EnvironmentValues {
    /// Do topo da cápsula de abas à borda de baixo da tela (medida no PrincipalView); 0 fora das abas.
    @Entry var alturaDaCapsula: CGFloat = 0
}

/// O fim da lista `ar` pt acima da cápsula de abas: a margem de baixo do conteúdo é a altura da cápsula mais o ar, menos o
/// que a rolagem já desconta sozinha, que é a área segura de baixo da janela (o indicador de início; 0 no SE). A da janela não
/// inclui o teclado e vale igual para a List e a ScrollView; é relida quando a rolagem muda, e só muda a margem se mudar.
private struct FimAcimaDaCapsula: ViewModifier {
    let ar: CGFloat
    @Environment(\.alturaDaCapsula) private var capsula
    @State private var inferior: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .contentMargins(.bottom, max(0, capsula + ar - inferior), for: .scrollContent)
            .onScrollGeometryChange(for: CGFloat.self) { $0.contentInsets.bottom + $0.containerSize.height } action: { _, _ in
                let agora = Self.inferiorDaJanela
                if agora != inferior { inferior = agora }
            }
    }

    @MainActor static var inferiorDaJanela: CGFloat {
        let janelas = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows)
        return (janelas.first(where: \.isKeyWindow) ?? janelas.first)?.safeAreaInsets.bottom ?? 0
    }
}

extension EnvironmentValues {
    /// O espaço do fim da pilha acima da cápsula, que o `fimDaPilhaAcimaDaCapsula` da rolagem mede; 0 fora dela.
    @Entry var espacoDoFimDaPilha: CGFloat = 0
}

/// O fim da pilha `ar` pt acima da cápsula de abas, com a conta e a releitura do `FimAcimaDaCapsula`, como espaço no fim do
/// conteúdo, e não como margem da rolagem: vai na ScrollView, e a pilha de dentro põe o espaço com o `espacoDoFimDaPilha()`.
/// Na tela Orçamento por tópico, no iOS 26.5 e na maior letra, a margem de rolagem sob a LazyVStack com um filho alto (o
/// cartão dos tópicos) devolvia a lista ao topo perto do fim, e o cartão do fora do orçamento nunca chegava à tela (#139).
/// Com o espaço dentro da pilha, como antes do #131, a lista para no fim.
private struct FimDaPilhaAcimaDaCapsula: ViewModifier {
    let ar: CGFloat
    @Environment(\.alturaDaCapsula) private var capsula
    @State private var inferior: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .environment(\.espacoDoFimDaPilha, max(0, capsula + ar - inferior))
            .onScrollGeometryChange(for: CGFloat.self) { $0.contentInsets.bottom + $0.containerSize.height } action: { _, _ in
                let agora = FimAcimaDaCapsula.inferiorDaJanela
                if agora != inferior { inferior = agora }
            }
    }
}

/// O espaço do fim que o `fimDaPilhaAcimaDaCapsula` da rolagem mede, posto no fim da pilha.
private struct EspacoDoFimDaPilha: ViewModifier {
    @Environment(\.espacoDoFimDaPilha) private var espaco

    func body(content: Content) -> some View { content.padding(.bottom, espaco) }
}

extension View {
    /// O fim da lista acima da cápsula de abas, com `ar` pt entre a última linha e a cápsula.
    func fimAcimaDaCapsula(ar: CGFloat) -> some View { modifier(FimAcimaDaCapsula(ar: ar)) }

    /// O mesmo fim, como espaço no fim da pilha de dentro da ScrollView: vai na ScrollView, com o `espacoDoFimDaPilha()` na
    /// pilha (ver `FimDaPilhaAcimaDaCapsula`).
    func fimDaPilhaAcimaDaCapsula(ar: CGFloat) -> some View { modifier(FimDaPilhaAcimaDaCapsula(ar: ar)) }

    /// O espaço do fim da pilha, medido pelo `fimDaPilhaAcimaDaCapsula` da ScrollView de fora.
    func espacoDoFimDaPilha() -> some View { modifier(EspacoDoFimDaPilha()) }
}

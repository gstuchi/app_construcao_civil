import Testing
import SwiftUI
@testable import Custta

/* O filtro numa List de verdade, com a linha da busca e os blocos de tópico da tela (etapa 4, PR 3a2): o campo volta ao lugar com o foco, e
   nenhum tópico aberto fica à vista sem os gastos, venha a pessoa de onde vier. */
@MainActor
struct ListaComABuscaTests {
    /// 24 tópicos com 12 gastos cada: "Material 0" a "Material 10" e um "Frete".
    private static let topicos = AchadosDoRelatorioTests.obra((0..<24).map { t in ("t\(t)", (0..<11).map { "Material \($0)" } + ["Frete"]) })
    private let estado: EstadoDoRelatorio, busca: BuscaDoRelatorio, janela: UIWindow, lista: UICollectionView

    /// As linhas da tela, nas mesmas posições: o título, a busca, o total e os tópicos.
    private struct Lista: View {
        let busca: BuscaDoRelatorio

        var body: some View {
            List {
                Group {
                    Text("Relatório").frame(height: 90)
                    LinhaDaBusca(busca: busca) { Text("6 meses") }
                    Color.clear.frame(height: 160)
                    ForEach(busca.estado.achados ?? ListaComABuscaTests.topicos) { BlocoDoTopicoNoRelatorio(topico: $0, estado: busca.estado) }
                }
                .linhaDaListaDaObra()
            }
            .listStyle(.plain)
            .listRowSpacing(Grade.entreBlocos)
            .environment(\.defaultMinListRowHeight, 0)
            .contentMargins(.horizontal, Grade.externa, for: .scrollContent)
        }
    }

    private init(abertos: Set<String>) async throws {
        let cena = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        estado = EstadoDoRelatorio(abertos: abertos)
        estado.receber(Self.topicos, total: 1)
        busca = BuscaDoRelatorio(estado: estado)
        janela = UIWindow(windowScene: cena)
        janela.traitOverrides.preferredContentSizeCategory = .large
        janela.rootViewController = UIHostingController(rootView: Lista(busca: busca))
        janela.makeKeyAndVisible()
        var achada: UIView?
        for _ in 1...400 where achada == nil {
            try await Task.sleep(for: .milliseconds(50))
            achada = LinhaDaBuscaTests.achar(em: janela) { $0 is UICollectionView }
        }
        lista = try #require(achada as? UICollectionView)
    }

    init() async throws { try await self.init(abertos: []) }

    private var aLista: [TopicoDoRelatorio] { estado.achados ?? Self.topicos }
    /// Os tópicos à vista, pelo lugar deles na lista. A linha do campo em foco fica entre as visíveis mesmo longe da tela.
    private var naTela: [Int] { lista.indexPathsForVisibleItems.map { $0.item - 3 }.filter { $0 >= 0 }.sorted() }
    private var aVista: [AberturaDoTopico] { naTela.map { estado.abertura(aLista[$0].id) } }
    /// O campo a 3 pt da barra, com o foco, e todo tópico à vista com os gastos.
    private var tudoNoLugar: Bool {
        let linha = lista.layoutAttributesForItem(at: IndexPath(item: 1, section: 0))?.frame.minY ?? .infinity
        return abs(linha - lista.contentOffset.y - lista.adjustedContentInset.top - 3) < 1 && !busca.abrindo && !aVista.isEmpty
            && !aVista.contains(.esperando) && LinhaDaBuscaTests.achar(em: janela) { $0.isFirstResponder } != nil
    }
    private var noAlto: Bool { abs(lista.contentOffset.y + lista.adjustedContentInset.top) < 1 }
    /// Lá embaixo, já desenhado, e ninguém à vista à espera dos gastos. Antes do desenho a List ainda diz as linhas de onde ela estava.
    private var noFim: Bool { (naTela.first ?? 0) > 5 && !aVista.contains(.esperando) }
    private var oFim: CGFloat { lista.contentSize.height - lista.bounds.height }
    private func rolar(_ y: CGFloat) { lista.setContentOffset(CGPoint(x: 0, y: y), animated: false) }

    /// A cada filtro novo, com a lista no fim: o campo volta ao lugar com o foco, e os tópicos à vista estão montados.
    @Test func oFiltroNovoTrazOCampoEMontaOsDaVista() async throws {
        defer { janela.isHidden = true }
        busca.abrir()
        #expect(try await vale { tudoNoLugar })
        for texto in ["m", "material", "material 1", "frete", "mat"] {
            rolar(oFim)
            #expect(try await vale { noFim }, "antes de “\(texto)”: \(aVista)")
            busca.texto = texto
            #expect(try await vale { tudoNoLugar }, "“\(texto)”: \(aVista)")
        }
    }

    /// Com o dedo na lista, como quem dita e rola, o filtro novo a leva ao campo uma vez, e depois ela segue o dedo, também quando ele sai. O
    /// foco continua cuidado. Sem o dedo, a lista volta ao campo, parada ou ainda deslizando.
    @Test(arguments: [ScrollPhase.interacting, .decelerating, .idle]) func oFiltroNaoDisputaAListaComODedo(fase: ScrollPhase) async throws {
        defer { janela.isHidden = true }
        busca.abrir()
        busca.texto = "m"
        #expect(try await vale { tudoNoLugar })
        let lugar = lista.contentOffset.y
        busca.lugar.mudou(fase)
        rolar(lugar - 40)
        busca.texto = "material"
        #expect(try await vale { abs(lista.contentOffset.y - lugar) < 1 }, "uma vez: \(lista.contentOffset.y)")
        try await Task.sleep(for: .milliseconds(50))
        rolar(lugar - 80)
        try await Task.sleep(for: .milliseconds(100))
        LinhaDaBuscaTests.achar(em: janela) { $0.isFirstResponder }?.resignFirstResponder()
        busca.lugar.mudou(.idle)
        #expect(busca.abrindo, "o controle: o dedo sai no meio da conferência")
        #expect(try await vale { !busca.abrindo && LinhaDaBuscaTests.achar(em: janela) { $0.isFirstResponder } != nil }, "o foco volta")
        #expect(abs(lista.contentOffset.y - (fase == .interacting ? lugar - 80 : lugar)) < 1, "\(lista.contentOffset.y), e o lugar \(lugar)")
    }

    /// O X da barra e o × do chip levam a lista ao alto. Com texto, sem deslizar: os tópicos voltam todos, e a troca a pararia no caminho.
    @Test(arguments: [("", false), ("material", false), ("material", true)]) func oXPoeAListaNoAlto(texto: String, chip: Bool) async throws {
        defer { janela.isHidden = true }
        busca.abrir()
        busca.texto = texto
        #expect(try await vale { tudoNoLugar })
        if chip {
            busca.largarOCampo()
            #expect(try await vale { LinhaDaBuscaTests.achar(em: janela) { $0.isFirstResponder } == nil })
        }
        rolar(lista.contentOffset.y + 45)
        busca.voltar(animado: true)
        #expect(try await vale { noAlto }, "parou em \(lista.contentOffset.y), e o alto é \(-lista.adjustedContentInset.top)")
        try await Task.sleep(for: .milliseconds(500))
        #expect(noAlto, "saiu do alto: \(lista.contentOffset.y)")
    }

    /// A lista levada ao fim de uma vez, como o VoiceOver faz: monta quem está à vista, e quem ficou no meio do caminho espera.
    @Test func noFimMontaQuemEstaAVista() async throws {
        defer { janela.isHidden = true }
        busca.abrir()
        busca.texto = "material"
        #expect(try await vale { tudoNoLugar })
        rolar(oFim)
        #expect(try await vale { noFim }, "\(aVista)")
        #expect(aLista.prefix(naTela.first ?? 0).dropFirst(3).allSatisfy { estado.abertura($0.id) == .esperando }, "os do meio, até o \(naTela)")
    }

    /// Quem não coube nos 30 de uma volta pede de novo. Aqui, os de cima pedem a cada volta, até acabarem, e passam na frente de quem está à vista.
    @Test func quemNaoCoubePedeDeNovo() async throws {
        defer { janela.isHidden = true }
        busca.abrir()
        busca.texto = "material"
        estado.receber(AchadosDoRelatorioTests.obra((0..<200).map { t in ("m\(t)", (0..<12).map { "Material \($0)" }) }), total: 1)
        #expect(try await vale { tudoNoLugar })
        rolar(oFim)
        @MainActor func osDeCima() {
            let naFrente = aLista.dropLast(30).filter { estado.abertura($0.id) == .esperando }.prefix(3)
            naFrente.forEach { estado.pedir($0.id) }
            if !naFrente.isEmpty { DispatchQueue.main.async { osDeCima() } }
        }
        osDeCima()
        #expect(try await vale { !aLista.dropLast(30).map { estado.abertura($0.id) }.contains(.esperando) }, "os de cima acabaram")
        #expect(try await vale { noFim }, "\(aVista)")
    }

    /// O 1º tópico, fechado à mão no alto, traz os de baixo para a tela: eles chegam com os gastos. O que muda de ordem num dado novo, também.
    @Test func quemSobeParaATelaChegaComOsGastos() async throws {
        defer { janela.isHidden = true }
        busca.abrir()
        busca.texto = "material"
        #expect(try await vale { tudoNoLugar })
        for (i, topico) in aLista.prefix(3).enumerated() {
            estado.alternar(topico.id)
            #expect(try await vale { aVista.starts(with: Array(repeating: .fechado, count: i + 1)) && aVista.dropFirst(i + 1).first == .montado(aosPoucos: false) }, "\(aVista)")
        }
        estado.receber(Self.topicos.reversed(), total: 1)
        #expect(try await vale { !aVista.contains(.esperando) }, "a ordem nova: \(aVista)")
        #expect(aVista.contains(.montado(aosPoucos: false)))
    }

    /// Quatro tópicos abertos antes da busca, longe um do outro: limpar o texto devolve os quatro. Os três do alto enchem os 30 gastos da volta, e o
    /// do fim só os traz quando chega à tela.
    @Test func limparDevolveOsAbertosComOsGastos() async throws {
        let teste = try await ListaComABuscaTests(abertos: ["t0", "t5", "t9", "t23"])
        defer { teste.janela.isHidden = true; janela.isHidden = true }
        teste.busca.abrir()
        for texto in ["frete", ""] {
            teste.busca.texto = texto
            #expect(try await vale { teste.tudoNoLugar }, "“\(texto)”: \(teste.aVista)")
        }
        #expect(teste.estado.abertura("t0") == .montado(aosPoucos: false) && teste.estado.abertura("t23") == .esperando)
        // O fim se afasta enquanto as alturas deixam de ser estimadas: cada olhada vai até ele de novo.
        #expect(try await vale { teste.rolar(teste.oFim); return teste.naTela.last == 23 && teste.aVista.last == .montado(aosPoucos: false) }, "\(teste.naTela)")
    }
}

import Observation
import SwiftUI
import Testing
@testable import Custta

/* A busca do Relatório sem tela (etapa 4, PR 3a2): fechada, com o campo ou com o chip, e o que cada gesto faz com o texto. O foco e o
   teclado estão no LinhaDaBuscaTests, embaixo, e nos testes de tela (BuscaNoRelatorio); a conta do lugar da lista, no LugarDaBuscaTests. */
@MainActor
struct BuscaDoRelatorioTests {
    /// A busca com o campo aberto, já com o teclado, e o texto dado.
    private func buscando(_ texto: String) -> BuscaDoRelatorio {
        let busca = BuscaDoRelatorio()
        busca.abrir()
        busca.abriu()
        busca.texto = texto
        return busca
    }

    @Test func aLupaAbreOCampoVazio() {
        let busca = BuscaDoRelatorio()
        #expect(busca.modo == .fechada)
        busca.abrir()
        #expect(busca.modo == .campo)
        #expect(busca.texto == "")
    }

    /// Com texto, o teclado que fecha deixa o chip, com o texto sem os espaços das pontas. A lupa devolve o campo com ele.
    @Test func comTextoOCampoViraOChipEALupaODevolve() {
        let busca = buscando(" ceramica ")
        busca.largarOCampo()
        #expect(busca.modo == .chip)
        #expect(busca.termo == "ceramica")
        busca.abrir()
        #expect(busca.modo == .campo)
        #expect(busca.termo == "ceramica", "o campo volta com o texto")
    }

    /// Sem nada que filtre, não há chip a mostrar: a busca fecha inteira. O acento solto não filtra (`semAcento`).
    @Test(arguments: ["", "   ", "\u{a0}\n", " \u{301} "])
    func semTextoABuscaFecha(_ texto: String) {
        let busca = buscando(texto)
        busca.largarOCampo()
        #expect(busca.modo == .fechada)
        #expect(busca.texto == "")
    }

    /// O X da barra, com o campo; o × do chip; e o último gasto que sai, com qualquer um dos dois. Também no meio da abertura, que acaba ali: o
    /// laço dela levaria a lista de volta ao lugar do campo, com a busca fechada.
    @Test(arguments: [false, true]) func fecharLimpaOTexto(comOChip: Bool) {
        let busca = BuscaDoRelatorio()
        busca.abrir()
        busca.texto = "ceramica"
        if comOChip { busca.largarOCampo() }
        busca.fechar()
        #expect(busca.modo == .fechada)
        #expect(busca.texto == "")
        #expect(!busca.abrindo)
    }

    /// Enquanto a lista e o teclado se ajeitam, a List pode refazer a linha e derrubar o foco: a busca não fecha na cara de quem tocou na
    /// lupa.
    @Test func ateAAberturaTerminarOFocoPerdidoNaoFechaNada() {
        let busca = BuscaDoRelatorio()
        busca.abrir()
        busca.texto = "ceramica"
        busca.perdeuOFoco()
        #expect(busca.modo == .campo)
        busca.abriu()
        busca.perdeuOFoco()
        #expect(busca.modo == .chip, "o controle: depois da abertura, ele vira o chip")
    }

    /// O "buscar" do teclado e o dedo que leva o campo para longe fecham na hora, mesmo no meio da abertura, e a encerram.
    @Test func largarOCampoEncerraAAbertura() {
        let busca = BuscaDoRelatorio()
        busca.abrir()
        busca.texto = "pia"
        busca.largarOCampo()
        #expect(busca.modo == .chip)
        #expect(!busca.abrindo)
    }

    /// A lista não lê a busca, e o resto da tela lê só o modo: uma letra não refaz mais que o campo.
    @Test func digitarNaoMudaOModo() {
        final class Marca: @unchecked Sendable { var mudou = false }
        let busca = buscando("ceramic"), marca = Marca()
        withObservationTracking { _ = busca.modo } onChange: { marca.mudou = true }
        busca.texto = "ceramica"
        #expect(!marca.mudou)
        busca.largarOCampo()
        #expect(marca.mudou, "o controle: o chip, sim")
    }
}

/* A linha da busca numa List de verdade, com um título que cresce com a letra em cima dela. */
@MainActor
struct LinhaDaBuscaTests {
    private let busca = BuscaDoRelatorio(), lugar = LugarDaBusca(), janela: UIWindow, lista: UICollectionView

    init() async throws {
        let cena = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let busca = busca, lugar = lugar
        janela = UIWindow(windowScene: cena)
        janela.traitOverrides.preferredContentSizeCategory = .accessibilityExtraExtraExtraLarge
        janela.rootViewController = UIHostingController(rootView: List {
            Text("Relatório da obra").font(.largeTitle)
            LinhaDaBusca(busca: busca, lugar: lugar) { Text("6 meses") }.linhaDaListaDaObra()
            ForEach(0..<40, id: \.self) { Text("Linha \($0)").frame(height: 100) }
        }.listStyle(.plain))
        janela.makeKeyAndVisible()
        var achada: UIView?
        for _ in 1...400 where achada == nil {
            try await Task.sleep(for: .milliseconds(50))
            achada = Self.achar(em: janela) { $0 is UICollectionView }
        }
        lista = try #require(achada as? UICollectionView)
    }

    private static func achar(em vista: UIView, _ serve: (UIView) -> Bool) -> UIView? {
        if serve(vista) { return vista }
        for filha in vista.subviews { if let achada = achar(em: filha, serve) { return achada } }
        return nil
    }

    /// A quantos pontos da barra está a linha da busca.
    private var daBarra: CGFloat {
        let linha = lista.layoutAttributesForItem(at: IndexPath(item: 1, section: 0))?.frame.minY ?? .infinity
        return linha - lista.contentOffset.y - lista.adjustedContentInset.top
    }
    private var comFoco: Bool { Self.achar(em: janela) { $0.isFirstResponder } != nil }

    /// Lê a condição até ela valer, por 20 s: na VM, a thread principal pode parar por segundos.
    private func vale(_ condicao: () -> Bool) async throws -> Bool {
        let limite = ContinuousClock.now + .seconds(20)
        while !condicao() {
            if ContinuousClock.now > limite { return false }
            try await Task.sleep(for: .milliseconds(50))
        }
        return true
    }

    /// A altura do campo ou do chip depois que ela muda, igual em três leituras seguidas: a da linha, sem o vão de cima.
    private func alturaDaPeca(depoisDe antes: CGFloat) async throws -> CGFloat {
        var lida: CGFloat = 0, iguais = 0
        _ = try await vale {
            let agora = (lista.layoutAttributesForItem(at: IndexPath(item: 1, section: 0))?.frame.height ?? 0) - lugar.vao
            iguais = agora == lida ? iguais + 1 : 0
            lida = agora
            return agora != antes && iguais >= 3 && !busca.abrindo
        }
        return lida
    }

    /// A letra que muda com o campo aberto mexe na altura do título: a lista vai de novo ao lugar, e o campo segue com o foco e o texto. Sem
    /// isso, da maior letra para a padrão, ele sumia atrás da barra com o teclado aberto.
    @Test func aLetraQueMudaDevolveOCampoAoLugar() async throws {
        defer { janela.isHidden = true }
        busca.abrir()
        busca.texto = "ceramica"
        for (vez, letra) in [UIContentSizeCategory.accessibilityExtraExtraExtraLarge, .large, .accessibilityExtraExtraExtraLarge].enumerated() {
            janela.traitOverrides.preferredContentSizeCategory = letra
            #expect(try await vale { busca.abertura == vez + 1 && !busca.abrindo }, "\(vez), \(letra.rawValue): a lista não foi ao lugar de novo")
            #expect(abs(daBarra - 3) < 1, "\(vez), \(letra.rawValue): fora do lugar")
            #expect(comFoco, "\(vez), \(letra.rawValue): sem o foco")
            #expect(busca.modo == .campo && busca.texto == "ceramica", "\(vez), \(letra.rawValue): o campo fica")
        }
    }

    /// Até meio segundo depois de a lista e o teclado assentarem, a List ainda pode refazer a linha e derrubar o foco: ele volta, tantas vezes
    /// quantas cair, e a busca não fecha na cara de quem tocou na lupa.
    @Test func oFocoQueCaiNaAberturaVolta() async throws {
        defer { janela.isHidden = true }
        busca.abrir()
        for queda in 1...2 {
            #expect(try await vale { comFoco && abs(daBarra - 3) < 1 }, "antes da \(queda)ª queda")
            Self.achar(em: janela) { $0.isFirstResponder }?.resignFirstResponder()
            #expect(!comFoco && busca.abrindo, "o controle: a \(queda)ª queda, ainda na abertura")
        }
        #expect(try await vale { comFoco && !busca.abrindo })
        #expect(busca.modo == .campo)
    }

    /// O "buscar" do teclado chega como uma quebra de linha, onde estiver o cursor: ela não fica no texto, e o campo vira o chip.
    @Test func oBuscarNaoFicaNoTexto() async throws {
        defer { janela.isHidden = true }
        busca.abrir()
        #expect(try await vale { comFoco })
        busca.texto = "pi\na"
        #expect(try await vale { busca.modo == .chip })
        #expect(busca.texto == "pia")
    }

    /// O texto que quebra fica a 8 pt da borda, no campo e no chip. Com uma linha, os dois têm a altura do mockup.
    @Test func oTextoQueQuebraNaoEncostaNaBorda() async throws {
        defer { janela.isHidden = true }
        janela.traitOverrides.preferredContentSizeCategory = .large
        busca.abrir()
        let linhas = "pia\u{2028}pia\u{2028}pia"
        var altura: CGFloat = 0
        for (peca, umaLinha, fonte) in [("campo", 52.0, Font.body), ("chip", 44, .subheadline.weight(.semibold))] {
            busca.texto = "pia"
            if peca == "chip" { busca.largarOCampo() }
            altura = try await alturaDaPeca(depoisDe: altura)
            #expect(abs(altura - umaLinha) < 0.5, "\(peca), uma linha: \(altura)")
            busca.texto = linhas
            altura = try await alturaDaPeca(depoisDe: altura)
            let texto = UIHostingController(rootView: Text(linhas).font(fonte).dynamicTypeSize(.large)).sizeThatFits(in: CGSize(width: 300, height: 1_000))
            #expect(abs(altura - texto.height - 16) < 2, "\(peca), três linhas: \(altura), e o texto \(texto.height)")
        }
    }

    /// O dedo na lista termina a abertura: ela para de levar a lista, que fica onde a pessoa a deixou.
    @Test func depoisDeTerminadaAAberturaNaoPuxaALista() async throws {
        defer { janela.isHidden = true }
        let longe = CGPoint(x: 0, y: 700)
        busca.abrir()
        // Quando termina de subir, o teclado leva a lista ao cursor, por conta do sistema: a prova começa depois dele.
        var parada = 0
        _ = try await vale {
            parada = lista.contentOffset == longe && !busca.abrindo ? parada + 1 : 0
            if !busca.abrindo { lista.setContentOffset(longe, animated: false) }
            return parada == 20
        }
        busca.abrir()
        #expect(try await vale { lista.contentOffset != longe }, "o controle: a abertura leva a lista")
        busca.abriu()
        lista.setContentOffset(longe, animated: false)
        try await Task.sleep(for: .seconds(1))
        #expect(lista.contentOffset == longe)
    }
}

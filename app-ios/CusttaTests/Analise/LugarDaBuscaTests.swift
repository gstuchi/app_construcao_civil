import Testing
import SwiftUI
@testable import Custta

/* O lugar da lista com a busca do Relatório aberta, numa UICollectionView de verdade: a tela de 402 × 874, a barra de 116 pt por cima e
   linhas de 100 pt com 12 de vão. A linha da busca, a 2ª, começa em 112. Na List da tela, quem confere é o BuscaNoRelatorio. */
@MainActor
struct LugarDaBuscaTests {
    private final class Linhas: NSObject, UICollectionViewDataSource {
        let quantas: Int
        init(_ quantas: Int) { self.quantas = quantas }
        func collectionView(_ lista: UICollectionView, numberOfItemsInSection secao: Int) -> Int { quantas }
        func collectionView(_ lista: UICollectionView, cellForItemAt linha: IndexPath) -> UICollectionViewCell {
            lista.dequeueReusableCell(withReuseIdentifier: "linha", for: linha)
        }
    }
    private let janela: UIWindow, lista: UICollectionView, linhas: Linhas, lugar = LugarDaBusca()

    private init(linhas quantas: Int) throws {
        let cena = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        janela = UIWindow(windowScene: cena)
        janela.frame = CGRect(x: 0, y: 0, width: 402, height: 874)
        let grade = UICollectionViewFlowLayout()
        grade.itemSize = CGSize(width: 402, height: 100)
        grade.minimumLineSpacing = 12
        lista = UICollectionView(frame: janela.bounds, collectionViewLayout: grade)
        lista.contentInsetAdjustmentBehavior = .never
        lista.contentInset = UIEdgeInsets(top: 116, left: 0, bottom: 34, right: 0)
        lista.register(UICollectionViewCell.self, forCellWithReuseIdentifier: "linha")
        linhas = Linhas(quantas)
        lista.dataSource = linhas
        janela.addSubview(lista)
        janela.isHidden = false
        lista.layoutIfNeeded()
        lista.contentOffset.y = -116
        // A marca de dentro de uma linha apresenta a lista, como na tela.
        let marca = MarcaDoLugar.Vista()
        marca.lugar = lugar
        try #require(lista.cellForItem(at: IndexPath(item: 1, section: 0))).contentView.addSubview(marca)
    }

    init() throws { try self.init(linhas: 40) }

    /// O alto da linha da busca na tela, contado do pé da barra.
    private var daBarra: CGFloat { 112 - lista.contentOffset.y - 116 }

    /// 3 pt abaixo da barra, que são os 8 do quadro aprovado até os botões dela. Já no lugar, a lista não anda.
    @Test func levaALinhaATresPontosDaBarra() {
        #expect(!lugar.levar(animado: false))
        #expect(daBarra == 3)
        #expect(lugar.levar(animado: false), "já está lá")
    }

    /// No iPhone sem recorte, a barra acaba em 74 pt e o véu da borda segue até 140: o campo desce até onde o texto dele se lê. Nos outros,
    /// ele fica no vão do quadro.
    @Test(arguments: [(74.0, 22.0), (101, 14), (116, 14)]) func ondeOVeuPassaDaBarraOCampoDesce(_ barra: CGFloat, _ vao: CGFloat) {
        lista.contentInset.top = barra
        #expect(lugar.vao == vao)
    }

    /// De perto, a lista desliza; de longe, vai de uma vez: o caminho todo rolando não diz nada a ninguém.
    @Test func dePertoDeslizaEDeLongeVaiDeUmaVez() async throws {
        #expect(!lugar.levar(animado: true))
        #expect(daBarra != 3, "ainda a caminho")
        for _ in 0..<200 where !lugar.levar(animado: true) || lista.isScrollAnimating { try await Task.sleep(for: .milliseconds(16)) }
        #expect(daBarra == 3, "chega, mesmo pedida a cada quadro")
        lista.contentOffset.y = 3000
        #expect(!lugar.levar(animado: true))
        #expect(daBarra == 3, "de longe, na hora")
    }

    /// Numa obra curta, a lista vai até onde o fim dela deixa. O teclado abre espaço embaixo, e ela termina de chegar.
    @Test func naObraCurtaTerminaDeChegarComOTeclado() throws {
        let curta = try LugarDaBuscaTests(linhas: 7)           // 772 pt de linhas numa parte à vista de 724
        _ = curta.lugar.levar(animado: false)
        #expect(curta.lista.contentOffset.y == CGFloat(772 + 34 - 874), "o fim da lista")
        #expect(curta.lugar.levar(animado: false), "mais que isso, não há para onde ir")
        curta.lista.contentInset.bottom = 336
        #expect(!curta.lugar.levar(animado: false))
        #expect(curta.daBarra == 3)
    }

    @Test func oXVoltaAoAlto() {
        lista.contentOffset.y = 3000
        lugar.irAoAlto(animado: true)
        #expect(lista.contentOffset.y == -116)
    }

    /// O teclado só fecha com o dedo na lista, e com o campo meia tela além da tela. Quando os dados mudam, o campo pula sem ninguém rolar.
    @Test func soODedoQueLevaOCampoLongeFechaOTeclado() {
        let perto = CGRect(x: 16, y: -400, width: 370, height: 52), longe = CGRect(x: 16, y: -500, width: 370, height: 52)
        #expect(!lugar.fechaOTeclado(longe), "sem o dedo")
        for fase in [ScrollPhase.tracking, .interacting, .decelerating] {
            lugar.mudou(fase)
            #expect(lugar.fechaOTeclado(longe), "\(fase)")
            #expect(!lugar.fechaOTeclado(perto), "\(fase)")
        }
        for fase in [ScrollPhase.animating, .idle] {
            lugar.mudou(fase)
            #expect(!lugar.fechaOTeclado(longe), "\(fase)")
        }
    }
}

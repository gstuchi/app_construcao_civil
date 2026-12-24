import Testing
import SwiftUI
@testable import Custta

/* O app lê, no próprio log, o laço de layout que o UIKit acusa numa List. O laço daqui é de verdade: o provocador repete a briga
   do gancho antigo da rolagem fixa (24/11), e o UIKit escreve a frase dele. Rodando em cada push, estes testes provam também que a
   frase continua a mesma no iOS da CI: se a Apple a mudar, o "não houve laço" das cenas de tela deixa de valer, e quem avisa é
   este arquivo. Todos os testes de unidade rodam no mesmo processo, e o log é do processo: cada leitura conta só a lista dela. */
@MainActor
@Suite(.serialized)
struct LacoNoLogTests {
    private struct Linhas: View {
        var body: some View {
            List {
                ForEach(0..<60, id: \.self) { i in
                    Text("Linha \(i)" + (i % 3 == 0 ? " com um texto comprido, que quebra em duas ou três linhas conforme a letra" : ""))
                        .padding(8)
                }
            }
            .listStyle(.plain)
        }
    }

    private func colecao(em vista: UIView) -> UICollectionView? {
        (vista as? UICollectionView) ?? vista.subviews.lazy.compactMap { colecao(em: $0) }.first
    }

    private func abrirLista() async throws -> (janela: UIWindow, lista: UICollectionView) {
        let cena = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let janela = UIWindow(windowScene: cena)
        janela.rootViewController = UIHostingController(rootView: Linhas())
        janela.isHidden = false
        for _ in 0..<80 {
            try await Task.sleep(for: .milliseconds(50))
            if let lista = colecao(em: janela), !lista.visibleCells.isEmpty { return (janela, lista) }
        }
        return (janela, try #require(colecao(em: janela), "a List não abriu"))
    }

    /// Fora da principal, como no app. Sem lista, o processo inteiro: é assim que a cena de tela lê.
    private func ler(_ marca: String, _ lista: UICollectionView?) async -> LeituraDoLaco {
        let endereco = lista.map { LacoNoLog.endereco(de: $0) }
        return await Task.detached { LacoNoLog.ler(marca, lista: endereco) }.value
    }

    @Test func achaOLacoDaLista() async throws {
        let (janela, lista) = try await abrirLista()
        defer { janela.isHidden = true }
        LacoNoLog.marcarComeco("laco")
        let provocados = await ProvocadorDoLaco.provocar(na: lista).lacos
        try #require(provocados >= 1, "o provocador não fez o laço")
        let lido = await ler("laco", lista)
        #expect(lido.lacos == provocados)
        #expect(lido.valeu)
        // Os laços dos outros testes entram nesta conta, e por isso o >=.
        let doProcesso = await ler("laco", nil)
        #expect(doProcesso.lacos >= provocados)
    }

    @Test func oLacoDeOutraListaNaoConta() async throws {
        let (janelaComLaco, comLaco) = try await abrirLista()
        defer { janelaComLaco.isHidden = true }
        let (janela, lista) = try await abrirLista()
        defer { janela.isHidden = true }
        LacoNoLog.marcarComeco("outra")
        try #require(await ProvocadorDoLaco.provocar(na: comLaco).lacos >= 1, "o provocador não fez o laço")
        let lido = await ler("outra", lista)
        #expect(lido.lacos == 0)
        #expect(lido.valeu)
    }

    /// O endereço de uma lista se repete: a nova nasce onde outra morreu, com os laços dela ainda no log do processo.
    @Test func oLacoDeAntesDoComecoNaoConta() async throws {
        let (janela, lista) = try await abrirLista()
        defer { janela.isHidden = true }
        try #require(await ProvocadorDoLaco.provocar(na: lista).lacos >= 1, "o provocador não fez o laço")
        LacoNoLog.marcarComeco("depois")
        let lido = await ler("depois", lista)
        #expect(lido.lacos == 0)
        #expect(lido.valeu)
    }

    /// O mesmo número está no `test0OEstadoDoAvisoNoLadoDoTeste` (RelatorioUITests): os dois lados do canal não se veem, e um campo
    /// fora do lugar faria uma cena com laço passar verde.
    @Test func oEstadoDoAvisoLevaALeituraInteira() {
        let lido = LeituraDoLaco(lacos: 3, comeco: true, fim: true, milissegundos: 900)
        #expect(lido.estado == 0x3_8400_0407)
        #expect(LeituraDoLaco().estado == 0x101)
        #expect(LeituraDoLaco(fim: true).estado == 0x105)
    }

    @Test func semALinhaDoComecoALeituraNaoVale() async throws {
        let (janela, lista) = try await abrirLista()
        defer { janela.isHidden = true }
        let lido = await ler("marca que ninguém escreveu", lista)
        #expect(lido.fim)
        #expect(!lido.comeco)
        #expect(!lido.valeu)
    }
}

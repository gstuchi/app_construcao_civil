import Testing
import SwiftUI
import UIKit
import CusttaNucleo
@testable import Custta

/* O vidro de um tópico aberto mais alto que a tela (VidroDoBloco). No iOS 26, o vidro alto demais não aparece com o fundo parado. O
   XCUITest não vê: o print dele redesenha a tela, com o vidro. Por isso a guarda é esta, no tamanho e no lugar das camadas de vidro. */
@MainActor
struct VidroDoBlocoTests {
    /// A conta: em todo lugar da rolagem, o vidro cobre o que se vê do bloco, nunca sai dele, e a ponta que não é a do bloco fica a
    /// 300 pt ou mais da tela, também na mais alta (956 pt).
    @Test func oVidroCobreOQueSeVeDoBloco() {
        var erros: [String] = []
        for tela in [667.0, 874, 956] {
            for bloco in [83.0, 873, 1_899, 1_901, 2_731, 5_331, 21_700] {
                let vidro = FaixaDoVidro.altura(doBloco: bloco)
                for alto in stride(from: tela, through: -bloco, by: -7) {
                    let inicio = FaixaDoVidro.inicio(noBlocoDe: bloco, alto: alto), fim = inicio + vidro
                    let dentro = inicio >= 0 && fim <= bloco
                    let emCima = inicio == 0 || alto + inicio <= -300
                    let embaixo = fim == bloco || alto + fim >= tela + 300
                    if !(dentro && emCima && embaixo) { erros.append("tela \(tela), bloco \(bloco), alto \(alto): \(inicio) a \(fim)") }
                }
            }
        }
        #expect(erros.isEmpty, "\(erros.count): \(erros.prefix(5))")
    }

    /// Num bloco que cabe no vidro, como quase todos, ele é do tamanho do bloco e não sai do lugar. No mais alto, para nos 5.700 px.
    @Test func numBlocoBaixoOVidroNaoAnda() {
        #expect(FaixaDoVidro.altura(doBloco: 21_700) * 3 == 5_700)
        for alto in stride(from: 900.0, through: -1_900, by: -50) { #expect(FaixaDoVidro.inicio(noBlocoDe: 1_900, alto: alto) == 0) }
        #expect(FaixaDoVidro.altura(doBloco: 72) == 72)
    }

    /// Na tela: a Cerâmica da obra pesada, com 76 gastos (~5.300 pt), no alto, no meio e no fim. Nenhuma camada de vidro passa de
    /// 8.192 px, e elas cobrem o que se vê do bloco.
    @Test func naTelaOVidroAcompanhaARolagem() async throws {
        let estado = Estado.de(DadosDeExemplo.vitrinePesada())
        let relatorio = relatorioObra(estado.obras[0], hoje: dataLocalISO(.now, fuso: .current), taxa: 1)
        let topico = try #require(topicosDoRelatorio(relatorio, de: estado.obras[0], proprios: []).first)
        let janela = try janelaCom(List {
            BlocoDoTopicoNoRelatorio(topico: topico, estado: EstadoDoRelatorio(abertos: [topico.id]))
                .listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 16)).listRowSeparator(.hidden).listRowBackground(Color.clear)
        }.listStyle(.plain))
        defer { janela.isHidden = true }
        let lista = try #require(await espera { colecao(janela).flatMap { $0.contentSize.height > 4_000 ? $0 : nil } }, "a lista com o bloco aberto")
        let fim = lista.contentSize.height - lista.bounds.height
        for y in [0, 700, 1_500, 2_600, 4_000, fim] {
            lista.contentOffset.y = y
            // O vidro anda depois da rolagem: espera até ele cobrir o que se vê do bloco, e só então cobra a altura.
            let cobre: Bool? = await espera {
                guard let celula = lista.visibleCells.first else { return nil }
                let visto = celula.convert(celula.bounds, to: nil).intersection(janela.bounds)
                return vidros(em: janela).contains { $0.minY <= visto.minY + 1 && $0.maxY >= visto.maxY - 1 } ? true : nil
            }
            #expect(cobre == true, "em \(Int(y)): \(vidros(em: janela)) não cobrem o que se vê do bloco")
            let alta = vidros(em: janela).map { $0.height * janela.screen.scale }.max() ?? 0
            #expect(alta > 0 && alta <= 8_192, "em \(Int(y)): um vidro de \(Int(alta)) px")
        }
    }

    /// O quadro, na janela, de cada camada por que o sistema desenha o que está atrás do vidro (`CABackdropLayer`, no QuartzCore).
    private func vidros(em janela: UIWindow) -> [CGRect] {
        func desce(_ raiz: CALayer) -> [CALayer] {
            (NSStringFromClass(type(of: raiz)).contains("Backdrop") ? [raiz] : []) + (raiz.sublayers ?? []).flatMap(desce)
        }
        return desce(janela.layer).map { $0.convert($0.bounds, to: janela.layer) }
    }

    private func colecao(_ view: UIView) -> UICollectionView? {
        (view as? UICollectionView) ?? view.subviews.lazy.compactMap { colecao($0) }.first
    }

    private func espera<T>(_ ler: () -> T?) async -> T? {
        for _ in 0..<100 { if let v = ler() { return v }; try? await Task.sleep(for: .milliseconds(100)) }
        return nil
    }
}

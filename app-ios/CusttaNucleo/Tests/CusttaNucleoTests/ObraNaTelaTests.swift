import Testing
@testable import CusttaNucleo

/* A tela da obra: lista por mês, "A vencer" no alto, a linha do gasto e os indicadores, com os números dos vetores. */
struct ObraNaTelaTests {
    static let hoje = "2026-10-12"

    func gasto(_ id: String, _ data: String, _ valor: Double, descricao: String = "", topico: String = "matbasicos",
               pagamento: String = "pix", parcela: (Int, Int)? = nil) -> ValorJSON {
        var g: [String: ValorJSON] = ["id": .texto(id), "valor": .numero(valor), "topico": .texto(topico), "descricao": .texto(descricao),
                                      "data": .texto(data), "pagamento": .texto(pagamento)]
        if let parcela {
            g["grupoId"] = .texto("gr")
            g["parcela"] = .objeto(["n": .numero(Double(parcela.0)), "de": .numero(Double(parcela.1))])
        }
        return .objeto(g)
    }

    func obra(_ gastos: [ValorJSON], extra: [String: ValorJSON] = [:]) -> Obra {
        var o: [String: ValorJSON] = ["id": .texto("o1"), "nome": .texto("Casa Alphaville"), "dataInicio": .texto("2025-08-12"),
                                      "fase": .texto("construcao"), "gastos": .lista(gastos)]
        o.merge(extra) { _, novo in novo }
        return Estado.de(.objeto(["obras": .lista([.objeto(o)])])).obras[0]
    }

    @Test func datasDaTela() {
        #expect(dataCurta("2026-10-05") == "05/10/26")
        #expect(dataPorExtenso("2026-10-05") == "5 de outubro de 2026")
        #expect(tituloDoMes("2026-03") == "Março de 2026")
        #expect(textoDoInicio(obra([]), hoje: Self.hoje) == "começou em 12/08/25 · 14 meses")
    }

    @Test func mesesDoMaisRecenteEAVencerNoAlto() {
        let o = obra([
            gasto("a", "2026-09-30", 100), gasto("b", "2026-10-10", 4980), gasto("c", "2026-10-12", 10),
            gasto("d", "2026-11-05", 6150, parcela: (5, 10)), gasto("e", "2026-10-15", 4800, parcela: (2, 6)),
            gasto("f", "2026-10-10", 1), gasto("g", "2026-11-05", 2300, parcela: (2, 3)),
        ])
        let lista = listaDaObra(o, hoje: Self.hoje)
        #expect(lista.meses.map(\.id) == ["2026-10", "2026-09"], "hoje fica fora do A vencer")
        #expect(lista.meses[0].gastos.map(\.id) == ["c", "f", "b"], "data e id do mais recente para o mais antigo, como o site")
        #expect(lista.meses[0].total == 4991)
        #expect(lista.meses[0].titulo == "Outubro de 2026")
        let aVencer = try! #require(lista.aVencer)
        #expect(aVencer.meses.map(\.id) == ["2026-10", "2026-11"], "o próximo vencimento primeiro")
        #expect(aVencer.meses[1].gastos.map(\.id) == ["d", "g"])
        #expect(aVencer.total == 13250)
        #expect(aVencer.resumo == "3 gastos · o próximo é em 15/10/26")
        #expect(listaDaObra(obra([gasto("a", "2026-09-30", 100)]), hoje: Self.hoje).aVencer == nil)
        let amanha = listaDaObra(obra([gasto("h", "2026-10-13", 10.5)]), hoje: Self.hoje)
        #expect(amanha.aVencer?.resumo == "1 gasto · o próximo é em 13/10/26" && amanha.aVencer?.total == 10.5, "amanhã já vence")
        let longe = listaDaObra(obra([gasto("i", "2026-10-12", 0.25), gasto("j", "2026-10-01", 0.5),
                                      gasto("k", "2027-03-05", 6150, parcela: (9, 10))]), hoje: Self.hoje)
        #expect(longe.meses.map(\.total) == [0.75] && longe.aVencer?.meses.map(\.id) == ["2027-03"],
                "centavos no total do mês; a parcela de março vence mesmo fora dos 30 dias do a pagar")
    }

    @Test func linhaDoGasto() {
        let topicos = mapaDeTopicos([])
        let pix = linhaDeGasto(Gasto(campos: gasto("a", "2026-10-10", 4980, descricao: "Cimento CP-II, 120 sacos").comoObjeto!), topicos: topicos)
        #expect(pix.titulo == "Cimento CP-II, 120 sacos")
        #expect(pix.topico == "Materiais básicos")
        #expect(pix.pagamento == "Pix")
        #expect(pix.data == "10/10/26")
        #expect(pix.valor == "\u{2212}R$\u{a0}4.980,00")
        #expect(pix.rotulo == "Cimento CP-II, 120 sacos. Materiais básicos, Pix, 10 de outubro de 2026")
        #expect(pix.valorFalado == "R$\u{a0}4.980,00")
        let semDescricao = linhaDeGasto(Gasto(campos: gasto("b", "2026-10-06", 2300, topico: "pintura", pagamento: "cartao", parcela: (1, 3)).comoObjeto!),
                                        topicos: topicos)
        #expect(semDescricao.titulo == "Pintura (1/3)", "sem descrição, o título é o tópico")
        #expect(semDescricao.topico == nil, "e a linha de baixo não repete o tópico")
        #expect(semDescricao.pagamento == "Cartão")
        #expect(semDescricao.rotulo == "Pintura, parcela 1 de 3. Cartão, 6 de outubro de 2026")
        let estranho = linhaDeGasto(Gasto(campos: gasto("c", "2026-10-06", 1, topico: "c_sumiu", pagamento: "boleto").comoObjeto!), topicos: topicos)
        #expect(estranho.titulo == "c_sumiu" && estranho.icone == "etiqueta" && estranho.pagamento == nil)
        let semTopico = linhaDeGasto(Gasto(campos: gasto("d", "2026-10-06", 1, topico: "").comoObjeto!), topicos: topicos)
        #expect(semTopico.titulo == "Outros" && semTopico.icone == "etiqueta", "tópico vazio cai em Outros")
    }

    /// O detalhe do tópico mostra os gastos de um tópico só, e o título da folha já o diz: a linha tira o tópico da linha de
    /// baixo e do VoiceOver ("Pix · 05/10/26", o `semTopico` do mockup) e deixa o resto como na lista da obra.
    @Test func linhaDoGastoSemOTopico() {
        let topicos = mapaDeTopicos([])
        func linhas(_ g: ValorJSON) -> (padrao: LinhaDeGasto, com: LinhaDeGasto, sem: LinhaDeGasto) {
            let gasto = Gasto(campos: g.comoObjeto!)
            return (linhaDeGasto(gasto, topicos: topicos), linhaDeGasto(gasto, topicos: topicos, comTopico: true),
                    linhaDeGasto(gasto, topicos: topicos, comTopico: false))
        }
        func semOTopico(_ l: LinhaDeGasto, rotulo: String) -> LinhaDeGasto {
            LinhaDeGasto(titulo: l.titulo, topico: nil, pagamento: l.pagamento, data: l.data, valor: l.valor, rotulo: rotulo,
                         valorFalado: l.valorFalado, icone: l.icone)
        }
        let cimento = linhas(gasto("a", "2026-10-10", 4980, descricao: "Cimento CP-II, 120 sacos"))
        #expect(cimento.padrao == cimento.com && cimento.com.topico == "Materiais básicos", "o padrão é a linha de sempre")
        #expect(cimento.sem == semOTopico(cimento.com, rotulo: "Cimento CP-II, 120 sacos. Pix, 10 de outubro de 2026"))
        #expect(cimento.sem.titulo == "Cimento CP-II, 120 sacos" && cimento.sem.pagamento == "Pix" && cimento.sem.data == "10/10/26")
        let semDescricao = linhas(gasto("b", "2026-10-06", 2300, topico: "pintura", pagamento: "cartao", parcela: (1, 3)))
        #expect(semDescricao.padrao == semDescricao.com)
        #expect(semDescricao.sem == semDescricao.com, "sem descrição, o título continua o tópico e a linha de baixo já vinha sem ele")
        #expect(semDescricao.sem.titulo == "Pintura (1/3)" && semDescricao.sem.rotulo == "Pintura, parcela 1 de 3. Cartão, 6 de outubro de 2026")
        let parcela = linhas(gasto("p", "2026-10-05", 6150, descricao: "Porcelanato 60×60", topico: "revest", pagamento: "cartao", parcela: (4, 10)))
        #expect(parcela.padrao == parcela.com && parcela.com.topico == "Cerâmica")
        #expect(parcela.sem == semOTopico(parcela.com, rotulo: "Porcelanato 60×60, parcela 4 de 10. Cartão, 5 de outubro de 2026"))
        #expect(parcela.sem.titulo == "Porcelanato 60×60 (4/10)")
        let boleto = linhas(gasto("c", "2026-10-06", 1_200, descricao: "Taxa da prefeitura", pagamento: "boleto"))
        #expect(boleto.padrao == boleto.com && boleto.com.rotulo == "Taxa da prefeitura. Materiais básicos, 6 de outubro de 2026")
        #expect(boleto.sem == semOTopico(boleto.com, rotulo: "Taxa da prefeitura. 6 de outubro de 2026"), "sem tópico e sem pagamento, só a data")
        #expect(boleto.sem.pagamento == nil)
    }

    /// O Relatório não mostra o pagamento: a linha dele tira o tópico e o pagamento, também do VoiceOver, e deixa o resto.
    @Test func linhaDoGastoSemOPagamento() {
        func linha(_ g: ValorJSON) -> LinhaDeGasto {
            linhaDeGasto(Gasto(campos: g.comoObjeto!), topicos: mapaDeTopicos([]), comTopico: false, comPagamento: false)
        }
        let parcela = linha(gasto("p", "2026-10-05", 6150, descricao: "Porcelanato 60×60", topico: "revest", pagamento: "cartao", parcela: (4, 10)))
        #expect(parcela.rotulo == "Porcelanato 60×60, parcela 4 de 10. 5 de outubro de 2026")
        #expect(parcela.pagamento == nil && parcela.titulo == "Porcelanato 60×60 (4/10)" && parcela.data == "05/10/26")
        let semDescricao = linha(gasto("b", "2026-10-06", 2300, topico: "pintura"))
        #expect(semDescricao.titulo == "Pintura" && semDescricao.rotulo == "Pintura. 6 de outubro de 2026")
    }

    @Test func indicadoresComOsTextosDoSite() {
        let comGastos = obra([gasto("a", "2026-09-30", 100), gasto("b", "2026-10-20", 50), gasto("c", "2026-12-20", 70)],
                             extra: ["valorEstimadoVenda": .numero(1_450_000), "areaM2": .numero(300)])
        let i = indicadoresDaObra(comGastos, taxa: 1, hoje: Self.hoje)
        #expect(i.totalGasto == "R$\u{a0}220,00")
        #expect(i.etiquetaDoTotal == "3 lançamentos")
        #expect(i.notaDoCorrigido.hasPrefix("Correção até hoje: +R$"))
        #expect(i.aPagar == "R$\u{a0}50,00" && i.etiquetaDoAPagar == "1 vencimento")
        #expect(i.venda == .estimada(valor: "R$\u{a0}1.450.000,00", nota: "R$ 4,8 mil/m² · 300 m²"))
        let vazia = indicadoresDaObra(obra([]), taxa: 1, hoje: Self.hoje)
        #expect(vazia.etiquetaDoTotal == "sem gastos" && vazia.etiquetaDoAPagar == "nada em 30 dias")
        #expect(vazia.venda == .semEstimativa)
        let semArea = indicadoresDaObra(obra([gasto("a", "2026-09-30", 100)], extra: ["valorEstimadoVenda": .numero(1000)]), taxa: 0, hoje: Self.hoje)
        #expect(semArea.venda == .estimada(valor: "R$\u{a0}1.000,00", nota: "margem R$\u{a0}900,00"))
        #expect(semArea.etiquetaDoTotal == "1 lançamento")
        let corrigidoAteHoje = totalCorrigido(comGastos, taxa: 1, hoje: Self.hoje)
        #expect(i.corrigido == moeda(corrigidoAteHoje) && i.notaDoCorrigido == "Correção até hoje: +" + moeda(corrigidoAteHoje - 220))
        let doisVencimentos = indicadoresDaObra(obra([gasto("b", "2026-10-20", 1_500), gasto("d", "2026-10-25", 2_000)]), taxa: 1, hoje: Self.hoje)
        #expect(doisVencimentos.etiquetaDoAPagar == "2 vencimentos" && doisVencimentos.aPagar == "R$\u{a0}3.500,00")
        let comTaxa = obra([gasto("a", "2025-10-12", 100_000)], extra: ["valorEstimadoVenda": .numero(1_000_000)])
        #expect(indicadoresDaObra(comTaxa, taxa: 1, hoje: Self.hoje).venda
                == .estimada(valor: "R$\u{a0}1.000.000,00",
                             nota: "margem " + moedaCurta(1_000_000 - totalCorrigido(comTaxa, taxa: 1, hoje: Self.hoje))),
                "a margem é sobre o corrigido, curta como no site")
        let areaQuebrada = obra([], extra: ["valorEstimadoVenda": .numero(1_450_000), "areaM2": .numero(120.5)])
        #expect(indicadoresDaObra(areaQuebrada, taxa: 1, hoje: Self.hoje).venda == .estimada(valor: "R$\u{a0}1.450.000,00", nota: "R$ 12 mil/m² · 120,5 m²"))
        #expect(indicadoresDaObra(obra([], extra: ["valorEstimadoVenda": .numero(0)]), taxa: 1, hoje: Self.hoje).venda == .semEstimativa)
        func vendaDe(_ gastou: Double, taxa: Double) -> VendaNaTela {
            indicadoresDaObra(obra([gasto("a", "2025-09-30", gastou)], extra: ["fase": .texto("vendida"),
                              "venda": .objeto(["valor": .numero(150_000), "data": .texto("2026-06-30")])]), taxa: taxa, hoje: Self.hoje).venda
        }
        #expect(vendaDe(100_000, taxa: 0) == .vendida(valor: "R$\u{a0}150.000,00", etiqueta: "Vendida em 30/06/26",
                                                    nota: "lucro R$ 50 mil · +R$ 50 mil vs banco", lucroPositivo: true))
        if case .vendida(_, _, let notaDoEmpate, let empateVerde) = vendaDe(150_000, taxa: 1) {
            #expect(empateVerde && notaDoEmpate.hasPrefix("lucro R$\u{a0}0,00 · -R$"), "lucro zero é verde, mesmo abaixo do banco: \(notaDoEmpate)")
        } else { Issue.record("empate") }
        let vendida = obra([gasto("a", "2025-09-30", 200_000)],
                           extra: ["fase": .texto("vendida"), "venda": .objeto(["valor": .numero(150_000), "data": .texto("2026-06-30")])])
        let v = indicadoresDaObra(vendida, taxa: 1, hoje: Self.hoje)
        #expect(v.notaDoCorrigido.hasPrefix("Correção até a venda: +R$"))
        let corrigidoAteAVenda = totalCorrigido(vendida, taxa: 1, hoje: Self.hoje)
        #expect(v.totalGasto == "R$\u{a0}200.000,00" && v.corrigido == moeda(corrigidoAteAVenda)
                && v.notaDoCorrigido == "Correção até a venda: +" + moeda(corrigidoAteAVenda - 200_000),
                "os valores e a correção por extenso, como o money do site; só as notas da venda encurtam")
        guard case .vendida(let valor, let etiqueta, let nota, let positivo) = v.venda else { Issue.record("vendida"); return }
        #expect(valor == "R$\u{a0}150.000,00" && etiqueta == "Vendida em 30/06/26" && !positivo)
        #expect(nota.hasPrefix("lucro -R$ 50 mil · -R$"), "\(nota)")
    }

    @Test func textosDeApagar() {
        let topicos = mapaDeTopicos([])
        let pix = linhaDeGasto(Gasto(campos: gasto("a", "2026-10-10", 4980, descricao: "Cimento CP-II, 120 sacos").comoObjeto!), topicos: topicos)
        #expect(textoDeApagarGasto(pix).titulo == "Apagar este gasto?")
        #expect(textoDeApagarGasto(pix).mensagem == "Cimento CP-II, 120 sacos · R$\u{a0}4.980,00. Não dá para desfazer.")
        let parcela = linhaDeGasto(Gasto(campos: gasto("p", "2026-10-05", 6150, descricao: "Porcelanato 60×60", parcela: (4, 10)).comoObjeto!), topicos: topicos)
        let t = textoDeApagarParcela(parcela, parcela: Parcela(n: 4, de: 10), restantes: 10)
        #expect(t.titulo == "Porcelanato 60×60 (4/10)" && t.mensagem == "Esta parcela faz parte de uma compra em 10x no cartão.")
        #expect(t.soEsta == "Apagar só esta parcela" && t.compraToda == "Apagar a compra toda (10 parcelas)")
        #expect(textoDeApagarParcela(parcela, parcela: Parcela(n: 4, de: 10), restantes: 1).compraToda == "Apagar a compra toda (1 parcela)")
    }
}

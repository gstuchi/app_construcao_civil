import Testing
import SwiftUI
@testable import Custta
import CusttaNucleo

/* A base dos gráficos de mês (etapa 4, PR 2b, tarefa 2). Os testes conferem:
   - a geometria na conta do mockup (parte1.js:120-140);
   - a grade, com uma linha por divisão e nenhuma no zero;
   - os meses na linha de base do mockup, e o mês que encostaria em outro escondido;
   - os rótulos crescendo com a letra e parados em 19 pt, e os meses fixos inteiros, sem corte;
   - o mês escolhido em negrito, na cor do texto, e o fixo colado nele escondido, em toda letra e nas duas telas;
   - em toda letra, no 18 Pro (402 pt) e num iPhone de 375 pt (o SE, o 12 e o 13 mini), nas duas disposições: os meses e os
     valores cabem sem encostar uns nos outros nem na placa, e o primeiro e o último mês ficam sempre.
   Os rótulos ficam fora da árvore de acessibilidade, e a auditoria não os vê: estes testes ficam no lugar dela (conselho de
   09/12). O desenho é medido por pixel, no escuro, a 1x, com 24 meses de março de 2025 a fevereiro de 2027. Na base grande,
   os 3 meses fixos dessa série levam o ano, o caso mais largo; na comum, só o "nov" fica sem ele. */
@MainActor
struct BaseDosGraficosTests {
    /// Uma conta de 24 meses, com o maior de R$ 98 mil: na escala de 4 divisões, de R$ 30 mil a R$ 120 mil.
    private let meses: [String] = (0..<24).map { (i: Int) -> String in
        let n = i + 2
        return String(format: "%04d-%02d", 2025 + n / 12, n % 12 + 1)
    }

    /// A conta do mockup num gasto por mês de 12 meses no miolo do bloco do 18 Pro (334 pt), com o maior valor de 61,3 pt.
    @Test func geometriaNaContaDoMockup() {
        let g = GeometriaDaBase(largura: 334, altura: 190, corpo: 13, divisoes: 4, meses: 12, disposicao: .colunas,
                                maiorValor: 61.3)
        #expect(g.calha == 72)
        #expect(g.base == 163)
        #expect(g.miolo == CGRect(x: 72, y: 10, width: 254, height: 153))
        #expect(g.placa == CGRect(x: 66, y: 0, width: 268, height: 171))
        #expect(g.yDaLinha(4) == 10 && g.yDaLinha(2) == 86.5)
        #expect(abs(g.x(0) - (72 + 254.0 / 24)) < 1e-9 && abs(g.x(11) - (326 - 254.0 / 24)) < 1e-9)
        #expect(abs(g.baseDoValor(4) - 14.68) < 1e-9)
        #expect(g.baseDoMes == 184)
    }

    /// Na evolução, o primeiro mês fica na borda esquerda do miolo e o último na direita; um mês só fica no meio.
    @Test func pontosDePontaAPonta() {
        let g = GeometriaDaBase(largura: 334, altura: 190, corpo: 13, divisoes: 4, meses: 3, disposicao: .pontos, maiorValor: 50)
        #expect(g.x(0) == 60 && g.x(1) == 193 && g.x(2) == 326)
        let um = GeometriaDaBase(largura: 334, altura: 190, corpo: 13, divisoes: 4, meses: 1, disposicao: .pontos, maiorValor: 50)
        #expect(um.x(0) == 193)
    }

    /// O rótulo do mês fica centrado no mês; o que passaria da borda do miolo encosta nela (parte1.js:137-139).
    @Test func rotuloDoMesNaoSaiDoMiolo() {
        let g = GeometriaDaBase(largura: 334, altura: 190, corpo: 13, divisoes: 4, meses: 24, disposicao: .colunas,
                                maiorValor: 61.3)
        #expect(g.inicioDoMes(0, larguraDoRotulo: 40) == 72)
        #expect(g.inicioDoMes(23, larguraDoRotulo: 40) == 286)
        #expect(abs(g.inicioDoMes(12, larguraDoRotulo: 40) - (g.x(12) - 20)) < 1e-9)
    }

    /// Quem aparece: cada rótulo a 8 pt ou mais de todo outro que aparece; na disputa, ganha quem vem antes na prioridade.
    @Test func rotulosQueAparecemSemEncostar() {
        // O 1 fica a 4 pt do 0, e o 2 a 4 pt do 3: os dois do meio somem.
        #expect(rotulosQueAparecem([0...60, 64...120, 128...186, 190...250], prioridade: [0, 3, 1, 2]) == [0, 3])
        // A 8 pt, os dois ficam; a 7, fica só o que vem antes na prioridade.
        #expect(rotulosQueAparecem([0...60, 68...100], prioridade: [0, 1]) == [0, 1])
        #expect(rotulosQueAparecem([0...60, 67...100], prioridade: [1, 0]) == [1])
    }

    /// O texto dos meses fica na linha de base do mockup, 6 pt acima do fim (parte1.js:140): o "nov", sem perna, termina
    /// nela. Uma série de 9 meses de 2026 dá os fixos "mar/26", "jun", "ago" e "nov".
    @Test func mesesNaLinhaDeBaseDoMockup() throws {
        let nove = (3...11).map { String(format: "2026-%02d", $0) }
        let p = try pixels(BaseDoGrafico(meses: nove, escala: escalaRedonda(98_000, divisoes: 4), disposicao: .colunas) {
            EmptyView()
        }.frame(width: 334).dynamicTypeSize(.large))
        let fim = try bordasDaPlaca(p).fim
        let grupos = gruposDeTinta(p, colunas: 0..<p.w, linhas: (fim + 1)..<p.h)
        #expect(grupos.count == 4, "\(grupos)")
        let nov = try #require(grupos.last)
        let fundo = try #require(((fim + 1)..<p.h).last { y in nov.contains { x in tinta(p.em(x, y)) } })
        #expect(abs(fundo - (p.h - 6)) <= 1, "o \"nov\" termina na linha \(fundo), e a base é a \(p.h - 6)")
    }

    /// Os rótulos crescem com a letra até o xxxLarge e param ali, em 19 pt; na menor letra, 12 pt.
    @Test(arguments: [(DynamicTypeSize.xSmall, 12.0), (.large, 13), (.xxLarge, 17), (.xxxLarge, 19), (.accessibility1, 19),
                      (.accessibility5, 19)])
    func corpoDosRotulosParaEm19Pontos(_ letra: DynamicTypeSize, _ corpo: Double) {
        #expect(corpoDoEixo(letra) == corpo)
    }

    /// A base no miolo do bloco: a tela menos as bordas de 16 e o recuo de 18 do bloco, 334 pt no 18 Pro (402) e 307 num
    /// iPhone de 375 pt. Na letra de acessibilidade, 322 e 295, a largura do SVG do mockup (parte1.js:111), 12 pt menor que
    /// a do app, que guarda o recuo de 18 em toda letra (Blocos.swift:14, spec `:44`). A largura do app fica com o xxxLarge,
    /// que tem os mesmos rótulos de 19 pt e a mesma base grande. Em toda letra, nas duas telas e nas duas disposições:
    /// - a altura é a do mockup: 190 pt, ou 230 quando os rótulos param nos 19 pt, do xxxLarge em diante (a base grande);
    /// - os meses fixos não encostam uns nos outros: o vão entre eles tem 8 pt ou mais;
    /// - o primeiro mês começa no começo do miolo (a placa mais 6) e o último acaba 8 pt antes da borda direita: os dois
    ///   ficam sempre;
    /// - cada mês do meio fica centrado no seu mês, a 4 pt ou menos (a tinta do "j" de "jun" começa antes da letra). No 18 Pro
    ///   aparecem todos os fixos, 4, ou 3 na base grande; em 375 pt, o do meio que encostaria em outro some;
    /// - os valores (4, ou 2 na base grande) ficam à esquerda da placa, a 3 pt ou mais dela.
    @Test(arguments: DynamicTypeSize.allCases, [402, 375])
    func rotulosCabemSemEncostar(_ letra: DynamicTypeSize, _ tela: Int) throws {
        let grande = letra >= .xxxLarge, largura = tela - 32 - (letra.isAccessibilitySize ? 48 : 36)
        let indices = rotulosDoEixoX(meses, quantos: grande ? 3 : 4).map(\.indice)
        for disposicao in [DisposicaoDosMeses.colunas, .pontos] {
            let p = try pixels(base(letra, largura: largura, disposicao: disposicao))
            #expect(p.w == largura && p.h == (grande ? 230 : 190), "\(disposicao): \(p.w)×\(p.h)")
            let (placa, fimDaPlaca) = try bordasDaPlaca(p)
            // Os meses: tinta embaixo da placa, em grupos de colunas com menos de 4 pt de vão entre elas.
            let grupos = gruposDeTinta(p, colunas: 0..<p.w, linhas: (fimDaPlaca + 1)..<p.h)
            #expect(tela == 402 ? grupos.count == indices.count : (2...indices.count).contains(grupos.count),
                    "\(disposicao): \(grupos)")
            for (a, b) in zip(grupos, grupos.dropFirst()) {
                #expect(b.lowerBound - a.upperBound >= 8, "\(disposicao): \(a) e \(b)")
            }
            let calha = placa + 6, direita = largura - 8
            #expect(((calha - 1)...(calha + 3)).contains(grupos.first?.lowerBound ?? -1), "\(disposicao): \(grupos), calha \(calha)")
            #expect(((direita - 4)...(direita + 1)).contains(grupos.last?.upperBound ?? -1), "\(disposicao): \(grupos)")
            // O centro de cada mês do meio, na conta do mockup (parte1.js:121-124).
            let miolo = Double(direita - calha), n = Double(meses.count)
            let centros = indices.dropFirst().dropLast().map { i in
                Double(calha) + (disposicao == .colunas ? (Double(i) + 0.5) * miolo / n : Double(i) * miolo / (n - 1))
            }
            for g in grupos.dropFirst().dropLast() {
                let meio = Double(g.lowerBound + g.upperBound) / 2
                #expect(centros.contains { abs($0 - meio) <= 4 }, "\(disposicao): \(g) longe de \(centros)")
            }
            // Os valores: tinta à esquerda da placa, nenhuma nos 3 pt antes dela, e uma faixa de linhas por valor.
            let valores = faixasDeTinta(p, colunas: 0..<placa, linhas: 0..<fimDaPlaca)
            #expect(valores.count == (grande ? 2 : 4), "\(disposicao): \(valores)")
            let vao = gruposDeTinta(p, colunas: max(0, placa - 3)..<placa, linhas: 0..<fimDaPlaca)
            #expect(vao.isEmpty, "\(disposicao): tinta a menos de 3 pt da placa: \(vao)")
        }
    }

    /// Nenhum mês fixo sai cortado: no 18 Pro, onde todos aparecem, a tinta de cada um, na ordem, tem a largura do texto
    /// inteiro, medido sozinho na mesma letra, com folga de 3 pt. Fora da árvore de acessibilidade, o rótulo cortado não
    /// chegaria à auditoria (o `.textClipped`).
    @Test(arguments: [DynamicTypeSize.large, .xxxLarge, .accessibility5])
    func mesesInteirosSemCorte(_ letra: DynamicTypeSize) throws {
        let largura = 402 - 32 - (letra.isAccessibilitySize ? 48 : 36)
        let p = try pixels(base(letra, largura: largura))
        let grupos = gruposDeTinta(p, colunas: 0..<p.w, linhas: (try bordasDaPlaca(p).fim + 1)..<p.h)
        let inteiros = try rotulosDoEixoX(meses, quantos: letra >= .xxxLarge ? 3 : 4).map { r in
            let s = try pixels(Text(r.texto).font(.footnote.monospacedDigit()).dynamicTypeSize(min(letra, .xxxLarge)).fixedSize())
            let g = gruposDeTinta(s, colunas: 0..<s.w, linhas: 0..<s.h)
            return (g.last?.upperBound ?? 0) - (g.first?.lowerBound ?? 0) + 1
        }
        try #require(grupos.count == inteiros.count && inteiros.allSatisfy { $0 > 10 }, "\(inteiros), \(grupos)")
        for (g, inteiro) in zip(grupos, inteiros) { #expect(g.count >= inteiro - 3, "\(g) contra \(inteiro)") }
    }

    /// O mês escolhido (o "mar" de 2026, que não é fixo) ganha o rótulo dele, centrado no mês, em negrito e na cor do texto:
    /// a tinta mais forte da linha dos meses. O fixo colado nele (o "jun/26", a menos de 8 pt) some, e os outros ficam.
    @Test func mesEscolhidoEmNegritoNaCorDoTexto() throws {
        let p = try pixels(base(.large, largura: 334, escolhido: 12))
        let (placa, fim) = try bordasDaPlaca(p)
        let grupos = gruposDeTinta(p, colunas: 0..<p.w, linhas: (fim + 1)..<p.h)
        let centro = centroDoMes(12, calha: placa + 6, direita: 334 - 8)
        let escolhido = try #require(grupos.firstIndex { abs(Double($0.lowerBound + $0.upperBound) / 2 - centro) <= 4 },
                                     "nenhum mês em \(centro): \(grupos)")
        let fortes = grupos.map { forca(p, $0, linhas: (fim + 1)..<p.h) }
        #expect(fortes.indices.allSatisfy { $0 == escolhido || fortes[escolhido] - fortes[$0] >= 30 }, "\(fortes)")
        #expect(grupos.count == 4, "o mar/25, o nov, o escolhido e o fev/27: \(grupos)")
        // O negrito: a tinta do escolhido passa de 1,2 vez a do mesmo texto sem negrito, desenhado à parte.
        let solto = try pixels(Text("mar").font(.footnote.monospacedDigit()).foregroundStyle(.white).fixedSize())
        let tintaSolta = (0..<solto.w).flatMap { x in (0..<solto.h).map { solto.em(x, $0)[3] } }.reduce(0, +)
        let tintaDoEscolhido = grupos[escolhido].flatMap { x in ((fim + 1)..<p.h).map { p.em(x, $0)[3] } }.reduce(0, +)
        #expect(Double(tintaDoEscolhido) >= 1.2 * Double(tintaSolta), "o negrito: \(tintaDoEscolhido) e \(tintaSolta)")
        for (a, b) in zip(grupos, grupos.dropFirst()) { #expect(b.lowerBound - a.upperBound >= 8, "\(a) e \(b)") }
    }

    /// O escolhido colado no primeiro mês (o "abr", ao lado do "mar/25" preso à borda): o fixo some, e o primeiro rótulo da
    /// linha é o do escolhido, centrado no mês dele.
    @Test func mesEscolhidoColadoNoPrimeiro() throws {
        let p = try pixels(base(.large, largura: 334, escolhido: 1))
        let (placa, fim) = try bordasDaPlaca(p)
        let grupos = gruposDeTinta(p, colunas: 0..<p.w, linhas: (fim + 1)..<p.h)
        let primeiro = try #require(grupos.first)
        let centro = centroDoMes(1, calha: placa + 6, direita: 334 - 8)
        #expect(abs(Double(primeiro.lowerBound + primeiro.upperBound) / 2 - centro) <= 4, "\(grupos), o abr em \(centro)")
    }

    /// Em toda letra, nas duas telas e com o escolhido nas pontas, colado nelas ou no meio: nenhum rótulo a menos de 8 pt de
    /// outro, e o do escolhido sempre à vista (a tinta mais forte da linha). O escolhido esconde todo fixo que encostaria
    /// nele, também o primeiro e o último (parte1.js:229-233). As larguras são as do teste de cima: na letra de
    /// acessibilidade, as do SVG do mockup. Em 375 pt, com 295, o mês do meio escolhido encosta nos 3 fixos e fica sozinho na
    /// linha. No app, com 307, isso não acontece: a linha sai nos mesmos pixels da do xxxLarge.
    @Test(arguments: DynamicTypeSize.allCases, [402, 375])
    func mesEscolhidoSemEncostarEmTodaLetra(_ letra: DynamicTypeSize, _ tela: Int) throws {
        let largura = tela - 32 - (letra.isAccessibilitySize ? 48 : 36)
        for escolhido in [0, 1, 12, 22, 23] {
            let p = try pixels(base(letra, largura: largura, escolhido: escolhido))
            let fim = try bordasDaPlaca(p).fim
            let grupos = gruposDeTinta(p, colunas: 0..<p.w, linhas: (fim + 1)..<p.h)
            let sozinho = tela == 375 && letra.isAccessibilitySize && escolhido == 12
            #expect(sozinho ? grupos.count == 1 : grupos.count >= 2, "escolhido \(escolhido): \(grupos)")
            for (a, b) in zip(grupos, grupos.dropFirst()) {
                #expect(b.lowerBound - a.upperBound >= 8, "escolhido \(escolhido): \(a) e \(b)")
            }
            let fortes = grupos.map { forca(p, $0, linhas: (fim + 1)..<p.h) }
            #expect(fortes.filter { $0 >= 705 }.count == 1, "escolhido \(escolhido): \(fortes)")
        }
    }

    /// A grade: uma linha pontilhada por divisão (4, ou 2 na base grande), a de cima no topo do miolo (10 pt) e nenhuma no
    /// zero (parte1.js:133).
    /// Lida no miolo, longe dos cantos da placa: as linhas em que 10 pixels ou mais deixam de ser só a placa. Entre os
    /// pontos de cada linha, aparece a placa. Cada valor fica no meio da sua linha, com a linha de base 0,36 do corpo
    /// abaixo dela (parte1.js:134), e acaba 4 pt antes da placa: o texto vai até a calha menos 10, e a placa começa na
    /// calha menos 6. A placa tem os cantos redondos (parte1.js:131, `rx` 12).
    @Test(arguments: [DynamicTypeSize.large, .xxxLarge])
    func gradeComUmaLinhaPorDivisaoESemZero(_ letra: DynamicTypeSize) throws {
        let divisoes = escalaDosGraficos(98_000, letra: letra).divisoes
        let p = try pixels(base(letra, largura: 334))
        let (placa, fimDaPlaca) = try bordasDaPlaca(p)
        let colunas = (placa + 20)..<(p.w - 20)
        let linhas = (0..<fimDaPlaca).filter { y in colunas.filter { !perto(p.em($0, y), corDaPlaca) }.count >= 10 }
        let faixas = linhas.reduce(into: [ClosedRange<Int>]()) { faixas, y in
            if let ultima = faixas.last, y - ultima.upperBound < 3 { faixas[faixas.count - 1] = ultima.lowerBound...y }
            else { faixas.append(y...y) }
        }
        // A base fica 8 pt acima do fim da placa, e o miolo vai do topo (10 pt) até ela.
        let base = Double(fimDaPlaca - 8)
        #expect(faixas.count == divisoes, "\(faixas)")
        for (n, faixa) in faixas.enumerated() {
            let meio = Double(faixa.lowerBound + faixa.upperBound) / 2, esperado = 10 + (base - 10) * Double(n) / Double(divisoes)
            #expect(abs(meio - esperado) <= 1.5, "linha \(n): \(meio) contra \(esperado)")
            let soPlaca = colunas.filter { x in faixa.allSatisfy { perto(p.em(x, $0), corDaPlaca) } }
            #expect(soPlaca.count >= colunas.count / 4, "linha \(n): \(soPlaca.count) de \(colunas.count) só placa")
        }
        let valores = faixasDeTinta(p, colunas: 0..<placa, linhas: 0..<fimDaPlaca)
        try #require(valores.count == faixas.count, "\(valores) contra \(faixas)")
        for (valor, linha) in zip(valores, faixas) {
            let meio = Double(valor.lowerBound + valor.upperBound) / 2
            let naLinha = Double(linha.lowerBound + linha.upperBound) / 2
            #expect(abs(meio - naLinha) <= 2, "valor em \(valor), linha em \(linha)")
        }
        let fimDosValores = try #require(gruposDeTinta(p, colunas: 0..<placa, linhas: 0..<fimDaPlaca).last?.upperBound)
        #expect(((placa - 7)...(placa - 4)).contains(fimDosValores), "valores até \(fimDosValores), placa em \(placa)")
        let cantos = [p.em(placa, 0), p.em(p.w - 1, 0)]
        #expect(cantos.allSatisfy { $0[3] < 40 }, "cantos de cima da placa: \(cantos)")
    }

    /// Os valores do eixo Y: de cima para baixo, os da escala, do maior para o menor. Cada um sai inteiro, com a tinta da
    /// largura do texto medido sozinho na mesma letra (folga de 3 pt), e acaba de 4 a 7 pt antes da placa: o texto vai até a
    /// calha menos 10 (`text-anchor="end"`, parte1.js:136). O maior começa na borda do gráfico, que é a interna do bloco: a
    /// calha é o maior valor mais 10 (parte1.js:125-127). Fora da árvore de acessibilidade, um valor cortado ou trocado de
    /// linha não chegaria à auditoria.
    @Test(arguments: [DynamicTypeSize.large, .xxxLarge])
    func valoresInteirosNaOrdem(_ letra: DynamicTypeSize) throws {
        let escala = escalaDosGraficos(98_000, letra: letra)
        let p = try pixels(base(letra, largura: 334))
        let (placa, fimDaPlaca) = try bordasDaPlaca(p)
        let linhas = faixasDeTinta(p, colunas: 0..<placa, linhas: 0..<fimDaPlaca)
        try #require(linhas.count == escala.rotulos.count, "\(linhas)")
        for (faixa, texto) in zip(linhas, escala.rotulos.reversed()) {
            let tinta = gruposDeTinta(p, colunas: 0..<placa, linhas: faixa.lowerBound..<(faixa.upperBound + 1))
            let s = try pixels(Text(texto).font(.footnote.monospacedDigit()).dynamicTypeSize(letra).fixedSize())
            let g = gruposDeTinta(s, colunas: 0..<s.w, linhas: 0..<s.h)
            let inteiro = (g.last?.upperBound ?? 0) - (g.first?.lowerBound ?? 0) + 1
            let (comeco, fim) = (tinta.first?.lowerBound ?? -1, tinta.last?.upperBound ?? -1)
            #expect(abs(fim - comeco + 1 - inteiro) <= 3, "\(texto): tinta de \(comeco) a \(fim), o texto inteiro tem \(inteiro)")
            #expect(((placa - 7)...(placa - 4)).contains(fim), "\(texto) acaba em \(fim), e a placa começa em \(placa)")
        }
        let comeco = try #require(gruposDeTinta(p, colunas: 0..<placa, linhas: 0..<fimDaPlaca).first?.lowerBound)
        #expect(comeco <= 2, "o maior valor começa em \(comeco), e não na borda do gráfico")
    }

    /// Os meses crescem com a letra e param no xxxLarge, em 19 pt: a tinta deles no xxxLarge tem 1,3 vez ou mais a altura da
    /// letra padrão (19 / 13 dá 1,46), e na AX5 a mesma do xxxLarge. Fora da árvore de acessibilidade, uma letra fixa não
    /// chegaria à auditoria (o `.dynamicType`).
    @Test func rotulosCrescemEParamNoXXXLarge() throws {
        func alturaDosMeses(_ letra: DynamicTypeSize) throws -> Int {
            let p = try pixels(base(letra, largura: 334))
            let faixas = faixasDeTinta(p, colunas: 0..<p.w, linhas: (try bordasDaPlaca(p).fim + 1)..<p.h)
            return faixas.count == 1 ? faixas[0].count : -faixas.count
        }
        let padrao = try alturaDosMeses(.large), xxx = try alturaDosMeses(.xxxLarge), ax5 = try alturaDosMeses(.accessibility5)
        #expect(padrao > 6 && Double(xxx) >= 1.3 * Double(padrao) && ax5 == xxx,
                "large \(padrao), xxxLarge \(xxx), AX5 \(ax5)")
    }

    /// A escala dos gráficos de mês: 4 divisões até o xxLarge e 2 do xxxLarge em diante, com a base grande (spec `:477`).
    @Test(arguments: DynamicTypeSize.allCases) func escalaEmDuasDivisoesNaBaseGrande(_ letra: DynamicTypeSize) {
        #expect(escalaDosGraficos(98_000, letra: letra).rotulos.count == (letra >= .xxxLarge ? 2 : 4), "\(letra)")
    }

    // MARK: Auxiliares

    /// A base da série de 24 meses, com 2 divisões a partir do xxxLarge e 4 antes, como o bloco vai pedir.
    private func base(_ letra: DynamicTypeSize, largura: Int, disposicao: DisposicaoDosMeses = .colunas,
                      escolhido: Int? = nil) -> some View {
        BaseDoGrafico(meses: meses, escala: escalaDosGraficos(98_000, letra: letra),
                      disposicao: disposicao, escolhido: escolhido) { EmptyView() }
            .frame(width: CGFloat(largura))
            .dynamicTypeSize(letra)
    }

    /// A tinta mais clara de um rótulo, no escuro: a maior soma de R, G e B. O texto (#EAFFF6) dá 735; o secundário do vidro
    /// (#D6E8E0), 670.
    private func forca(_ p: (w: Int, h: Int, em: (Int, Int) -> [Int]), _ grupo: ClosedRange<Int>, linhas: Range<Int>) -> Int {
        grupo.flatMap { x in linhas.map { y in p.em(x, y)[0...2].reduce(0, +) } }.max() ?? 0
    }

    /// O centro do mês `i` da série de 24, nas colunas, na conta do mockup (parte1.js:179 e :186).
    private func centroDoMes(_ i: Int, calha: Int, direita: Int) -> Double {
        Double(calha) + (Double(i) + 0.5) * Double(direita - calha) / Double(meses.count)
    }

    /// A placa do escuro (#04100C a 58%) sobre o vazio, pré-multiplicada.
    private let corDaPlaca = [2, 9, 7, 148]

    private func perto(_ pixel: [Int], _ esperado: [Int]) -> Bool { zip(pixel, esperado).allSatisfy { abs($0 - $1) <= 2 } }

    /// A coluna onde a placa começa (a calha menos 6), lida na linha 30, entre os valores e longe do canto; e a primeira
    /// linha embaixo dela (a base mais 8), lida 20 pt para dentro.
    private func bordasDaPlaca(_ p: (w: Int, h: Int, em: (Int, Int) -> [Int])) throws -> (inicio: Int, fim: Int) {
        let inicio = try #require((0..<p.w).first { perto(p.em($0, 30), corDaPlaca) }, "sem placa na linha 30")
        let fim = try #require((0..<p.h).first { p.em(inicio + 20, $0)[3] == 0 }, "a placa não acaba")
        return (inicio, fim)
    }

    /// Tinta de texto sobre o vazio: o pixel não é transparente.
    private func tinta(_ pixel: [Int]) -> Bool { pixel[3] > 40 }

    /// As colunas com tinta nas linhas dadas, juntas em grupos quando o vão entre elas é menor que 4 pt.
    private func gruposDeTinta(_ p: (w: Int, h: Int, em: (Int, Int) -> [Int]), colunas: Range<Int>,
                               linhas: Range<Int>) -> [ClosedRange<Int>] {
        let comTinta = colunas.filter { x in linhas.contains { y in tinta(p.em(x, y)) } }
        return comTinta.reduce(into: [ClosedRange<Int>]()) { grupos, x in
            if let ultimo = grupos.last, x - ultimo.upperBound < 4 { grupos[grupos.count - 1] = ultimo.lowerBound...x }
            else { grupos.append(x...x) }
        }
    }

    /// As linhas com tinta nas colunas dadas, juntas em faixas quando o vão entre elas é menor que 4 pt.
    private func faixasDeTinta(_ p: (w: Int, h: Int, em: (Int, Int) -> [Int]), colunas: Range<Int>,
                               linhas: Range<Int>) -> [ClosedRange<Int>] {
        let comTinta = linhas.filter { y in colunas.contains { x in tinta(p.em(x, y)) } }
        return comTinta.reduce(into: [ClosedRange<Int>]()) { faixas, y in
            if let ultima = faixas.last, y - ultima.upperBound < 4 { faixas[faixas.count - 1] = ultima.lowerBound...y }
            else { faixas.append(y...y) }
        }
    }

    /// Os pixels RGBA (pré-multiplicados) de uma vista, no escuro, a 1x: a largura, a altura e o pixel em (x, y).
    private func pixels(_ conteudo: some View) throws -> (w: Int, h: Int, em: (Int, Int) -> [Int]) {
        let r = ImageRenderer(content: conteudo.environment(\.paleta, Paleta()).environment(\.colorScheme, .dark))
        r.scale = 1
        let imagem = try #require(r.cgImage)
        let (w, h) = (imagem.width, imagem.height)
        var rgba = [UInt8](repeating: 0, count: w * h * 4)
        rgba.withUnsafeMutableBytes { bytes in
            CGContext(data: bytes.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)?
                .draw(imagem, in: CGRect(x: 0, y: 0, width: w, height: h))
        }
        let copia = rgba
        return (w, h, { x, y in (0..<4).map { Int(copia[(y * w + x) * 4 + $0]) } })
    }
}

import XCTest

/* O laudo das marcas do gasto por mês (2b; spec da etapa 4, "Laudo das marcas"): as barras a 3:1 com o fundo delas, nos
   dois temas e nos vidros Transparente e Fosco. A `BarraApagada` conta como dado. O fundo de cada barra é a placa do
   gráfico: a grade e a linha da base saem dos dois prints (`-custta.gradeApagada YES`, só Debug), como o fundo de cada
   pedaço do anel é a placa. Sem isso, onde a barra cobre uma linha, o fundo medido é a linha (a sonda de 10/12: de 2,3 a
   2,5:1 contra a grade e 1,4:1 contra a linha da base, no escuro).
   As duas obras dão as quatro formas. A Casa Alphaville (v1) tem as pagas, a acesa (este mês) e os meses a vencer, com
   a hachura e o contorno tracejado, que o `medirMarcas` separa em mais de uma marca por mês. A Casa Morumbi (a7) tem as
   pagas, a acesa e os 3 meses sem gasto, no traço. A tela para pelo gancho do bloco, como no laudo de leitura do mês.
   O teste mora na classe do laudo da análise, no job dela, o `laudo-etapa4`: o `laudo-etapa4-b`, com o laudo dos
   Gráficos, não tem folga para ele (a regra do plano para a cena que sobra, no parecer do Prumo de 11/12). */

extension LeituraDaAnaliseUITests {
    /// O destaque do catálogo (scripts/cores-app-ios.mjs:31), no escuro e no claro: a cor da barra acesa.
    static let destaqueDasBarras: [String: (r: Int, g: Int, b: Int)] = ["escuro": (0x3A, 0xD1, 0x7E),
                                                                        "claro": (0x17, 0x7A, 0x4A)]

    /// As marcas de uma cena por forma: a acesa, pela cor do destaque (a até 28 por canal, a tolerância do anel); as a
    /// vencer, as que ficam à direita dela (os meses depois deste); os meses sem gasto, pelo traço de até 3,5 pt de altura;
    /// e as pagas, as outras.
    struct MarcasDasBarras {
        var acesas: [LaudoDeContraste.Palavra] = []
        var aVencer: [LaudoDeContraste.Palavra] = []
        var semGasto: [LaudoDeContraste.Palavra] = []
        var pagas: [LaudoDeContraste.Palavra] = []

        init(_ marcas: [LaudoDeContraste.Palavra], destaque: (r: Int, g: Int, b: Int)) {
            func distancia(_ m: LaudoDeContraste.Palavra) -> Int {
                max(abs(Int(m.cor.r) - destaque.r), abs(Int(m.cor.g) - destaque.g), abs(Int(m.cor.b) - destaque.b))
            }
            acesas = marcas.filter { distancia($0) <= 28 }
            let borda = acesas.map(\.caixa.maxX).max() ?? .infinity
            for m in marcas where distancia(m) > 28 {
                if m.caixa.minX >= borda - 0.5 {
                    aVencer.append(m)
                } else if m.caixa.height <= 3.5 {
                    semGasto.append(m)
                } else {
                    pagas.append(m)
                }
            }
        }
    }

    /// Quantos meses a série de uma obra datada em dias a partir de hoje tem antes deste e depois dele: do mês do
    /// primeiro gasto ao do último, pela conta de dias do app (`gastosDaVitrine`: o calendário gregoriano, no fuso do
    /// aparelho).
    static func mesesDaSerie(primeiro: Int, ultimo: Int, hoje: Date = Date()) -> (antes: Int, depois: Int) {
        let calendario = Calendar(identifier: .gregorian)
        func mes(_ dias: Int) -> Date {
            calendario.dateInterval(of: .month, for: calendario.date(byAdding: .day, value: dias, to: hoje)!)!.start
        }
        return (calendario.dateComponents([.month], from: mes(primeiro), to: mes(0)).month!,
                calendario.dateComponents([.month], from: mes(0), to: mes(ultimo)).month!)
    }

    /// O laudo das marcas do gasto por mês: cada forma conferida pela série da obra, e cada marca a 3:1 com a placa
    /// atrás.
    @MainActor func testMarcasDoGastoPorMes() {
        // A série de cada obra, em meses antes deste e depois dele, e as pagas e os traços onde eles não mudam com o
        // dia. A a7 data os gastos por mês (`meses()`, TransporteFalsoApp.swift): 20 pagos e 3 sem gasto antes deste, e
        // nenhum depois, em todo dia. A v1 os data em dias a partir de hoje (de -424 a +175, VitrineDaObra.swift), e a
        // série muda com o dia (a conta da Lupa, 11/12): perto da virada do mês, os 4 primeiros gastos caem num mês só,
        // a série perde um mês, o topo da escala sobe de 240 para 400 mil, e uma paga de R$ 6.150 desce a 2,35 pt, a
        // altura do traço. Por isso a v1 conta os meses pela coluna de cada marca, e não pela altura. A conta dela sai
        // a cada cena, logo depois dos prints, para a meia-noite no meio do laudo não a desencontrar da conta do app.
        let pagasESemGasto = ["a7": (pagas: 20, semGasto: 3)]
        var falhas: [String] = []
        for obra in ["v1", "a7"] {
            for tema in temas {
                for vidro in ["transparente", "fosco"] {
                    let nome = "marcas, gasto por mês, \(obra), \(tema), \(vidro)"
                    guard let marcas = marcasDoGastoPorMes(nome, obra: obra, tema: tema, vidro: vidro) else { continue }
                    let formas = MarcasDasBarras(marcas, destaque: Self.destaqueDasBarras[tema]!)
                    let serie = obra == "v1" ? Self.mesesDaSerie(primeiro: -424, ultimo: 175) : (antes: 23, depois: 0)
                    conferirColunas(nome, formas, serie: serie)
                    if let par = pagasESemGasto[obra] {
                        XCTAssertEqual(formas.pagas.count, par.pagas, "\(nome): uma barra por mês pago")
                        XCTAssertEqual(formas.semGasto.count, par.semGasto, "\(nome): um traço por mês sem gasto")
                    }
                    let porForma = [("acesa", formas.acesas), ("paga", formas.pagas), ("sem gasto", formas.semGasto),
                                    ("a vencer", formas.aVencer)]
                    for (forma, lista) in porForma where !lista.isEmpty {
                        let notas = lista.map(\.nota)
                        Swift.print(String(format: "marcas | %@ | %@ × %d | nota %.2f a %.2f", nome, forma, lista.count,
                                           notas.min()!, notas.max()!))
                        falhas += lista.filter { $0.nota < Self.portaoDasMarcas }.map { m in
                            String(format: "%@: %@ %@ em %.0f,%.0f fica em %.2f:1 (pior pixel %.2f:1)", nome, forma, m.corHex,
                                   m.caixa.minX, m.caixa.minY, m.nota, m.minimo)
                        }
                    }
                }
            }
        }
        XCTAssertTrue(falhas.isEmpty, "Abaixo de \(Self.portaoDasMarcas):1:\n" + falhas.joined(separator: "\n"))
    }

    /// Confere as marcas de uma cena pela coluna de cada uma, contada da acesa pelo passo das barras: uma acesa, uma
    /// barra em cada mês antes deste, ao menos uma marca em cada mês depois dele (a hachura e o tracejado de um mês a
    /// vencer saem em mais de uma), e nenhuma fora da série. A barra tem 62% da coluna: o centro de cada marca cai na
    /// coluna dela.
    @MainActor func conferirColunas(_ nome: String, _ formas: MarcasDasBarras, serie: (antes: Int, depois: Int)) {
        XCTAssertEqual(formas.acesas.count, 1, "\(nome): a barra deste mês, acesa")
        let antes = (formas.pagas + formas.semGasto).sorted { $0.caixa.midX < $1.caixa.midX }
        guard formas.acesas.count == 1, let acesa = formas.acesas.first?.caixa, !antes.isEmpty else {
            XCTFail("\(nome): sem a acesa ou sem barra antes dela, as colunas ficam sem conta")
            return
        }
        let centros = antes.map(\.caixa.midX) + [acesa.midX]
        let distancias = zip(centros.dropFirst(), centros).map { $0 - $1 }.sorted()
        let passo = distancias[distancias.count / 2]                     // a mediana: o passo das colunas
        func coluna(_ marca: LaudoDeContraste.Palavra) -> Int {
            Int(((marca.caixa.midX - acesa.midX) / passo).rounded())
        }
        XCTAssertEqual(antes.map(coluna), Array(stride(from: -serie.antes, through: -1, by: 1)),
                       "\(nome): uma barra em cada um dos \(serie.antes) meses antes deste (passo de \(passo) pt)")
        XCTAssertEqual(Set(formas.aVencer.map(coluna)), Set(stride(from: 1, through: serie.depois, by: 1)),
                       "\(nome): marcas em cada um dos \(serie.depois) meses depois deste, e em nenhum outro")
    }

    /// Abre o gasto por mês pelo gancho do bloco duas vezes, com e sem as marcas, sempre sem a grade e a linha da base, e
    /// mede as marcas no quadro do gráfico. Registra o quadro e quantas marcas; anexa o print normal com elas.
    @MainActor func marcasDoGastoPorMes(_ nome: String, obra: String, tema: String,
                                        vidro: String) -> [LaudoDeContraste.Palavra]? {
        let argumentos = ["-custta.tema", tema, "-custta.vidro", vidro, "-custta.blocoNoAlto", "gastoPorMes",
                          "-custta.gradeApagada", "YES"] + piorMomento
        func fotografar(apagadas: Bool) -> (foto: XCUIScreenshot, quadro: CGRect, largura: CGFloat)? {
            let app = abrirApp(conta: "senha", dados: "analise", abrir: "graficos:\(obra)",
                               argumentos: argumentos + (apagadas ? ["-custta.marcasApagadas", "YES"] : []))
            defer { app.terminate() }
            let grafico = app.elemento("gastoPorMes")
            guard grafico.waitForExistence(timeout: 30) else {
                XCTFail("\(nome): o gasto por mês não apareceu")
                return nil
            }
            Thread.sleep(forTimeInterval: 3)                               // o vidro e o gancho assentam
            return (XCUIScreen.main.screenshot(), grafico.frame, app.frame.width)
        }
        guard let normal = fotografar(apagadas: false), let semMarcas = fotografar(apagadas: true) else { return nil }
        guard normal.quadro == semMarcas.quadro else {
            XCTFail("\(nome): o gráfico mudou de lugar entre os prints (\(normal.quadro) e \(semMarcas.quadro))")
            return nil
        }
        let imagem = normal.foto.image.cgImage!
        let escala = CGFloat(imagem.width) / normal.largura
        let marcas: [LaudoDeContraste.Palavra]
        do {
            marcas = try LaudoDeContraste.medirMarcas(normal: Retrato(imagem), semMarcas: Retrato(semMarcas.foto.image.cgImage!),
                                                      escala: escala, em: [normal.quadro])
        } catch {
            XCTFail("\(nome): \(error)")
            return nil
        }
        anexar(nome, normal.foto.image, marcas, escala, portao: Self.portaoDasMarcas, tipo: "marcas")
        Swift.print(String(format: "marcas | %@ | quadro %.0f,%.0f %.0f×%.0f | %d marcas", nome, normal.quadro.minX,
                           normal.quadro.minY, normal.quadro.width, normal.quadro.height, marcas.count))
        return marcas
    }
}

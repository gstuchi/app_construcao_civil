import XCTest

/* As marcas do anel dos Gráficos (2a): medidas desde a tarefa 3 e cobradas na tarefa 8. O `medirMarcas` junta os pixels de
   marca por vizinhança, mas os pedaços do anel se tocam e, no escuro, os crescentes do aro também viram marca: o anel
   inteiro dá um grupo só, com a cor do maior. Aqui a conta é por cor. Os pixels de marca da coroa que casam com uma das 7
   cores dos pedaços (as do catálogo, scripts/cores-app-ios.mjs:119-125), a até 28 por canal (a tolerância do miolo),
   entram na conta; o resto (os crescentes do aro e o serrilhado) fica fora. O `medirMarcas` entra só pela guarda de cena.
   O teste mora na classe do laudo dos Gráficos, no job dela, o `laudo-etapa4-b` (#163). */

extension LaudoDeContraste {
    /// As 7 cores dos pedaços (Grafico1 a Grafico6 e GraficoOutros), no escuro e no claro, do catálogo.
    static let coresDoAnel: [String: [(r: UInt8, g: UInt8, b: UInt8)]] = [
        "escuro": [(0x19, 0x9E, 0x70), (0x39, 0x87, 0xE5), (0xD5, 0x51, 0x81), (0x90, 0x85, 0xE9), (0xD9, 0x59, 0x26),
                   (0x14, 0xA3, 0xC7), (0x8F, 0xA8, 0x9C)],
        "claro": [(0x10, 0x97, 0x6A), (0x2A, 0x78, 0xD6), (0xD1, 0x4F, 0x86), (0x62, 0x50, 0xD6), (0xDC, 0x5A, 0x1E),
                  (0x0C, 0x86, 0xA4), (0x5E, 0x7A, 0x6E)],
    ]

    /// O anel na tela, em pontos: o centro e a escala da caixa (o lado do anel, sem a placa, sobre os 240 do mockup). O
    /// traço vai do raio 86 ao 114 da caixa de 240; o aro, de 16,5 pt, fica no começo de cada pedaço.
    struct AnelNaTela {
        let centro: CGPoint
        let escala: CGFloat
    }

    /// Uma das cores do anel medida: qual (0 a 5, as cores; 6, "Outros"), quantos pixels de marca casaram com ela, e a
    /// marca, com a cor lida (a mediana desses pixels), a nota e o pior pixel.
    struct CorDoAnel {
        let indice: Int
        let pixels: Int
        let marca: Palavra
    }

    /// O que a medida do anel devolve: as cores achadas e, para o registro, quantos grupos o `medirMarcas` cru acha,
    /// quantos pixels mudam longe das marcas (o que a guarda conta), e quantos pixels da coroa, no print sem marcas, ficam
    /// longe da placa (de quantos medidos).
    struct LaudoDoAnel {
        let cores: [CorDoAnel]
        let grupos: Int
        let longe: Int
        let foraDaPlaca: Int
        let medidosNaPlaca: Int
    }

    /// Mede as marcas do anel por cor. A guarda é a do `medirMarcas`, no quadro do anel (a placa inteira): longe das marcas,
    /// os dois prints têm de ser iguais. Cada pixel da coroa que muda mais que o limiar da letra entre os prints e casa com
    /// uma das `cores` conta para ela. A nota de cada cor é a do `medirMarcas`: o percentil 1 do contraste da cor lida
    /// contra o print sem marcas, no mesmo pixel e nos de 2 px em volta.
    ///
    /// O fundo do anel é a placa: no print sem marcas, a coroa (a 2 pt das bordas do traço, longe do serrilhado) tem de ficar
    /// a até `ruido` da placa lida no raio 120, no mesmo ângulo. Ficam de fora a caixa das 12 h (o entalhe entre o último
    /// pedaço e o primeiro, onde o trilho fica, e o aro do primeiro) e os discos do aro, que ficam nos dois prints. O começo
    /// de cada pedaço sai do print normal: na linha do meio do traço, onde a cor muda; o aro tem o centro 14 pt adiante.
    static func medirOAnel(normal: Retrato, semMarcas: Retrato, escala: CGFloat, quadro: CGRect, anel: AnelNaTela,
                           cores: [(r: UInt8, g: UInt8, b: UInt8)]) throws -> LaudoDoAnel {
        let grupos = try medirMarcas(normal: normal, semMarcas: semMarcas, escala: escala, em: [quadro]).count
        let w = normal.largura, h = normal.altura, a = normal.rgba, b = semMarcas.rgba
        let e = anel.escala * escala                                  // pixels por ponto da caixa de 240
        let cx = anel.centro.x * escala, cy = anel.centro.y * escala
        func distancia(_ k: Int, _ c: (r: UInt8, g: UInt8, b: UInt8)) -> Int {
            max(abs(Int(a[k]) - Int(c.r)), abs(Int(a[k + 1]) - Int(c.g)), abs(Int(a[k + 2]) - Int(c.b)))
        }
        func cor(_ k: Int) -> Int? {
            var melhor: Int?, menor = 29
            for (i, c) in cores.enumerated() where distancia(k, c) < menor { menor = distancia(k, c); melhor = i }
            return melhor
        }
        func muda(_ k: Int) -> Int {
            max(abs(Int(a[k]) - Int(b[k])), abs(Int(a[k + 1]) - Int(b[k + 1])), abs(Int(a[k + 2]) - Int(b[k + 2])))
        }
        func ponto(_ angulo: Double, _ raio: Double) -> (x: Int, y: Int) {
            (Int((Double(cx) + raio * sin(angulo)).rounded(.down)), Int((Double(cy) - raio * cos(angulo)).rounded(.down)))
        }

        // Os pixels de marca do quadro (para a guarda) e os da coroa, por cor.
        let x0 = max(0, Int(quadro.minX * escala)), x1 = min(w, Int(quadro.maxX * escala))
        let y0 = max(0, Int(quadro.minY * escala)), y1 = min(h, Int(quadro.maxY * escala))
        var marca = [Bool](repeating: false, count: w * h)
        var porCor = [[Int]](repeating: [], count: cores.count)
        let r0 = 86 * e, r1 = 114 * e
        for y in y0..<y1 {
            for x in x0..<x1 {
                let i = y * w + x
                guard muda(i * 4) > limiarDaLetra else { continue }
                marca[i] = true
                let dx = CGFloat(x) + 0.5 - cx, dy = CGFloat(y) + 0.5 - cy, d2 = dx * dx + dy * dy
                if d2 >= r0 * r0, d2 <= r1 * r1, let c = cor(i * 4) { porCor[c].append(i) }
            }
        }
        // Longe das marcas (mais de 2 pt), o que mudou mais que o ruído: a conta da guarda, para o registro.
        let perto = dilatar(marca, w, h, rx: Int(2 * escala), ry: Int(2 * escala))
        var longe = 0
        for y in y0..<y1 { for x in x0..<x1 where !perto[y * w + x] && muda((y * w + x) * 4) > ruido { longe += 1 } }

        var achadas: [CorDoAnel] = []
        for (indice, membros) in porCor.enumerated() where !membros.isEmpty {
            func mediana(_ canal: Int) -> UInt8 { membros.map { a[$0 * 4 + canal] }.sorted()[membros.count / 2] }
            let lida = (r: mediana(0), g: mediana(1), b: mediana(2))
            let lt = luminancia(lida.r, lida.g, lida.b)
            var notas: [Double] = []
            notas.reserveCapacity(membros.count * 5)
            for i in membros {
                let x = i % w, y = i / w
                for (dx, dy) in [(0, 0), (-2, 0), (2, 0), (0, -2), (0, 2)] {
                    let vx = x + dx, vy = y + dy
                    guard vx >= 0, vx < w, vy >= 0, vy < h else { continue }
                    let v = (vy * w + vx) * 4
                    notas.append(contraste(lt, luminancia(b[v], b[v + 1], b[v + 2])))
                }
            }
            notas.sort()
            let xs = membros.map { $0 % w }, ys = membros.map { $0 / w }
            let caixa = CGRect(x: CGFloat(xs.min()!) / escala, y: CGFloat(ys.min()!) / escala,
                               width: CGFloat(xs.max()! - xs.min()! + 1) / escala, height: CGFloat(ys.max()! - ys.min()! + 1) / escala)
            achadas.append(CorDoAnel(indice: indice, pixels: membros.count,
                                     marca: Palavra(caixa: caixa, cor: lida, nota: notas[notas.count / 100], minimo: notas[0])))
        }

        // O começo de cada pedaço, na linha do meio do traço (raio 100), no print normal: onde a cor muda, depois da caixa
        // das 12 h. O aro tem o centro na ponta redonda do começo, 14 pt adiante.
        let meio = 100 * Double(e), passo = 0.5 / meio
        var aros: [(x: Double, y: Double)] = []
        var anterior: Int?
        var angulo = 0.0
        while angulo < 2 * Double.pi {
            let p = ponto(angulo, meio)
            if p.x >= 0, p.x < w, p.y >= 0, p.y < h, let c = cor((p.y * w + p.x) * 4) {
                if let anterior, c != anterior, angulo > 0.2 {
                    let centro = angulo + 14.0 / 100
                    aros.append((Double(cx) + meio * sin(centro), Double(cy) - meio * cos(centro)))
                }
                anterior = c
            }
            angulo += passo
        }
        // A coroa no print sem marcas contra a placa no raio 120, no mesmo ângulo.
        let dentro = 88 * e, fora = 112 * e, raioDoAro = Double(16.5 * e + 1.5 * escala)
        let caixaDas12 = CGRect(x: cx - 16 * e, y: cy - 118 * e, width: 49 * e, height: 36 * e)
        var foraDaPlaca = 0, medidos = 0
        for y in Int(cy - fora)...Int(cy + fora) {
            for x in Int(cx - fora)...Int(cx + fora) {
                guard x >= 0, x < w, y >= 0, y < h else { continue }
                let dx = Double(x) + 0.5 - Double(cx), dy = Double(y) + 0.5 - Double(cy), d2 = dx * dx + dy * dy
                guard d2 >= Double(dentro * dentro), d2 <= Double(fora * fora) else { continue }
                guard !caixaDas12.contains(CGPoint(x: CGFloat(x) + 0.5, y: CGFloat(y) + 0.5)) else { continue }
                guard !aros.contains(where: { ($0.x - Double(x) - 0.5) * ($0.x - Double(x) - 0.5)
                    + ($0.y - Double(y) - 0.5) * ($0.y - Double(y) - 0.5) <= raioDoAro * raioDoAro }) else { continue }
                let placa = ponto(atan2(dx, -dy), 120 * Double(e))
                guard placa.x >= 0, placa.x < w, placa.y >= 0, placa.y < h else { continue }
                let k = (y * w + x) * 4, p = (placa.y * w + placa.x) * 4
                medidos += 1
                if max(abs(Int(b[k]) - Int(b[p])), abs(Int(b[k + 1]) - Int(b[p + 1])), abs(Int(b[k + 2]) - Int(b[p + 2]))) > ruido {
                    foraDaPlaca += 1
                }
            }
        }
        return LaudoDoAnel(cores: achadas, grupos: grupos, longe: longe, foraDaPlaca: foraDaPlaca, medidosNaPlaca: medidos)
    }
}

extension LeituraDosGraficosUITests {
    /// O laudo das marcas do anel dos Gráficos (spec da etapa 4, "Laudo das marcas"): os 7 pedaços da Casa Alphaville (os 6
    /// maiores e "Outros") a 3:1 com a placa atrás deles, nos dois temas e nos vidros Transparente e Fosco, com o anel
    /// parado a 240 pt. Cada cena sai em dois prints, um normal e um com as marcas apagadas (`-custta.marcasApagadas`, só
    /// Debug): a tinta dos pedaços some, o trilho é furado pela forma deles, e o aro fica nos dois.
    @MainActor func testMarcasDoAnel() {
        var falhas: [String] = []
        for tema in temas {
            for vidro in ["transparente", "fosco"] {
                let nome = "marcas, anel dos gráficos, \(tema), \(vidro)"
                guard let laudo = laudoDoAnel(nome, abrir: "graficos:v1", tema: tema, argumentos: ["-custta.vidro", vidro] + piorMomento)
                else { continue }
                XCTAssertEqual(laudo.cores.map(\.indice), Array(0...6), "\(nome): as 7 cores dos pedaços")
                for cor in laudo.cores where cor.pixels < 1_000 {
                    XCTFail("\(nome): a cor \(cor.marca.corHex) tem só \(cor.pixels) pixels")
                }
                XCTAssertEqual(laudo.foraDaPlaca, 0, "\(nome): o fundo da coroa, no print sem marcas, é a placa "
                               + "(\(laudo.foraDaPlaca) de \(laudo.medidosNaPlaca) pixels longe dela)")
                falhas += laudo.cores.filter { $0.marca.nota < Self.portaoDasMarcas }.map { c in
                    "\(nome): a cor \(c.marca.corHex) fica em " + String(format: "%.2f:1 (pior pixel %.2f:1)", c.marca.nota, c.marca.minimo)
                }
            }
        }
        XCTAssertTrue(falhas.isEmpty, "Abaixo de \(Self.portaoDasMarcas):1:\n" + falhas.joined(separator: "\n"))
    }

    /// Abre os Gráficos pelo gancho duas vezes, com e sem as marcas, fotografa o anel e o mede por cor. Registra cada cor, os
    /// grupos do `medirMarcas` cru, a conta da guarda e a coroa contra a placa; anexa o print normal com as marcas.
    @MainActor func laudoDoAnel(_ nome: String, abrir: String, tema: String, argumentos: [String]) -> LaudoDeContraste.LaudoDoAnel? {
        func fotografar(apagadas: Bool) -> (foto: XCUIScreenshot, quadro: CGRect, largura: CGFloat)? {
            let app = abrirApp(conta: "senha", dados: "analise", abrir: abrir,
                               argumentos: ["-custta.tema", tema] + argumentos + (apagadas ? ["-custta.marcasApagadas", "YES"] : []))
            defer { app.terminate() }
            let anel = app.elemento("anelDosGraficos")
            guard anel.waitForExistence(timeout: 30) else {
                XCTFail("\(nome): o anel não apareceu")
                return nil
            }
            Thread.sleep(forTimeInterval: 2)                               // o vidro assenta
            return (XCUIScreen.main.screenshot(), anel.frame, app.frame.width)
        }
        guard let normal = fotografar(apagadas: false), let semMarcas = fotografar(apagadas: true) else { return nil }
        let imagem = normal.foto.image.cgImage!
        let escala = CGFloat(imagem.width) / normal.largura
        // O quadro do anel é a largura do bloco e a altura da placa, 8 pt maior que o anel de cada lado.
        let quadro = normal.quadro
        let anel = LaudoDeContraste.AnelNaTela(centro: CGPoint(x: quadro.midX, y: quadro.midY), escala: (quadro.height - 16) / 240)
        let laudo: LaudoDeContraste.LaudoDoAnel
        do {
            laudo = try LaudoDeContraste.medirOAnel(normal: Retrato(imagem), semMarcas: Retrato(semMarcas.foto.image.cgImage!),
                                                    escala: escala, quadro: quadro, anel: anel,
                                                    cores: LaudoDeContraste.coresDoAnel[tema]!)
        } catch {
            XCTFail("\(nome): \(error)")
            return nil
        }
        anexar(nome, normal.foto.image, laudo.cores.map(\.marca), escala, portao: Self.portaoDasMarcas, tipo: "marcas")
        Swift.print(String(format: "marcas | %@ | anel %.0f pt em %.0f,%.0f | %d grupos crus | %d pixels longe das marcas | "
                           + "coroa: %d de %d longe da placa", nome, quadro.height - 16, quadro.minX, quadro.minY, laudo.grupos,
                           laudo.longe, laudo.foraDaPlaca, laudo.medidosNaPlaca))
        for cor in laudo.cores {
            Swift.print(String(format: "marcas | %@ | cor %d %@ | %d px | nota %.2f | pior %.2f", nome, cor.indice, cor.marca.corHex,
                               cor.pixels, cor.marca.nota, cor.marca.minimo))
        }
        return laudo
    }
}

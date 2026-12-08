import XCTest

/* O anel dos Gráficos no print da tela (2a, tarefa 4): as cores ao longo do meio do traço e a sequência delas. Numa
   `extension XCTestCase`, para as classes da pasta. */
extension XCTestCase {
    /// As cores ao longo do meio do traço do anel, de grau em grau a partir do topo, no print da tela: a cor do catálogo
    /// (escuro) mais perto, a até 28 por canal, ou nil (trilho, aro, emenda).
    @MainActor func coresAoLongoDoAnel(_ anel: XCUIElement, app: XCUIApplication) -> [Int?] {
        let imagem = XCUIScreen.main.screenshot().image.cgImage!
        let retrato = Retrato(imagem), escala = Double(imagem.width) / Double(app.frame.width)
        // O quadro do anel é a largura do bloco e a altura da placa, 8 pt maior que o anel de cada lado.
        let quadro = anel.frame, raio = 100 * Double(quadro.height - 16) / 240 * escala
        let cx = Double(quadro.midX) * escala, cy = Double(quadro.midY) * escala
        let cores = LaudoDeContraste.coresDoAnel["escuro"]!
        return (0..<360).map { grau in
            let angulo = Double(grau) * .pi / 180
            let x = Int((cx + raio * sin(angulo)).rounded(.down)), y = Int((cy - raio * cos(angulo)).rounded(.down))
            let k = (y * retrato.largura + x) * 4
            let distancias = cores.map { c in
                max(abs(Int(retrato.rgba[k]) - Int(c.r)), abs(Int(retrato.rgba[k + 1]) - Int(c.g)),
                    abs(Int(retrato.rgba[k + 2]) - Int(c.b)))
            }
            let menor = distancias.min()!
            return menor <= 28 ? distancias.firstIndex(of: menor) : nil
        }
    }

    /// A sequência das cores achadas, sem repetir as seguidas e sem os nil.
    func trechos(_ cores: [Int?]) -> [Int] {
        cores.compactMap { $0 }.reduce(into: []) { if $0.last != $1 { $0.append($1) } }
    }
}

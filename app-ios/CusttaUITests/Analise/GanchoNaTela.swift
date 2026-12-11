import XCTest

/* O gancho do laudo que para a cena dos Gráficos pelo bloco (2b, tarefa 3; GanchoDoBloco.swift): com o
   `-custta.blocoNoAlto gastoPorMes`, o alto do bloco do gasto por mês fica 140 pt abaixo do alto da tela, onde começa a
   faixa medida das cenas roladas do laudo; se o conteúdo acaba antes, a tela para no fim. */
extension AnaliseUITests {
    /// Na maior letra, o bloco é mais alto que a tela: o cabeçalho dele fica o recuo de cima do bloco (22 pt) abaixo dos
    /// 140, e lá continua 3 s depois. Na letra padrão, o bloco é o último e mais baixo que a tela: a rolagem para no fim,
    /// com o bloco inteiro abaixo dos 140 pt e os 48 pt de ar acima da cápsula (como no
    /// `testFimDosGraficosAcimaDaCapsulaNasDuasLetras`). Um arrasto solta a tela, como na rolagem fixa: sem isso, o gancho
    /// brigaria com o dedo de qualquer teste que rolasse a cena.
    @MainActor func testGanchoDoLaudoPoeOGastoPorMesNoAlto() throws {
        let maior = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        for (letra, extra) in [("letra padrão", [String]()), ("maior letra", maior)] {
            let app = abrirApp(conta: "senha", dados: "analise", abrir: "graficos:v1",
                               argumentos: ["-custta.reduzirMovimento", "YES", "-custta.blocoNoAlto", "gastoPorMes"] + extra)
            let cabecalho = app.elemento("cabecalhoDoGastoPorMes")
            XCTAssertTrue(cabecalho.waitForExistence(timeout: 30), "\(letra): o bloco")
            // A rolagem assenta, como no laudo, e fica: no iOS 26, a tela já voltou sozinha ao topo uns 2 s depois de rolada.
            for espera in [2.0, 3.0] {
                Thread.sleep(forTimeInterval: espera)
                let alto = cabecalho.frame.minY
                print(String(format: "gancho | gasto por mês, %@ | o cabeçalho a %.1f pt do alto", letra, alto))
                if extra.isEmpty {
                    let fim = app.elemento("numerosDoGastoPorMes").frame.maxY + 16
                    XCTAssertEqual(app.buttons["aba-obras"].frame.minY - 4 - fim, 48, accuracy: 2, "\(letra): a tela no fim")
                    XCTAssertGreaterThanOrEqual(alto, 140 + 16, "\(letra): o bloco inteiro abaixo dos 140 pt")
                } else {
                    XCTAssertEqual(alto, 140 + 22, accuracy: 1.5, "\(letra): o alto do bloco nos 140 pt")
                }
            }
            if !extra.isEmpty {
                // O arrasto que a VM perde se repete: arrastar de novo só leva a tela mais longe.
                let de = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45))
                for _ in 0..<3 {
                    guard cabecalho.frame.minY < 140 + 22 + 60 else { break }
                    de.press(forDuration: 0.05, thenDragTo: de.withOffset(CGVector(dx: 0, dy: 160)), withVelocity: .slow,
                             thenHoldForDuration: 0.3)
                    Thread.sleep(forTimeInterval: 2)
                }
                print(String(format: "gancho | gasto por mês, %@ | depois do arrasto, o cabeçalho a %.1f pt do alto", letra,
                             cabecalho.frame.minY))
                XCTAssertGreaterThan(cabecalho.frame.minY, 140 + 22 + 60, "\(letra): o arrasto solta a tela")
            }
            app.terminate()
        }
    }
}

import XCTest

/* Os testes de tela do Relatório (etapa 4, marco 3), num job só deles, o app-etapa4-b: o app-etapa4 passou de 45 min
   em dois runs depois do 2c (46,1 no #175, run 49741354388), e o marco 3 não põe nada nele. A classe nasce no PR só de
   CI que abre o marco, com o teste da costura do Relatório, que saiu do AnaliseUITests sem mudar, pela mesma abertura
   (`abrir`, no AnaliseUITests.swift). Os testes do Relatório chegam aqui como `extension` desta classe, nos arquivos
   deles da pasta, sem mudar o yml. */
@MainActor
final class RelatorioUITests: XCTestCase {
    /// Sem abrir o app: o mesmo número do `oEstadoDoAvisoLevaALeituraInteira` (LacoNoLogTests), lido do lado do teste.
    func test0OEstadoDoAvisoNoLadoDoTeste() {
        let lido = LeitorDoLaco.Resposta(estado: 0x3_8400_0407)
        XCTAssertEqual(lido.lacos, 3)
        XCTAssertEqual(lido.milissegundos, 900)
        XCTAssertTrue(lido.valeu)
        XCTAssertFalse(LeitorDoLaco.Resposta(estado: 0x3_8400_0007).valeu, "a conta se perdeu no caminho, e a leitura valeu")
        XCTAssertFalse(LeitorDoLaco.Resposta(estado: 0x3_8400_0405).valeu, "valeu sem a linha do começo")
        XCTAssertFalse(LeitorDoLaco.Resposta(estado: 0x3_8400_0403).valeu, "valeu sem a linha do fim")
    }

    func testRelatorioAbreSobreAObraEVoltaParaEla() {
        let app = abrir("relatorio:v3", titulo: "Relatório", obra: "Casa Tamboré 4")
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(app.elemento("tituloDaObra").waitForExistence(timeout: 5), "o voltar leva à obra")
        XCTAssertFalse(app.navigationBars["Relatório"].exists)
    }
}

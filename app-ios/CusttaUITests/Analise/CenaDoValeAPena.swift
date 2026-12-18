import XCTest

/* O que os laudos do "Vale a pena?" usam nas duas classes do laudo da análise: as leituras do LeituraDaAnaliseUITests
   (laudo-etapa4) e a dos estados, no OutrasLeiturasDaAnaliseUITests (laudo-etapa4-d). Saíram do `private` da
   LeituraDaAnaliseUITests sem mudar, fora a rolagem do veredito, que numa extensão de protocolo é calculada. */
extension LaudoDeLeitura {
    /// Uma cena do "Vale a pena?", com os falsos da análise: a Casa Alphaville é a primeira obra elegível, com a venda
    /// estimada em R$ 1.450.000,00 (vale a pena).
    func cena(_ nome: String, _ argumentos: [String], espera: String = "tituloValeAPena", dados: String = "analise",
              rolagem: Int? = nil, assunto: [String] = [], toques: (@MainActor (XCUIApplication) -> Void)? = nil) -> Cena {
        Cena(nome: "vale a pena, \(nome)", conta: "senha", argumentos: argumentos + (rolagem.map { ["-custta.rolagem", "\($0)"] } ?? []),
             espera: espera, escopo: "tudo", dados: dados, abrir: "aba:valeAPena", rolada: rolagem != nil, toques: toques,
             assunto: assunto)
    }

    /// A rolagem do veredito, em pontos, medida no 18 Pro (402 × 874): deixa o veredito inteiro entre a borda de cima
    /// (140 pt) e a de baixo (734), com a obra e o preço à vista, para o toque.
    static var rolagemDoVeredito: Int { 50 }
}

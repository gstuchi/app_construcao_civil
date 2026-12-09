import XCTest

/* O laudo de leitura dos Gráficos (2a, tarefa 8), na máquina do laudo (`LaudoDeLeitura`): cada cena em dois prints, um
   normal e um com o texto apagado, com o fundo parado no pior caso, e o portão de 4,5:1 no pior ponto de cada palavra. Na
   classe dos testes de tela da análise, como manda a condição 3 do plano do marco 2 (o `app-etapa4`; as marcas do anel ficam
   no `laudo-etapa4`), até o job novo do laudo dos Gráficos (o PR só de CI, relato do 2a, fatia 3): com a classe nova, muda só
   o tipo da extension. As rolagens saem dos quadros medidos no iPhone de 402 × 874 pt (o 17 Pro do iOS 26.5 e o 18 Pro do
   iOS 27): a faixa medida de uma cena rolada vai dos 140 pt de cima ao pé da tela menos 140. */
extension AnaliseUITests: LaudoDeLeitura {
    /// O alto dos Gráficos: a cápsula com o nome da obra, o cabeçalho do bloco e o anel (o meio dele, na letra padrão).
    private static let altoDosGraficos = ["obraDaAnalise", "cabecalhoDoAnel", "anelDosGraficos"]
    /// Na letra padrão, as linhas da lista do 4º tópico ao fim e o "Inclui R$ … a vencer.": a 4ª linha começa nos 140 pt de
    /// cima (a linha da Cerâmica, cortada pela borda, fica fora), e a frase termina 38 pt acima da faixa de baixo.
    private static let rolagemDaListaDoAnel = 510
    /// Na maior letra, com a Estrutura escolhida: o anel inteiro abaixo da barra (para o toque) e a leitura embaixo dele, do
    /// nome ao "Ver gastos ›" de 72 pt, inteira na faixa medida.
    private static let rolagemDaLeituraNaMaiorLetra = 370
    /// Na maior letra, o fim da lista, em três linhas por tópico, e o "Inclui R$ … a vencer.", 31 pt acima da faixa de baixo.
    private static let rolagemDaListaNaMaiorLetra = 2930

    /// Uma cena dos Gráficos de uma obra dos falsos da análise (a Casa Alphaville, v1, com 14 tópicos e parcelas a vencer).
    private func cenaDosGraficos(_ nome: String, _ argumentos: [String], obra: String = "v1", espera: String = "anelDosGraficos",
                                 rolagem: Int? = nil, assunto: [String],
                                 toques: (@MainActor (XCUIApplication) -> Void)? = nil) -> Cena {
        Cena(nome: "gráficos, \(nome)", conta: "senha",
             argumentos: argumentos + (rolagem.map { ["-custta.rolagem", "\($0)"] } ?? []), espera: espera, escopo: "tudo",
             dados: "analise", abrir: "graficos:\(obra)", rolada: rolagem != nil, toques: toques, assunto: assunto)
    }

    /// Escolhe a Estrutura (o 2º pedaço) pelo toque no anel e espera o "Ver gastos". A rolagem fixa anda 0,3 s depois de a tela
    /// abrir (`RolagemFixaDoTeste`): as cores ao longo do anel saem do print com ele já parado.
    @MainActor private func escolherAEstrutura(_ app: XCUIApplication) {
        let anel = app.elemento("anelDosGraficos")
        XCTAssertTrue(anel.waitForExistence(timeout: 10), "o anel")
        usleep(400_000)
        var quadro = anel.frame
        for _ in 0..<15 {
            usleep(200_000)
            let agora = anel.frame
            guard agora != quadro else { break }
            quadro = agora
        }
        let cores = coresAoLongoDoAnel(anel, app: app)
        tocar(app, pontoDoAnel(anel, grau: meioDaCor(1, cores), raio: 100), ate: app.buttons["verGastos"],
              "o toque escolhe a Estrutura", cena: "laudo dos Gráficos")
    }

    /// Os Gráficos nos dois temas: o alto (o título, a cápsula, o cabeçalho, o meio do anel e o começo da lista), no
    /// Transparente e no Fosco; a Estrutura escolhida, com o meio dela e o "Ver gastos ›" na pílula verde; e o fim da lista,
    /// rolada, com o "Inclui R$ … a vencer." em âmbar. No Fosco, o título fica nos dois prints (`TituloNoLaudo`): o vidro
    /// da cápsula, 4 pt abaixo dele, refrata as letras do título até dentro dela, e no escuro do iOS 27 o título apagado
    /// mudava 679 pixels longe das letras. O título, sobre a aurora, tem o mesmo fundo nas duas doses: mede-se no Transparente.
    @MainActor func testLeituraDosGraficos() {
        var cenas: [Cena] = []
        for tema in temas {
            let combo = ["-custta.tema", tema] + piorMomento
            cenas += [
                cenaDosGraficos("\(tema), Transparente", combo, assunto: Self.altoDosGraficos),
                cenaDosGraficos("\(tema), Fosco", combo + ["-custta.vidro", "fosco", "-custta.tituloNoLaudo", "YES"],
                                assunto: Self.altoDosGraficos),
                cenaDosGraficos("pedaço escolhido, \(tema)", combo, assunto: ["anelDosGraficos", "verGastos"]) { app in
                    self.escolherAEstrutura(app)
                },
                cenaDosGraficos("lista, \(tema)", combo, espera: "linhaDoAnel-pintura", rolagem: Self.rolagemDaListaDoAnel,
                                assunto: ["linhaDoAnel-pintura", "aVencerDoAnel"]),
            ]
        }
        cobrar(cenas)
    }

    /// Na maior letra, no escuro: o alto, com a contagem no cabeçalho e o anel sem o meio; a leitura da Estrutura escolhida,
    /// embaixo do anel, com o "Ver gastos ›" de 72 pt; e o fim da lista, em três linhas por tópico, com o "a vencer".
    @MainActor func testLeituraDosGraficosNaMaiorLetra() {
        let grande = ["-custta.tema", "escuro"] + piorMomento + maiorLetra
        cobrar([
            cenaDosGraficos("na maior letra", grande, assunto: ["obraDaAnalise", "cabecalhoDoAnel"]),
            cenaDosGraficos("na maior letra, pedaço escolhido", grande, rolagem: Self.rolagemDaLeituraNaMaiorLetra,
                            assunto: ["verGastos"]) { app in self.escolherAEstrutura(app) },
            cenaDosGraficos("na maior letra, lista", grande, espera: "linhaDoAnel-pintura", rolagem: Self.rolagemDaListaNaMaiorLetra,
                            assunto: ["linhaDoAnel-pintura", "aVencerDoAnel"]),
        ])
    }

    /// Os estados, no escuro: a obra sem gastos (a Casa Cotia, a2), com a frase e a dica no lugar do anel; e o alto com
    /// "Aumentar contraste".
    @MainActor func testLeituraDosEstadosDosGraficos() {
        let escuro = ["-custta.tema", "escuro"] + piorMomento
        cobrar([
            cenaDosGraficos("sem gastos", escuro, obra: "a2", espera: "vazioDosGraficos", assunto: ["vazioDosGraficos"]),
            cenaDosGraficos("com Aumentar contraste", escuro + ["-custta.aumentarContraste", "YES"], assunto: Self.altoDosGraficos),
        ])
    }
}

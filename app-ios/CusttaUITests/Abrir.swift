import XCTest

/// Abre o app com os serviços falsos (Custta/Falsos). Nada de rede nem de Firebase. `abrir: "obra:v1"` já abre a obra;
/// `folha: "novaObra"` abre uma folha quando os dados chegam; `gravacao: "recusa"` recusa toda gravação; `extra` passa
/// outras variáveis dos falsos (`CUSTTA_APAGAR_REMOTO`, `CUSTTA_MUDANCA_REMOTA`).
@MainActor
func abrirApp(conta: String = "nenhuma", dados: String = "exemplo", rede: String? = nil, leitura: String? = nil,
              limpeza: String? = nil, abrir: String? = nil, marca: String? = nil, folha: String? = nil, gravacao: String? = nil,
              argumentos: [String] = [], extra: [String: String] = [:]) -> XCUIApplication {
    let app = XCUIApplication()
    var ambiente = ["CUSTTA_SERVICOS": "falsos", "CUSTTA_CONTA": conta, "CUSTTA_DADOS": dados].merging(extra) { _, novo in novo }
    if let abrir { ambiente["CUSTTA_ABRIR"] = abrir }
    if let folha { ambiente["CUSTTA_FOLHA"] = folha }
    if let gravacao { ambiente["CUSTTA_GRAVACAO"] = gravacao }
    if let marca { ambiente["CUSTTA_MARCA"] = marca }
    if let rede { ambiente["CUSTTA_REDE"] = rede }
    if let leitura { ambiente["CUSTTA_LEITURA"] = leitura }
    if let limpeza { ambiente["CUSTTA_LIMPEZA"] = limpeza }
    app.launchEnvironment = ambiente
    app.launchArguments += argumentos
    if primeiraAbertura == .emCurso { esperarAAberturaAtrasada(app) }
    primeiraAbertura = primeiraAbertura == .nenhuma ? .emCurso : .feita
    app.launch()
    primeiraAbertura = .feita
    return app
}

/// A 1ª abertura do runner (o processo dos testes): `.emCurso` durante o `launch()`. A queda do `launch()` interrompe o
/// teste, com o `continueAfterFailure` ligado ou não, e o estado fica em `.emCurso` para o teste seguinte.
private enum PrimeiraAbertura { case nenhuma, emCurso, feita }
@MainActor private var primeiraAbertura = PrimeiraAbertura.nenhuma

/// Na CI, logo depois do boot, o xcodebuild às vezes despacha a 1ª abertura do job muito depois do pedido (92 s no #131),
/// e o XCTest desiste aos 60 s: o 1º teste cai aqui ("Failed to launch … Timed out"), e é honesto que caia. O teste seguinte
/// pede a abertura dele antes de a atrasada sair, e o xcodebuild solta as duas no mesmo instante: uma derruba o processo da
/// outra antes do resume ("Error resuming pid … signal 19"), e no #131 o xcodebuild parou até o teto do job (49 min). Por
/// isso, quando a 1ª abertura não terminou, o teste seguinte espera a atrasada pôr o app de pé, fecha o app e só então abre
/// o dele. O teto é de 180 s, folgado: passar dele devolve a trava. Uma vez por runner: se a abertura cair do lado do
/// xcodebuild em todo teste, a espera não se soma em cada um (o app que cai ou trava ao abrir nem chega aqui, porque o
/// `launch()` dele volta). O `terminate()` pode pegar a atrasada antes do resume e deixar no log do xcodebuild o mesmo
/// "Error resuming pid … signal 19", inofensivo: a linha "abertura |" logo antes diz o que houve.
@MainActor private func esperarAAberturaAtrasada(_ app: XCUIApplication) {
    let inicio = Date()
    let chegou = app.wait(for: .runningForeground, timeout: 180)
    let tempo = String(format: "%.1f", Date().timeIntervalSince(inicio))
    Swift.print("abertura | a 1ª abertura não terminou: "
                + (chegou ? "a atrasada chegou em \(tempo) s, e o app fecha antes de abrir" : "nada chegou em \(tempo) s"))
    if chegou { app.terminate() }
}

extension XCUIApplication {
    /// Elemento por identificador, de qualquer tipo (linha de lista, seção, texto).
    func elemento(_ id: String) -> XCUIElement { descendants(matching: .any).matching(identifier: id).firstMatch }

    /// Rola aos poucos até o elemento ficar à vista acima da cápsula de abas: o que passa por baixo dela não recebe o
    /// toque, e o `isHittable` do XCUITest não sabe disso (o toque cai na aba). O arrasto termina parado, sem impulso:
    /// um toque com a lista ainda deslizando só a para e não chega ao botão.
    func rolarAte(_ elemento: XCUIElement, tentativas: Int = 12) {
        let capsula = buttons["aba-obras"]
        let limite = (capsula.exists ? capsula.frame.minY : frame.maxY) - 16
        // Sai assim que chega: o `where` do for não sai do laço, e cada volta ociosa custa três consultas (~1,8 s na CI).
        for _ in 0..<tentativas {
            if elemento.exists && elemento.isHittable && elemento.frame.maxY < limite { return }
            coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
                .press(forDuration: 0.05, thenDragTo: coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45)),
                       withVelocity: .slow, thenHoldForDuration: 0.3)
        }
    }

    /// Volta a lista ao alto pelo dedo, até o título da obra ficar à vista. Na List, a peça do alto sai da árvore quando a lista
    /// rola para longe dela.
    func rolarAteOTopo(tentativas: Int = 12) {
        let titulo = elemento("tituloDaObra")
        for _ in 0..<tentativas {
            if titulo.exists && titulo.isHittable { return }
            swipeDown(velocity: .fast)
        }
    }

    /// Volta pelo gesto da borda esquerda, como o polegar (o XCUITest não tem "voltar" do sistema). No iOS 26 da CI, o arrasto
    /// sintetizado às vezes não volta depois de voltar pelo botão e entrar de novo, sem alerta e com o voltar à vista (runs
    /// 39710458060 e 39799242127). Lá, se `saindo` não some em 2 s, ele se repete uma vez, com um print e uma linha no log;
    /// no iOS 27 nada muda.
    func voltarPelaBorda(saindo: XCUIElement? = nil) {
        let borda = coordinate(withNormalizedOffset: CGVector(dx: 0.0, dy: 0.5))
        let fim = coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.5))
        borda.press(forDuration: 0.05, thenDragTo: fim)
        let ios27 = OperatingSystemVersion(majorVersion: 27, minorVersion: 0, patchVersion: 0)
        guard let saindo, !ProcessInfo.processInfo.isOperatingSystemAtLeast(ios27), !saindo.waitForNonExistence(timeout: 2) else {
            return
        }
        let tentativa = "borda | 2ª tentativa (iOS 26)"
        let foto = XCTAttachment(screenshot: screenshot())
        foto.name = tentativa
        foto.lifetime = .keepAlways
        XCTContext.runActivity(named: tentativa) { $0.add(foto) }
        Swift.print(tentativa)
        borda.press(forDuration: 0.05, thenDragTo: fim)
    }

    /// Toca nas duas pontas da linha de um botão (x = 30 e a largura da tela − 30, na altura do meio dele), longe do
    /// texto, e confere que cada toque abre o alerta; "Cancelar" fecha. A folga do dedo do SwiftUI (~12 pt) não chega lá:
    /// só abre se a linha inteira for o botão.
    func tocarNasPontas(da linha: XCUIElement, abrindo alerta: XCUIElement) {
        for x in [30, frame.width - 30] {
            coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x, dy: linha.frame.midY)).tap()
            guard alerta.waitForExistence(timeout: 3) else { return XCTFail("o toque em x = \(Int(x)) não abre o alerta") }
            alerta.buttons["Cancelar"].tap()
            XCTAssertTrue(alerta.waitForNonExistence(timeout: 3))
        }
    }

    /// Arrasta a linha para a esquerda e espera o "Apagar" dela (`apagar-<id>`); se ele não vem, arrasta de novo, até 4
    /// arrastos, e devolve o botão. Na CI do iOS 26.5, o 1º arrasto do `app-etapa3` (a g039 da folha do A pagar, no 4º teste
    /// do job) chegou inteiro ao backboardd e ao app, mas o SpringBoard ficou 1,9 s sem responder e só soltou o gate de
    /// gestos do sistema depois de o dedo sair: o pan da linha não começou, e o XCTest não acusa nada (run 46831838715; a
    /// mesma cena caiu em 24/10 e em 28/10). Arrastar de novo é seguro: numa linha aberta, o arrasto para a esquerda a deixa
    /// aberta, e o arrasto nunca apaga (`LinhaArrastavel`). A espera de 30 s cobre um efeito atrasado sem dois arrastos
    /// sobrepostos, como o `tocar` da auditoria das teclas do preço; os 4 arrastos, perdas seguidas com folga. Cada arrasto
    /// repetido vai para o log, com um print da tela, e a falha aponta a linha de quem chamou.
    @discardableResult
    func arrastarParaApagar(_ linha: XCUIElement, _ id: String, _ oQue: String = "arrastar para a esquerda mostra Apagar",
                            file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        let apagar = buttons["apagar-\(id)"]
        var arrastos = 0
        while arrastos < 4, linha.exists, !apagar.exists {
            arrastos += 1
            if arrastos > 1 {
                let tentativa = "arrasto | \(arrastos)ª tentativa: \(oQue) (\(id))"
                let foto = XCTAttachment(screenshot: screenshot())
                foto.name = tentativa
                foto.lifetime = .keepAlways
                XCTContext.runActivity(named: tentativa) { $0.add(foto) }
                Swift.print(tentativa)
            }
            linha.swipeLeft()
            if apagar.waitForExistence(timeout: 30) { break }
        }
        if !apagar.exists {
            let porque = arrastos == 0 ? "a linha não estava na tela" : "\(arrastos) arrasto\(arrastos == 1 ? "" : "s") sem o Apagar"
            XCTFail("\(oQue) (\(id): \(porque))", file: file, line: line)
        }
        return apagar
    }

    /// Os botões da cápsula de abas, quantos forem: cada aba é um botão com o identificador `aba-<nome>`. Quem precisa do
    /// lugar da cápsula (o laudo de leitura, a auditoria) pergunta aqui, e uma aba nova não fica de fora de uma lista
    /// escrita à mão.
    var abasDaCapsula: [XCUIElement] {
        buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'aba-'")).allElementsBoundByIndex
    }

    /// Troca de aba pela cápsula de abas (aba-obras, aba-ajustes).
    func abrirAba(_ aba: String) {
        let botao = buttons["aba-\(aba)"]
        XCTAssertTrue(botao.waitForExistence(timeout: 10), "aba \(aba)")
        botao.tap()
    }

    /// Digita num campo que já devia estar com o foco: o XCUITest não espera a transição da folha, então toca no campo até
    /// o teclado aparecer (FinalizarSaida, be2242c).
    func digitarComFoco(_ texto: String, em campo: XCUIElement) {
        XCTAssertTrue(campo.waitForExistence(timeout: 10), "campo \(campo.identifier)")
        for _ in 0..<5 where !keyboards.firstMatch.exists {
            campo.tap()
            _ = keyboards.firstMatch.waitForExistence(timeout: 1.5)
        }
        campo.typeText(texto)
    }

    /// Toca no campo, digita e espera o campo mostrar o texto (`esperarTexto`). O typeText volta quando as teclas chegam
    /// ao app, e o teclado só põe o texto no campo depois: na VM do iOS 26, o da confirmação de senha entrou até 1,4 s depois
    /// do toque seguinte, e a conta foi validada com a confirmação antiga (#130, nas duas tentativas de 03/12).
    func digitar(_ texto: String, em id: String, seguro: Bool = false) {
        let campo = seguro ? secureTextFields[id] : textFields[id]
        XCTAssertTrue(campo.waitForExistence(timeout: 10), "campo \(id)")
        campo.tap()
        if seguro { recusarSenhaForte() }
        campo.typeText(texto)
        campo.esperarTexto(texto, seguro: seguro)
    }

    /// Depois de entrar com e-mail e senha, o iOS 27 do simulador oferece guardar a senha numa folha de outro processo
    /// ("Save Password?", com "Not Now" e "Save"), por cima do meio da tela: o toque seguinte cai nela e não chega ao app (a
    /// conferência cruzada não abria a obra). Quando ela aparece (até 5 s), "Not Now" a fecha; no iOS 26 ela pode não
    /// aparecer. O toque se repete até a folha sair, como no `recusarSenhaForte`.
    func recusarGuardarSenha() {
        let agoraNao = buttons.matching(NSPredicate(format: "label IN %@", ["Not Now", "Agora Não", "Agora não"])).firstMatch
        guard agoraNao.waitForExistence(timeout: 5) else { return }
        for _ in 1...3 {
            guard agoraNao.exists else { break }
            agoraNao.tap()
            _ = agoraNao.waitForNonExistence(timeout: 1.5)
        }
        XCTAssertFalse(agoraNao.exists, "a oferta de guardar a senha não fechou")
    }

    /// O iOS 27 do simulador oferece uma senha forte ao focar um campo de senha nova (.newPassword), mesmo com o
    /// app sem domínio associado: a folha "Use Strong Password?" toma o lugar do teclado e engole a digitação.
    /// Quando ela aparece (até 5 s), é fechada; no iOS 26 da CI ela pode não aparecer. Na 1ª rodada depois de ligar
    /// o simulador, ela vem 2,7 a 3,7 s depois do toque no campo, e a espera de 2 s deixou passar a mais lenta (o
    /// campo ficou com um "•" só, na revisão dos opcionais, 05/12): 5 s, como no `recusarGuardarSenha`. A folha é de
    /// outro processo, que o XCUITest não espera assentar: tocado na animação de entrada, o xmark perde o toque e a
    /// folha fica (cada tecla troca então o caractere do campo). Por isso o toque se repete até a folha sair.
    func recusarSenhaForte() {
        let oferta = buttons["GenerateStrongPasswordButton"]
        guard oferta.waitForExistence(timeout: 5) else { return }
        for _ in 1...3 where oferta.exists {
            buttons["xmark"].tap()
            _ = oferta.waitForNonExistence(timeout: 1.5)
        }
        XCTAssertFalse(oferta.exists, "a oferta de senha forte não fechou")
    }
}

extension XCUIElement {
    /// Espera o campo mostrar `texto`: lê a cada 200 ms até 5 s e relê no fim, porque uma leitura lenta da VM pode passar do
    /// prazo com o valor velho (o laço da pílula da Afazeres). No campo seguro, o valor é um "•" por caractere; vazio, o
    /// campo devolve o exemplo ou nada. Sem o texto no prazo, deixa uma linha no log e volta: quem reprova é a conferência
    /// do teste, na tela.
    @discardableResult func esperarTexto(_ texto: String, seguro: Bool = false) -> Bool {
        let esperado = seguro ? String(repeating: "•", count: texto.count) : texto
        func mostra() -> Bool {
            let valor = value as? String ?? ""
            return texto.isEmpty ? valor.isEmpty || valor == placeholderValue : valor == esperado
        }
        let ate = Date.now.addingTimeInterval(5)
        var ok = mostra()
        while !ok && Date.now < ate {
            usleep(200_000)
            ok = mostra()
        }
        if ok || mostra() { return true }
        Swift.print("digitar | o campo \(identifier) não mostrou o texto em 5 s: \(value as? String ?? "sem valor")")
        return false
    }
}

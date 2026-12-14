import Accessibility
import SwiftUI
import Testing
import UIKit

/* A árvore de acessibilidade que o SwiftUI monta, lida dentro do processo pelos testes de fumaça da voz dos gráficos
   (VozDoGastoPorMesTests e VozDaEvolucaoTests): o `increment()` do XCUITest só existe no macOS.
   O SwiftUI só monta a árvore com um cliente de acessibilidade ligado, e num teste hospedado não há nenhum: sem isto, a
   janela só tem a view do SwiftUI, sem elementos. `ligarAAutomacao` liga a automação pela libAccessibility
   (`_AXSSetAutomationEnabled`) e devolve o que a deixa como estava. É API privada, só do teste; se ela sumir, o teste cai e
   diz por quê. A automação é global, e não de um teste só: ligar e devolver é seguro porque o esquema roda o alvo
   em série (`parallelizable = "NO"`), e um teste não desliga a do outro no meio. */

/// Liga a automação de acessibilidade e devolve o que a deixa como estava.
func ligarAAutomacao() throws -> () -> Void {
    let lib = try #require(dlopen("/usr/lib/libAccessibility.dylib", RTLD_NOW), "a libAccessibility")
    let ler = unsafeBitCast(try #require(dlsym(lib, "_AXSAutomationEnabled")), to: (@convention(c) () -> Int32).self)
    let ligar = unsafeBitCast(try #require(dlsym(lib, "_AXSSetAutomationEnabled")),
                              to: (@convention(c) (Int32) -> Void).self)
    let estava = ler()
    ligar(1)
    return { ligar(estava) }
}

/// A view numa janela de 402 × 874 pt, à vista e com o layout feito. O teste a esconde no fim (`isHidden = true`).
@MainActor func janelaCom(_ view: some View) throws -> UIWindow {
    let cena = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
    let janela = UIWindow(windowScene: cena)
    janela.frame = CGRect(x: 0, y: 0, width: 402, height: 874)
    janela.rootViewController = UIHostingController(rootView: view)
    janela.isHidden = false
    janela.rootViewController?.view.layoutIfNeeded()
    return janela
}

/// Todo nó da árvore de acessibilidade a partir de `no`: os elementos que ele lista ou, sem lista, as subviews.
@MainActor func nosDaArvore(_ no: NSObject) -> [NSObject] {
    if let filhos = no.accessibilityElements { return [no] + filhos.compactMap { $0 as? NSObject }.flatMap(nosDaArvore) }
    return [no] + ((no as? UIView)?.subviews.flatMap(nosDaArvore) ?? [])
}

/// O texto que o nó devolve ao seletor: o nó do SwiftUI responde sem adotar o protocolo.
@MainActor func textoDoNo(_ no: NSObject, _ seletor: String) -> String? {
    let s = NSSelectorFromString(seletor)
    return no.responds(to: s) ? no.perform(s)?.takeUnretainedValue() as? String : nil
}

/// O descritor do gráfico (o `AXChartDescriptor`) que o nó devolve, se houver.
@MainActor func descritorDoNo(_ no: NSObject) -> AXChartDescriptor? {
    let s = NSSelectorFromString("accessibilityChartDescriptor")
    return no.responds(to: s) ? no.perform(s)?.takeUnretainedValue() as? AXChartDescriptor : nil
}

/// O nó `identificador` da árvore a partir de `raiz`, com o valor pedido. A árvore chega depois do layout, e o valor novo,
/// depois do passo: espera até 10 s por ele (o teto é para a VM da CI; no Mac, chega em menos de 0,1 s).
@MainActor func noComValor(_ raiz: UIView, _ identificador: String, _ valor: String) async throws -> NSObject {
    var achado: NSObject?
    for _ in 0..<100 {
        achado = nosDaArvore(raiz).first { textoDoNo($0, "accessibilityIdentifier") == identificador }
        if achado?.accessibilityValue == valor { break }
        try await Task.sleep(for: .milliseconds(100))
    }
    let no = try #require(achado, "\(identificador) na árvore de acessibilidade")
    #expect(no.accessibilityValue == valor)
    return no
}

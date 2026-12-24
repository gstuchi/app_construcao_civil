#if DEBUG
import OSLog
import UIKit

/* O laço de layout que o UIKit acusa numa lista só aparece no log: ele corta a briga em 100 voltas, o app segue vivo e o teste de
   tela passa verde (24/11: 6 laços em 2 testes verdes). Aqui o app lê o próprio log e diz quantos laços houve desde que abriu, para
   o teste cair. Funciona na VM da CI, num job verde e sem nada no workflow.
   Um zero só vale com a leitura provada, por duas linhas de controle no mesmo nível da frase (erro): a do começo, que seria a
   primeira a sumir se o log fosse cortado, e a do fim, escrita logo antes de ler. */
struct LeituraDoLaco: Equatable, Sendable {
    var lacos = 0
    var comeco = false
    var fim = false
    var milissegundos = 0
    var valeu: Bool { comeco && fim }
}

enum LacoNoLog {
    private static let doUIKit = "UICollectionViewFeedbackLoopDebugger"
    private static let frase = "is stuck in its update loop"
    private static let doControle = "lacoNoLog"
    private static let registro = Logger(subsystem: "br.com.custta.teste", category: doControle)

    static func marcarComeco(_ marca: String) { registro.error("começo \(marca, privacy: .public)") }

    /// O endereço da lista como a mensagem do UIKit o traz no segundo parágrafo ("Collection view: <…: 0x104d6b810; …"). O da
    /// primeira frase é de outro objeto.
    @MainActor static func endereco(de lista: UICollectionView) -> String { "0x" + String(UInt(bitPattern: ObjectIdentifier(lista)), radix: 16) }

    /// Os laços desde que o processo abriu; com `lista`, só os dela, e só depois da linha do começo: o endereço se repete, e a lista
    /// nova nasce onde outra morreu, com os laços da outra ainda no log. Lê fora da principal: leva de 0,9 a 1,7 s no Mac, com o log
    /// de uma cena. O armazém nasce aqui porque guarda o intervalo de quando foi criado, e sem o filtro a leitura cresce com o log
    /// inteiro.
    static func ler(_ marca: String, lista: String? = nil) -> LeituraDoLaco {
        let relogio = ContinuousClock.now
        var lido = LeituraDoLaco()
        // De cada leitura: a linha do fim de uma anterior não prova que esta chegou até aqui.
        let fim = "fim \(marca) \(UUID().uuidString.prefix(8))"
        registro.error("\(fim, privacy: .public)")
        let filtro = NSPredicate(format: "category IN %@", [doUIKit, doControle])
        do {
            for case let linha as OSLogEntryLog in try OSLogStore(scope: .currentProcessIdentifier).getEntries(matching: filtro) {
                let texto = linha.composedMessage
                if linha.category == doUIKit {
                    if texto.contains(frase), lista.map({ texto.contains(": \($0);") }) ?? true { lido.lacos += 1 }
                } else if texto == "começo \(marca)" {
                    lido.comeco = true
                    if lista != nil { lido.lacos = 0 }
                } else if texto == fim {
                    lido.fim = true
                }
            }
        } catch {
            // A leitura não vale e o teste cai; o motivo só existe aqui.
            GuardaDoLaco.anotar("LACO-ERRO \(marca) \(error)")
        }
        lido.milissegundos = Int((ContinuousClock.now - relogio) / .milliseconds(1))
        return lido
    }
}
#endif

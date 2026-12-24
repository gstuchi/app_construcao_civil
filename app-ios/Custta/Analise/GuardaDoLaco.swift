#if DEBUG
import Foundation
import notify

/* O canal do laço no log com o teste de tela, ligado pela tela do Relatório. `-custta.lacoNoLog <marca>` escreve a linha do começo;
   a leitura sai quando o teste avisa (notify_post de "br.com.custta.laco.<marca>.ler") e volta no estado de
   "br.com.custta.laco.<marca>.lido". Sem botão na tela, que mudaria a cena, e sem consulta à árvore, que com um tópico grande
   aberto leva vários segundos na VM. */
enum GuardaDoLaco {
    @MainActor private static var ligada = false

    @MainActor static func ligar() {
        guard !ligada, let marca = UserDefaults.standard.string(forKey: "custta.lacoNoLog") else { return }
        ligada = true
        LacoNoLog.marcarComeco(marca)
        ouvir(marca)
    }

    /// Fora do ator principal: o aviso chega numa fila de fundo, e é nela que o log é lido.
    private static func ouvir(_ marca: String) {
        var pedido: Int32 = 0
        notify_register_dispatch("br.com.custta.laco.\(marca).ler", &pedido, .global(qos: .userInitiated)) { _ in
            let lido = LacoNoLog.ler(marca)
            anotar("LACO-LIDO \(marca) pid=\(getpid()) lacos=\(lido.lacos) comeco=\(lido.comeco) fim=\(lido.fim) ms=\(lido.milissegundos)")
            responder("br.com.custta.laco.\(marca).lido", lido.estado)
        }
    }

    /// O registro não se cancela: o estado de um aviso só vive enquanto alguém o tem registrado.
    private static func responder(_ nome: String, _ estado: UInt64) {
        var token: Int32 = 0
        notify_register_check(nome, &token)
        notify_set_state(token, estado)
    }

    static func anotar(_ texto: String) { FileHandle.standardError.write(Data((texto + "\n").utf8)) }
}

extension LeituraDoLaco {
    /// O que vai no estado do aviso, e o LeitorDoLaco (CusttaUITests) desfaz: bit 0, respondeu; bits 1 e 2, as linhas do começo e
    /// do fim; de 8 a 23, os laços com 1 a mais, para um zero ali ser conta perdida no caminho, e não "sem laço"; de 24 em diante, os
    /// milissegundos.
    var estado: UInt64 {
        1 | (comeco ? 2 : 0) | (fim ? 4 : 0) | UInt64(min(lacos, 0xFFFE) + 1) << 8 | UInt64(min(milissegundos, 0xFFFF_FFFF)) << 24
    }
}
#endif

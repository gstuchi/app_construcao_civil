import Foundation
import notify

/// O lado do teste do laço no log (Custta/Analise/GuardaDoLaco.swift): pede ao app que leia o próprio log e espera a resposta, sem
/// tocar na tela nem ler a árvore. Um leitor por abertura do app: a marca não se repete.
struct LeitorDoLaco {
    struct Resposta {
        let lacos: Int, comeco: Bool, fim: Bool, milissegundos: Int

        /// O contrário do `LeituraDoLaco.estado` (Custta/Analise/GuardaDoLaco.swift).
        init(estado: UInt64) {
            lacos = Int(estado >> 8 & 0xFFFF) - 1
            comeco = estado & 2 != 0
            fim = estado & 4 != 0
            milissegundos = Int(estado >> 24)
        }

        /// Sem as duas linhas de controle, um zero não prova nada; com −1, a conta se perdeu no caminho.
        var valeu: Bool { comeco && fim && lacos >= 0 }
    }

    let marca = "m" + UUID().uuidString.prefix(8)
    var argumentos: [String] { ["-custta.lacoNoLog", marca] }

    /// 90 s porque a 1ª leitura de cada abertura pede ao iOS um processo novo (OSLogService), e a VM da CI às vezes passa até 1 min
    /// sem criar nenhum. Em 24/12 ele levou 24,7 s para nascer, e a conta chegou 1,4 s depois do prazo de então, de 30 s, com o app livre.
    func ler(ate limite: TimeInterval = 90) -> Resposta? {
        var token: Int32 = 0, lido: UInt64 = 0
        notify_register_check("br.com.custta.laco.\(marca).lido", &token)
        defer { notify_cancel(token) }
        // O estado guarda a última resposta: sem zerar, a 2ª leitura da mesma abertura receberia a da 1ª.
        notify_set_state(token, 0)
        notify_post("br.com.custta.laco.\(marca).ler")
        let fim = Date.now.addingTimeInterval(limite)
        while Date.now < fim {
            notify_get_state(token, &lido)
            if lido != 0 { return Resposta(estado: lido) }
            usleep(50_000)
        }
        return nil
    }
}

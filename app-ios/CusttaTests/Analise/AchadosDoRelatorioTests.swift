import Testing
import CusttaNucleo
@testable import Custta

/* O filtro da busca do Relatório (etapa 4, PR 3a2): o que ele acha, e quais tópicos abrem e montam em cada caso da regra da sonda S5. */
@MainActor
struct AchadosDoRelatorioTests {
    /// Os tópicos com um gasto por descrição. O último soma R$ 1.000, e cada um antes dele, R$ 1.000 a mais: a ordem dada é a do Relatório.
    static func obra(_ topicos: [(String, [String])]) -> [TopicoDoRelatorio] {
        let gastos = topicos.enumerated().flatMap { t, topico in
            topico.1.enumerated().map { i, descricao -> ValorJSON in
                .objeto(["id": .texto("\(topico.0)-\(i)"), "topico": .texto(topico.0), "valor": .numero(Double(1_000 * (topicos.count - t)) / Double(topico.1.count)),
                         "descricao": .texto(descricao), "data": .texto("2026-09-12"), "pagamento": .texto("pix")])
            }
        }
        let obra = Obra(arvore: ["id": .texto("o"), "nome": .texto("Casa"), "fase": .texto("construcao"), "dataInicio": .texto("2026-09-01"), "gastos": .lista(gastos)])
        return topicosDoRelatorio(relatorioObra(obra, hoje: "2026-10-12", taxa: 1), de: obra, proprios: [])
    }

    private static let casa = obra([("revest", ["Cerâmica da sala", "Rejunte", "Porcelanato"]), ("terreno", ["Sinal"]), ("estrutura", ["Cimento", "Cola de cerâmica"])])

    // MARK: o que o filtro acha

    @Test func osAchadosPorTopicoNaOrdemDaObra() throws {
        let achados = achadosDoRelatorio(Self.casa, filtro: "ceramica", total: 6_000)
        #expect(achados.map(\.id) == Self.casa.map(\.id).filter { $0 != "terreno" }, "a ordem da obra, sem os tópicos sem achados")
        let estrutura = try #require(achados.first { $0.id == "estrutura" }), antes = try #require(Self.casa.first { $0.id == "estrutura" })
        #expect(estrutura.gastos.map(\.gasto.descricao) == ["Cola de cerâmica"])
        #expect(estrutura.linha == "1 de 2 gastos · 8,3%", "a parte é dos achados sobre a obra inteira")
        #expect(estrutura.bruto == 500 && estrutura.corrigido == antes.gastos[1].corrigido, "a soma é só dos achados")
        #expect(estrutura.cor == antes.cor, "a cor segue a do anel")
    }

    /// Pelo nome do tópico entram todos os gastos dele, com as somas de antes.
    @Test func oNomeDoTopicoAchaTodosOsGastosDele() throws {
        let achado = try #require(achadosDoRelatorio(Self.casa, filtro: "terren", total: 6_000).first), antes = try #require(Self.casa.first { $0.id == "terreno" })
        #expect(achado.gastos == antes.gastos)
        #expect(achado.linha.hasPrefix("1 de 1 gasto · "))
    }

    // MARK: quem abre e quem monta

    /// Sete tópicos, do maior para o menor, com 20, 25, 40, 5, 5, 5 e 5 gastos: "Material 0", "Material 1"…, e o último gasto de cada um é o "Frete".
    private static let quantos = [("revest", 20), ("terreno", 25), ("estrutura", 40), ("pintura", 5), ("telhado", 5), ("eletrica", 5), ("piscina", 5)]
    private static let grande = obra(quantos.map { nome, n in (nome, (1..<n).map { "Material \($0)" } + ["Frete"]) })
    private let montado = AberturaDoTopico.montado(aosPoucos: false)

    private func estado(abertos: Set<String> = [], filtro: String = "") -> EstadoDoRelatorio {
        let estado = EstadoDoRelatorio(abertos: abertos)
        estado.receber(Self.grande, total: 1)
        if !filtro.isEmpty { estado.filtrar(filtro) }
        return estado
    }
    private func como(_ estado: EstadoDoRelatorio) -> [AberturaDoTopico] { (estado.achados ?? Self.grande).map { estado.abertura($0.id) } }

    /// Todo tópico com achados está aberto desde já, para a seta e a voz. Os gastos, só os de cima, até somar 30.
    @Test func oFiltroAbreTodosEMontaOsDeCima() {
        let estado = estado(filtro: "material")
        #expect(estado.achados?.count == 7)
        #expect(como(estado) == [montado, montado] + Array(repeating: .esperando, count: 5), "19 e 24: o 2º passa dos 30")
        #expect(como(estado).map(\.aberto) == Array(repeating: true, count: 7))
    }

    /// Quem chega à tela monta na volta seguinte da thread principal, de cima para baixo e até somar 30, seja qual for a ordem dos pedidos.
    /// O que não coube pede de novo, e o que não pediu não monta.
    @Test func quemChegaMontaDeCimaParaBaixoComOLimite() async throws {
        let estado = estado(filtro: "material")
        for id in ["telhado", "pintura", "estrutura"] { estado.pedir(id) }
        #expect(estado.abertura("estrutura") == .esperando, "a volta do pedido")
        try await Task.sleep(for: .milliseconds(20))
        #expect(como(estado) == [montado, montado, montado] + Array(repeating: .esperando, count: 4), "39 da estrutura: os outros não cabem")
        for id in ["telhado", "pintura"] { estado.pedir(id) }
        try await Task.sleep(for: .milliseconds(20))
        #expect(como(estado) == Array(repeating: montado, count: 5) + [.esperando, .esperando])
    }

    /// O fechado à mão fica fechado até o filtro mudar, também se ele some e volta por um dado novo. Os outros seguem abertos.
    @Test func fechadoAMaoFicaFechadoAteOFiltroMudar() async throws {
        let estado = estado(filtro: "material")
        estado.alternar("terreno")
        #expect(estado.abertura("terreno") == .fechado)
        estado.receber(Self.grande.filter { $0.id != "terreno" }, total: 1)
        estado.receber(Self.grande, total: 1)
        #expect(estado.abertura("terreno") == .fechado, "sumiu e voltou")
        estado.pedir("terreno")
        try await Task.sleep(for: .milliseconds(20))
        #expect(estado.abertura("terreno") == .fechado, "a chegada não abre")
        estado.filtrar("frete")
        #expect(estado.abertura("terreno") == montado)
    }

    /// Só o toque faz os gastos aparecerem aos poucos: quem monta pelo filtro ou pela chegada entra de uma vez.
    @Test func soOToqueApareceAosPoucos() {
        let estado = estado(filtro: "material")
        estado.alternar("revest")
        estado.alternar("revest")
        #expect(estado.abertura("revest") == .montado(aosPoucos: true))
        #expect(estado.abertura("terreno") == montado)
        estado.filtrar("frete")
        #expect(estado.abertura("revest") == montado)
    }

    /// Limpar a busca devolve os que a pessoa tinha aberto antes dela, com o mesmo limite. O que ela fechou durante a busca não mexe neles, e um
    /// gasto novo no meio também não.
    @Test func limparDevolveOsAbertosDeAntes() {
        let estado = estado(abertos: ["revest", "terreno", "telhado"], filtro: "frete")
        estado.alternar("revest")
        estado.receber(Self.grande.filter { $0.id != "piscina" }, total: 1)
        estado.filtrar("")
        #expect(estado.achados == nil)
        #expect(estado.abertos == ["revest", "terreno", "telhado"])
        #expect(como(estado) == [montado, montado, .fechado, .fechado, .esperando, .fechado, .fechado])
    }

    /// Um dado novo refaz os achados e não fecha nem desmonta ninguém, mesmo com outra ordem.
    @Test func oDadoNovoSoAcrescenta() {
        let estado = estado(filtro: "material")
        estado.receber(Self.grande.reversed(), total: 1)
        #expect(estado.achados?.map(\.id) == Self.grande.map(\.id).reversed())
        #expect(estado.abertura("revest") == montado && estado.abertura("terreno") == montado)
        #expect(estado.abertura("piscina") == .esperando, "a conta não recomeça")
    }

    /// O primeiro achado de um tópico chega num dado novo: ele entra aberto e monta quando chega à tela, de uma vez.
    @Test func oTopicoQueApareceEntraAberto() async throws {
        let estado = EstadoDoRelatorio()
        estado.receber(Self.grande.filter { $0.id != "piscina" }, total: 1)
        estado.filtrar("material")
        estado.receber(Self.grande, total: 1)
        #expect(estado.abertura("piscina") == .esperando)
        estado.pedir("piscina")
        try await Task.sleep(for: .milliseconds(20))
        #expect(estado.abertura("piscina") == montado)
    }

    // MARK: o texto que muda e o que não muda o filtro

    /// O "buscar" do teclado põe um "\n" onde está o cursor, e ele só sai depois do desenho. O filtro nem o vê: com ele, a lista esvaziaria,
    /// voltaria e perderia o que a pessoa fechou. O espaço do fim e o acento também não mudam nada.
    @Test func oTextoQueNaoMudaOFiltroNaoMexeEmNada() {
        let estado = EstadoDoRelatorio(), busca = BuscaDoRelatorio(estado: estado)
        estado.receber(Self.grande, total: 1)
        busca.abrir()
        busca.texto = "material"
        estado.alternar("terreno")
        let abertura = busca.abertura
        for texto in ["mate\nrial", "material ", "matérial", " MATERIAL"] {
            busca.texto = texto
            #expect(busca.abertura == abertura && estado.abertura("terreno") == .fechado, "“\(texto)”")
        }
        busca.texto = "materia"
        #expect(busca.abertura == abertura + 1 && estado.abertura("terreno") == montado, "o controle: uma letra a menos")
    }

    /// O filtro que muda leva a lista ao lugar outra vez, sem deslizar. Fechar com texto também muda o filtro, e não: a lista vai ao alto.
    @Test func fecharComTextoNaoLevaAListaDeVoltaAoCampo() {
        let busca = BuscaDoRelatorio()
        busca.abrir(animado: true)
        #expect(busca.abrindo && busca.desliza)
        busca.abriu()
        busca.texto = "cimento"
        #expect(busca.abrindo && !busca.desliza)
        for fechar in [busca.fechar, { busca.voltar(animado: true) }] {
            busca.abrir()
            busca.texto = "cimento"
            let abertura = busca.abertura
            fechar()
            #expect(busca.modo == .fechada && busca.texto.isEmpty && !busca.abrindo && busca.abertura == abertura)
        }
    }

    /// Fora da busca, tudo como no 3a: o toque abre e monta na hora, qualquer que seja o tamanho.
    @Test func semBuscaOToqueMontaNaHora() {
        let estado = estado()
        for id in ["estrutura", "terreno"] { estado.alternar(id) }
        #expect(estado.abertura("estrutura").aberto && estado.abertura("terreno") == .montado(aosPoucos: true))
        #expect(estado.abertura("revest") == .fechado)
    }
}

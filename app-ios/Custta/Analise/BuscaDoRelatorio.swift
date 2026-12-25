import SwiftUI
import CusttaNucleo

/* A busca do Relatório (etapa 4, PR 3a2; mockup aprovado, parte 2, 1b): a lupa da barra abre o campo embaixo do título, no lugar da cápsula de
   metadados, e vira o X que fecha a busca. Fechado o teclado com texto, o campo vira o chip "“ceramica” ×", e a lupa volta, para devolver o
   campo com o texto. */

/// O que a busca tem na tela, o texto e o filtro. O texto, só o campo e o chip leem; a lista lê os achados, que só mudam com o filtro.
@MainActor @Observable final class BuscaDoRelatorio {
    enum Modo { case fechada, campo, chip }

    @ObservationIgnored let estado: EstadoDoRelatorio
    @ObservationIgnored let lugar = LugarDaBusca()
    private(set) var modo = Modo.fechada
    var texto = "" { didSet { filtrar() } }
    /// Muda a cada vez que a lista tem de ir ao lugar: na lupa, na letra do sistema e no filtro que muda.
    private(set) var abertura = 0
    /// Do toque na lupa, ou do filtro que mudou, até a lista e o teclado estarem no lugar.
    @ObservationIgnored private(set) var abrindo = false
    /// A lista desliza até o lugar. Com o filtro mudando, ela muda inteira, e não há movimento a acompanhar.
    @ObservationIgnored private(set) var desliza = true

    init(estado: EstadoDoRelatorio = EstadoDoRelatorio()) { self.estado = estado }

    /// O texto sem os espaços das pontas, como o chip o mostra.
    var termo: String { aparadoJS(texto) }

    /// Um espaço no fim ou um acento não mudam o filtro, e a lista nem sabe deles; nem o "\n" do "buscar", que passa pelo texto. Quando ele muda,
    /// a lista vai ao lugar primeiro: rolada, a List seguraria a linha do alto, e a tela pararia no meio de outro tópico.
    private func filtrar() {
        let novo = aparadoJS(semAcento(texto.replacingOccurrences(of: "\n", with: "")))
        guard novo != estado.filtro else { return }
        if modo == .campo {
            lugar.levar(animado: false)
            irAoLugar(deslizando: false)
        }
        estado.filtrar(novo)
    }

    /// A lupa. Primeiro a lista: com ela longe, a linha que abre o campo nem existe. O texto do chip fica no campo.
    func abrir(animado: Bool = false) {
        lugar.levar(animado: animado)
        modo = .campo
        irAoLugar(deslizando: animado)
    }

    private func irAoLugar(deslizando: Bool) {
        abertura += 1
        abrindo = true
        desliza = deslizando
    }

    func abriu() { abrindo = false }

    /// O teclado fechou sem a pessoa pedir pelo campo. No meio da abertura, quem derruba o foco é a List, que refez a linha: ele se pede de
    /// novo.
    func perdeuOFoco() {
        if !abrindo { largarOCampo() }
    }

    /// O campo vira o chip ou, sem nada que filtre, a busca fecha inteira.
    func largarOCampo() {
        guard modo == .campo else { return }
        if estado.filtro.isEmpty { return fechar() }
        modo = .chip
        abrindo = false
    }

    func fechar() {
        modo = .fechada
        texto = ""
        abrindo = false
    }

    /// O X da barra e o × do chip: a busca fecha, e a lista volta ao alto.
    func voltar(animado: Bool) {
        lugar.irAoAlto(animado: animado && estado.filtro.isEmpty)
        fechar()
    }
}

/// O botão da barra: a lupa ou, com o campo aberto, o X que fecha a busca. Fica com os 44 pt do lápis da obra em qualquer letra, porque a
/// barra não cresce; na de acessibilidade, o dedo parado nele mostra o ícone e o nome ampliados.
struct LupaDaBarra: View {
    let busca: BuscaDoRelatorio
    @Environment(\.opcoes) private var opcoes
    @Environment(\.paleta) private var paleta

    var body: some View {
        let aberta = busca.modo == .campo, nome = aberta ? "Fechar a busca" : "Buscar gasto ou tópico"
        Button {
            if aberta { busca.voltar(animado: !opcoes.reduzirMovimento) } else { busca.abrir(animado: !opcoes.reduzirMovimento) }
        } label: {
            icone(aberta)
                .foregroundStyle(paleta.cor(.texto))
                .frame(width: 44, height: 44)
                .superficie(.navegacao, em: .circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(nome)
        .accessibilityShowsLargeContentViewer {
            icone(aberta)
            Text(nome)
        }
        .accessibilityIdentifier("buscarNoRelatorio")
    }

    @ViewBuilder private func icone(_ aberta: Bool) -> some View {
        if aberta {
            Image(systemName: "xmark").font(.system(size: 17, weight: .semibold))
        } else {
            Image(decorative: "Icones/lupa").resizable().frame(width: 22, height: 22)
        }
    }
}

/// A linha embaixo do título: a cápsula de metadados, o campo ou o chip. É uma linha só da List, e só ela lê a busca: trocar de linha faria a
/// List medir de novo as de cima, e a tela pularia debaixo do dedo.
struct LinhaDaBusca<Metadados: View>: View {
    let busca: BuscaDoRelatorio
    @ViewBuilder let metadados: Metadados
    @Environment(\.opcoes) private var opcoes
    @Environment(\.dynamicTypeSize) private var letra
    @FocusState private var foco: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            switch busca.modo {
            case .fechada: metadados
            case .campo:
                CampoDoRelatorio(busca: busca, foco: $foco, buscar: largar)
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { if busca.lugar.fechaOTeclado($0) { largar() } }
            case .chip:
                ChipDaBusca(termo: busca.termo) { busca.voltar(animado: !opcoes.reduzirMovimento) }
            }
        }
        // O sólido fica a 16 pt da cápsula e a 12 do campo e do chip. Em cima dos dois, o vão tira o texto do desfoque da barra, que o
        // deixava mole; ele é da linha, e não do lugar da lista, para a cápsula da obra seguir escondida atrás da barra.
        .padding(.bottom, busca.modo == .fechada ? 4 : 0)
        .padding(.top, busca.modo == .fechada ? 0 : busca.lugar.vao)
        .background { MarcaDoLugar(lugar: busca.lugar) }
        .task(id: busca.abertura) { await abrir() }
        // A letra que muda mexe na altura do título, e a lista vai de novo ao lugar: sem isso, o campo podia sumir atrás da barra com o
        // teclado aberto. Na auditoria do iOS 26, a List ainda refaz a linha a cada letra e derruba o foco.
        .onChange(of: letra) { if busca.modo == .campo { busca.abrir() } }
        .onChange(of: foco) { if !foco { busca.perdeuOFoco() } }
    }

    /// Leva a lista ao lugar e põe o teclado, uma volta por quadro. Só termina meio segundo depois de os dois assentarem: numa obra curta, a
    /// lista só chega lá com o espaço que o teclado abre, e a List pode refazer a linha e derrubar o foco. O dedo que começa a arrastar também
    /// termina. O que já arrastava quando o filtro mudou, no ditado, fica com a lista: ela foi ao campo uma vez, e daqui só o foco se confere.
    private func abrir() async {
        var assentados = 0, daPessoa = false
        for _ in 0..<150 {
            guard busca.abrindo, !Task.isCancelled else { return }
            if busca.lugar.arrastando { daPessoa = true }
            let noLugar = daPessoa || busca.lugar.levar(animado: busca.desliza)
            assentados = noLugar && foco ? assentados + 1 : 0
            if assentados == 30 { break }
            if !foco { foco = true }
            try? await Task.sleep(for: .milliseconds(16))
        }
        busca.abriu()
    }

    private func largar() {
        foco = false
        busca.largarOCampo()
    }
}

/// O campo, com a lupa e o × que apaga o texto (parte2.css:198-203). É o `CampoDaBusca` da obra sem o × de fechar, que aqui é o da barra: o
/// texto quebra linha na letra grande, e o exemplo é desenhado num Text, porque o prompt do sistema não quebra.
private struct CampoDoRelatorio: View {
    @Bindable var busca: BuscaDoRelatorio
    let foco: FocusState<Bool>.Binding
    let buscar: () -> Void
    private static let exemplo = "Buscar gasto ou tópico"
    @Environment(\.paleta) private var paleta
    @Environment(\.vidro) private var vidro
    @Environment(\.dynamicTypeSize) private var letra

    var body: some View {
        let grande = letra.isAccessibilitySize, lupa: CGFloat = grande ? 34 : 22
        HStack(spacing: 12) {
            Image(decorative: "Icones/lupa").resizable().frame(width: lupa, height: lupa)
                .foregroundStyle(paleta.cor(vidro.secundario))
            // Pelo alto: o TextField que quebra linha não dá a linha de base, e por ela o exemplo subia ~10 pt.
            ZStack(alignment: .topLeading) {
                if busca.texto.isEmpty {
                    // O secundário mais forte também na superfície sólida: o do vidro sólido não chega a 4,5:1 sob o véu da borda.
                    Text(Self.exemplo)
                        .foregroundStyle(paleta.cor(.secundarioTransparente))
                        .accessibilityHidden(true)
                        .onTapGesture { foco.wrappedValue = true }
                }
                TextField(Self.exemplo, text: $busca.texto, prompt: Text(Self.exemplo).foregroundStyle(.clear), axis: .vertical)
                    .foregroundStyle(paleta.cor(.texto))
                    .textInputAutocapitalization(.never)
                    .submitLabel(.search)
                    .focused(foco)
                    .accessibilityLabel(Self.exemplo)       // com prompt, o título do TextField não vira o rótulo
                    .accessibilityIdentifier("campoDaBusca")
                    // No campo que quebra linha, o "buscar" do teclado chega como "\n": sai do texto e fecha o teclado.
                    .onChange(of: busca.texto) { _, novo in
                        guard novo.contains("\n") else { return }
                        busca.texto = novo.replacingOccurrences(of: "\n", with: "")
                        buscar()
                    }
            }
            .font(.body)
            .padding(.vertical, grande ? 0 : 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            if !busca.texto.isEmpty {
                Button { busca.texto = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: grande ? 30 : 18))
                        .foregroundStyle(paleta.cor(vidro.secundario))
                        .frame(width: grande ? 52 : 44, height: grande ? 52 : 44)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Apagar o texto")
                .accessibilityIdentifier("campoDaBusca-apagar")
            }
        }
        .padding(.leading, Grade.recuo)
        .padding(.trailing, busca.texto.isEmpty ? Grade.recuo : 6)
        .padding(.vertical, grande ? 12 : 0)
        .frame(minHeight: grande ? 84 : 52)
        .superficie(.conteudo, em: .rect(cornerRadius: grande ? 34 : 26))
    }
}

/// O chip, um botão só, que tira a busca. O texto comprido quebra linha, e por isso o canto é o de uma linha: o da cápsula cresceria com a
/// altura e comeria o texto.
private struct ChipDaBusca: View {
    let termo: String
    let tirar: () -> Void
    @Environment(\.paleta) private var paleta
    @Environment(\.vidro) private var vidro
    @Environment(\.dynamicTypeSize) private var letra

    var body: some View {
        let grande = letra.isAccessibilitySize
        Button(action: tirar) {
            HStack(spacing: 0) {
                Text("“\(termo)”")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(paleta.cor(.texto))
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, grande ? 10 : 8)
                Image(systemName: "xmark")
                    .font(.system(size: grande ? 22 : 14, weight: .semibold))
                    .foregroundStyle(paleta.cor(vidro.secundario))
                    .frame(width: grande ? 52 : 44, height: grande ? 52 : 44)
            }
            .padding(EdgeInsets(top: 0, leading: Grade.recuo, bottom: 0, trailing: 4))
            .frame(minHeight: grande ? 72 : 44)
            .superficie(.conteudo, em: .rect(cornerRadius: grande ? 32 : 22))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Busca: \(termo), remover")
        .accessibilityIdentifier("chipDaBusca")
    }
}

import Nucleo
import SwiftUI

extension Senal.Familia {
    var titulo: String {
        switch self {
        case .peligro: "Peligro"
        case .prioridad: "Prioridad"
        case .prohibicion: "Prohibición y restricción"
        case .obligacion: "Obligación"
        case .fin: "Fin de prohibición u obligación"
        case .indicacion: "Indicaciones generales"
        case .carriles: "Carriles"
        case .servicio: "Servicios"
        case .orientacion: "Orientación"
        case .panel: "Paneles complementarios"
        case .otras: "Otras señales"
        }
    }

    var muestra: String {
        switch self {
        case .peligro: "P-13a"
        case .prioridad: "R-2"
        case .prohibicion: "R-101"
        case .obligacion: "R-402"
        case .fin: "R-500"
        case .indicacion: "S-13"
        case .carriles: "S-52"
        case .servicio: "S-105"
        case .orientacion: "S-410"
        case .panel: "S-800"
        case .otras: "S-991a"
        }
    }
}

struct SenalesVista: View {
    @Environment(Estudio.self) private var estudio
    @State private var busca = ""
    @State private var serie: SerieSenales?

    var body: some View {
        NavigationStack {
            List {
                if busca.isEmpty {
                    Section {
                        ForEach(Senal.Familia.allCases, id: \.self) { f in
                            NavigationLink { FamiliaVista(familia: f) } label: {
                                HStack(spacing: 14) {
                                    PlacaSenal(codigo: f.muestra, lado: 48)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(f.titulo).font(.body.weight(.medium))
                                        Text("\(estudio.contenido.senales.count { $0.familia == f }) señales").font(.footnote).foregroundStyle(.secondary)
                                    }
                                }
                                .accessibilityElement(children: .combine)
                            }
                            .accessibilityIdentifier("familia.\(f.rawValue)")
                        }
                    } footer: { Text("Catálogo oficial vigente desde el 1 de julio de 2025 (Real Decreto 465/2025).") }
                } else {
                    let r = encontradas
                    if r.isEmpty { ContentUnavailableView.search(text: busca) }
                    ForEach(r) { FilaSenal(senal: $0) }
                }
            }
            .navigationTitle("Señales")
            .searchable(text: $busca, placement: .navigationBarDrawer(displayMode: .always), prompt: "Nombre o código, como R-301")
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Test") { serie = SerieSenales(estudio, familia: nil) }.accessibilityIdentifier("senales.test") } }
            .fullScreenCover(item: $serie) { TestSenalesVista(serie: $0) }
        }
    }

    private var encontradas: [Senal] {
        let q = busca.trimmingCharacters(in: .whitespaces)
        let cod = q.replacingOccurrences(of: "-", with: "").replacingOccurrences(of: " ", with: "").lowercased()
        return estudio.contenido.senales.filter {
            $0.codigo.replacingOccurrences(of: "-", with: "").lowercased().hasPrefix(cod) || $0.nombre.localizedStandardContains(q)
        }
    }
}

struct FilaSenal: View {
    let senal: Senal
    @State private var ficha = false

    var body: some View {
        Button { ficha = true } label: {
            HStack(spacing: 14) {
                PlacaSenal(codigo: senal.codigo, lado: 64)
                VStack(alignment: .leading, spacing: 2) {
                    Text(senal.nombre).multilineTextAlignment(.leading)
                    Text(senal.codigo).font(.footnote).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            .contentShape(.rect)
            .accessibilityElement(children: .combine)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("senal.\(senal.codigo)")
        .sheet(isPresented: $ficha) { FichaSenal(senal: senal) }
    }
}

struct FamiliaVista: View {
    @Environment(Estudio.self) private var estudio
    let familia: Senal.Familia
    @State private var serie: SerieSenales?

    var body: some View {
        let s = estudio.contenido.senales.filter { $0.familia == familia }
        List(s) { FilaSenal(senal: $0) }
            .navigationTitle(familia.titulo).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if s.count(where: \.test) >= 4 {
                    ToolbarItem(placement: .topBarTrailing) { Button("Test") { serie = SerieSenales(estudio, familia: familia) }.accessibilityIdentifier("familia.test") }
                }
            }
            .fullScreenCover(item: $serie) { TestSenalesVista(serie: $0) }
    }
}

struct FichaSenal: View {
    @Environment(\.dismiss) private var cerrar
    let senal: Senal

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    PlacaSenal(codigo: senal.codigo, lado: 190).frame(maxWidth: .infinity)
                    Text(senal.nombre).font(.title2.bold()).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                    Text(senal.definicion).fixedSize(horizontal: false, vertical: true)
                    Text("Definición del catálogo oficial, Real Decreto 465/2025.").font(.footnote).foregroundStyle(.secondary)
                }
                .padding(20)
            }
            .navigationTitle(senal.codigo).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Cerrar") { cerrar() }.accessibilityIdentifier("senal.cerrar") } }
        }
        .presentationDetents([.medium, .large])
    }
}

@MainActor
struct SerieSenales: Identifiable {
    let id = UUID()
    let preguntas: [PreguntaSenal]
    init(_ e: Estudio, familia: Senal.Familia?) {
        preguntas = PreguntaSenal.serie(e.contenido.senales, familia: familia, cuantas: 10, progreso: e.progreso, azar: &e.azar)
    }

    init(parecidas e: Estudio) {
        preguntas = PreguntaSenal.parecidas(e.contenido.senales, grupos: e.contenido.parecidas ?? [], cuantas: 10, progreso: e.progreso, azar: &e.azar)
    }
}

struct TestSenalesVista: View {
    @Environment(Estudio.self) private var estudio
    @Environment(\.dismiss) private var cerrar
    let serie: SerieSenales
    @State private var i = 0
    @State private var elegida: String?
    @State private var aciertos = 0
    @State private var falladas: [Senal] = []

    var body: some View {
        NavigationStack {
            Group {
                if i < serie.preguntas.count { pregunta(serie.preguntas[i]) } else { fin }
            }
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Salir", systemImage: "xmark") { cerrar() }.accessibilityIdentifier("senales.salir") } }
        }
        .interactiveDismissDisabled()
    }

    private func pregunta(_ q: PreguntaSenal) -> some View {
        ScrollViewReader { lector in
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if q.tipo == .queSignifica {
                        PlacaSenal(codigo: q.senal.codigo, lado: 170).frame(maxWidth: .infinity).accessibilityHidden(false).accessibilityLabel("Señal \(q.senal.codigo)")
                        Text("¿Qué señal es?").font(.title3.weight(.semibold))
                        VStack(spacing: 10) {
                            ForEach(Array(q.opciones.enumerated()), id: \.element.codigo) { n, s in
                                OpcionVista(letra: ["A", "B", "C"][n], texto: s.nombre, estado: estado(s, q)) { elegir(s, q, lector) }
                                    .accessibilityIdentifier("senales.opcion.\(n)")
                            }
                        }
                    } else {
                        Text(q.senal.nombre).font(.title2.bold()).fixedSize(horizontal: false, vertical: true)
                        Text("¿Cuál es?").foregroundStyle(.secondary)
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                            ForEach(Array(q.opciones.enumerated()), id: \.element.codigo) { n, s in dibujo(n, s, q, lector) }
                        }
                    }
                    if let e = elegida {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(e == q.senal.codigo ? "Correcto" : "No es esa").font(.headline).foregroundStyle(e == q.senal.codigo ? .bien : .red)
                            Text(q.senal.definicion).fixedSize(horizontal: false, vertical: true)
                        }
                        .id("explica")
                    }
                }
                .id("arriba")
                .padding(20).frame(maxWidth: 640).frame(maxWidth: .infinity)
            }
            .barraInferior {
                Button(i + 1 == serie.preguntas.count ? "Ver resultado" : "Siguiente") {
                    i += 1
                    elegida = nil
                    lector.scrollTo("arriba", anchor: .top)
                }
                .buttonStyle(BotonPrincipal()).disabled(elegida == nil).accessibilityIdentifier("senales.siguiente")
            }
        }
        .navigationTitle("\(i + 1) de \(serie.preguntas.count)").navigationBarTitleDisplayMode(.inline)
    }

    private func dibujo(_ n: Int, _ s: Senal, _ q: PreguntaSenal, _ lector: ScrollViewProxy) -> some View {
        let e = estado(s, q)
        return Button { elegir(s, q, lector) } label: {
            PlacaSenal(codigo: s.codigo, lado: 120).frame(maxWidth: .infinity).padding(.vertical, 12)
                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(e == .bien ? Color.bien : e == .mal ? .red : .clear, lineWidth: 3))
                .overlay(alignment: .topTrailing) {
                    if e == .bien || e == .mal { Image(systemName: e == .bien ? "checkmark.circle.fill" : "xmark.circle.fill").font(.title2).foregroundStyle(e == .bien ? .bien : .red).padding(8) }
                }
                .opacity(e == .apagada ? 0.5 : 1)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Señal \(s.codigo)").accessibilityIdentifier("senales.dibujo.\(n)")
    }

    private func estado(_ s: Senal, _ q: PreguntaSenal) -> OpcionVista.Estado {
        guard let e = elegida else { return .libre }
        return s == q.senal ? .bien : s.codigo == e ? .mal : .apagada
    }

    private func elegir(_ s: Senal, _ q: PreguntaSenal, _ lector: ScrollViewProxy) {
        guard elegida == nil else { return }
        let bien = s == q.senal
        elegida = s.codigo
        if bien { aciertos += 1 } else { falladas.append(q.senal) }
        estudio.anotar(PreguntaSenal.clave(q.senal), acierto: bien)
        UINotificationFeedbackGenerator().notificationOccurred(bien ? .success : .error)
        withAnimation { lector.scrollTo("explica", anchor: .bottom) }
    }

    private var fin: some View {
        List {
            Section {
                Text("\(aciertos) de \(serie.preguntas.count)").font(.system(size: 56, weight: .bold, design: .rounded)).monospacedDigit().minimumScaleFactor(0.5)
                    .listRowBackground(Color.clear).accessibilityIdentifier("senales.marcador")
            }
            if !falladas.isEmpty { Section("Para repasar") { ForEach(falladas) { FilaSenal(senal: $0) } } }
        }
        .barraInferior { Button("Listo") { cerrar() }.buttonStyle(BotonPrincipal()).accessibilityIdentifier("senales.listo") }
        .navigationTitle("Resultado").navigationBarTitleDisplayMode(.inline)
    }
}

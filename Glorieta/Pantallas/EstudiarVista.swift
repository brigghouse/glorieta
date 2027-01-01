import Nucleo
import SwiftUI

struct EstudiarVista: View {
    @Environment(Estudio.self) private var estudio
    let irAPracticar: () -> Void
    @State private var ajustes = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if let t = estudio.siguiente {
                        NavigationLink(value: t) {
                            FilaConPlaca(codigo: t.senal, lado: 64) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(estudio.progreso.leidos.isEmpty ? "Empieza por aquí" : "Sigue por aquí").font(.subheadline).foregroundStyle(.secondary)
                                    Text(t.titulo).font(.title3.weight(.semibold))
                                }
                            } cola: { EmptyView() }
                            .padding(.vertical, 6)
                        }
                        .accessibilityIdentifier("estudiar.seguir")
                    }
                    if let d = diasQueFaltan { Label(d, systemImage: "calendar").font(.subheadline) }
                }
                Section {
                    NavigationLink { NovedadesVista() } label: { Label("Qué ha cambiado en 2025 y 2026", systemImage: "sparkle.magnifyingglass") }
                        .accessibilityIdentifier("estudiar.novedades")
                    NavigationLink { ClavesVista() } label: { Label("Chuleta para el último repaso", systemImage: "list.bullet.rectangle") }
                        .accessibilityIdentifier("estudiar.claves")
                }
                Section("Temas") {
                    ForEach(Array(estudio.contenido.temas.enumerated()), id: \.element.id) { i, t in
                        NavigationLink(value: t) { FilaTema(numero: i + 1, tema: t) }.accessibilityIdentifier("tema.\(i + 1)")
                    }
                }
            }
            .navigationTitle("Estudiar")
            .navigationDestination(for: Tema.self) { TemaVista(tema: $0) }
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Ajustes", systemImage: "gearshape") { ajustes = true }.accessibilityIdentifier("ajustes") } }
            .sheet(isPresented: $ajustes) { AjustesVista() }
        }
    }

    private var diasQueFaltan: String? {
        guard let f = estudio.progreso.fechaExamen else { return nil }
        let c = Calendar.current
        let n = c.dateComponents([.day], from: c.startOfDay(for: .now), to: c.startOfDay(for: f)).day ?? 0
        return switch n {
        case ..<0: nil
        case 0: "Hoy es tu examen"
        case 1: "Tu examen es mañana"
        default: "Faltan \(n) días para tu examen"
        }
    }
}

struct FilaTema: View {
    @Environment(Estudio.self) private var estudio
    let numero: Int
    let tema: Tema

    var body: some View {
        let n = estudio.progreso.dominadas(tema.preguntas)
        FilaConPlaca(codigo: tema.senal, lado: 44, hueco: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(tema.titulo).font(.body.weight(.medium))
                Text(estado(n)).font(.footnote).foregroundStyle(.secondary)
            }
        } cola: {
            Anillo(valor: tema.preguntas.isEmpty ? 0 : Double(n) / Double(tema.preguntas.count))
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Tema \(numero), \(tema.titulo). \(estado(n))")
        .accessibilityAddTraits(.isButton)
    }

    private func estado(_ n: Int) -> String {
        let leidos = tema.apartados.count { estudio.leido(tema, $0) }
        if n > 0 { return "Dominas \(n) de \(tema.preguntas.count)" }
        if leidos > 0 { return "\(leidos) de \(tema.apartados.count) apartados leídos" }
        return "Sin empezar"
    }
}

struct TemaVista: View {
    @Environment(Estudio.self) private var estudio
    @Environment(\.dynamicTypeSize) private var letra
    let tema: Tema
    @State private var enTest = false

    private var numero: Int { (estudio.contenido.temas.firstIndex(of: tema) ?? 0) + 1 }

    var body: some View {
        List {
            Section {
                let fila = letra.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10)) : AnyLayout(HStackLayout(alignment: .top, spacing: 14))
                // El título va dentro de la lista: el grande de la barra solo tiene una línea y se corta.
                VStack(alignment: .leading, spacing: 14) {
                    Text(tema.titulo).font(.title.bold()).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader).accessibilityIdentifier("tema.titulo")
                    fila {
                        PlacaSenal(codigo: tema.senal, lado: 72)
                        Text(tema.resumen).font(.body).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 0, leading: 4, bottom: 4, trailing: 4))
            }
            Section("Apuntes") {
                ForEach(Array(tema.apartados.enumerated()), id: \.element.id) { i, a in
                    NavigationLink { ApartadoVista(tema: tema, indice: i) } label: {
                        HStack {
                            Text(a.titulo)
                            Spacer()
                            if estudio.leido(tema, a) { Image(systemName: "checkmark").font(.footnote.weight(.semibold)).foregroundStyle(.bien).accessibilityLabel("Leído") }
                        }
                    }
                    .accessibilityIdentifier("apartado.\(i + 1)")
                }
            }
            Section {
                Button("Test de 10 preguntas") { test(10) }.accessibilityIdentifier("tema.test10")
                Button("Todas las del tema (\(tema.preguntas.count))") { test(tema.preguntas.count) }.accessibilityIdentifier("tema.testTodas")
                let dificiles = tema.preguntas.filter(\.dificil)
                if !dificiles.isEmpty {
                    Button("Solo las difíciles (\(dificiles.count))") {
                        estudio.empezarPractica(tema.titulo, de: dificiles, cuantas: dificiles.count)
                        enTest = true
                    }
                    .accessibilityIdentifier("tema.dificiles")
                }
            } header: { Text("Test") } footer: {
                Text("Dominas \(estudio.progreso.dominadas(tema.preguntas)) de \(tema.preguntas.count). Una pregunta cuenta como dominada cuando la aciertas en dos días distintos.")
            }
        }
        .navigationTitle("Tema \(numero) de \(estudio.contenido.temas.count)").navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(isPresented: $enTest) { TestVista() }
    }

    private func test(_ n: Int) {
        estudio.empezarPractica(tema.titulo, de: tema.preguntas, cuantas: n)
        enTest = true
    }
}

struct ApartadoVista: View {
    @Environment(Estudio.self) private var estudio
    let tema: Tema
    @State var indice: Int
    @State private var enTest = false
    @State private var voz = Voz()

    private var a: Apartado { tema.apartados[indice] }
    private var preguntas: [Pregunta] { tema.preguntas.filter { $0.apartado == a.id } }

    var body: some View {
        ScrollViewReader { lector in
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text(a.titulo).font(.title.bold()).accessibilityAddTraits(.isHeader).id("arriba")
                    ForEach(Array(a.bloques.enumerated()), id: \.offset) { BloqueVista(bloque: $0.element) }
                    if !a.ley.isEmpty {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Dónde lo dice la ley").font(.headline)
                            BotonesLey(ley: a.ley)
                        }
                        .padding(.top, 8)
                    }
                    if !preguntas.isEmpty {
                        Button("Comprobar con \(min(3, preguntas.count)) \(preguntas.count == 1 ? "pregunta" : "preguntas")") {
                            voz.parar()
                            estudio.marcarLeido(tema, a)
                            estudio.empezarPractica(a.titulo, de: preguntas, cuantas: 3)
                            enTest = true
                        }
                        .buttonStyle(BotonSecundario())
                        .accessibilityIdentifier("apartado.comprobar")
                    }
                }
                .padding(20)
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity)
            }
            .barraInferior {
                if indice + 1 < tema.apartados.count {
                    Button("Siguiente: \(tema.apartados[indice + 1].titulo)") {
                        voz.parar()
                        estudio.marcarLeido(tema, a)
                        indice += 1
                        lector.scrollTo("arriba", anchor: .top)
                    }
                    .buttonStyle(BotonPrincipal()).lineLimit(2)
                    .accessibilityIdentifier("apartado.siguiente")
                } else {
                    Button("Hacer el test del tema") {
                        voz.parar()
                        estudio.marcarLeido(tema, a)
                        estudio.empezarPractica(tema.titulo, de: tema.preguntas, cuantas: 10)
                        enTest = true
                    }
                    .buttonStyle(BotonPrincipal())
                    .accessibilityIdentifier("apartado.test")
                }
            }
        }
        .background(Color(.systemBackground))
        .navigationTitle("\(indice + 1) de \(tema.apartados.count)").navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .topBarTrailing) { BotonVoz(voz: voz) { a.hablado } } }
        .toolbar(.hidden, for: .tabBar)
        .onDisappear { voz.parar() }
        .fullScreenCover(isPresented: $enTest) { TestVista() }
    }
}

extension Apartado {
    /// Los apuntes tal como se leen en voz alta.
    var hablado: String {
        ([titulo] + bloques.flatMap { b -> [String] in
            switch b.tipo {
            case .tabla: (b.filas ?? []).map { $0.joined(separator: ", ") }
            case .senales: []
            case .escena: b.lista ?? []
            default: (b.texto.map { [$0] } ?? []) + (b.lista ?? [])
            }
        }).map { $0.hasSuffix(".") ? $0 : $0 + "." }.joined(separator: " ")
    }
}

struct BloqueVista: View {
    @Environment(Estudio.self) private var estudio
    let bloque: Bloque
    @State private var senal: Senal?

    var body: some View {
        switch bloque.tipo {
        case .texto:
            Text(conNegrita(bloque.texto ?? "")).fixedSize(horizontal: false, vertical: true)
        case .lista:
            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array((bloque.lista ?? []).enumerated()), id: \.offset) { _, t in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Circle().frame(width: 5, height: 5).offset(y: -3).foregroundStyle(.secondary)
                        Text(conNegrita(t)).fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        case .clave: aviso("Para el examen", "star.fill", .tinta)
        case .ojo: aviso("Ojo", "exclamationmark.triangle.fill", .red)
        case .nuevo: aviso("Cambio reciente", "clock.arrow.circlepath", .blue)
        case .tabla: tabla
        case .senales:
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: 12) {
                    ForEach(bloque.lista ?? [], id: \.self) { c in
                        if let s = estudio.senales[c] {
                            Button { senal = s } label: {
                                VStack(spacing: 6) {
                                    PlacaSenal(codigo: c, lado: 92)
                                    Text(s.nombre).font(.caption).multilineTextAlignment(.center).lineLimit(3).frame(width: 104)
                                }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(s.nombre)
                        }
                    }
                }
            }
            .scrollIndicators(.hidden)
            .sheet(item: $senal) { FichaSenal(senal: $0) }
        case .escena:
            VStack(alignment: .leading, spacing: 8) {
                Lamina(ruta: bloque.imagen ?? "", descripcion: bloque.lista?.first)
                if let p = bloque.texto, !p.isEmpty { Text(p).font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
            }
        }
    }

    private func aviso(_ titulo: String, _ icono: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(titulo, systemImage: icono).font(.subheadline.weight(.semibold)).foregroundStyle(color)
            Text(conNegrita(bloque.texto ?? "")).fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(color.opacity(0.08), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    @Environment(\.dynamicTypeSize) private var letra

    @ViewBuilder private var tabla: some View {
        let cab = bloque.cabecera ?? [], filas = bloque.filas ?? []
        VStack(spacing: 0) {
            if letra.isAccessibilitySize {
                ForEach(Array(filas.enumerated()), id: \.offset) { i, f in
                    if i > 0 { Divider() }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(f.first ?? "").font(.body.weight(.semibold))
                        ForEach(Array(zip(cab, f).enumerated().dropFirst()), id: \.offset) { Text("\($0.element.0): \($0.element.1)") }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading).padding(12)
                }
            } else {
                fila(cab).font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                ForEach(Array(filas.enumerated()), id: \.offset) { _, f in
                    Divider()
                    fila(f).accessibilityElement(children: .ignore).accessibilityLabel(zip(cab, f).map { "\($0): \($1)" }.joined(separator: ", "))
                }
            }
        }
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func fila(_ c: [String]) -> some View {
        HStack(alignment: .top, spacing: 10) {
            ForEach(Array(c.enumerated()), id: \.offset) { i, t in
                Text(conNegrita(t)).fontWeight(i == 0 ? nil : .medium).frame(maxWidth: .infinity, alignment: .leading).fixedSize(horizontal: false, vertical: true)
            }
        }
        .font(.subheadline)
        .padding(.horizontal, 12).padding(.vertical, 10)
    }
}

/// Todos los cambios recientes de la norma, juntos.
struct NovedadesVista: View {
    @Environment(Estudio.self) private var estudio

    var body: some View {
        List {
            Section {
                Text("El Reglamento General de Circulación cambió el 1 de octubre de 2026, y el catálogo de señales, el 1 de julio de 2025. Si estudias con material antiguo, mira esto.")
                    .listRowBackground(Color.clear)
            }
            ForEach(estudio.contenido.temas) { t in
                let n = t.apartados.flatMap { a in a.bloques.filter { $0.tipo == .nuevo } }
                if !n.isEmpty {
                    Section(t.titulo) { ForEach(Array(n.enumerated()), id: \.offset) { Text(conNegrita($0.element.texto ?? "")) } }
                }
            }
        }
        .navigationTitle("Qué ha cambiado").navigationBarTitleDisplayMode(.inline)
    }
}

struct ClavesVista: View {
    @Environment(Estudio.self) private var estudio

    var body: some View {
        List {
            ForEach(estudio.contenido.temas) { t in
                let c = t.apartados.flatMap { a in a.bloques.filter { $0.tipo == .clave || $0.tipo == .ojo } }
                if !c.isEmpty {
                    Section(t.titulo) { ForEach(Array(c.enumerated()), id: \.offset) { Text(conNegrita($0.element.texto ?? "")).font(.subheadline) } }
                }
            }
        }
        .navigationTitle("Chuleta").navigationBarTitleDisplayMode(.inline)
    }
}

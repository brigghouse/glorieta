import Nucleo
import SwiftUI

/// El test en marcha, de práctica o de examen. Al acabar enseña el resultado en la misma pantalla.
struct TestVista: View {
    @Environment(Estudio.self) private var estudio
    @Environment(\.dismiss) private var cerrar
    @Environment(\.scenePhase) private var fase
    @State private var resultado: Simulacro?
    @State private var resumen: Resumen?
    @State private var salir = false
    @State private var entregar = false
    @State private var indice = false
    @State private var voz = Voz()
    @State private var marca: Date?
    private let reloj = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    struct Resumen { var aciertos: Int; var falladas: [Pregunta]; var total: Int; var sinFallar = false }

    var body: some View {
        NavigationStack {
            Group {
                if let r = resultado {
                    ResultadoVista(simulacro: r, repasar: { estudio.empezar(.practica, titulo: "Las que has fallado", $0); resultado = nil }) { cerrar() }
                } else if let r = resumen {
                    FinPracticaVista(resumen: r, repetir: { estudio.empezar(.practica, titulo: "Las que has fallado", r.falladas); resumen = nil }, cerrar: { cerrar() })
                } else if let s = estudio.sesion {
                    test(s)
                } else {
                    Color.clear.onAppear { cerrar() }
                }
            }
        }
        .interactiveDismissDisabled()
        .onReceive(reloj) { _ in contar() }
        .onChange(of: fase, initial: true) { _, f in marca = f == .active ? .now : nil }
        .onDisappear { voz.parar() }
    }

    private func contar() {
        guard fase == .active, resultado == nil, resumen == nil, let s = estudio.sesion else { return }
        let ahora = Date.now
        if let m = marca { estudio.sumar(segundos: ahora.timeIntervalSince(m)) }
        marca = ahora
        if s.modo == .examen, s.restante <= 0 { acabar() }
    }

    private func acabar() {
        guard let s = estudio.sesion else { return }
        voz.parar()
        if s.modo == .examen {
            resultado = estudio.terminar()
        } else {
            let hechas = zip(s.preguntas, s.elegidas).filter { $0.1 != nil }.map { (estudio.pregunta($0.0), $0.1!) }
            resumen = Resumen(aciertos: hechas.count { $0.0.correcta == $0.1 }, falladas: hechas.filter { $0.0.correcta != $0.1 }.map(\.0), total: hechas.count, sinFallar: s.hastaFallar == true)
            estudio.terminar()
        }
    }

    private func test(_ s: Sesion) -> some View {
        let p = estudio.pregunta(s.preguntas[s.actual])
        let vista = s.modo == .practica ? s.elegidas[s.actual] : nil
        let sinFallar = s.hastaFallar == true
        let ultima = s.actual + 1 == s.preguntas.count || (sinFallar && vista != nil && vista != p.correcta)
        return ScrollViewReader { lector in
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    PreguntaVista(pregunta: p, orden: s.orden[s.actual], elegida: s.elegidas[s.actual], corregida: vista != nil) { o in
                        estudio.elegir(o)
                        if s.modo == .practica {
                            UINotificationFeedbackGenerator().notificationOccurred(o == p.correcta ? .success : .error)
                            withAnimation { lector.scrollTo("explica", anchor: .bottom) }
                        }
                    }
                    .id("arriba")
                    if s.modo == .examen {
                        let d = s.dudosa(s.actual)
                        Button { estudio.alternarDudosa() } label: {
                            Label(d ? "Marcada para revisar" : "Marcar para revisar", systemImage: d ? "flag.fill" : "flag").font(.subheadline.weight(.medium))
                                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("test.marcar")
                    }
                    if let e = vista { ExplicaVista(pregunta: p, acierto: e == p.correcta).id("explica") }
                }
                .padding(20)
                .frame(maxWidth: 640).frame(maxWidth: .infinity)
            }
            .barraInferior {
                HStack(spacing: 10) {
                    if s.modo == .examen {
                        Button { mover(-1, lector) } label: { Image(systemName: "chevron.left").frame(maxWidth: 24) }
                            .buttonStyle(BotonSecundario()).frame(width: 64).disabled(s.actual == 0).opacity(s.actual == 0 ? 0.4 : 1)
                            .accessibilityLabel("Anterior").accessibilityIdentifier("test.anterior")
                    }
                    Button(ultima ? (s.modo == .examen ? "Terminar" : "Ver resultado") : "Siguiente") {
                        if !ultima { mover(1, lector) } else if s.modo == .examen { entregar = true } else { acabar() }
                    }
                    .buttonStyle(BotonPrincipal())
                    .disabled(s.modo == .practica && vista == nil)
                    .accessibilityIdentifier("test.siguiente")
                }
            }
        }
        .navigationTitle(s.modo == .examen ? tiempo(s.restante) : "\(s.actual + 1) de \(s.preguntas.count)")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Salir", systemImage: "xmark") { s.contestadas == 0 ? { estudio.abandonar(); cerrar() }() : (salir = true) }.accessibilityIdentifier("test.salir")
            }
            ToolbarItem(placement: .principal) {
                if s.modo == .examen {
                    Text(tiempo(s.restante)).font(.headline).monospacedDigit().foregroundStyle(s.restante < 300 ? .red : .primary)
                        .accessibilityLabel("Quedan \(Int(s.restante) / 60) minutos").accessibilityIdentifier("test.tiempo")
                } else if sinFallar {
                    Text(s.actual == 0 ? "Sin fallar" : s.actual == 1 ? "1 seguida" : "\(s.actual) seguidas").font(.headline).monospacedDigit().accessibilityIdentifier("test.seguidas")
                } else {
                    VStack(spacing: 4) {
                        Text("\(s.actual + 1) de \(s.preguntas.count)").font(.subheadline.weight(.semibold)).monospacedDigit()
                        ProgressView(value: Double(s.contestadas), total: Double(s.preguntas.count)).frame(width: 120)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                if s.modo == .examen {
                    Button("\(s.actual + 1)/\(s.preguntas.count)") { indice = true }.monospacedDigit().accessibilityLabel("Ver todas las preguntas").accessibilityIdentifier("test.indice")
                } else {
                    BotonVoz(voz: voz) { ([p.enunciado] + s.orden[s.actual].enumerated().map { "\(["A", "B", "C"][$0.offset]): \(p.opciones[$0.element])" }).joined(separator: ". ") }
                }
            }
        }
        .sheet(isPresented: $indice) { IndiceVista() }
        .confirmationDialog(s.modo == .examen ? "Salir del simulacro" : "Salir del test", isPresented: $salir, titleVisibility: .visible) {
            Button("Guardar y seguir luego") { cerrar() }.accessibilityIdentifier("test.guardar")
            Button(s.modo == .examen ? "Descartar el simulacro" : "Terminar ya", role: .destructive) {
                if s.modo == .examen { estudio.abandonar(); cerrar() } else { acabar() }
            }
            Button("Cancelar", role: .cancel) {}
        } message: {
            Text(s.modo == .examen ? "Si lo guardas, el reloj se para." : "Lo que ya has contestado cuenta.")
        }
        .alert("¿Entregar el examen?", isPresented: $entregar) {
            Button("Entregar") { acabar() }
            if s.contestadas < s.preguntas.count || s.dudosas != nil {
                Button("Ver la lista") {
                    // La lista no se abre hasta que el aviso se ha ido.
                    Task { try? await Task.sleep(for: .milliseconds(400)); indice = true }
                }
            }
            Button("Seguir", role: .cancel) {}
        } message: {
            Text(avisoAlEntregar(s))
        }
    }

    private func avisoAlEntregar(_ s: Sesion) -> String {
        let b = s.preguntas.count - s.contestadas, d = s.dudosas?.count ?? 0
        var t = b == 0 ? "Has contestado todas." : b == 1 ? "Queda 1 en blanco y cuenta como fallo." : "Quedan \(b) en blanco y cuentan como fallos."
        if d > 0 { t += d == 1 ? " Tienes 1 marcada para revisar." : " Tienes \(d) marcadas para revisar." }
        return t
    }

    private func mover(_ d: Int, _ lector: ScrollViewProxy) {
        voz.parar()
        estudio.ir(a: (estudio.sesion?.actual ?? 0) + d)
        lector.scrollTo("arriba", anchor: .top)
    }

    private func tiempo(_ s: Double) -> String { String(format: "%02d:%02d", Int(s) / 60, Int(s) % 60) }
}

struct PreguntaVista: View {
    let pregunta: Pregunta
    let orden: [Int]
    let elegida: Int?
    let corregida: Bool
    let elegir: (Int) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            if let i = pregunta.imagen { Lamina(ruta: i, descripcion: pregunta.descripcion) }
            Text(pregunta.enunciado).font(.title3.weight(.semibold)).fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader).accessibilityIdentifier("test.enunciado")
            VStack(spacing: 10) {
                ForEach(Array(orden.enumerated()), id: \.element) { i, o in
                    OpcionVista(letra: ["A", "B", "C", "D"][i], texto: pregunta.opciones[o], estado: estado(o)) { elegir(o) }
                        .accessibilityIdentifier("test.opcion.\(i)")
                }
            }
        }
    }

    private func estado(_ o: Int) -> OpcionVista.Estado {
        if corregida { return o == pregunta.correcta ? .bien : o == elegida ? .mal : .apagada }
        return o == elegida ? .elegida : .libre
    }
}

struct OpcionVista: View {
    enum Estado { case libre, elegida, bien, mal, apagada }
    let letra: String
    let texto: String
    let estado: Estado
    let tocar: () -> Void

    var body: some View {
        Button(action: tocar) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Group {
                    switch estado {
                    case .bien: Image(systemName: "checkmark.circle.fill")
                    case .mal: Image(systemName: "xmark.circle.fill")
                    default: Text(letra)
                    }
                }
                .font(.headline).foregroundStyle(color)
                .frame(minWidth: 22)
                Text(texto).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(14)
            .frame(minHeight: 52)
            .background(fondo, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(borde, lineWidth: 2))
            .opacity(estado == .apagada ? 0.55 : 1)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(letra). \(texto)")
        .accessibilityValue(estado == .bien ? "Correcta" : estado == .mal ? "Tu respuesta, incorrecta" : estado == .elegida ? "Elegida" : "")
        .accessibilityAddTraits(estado == .elegida ? .isSelected : [])
    }

    private var color: Color { estado == .bien ? .bien : estado == .mal ? .red : estado == .elegida ? .tinta : .secondary }
    private var borde: Color { estado == .bien ? .bien : estado == .mal ? .red : estado == .elegida ? .tinta : .clear }
    private var fondo: Color { estado == .bien ? .bien.opacity(0.1) : estado == .mal ? .red.opacity(0.1) : Color(.secondarySystemBackground) }
}

struct ExplicaVista: View {
    @Environment(Estudio.self) private var estudio
    let pregunta: Pregunta
    var acierto: Bool?
    @State private var leyendo = false

    private var apunte: Apartado? { estudio.tema(pregunta.tema)?.apartados.first { $0.id == pregunta.apartado } }

    private func accion(_ t: String, _ i: String, _ f: @escaping () -> Void) -> some View {
        Button(action: f) {
            Label(t, systemImage: i).font(.subheadline.weight(.medium)).multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let a = acierto { Text(a ? "Correcto" : "No es esa").font(.headline).foregroundStyle(a ? .bien : .red).accessibilityIdentifier("test.veredicto") }
            Text(pregunta.explica).fixedSize(horizontal: false, vertical: true)
            BotonesLey(ley: pregunta.ley, fuente: pregunta.fuente)
            if let a = apunte {
                accion("Repasar el apunte: \(a.titulo)", "book") { leyendo = true }.accessibilityIdentifier("explica.apunte")
                    .sheet(isPresented: $leyendo) { ApunteVista(apartado: a) }
            }
            let guardada = estudio.progreso.guardada(pregunta.id)
            accion(guardada ? "Guardada" : "Guardar para luego", guardada ? "bookmark.fill" : "bookmark") { estudio.alternarGuardada(pregunta.id) }
                .accessibilityIdentifier("explica.guardar")
            if let u = correo {
                Link("Avisar de un error en esta pregunta", destination: u).font(.footnote).foregroundStyle(.secondary).frame(minHeight: 44)
            }
        }
    }

    private var correo: URL? {
        var c = URLComponents(string: "mailto:ian@brighousesec.com")
        c?.queryItems = [URLQueryItem(name: "subject", value: "Glorieta, pregunta \(pregunta.id)"), URLQueryItem(name: "body", value: "\(pregunta.enunciado)\n\nQué está mal:\n")]
        return c?.url
    }
}

/// El apartado de los apuntes que contesta una pregunta, sin salir del test.
struct ApunteVista: View {
    @Environment(\.dismiss) private var cerrar
    let apartado: Apartado

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text(apartado.titulo).font(.title2.bold()).accessibilityAddTraits(.isHeader)
                    ForEach(Array(apartado.bloques.enumerated()), id: \.offset) { BloqueVista(bloque: $0.element) }
                }
                .padding(20).frame(maxWidth: 640).frame(maxWidth: .infinity)
            }
            .navigationTitle("Apuntes").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Cerrar") { cerrar() }.accessibilityIdentifier("apunte.cerrar") } }
        }
    }
}

struct IndiceVista: View {
    @Environment(Estudio.self) private var estudio
    @Environment(\.dismiss) private var cerrar

    var body: some View {
        NavigationStack {
            ScrollView {
                if let s = estudio.sesion {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 52), spacing: 10)], spacing: 10) {
                        ForEach(s.preguntas.indices, id: \.self) { i in
                            let hecha = s.elegidas[i] != nil
                            Button { estudio.ir(a: i); cerrar() } label: {
                                Text("\(i + 1)").font(.headline).monospacedDigit().frame(maxWidth: .infinity, minHeight: 52)
                                    .foregroundStyle(hecha ? Color.fondoTinta : .primary)
                                    .background(hecha ? Color.tinta : Color(.secondarySystemFill), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(i == s.actual ? Color.blue : .clear, lineWidth: 3))
                                    .overlay(alignment: .topTrailing) {
                                        if s.dudosa(i) { Image(systemName: "flag.fill").font(.caption2).foregroundStyle(hecha ? Color.fondoTinta : .primary).padding(6) }
                                    }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Pregunta \(i + 1), \(hecha ? "contestada" : "en blanco")\(s.dudosa(i) ? ", marcada para revisar" : "")")
                        }
                    }
                    .padding(20)
                }
            }
            .navigationTitle("Preguntas").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Cerrar") { cerrar() } } }
        }
        .presentationDetents([.medium, .large])
    }
}

struct FinPracticaVista: View {
    @Environment(Estudio.self) private var estudio
    let resumen: TestVista.Resumen
    let repetir: () -> Void
    let cerrar: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(resumen.sinFallar ? "\(resumen.aciertos)" : "\(resumen.aciertos) de \(resumen.total)").font(.system(size: 56, weight: .bold, design: .rounded)).monospacedDigit().minimumScaleFactor(0.5).accessibilityIdentifier("fin.marcador")
                    if resumen.sinFallar { Text("\(resumen.aciertos == 1 ? "acierto seguido" : "aciertos seguidos").\(estudio.progreso.record.map { " Tu récord es \($0)." } ?? "")").font(.title3.weight(.semibold)) }
                    Text(resumen.falladas.isEmpty ? "Todas bien." : "Las que has fallado vuelven hoy en el repaso.").foregroundStyle(.secondary)
                }
                ForEach(resumen.falladas) { p in FallaVista(pregunta: p, elegida: nil) }
            }
            .padding(20).frame(maxWidth: 640).frame(maxWidth: .infinity)
        }
        .background(Color(.systemGroupedBackground))
        .barraInferior {
            VStack(spacing: 8) {
                if !resumen.falladas.isEmpty { Button("Repetir las falladas", action: repetir).buttonStyle(BotonSecundario()).accessibilityIdentifier("fin.repetir") }
                Button("Listo", action: cerrar).buttonStyle(BotonPrincipal()).accessibilityIdentifier("fin.listo")
            }
        }
        .navigationTitle("Resultado").navigationBarTitleDisplayMode(.inline)
    }
}

/// Una pregunta fallada con su respuesta buena y el porqué.
struct FallaVista: View {
    let pregunta: Pregunta
    let elegida: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let i = pregunta.imagen { Lamina(ruta: i, descripcion: pregunta.descripcion) }
            Text(pregunta.enunciado).font(.headline).fixedSize(horizontal: false, vertical: true)
            if let e = elegida, e != pregunta.correcta {
                Label(e < 0 ? "En blanco" : pregunta.opciones[e], systemImage: "xmark").foregroundStyle(.red).accessibilityLabel(e < 0 ? "En blanco" : "Contestaste: \(pregunta.opciones[e])")
            }
            Label(pregunta.opciones[pregunta.correcta], systemImage: "checkmark").foregroundStyle(.bien).accessibilityLabel("Correcta: \(pregunta.opciones[pregunta.correcta])")
            ExplicaVista(pregunta: pregunta)
        }
        .tarjeta()
    }
}

struct ResultadoVista: View {
    @Environment(Estudio.self) private var estudio
    let simulacro: Simulacro
    var repasar: (([Pregunta]) -> Void)?
    var cerrar: (() -> Void)?

    var body: some View {
        let pares = Array(zip(simulacro.preguntas, simulacro.elegidas)).compactMap { id, e in estudio.preguntas([id]).first.map { ($0, e) } }
        let falladas = pares.filter { $0.0.correcta != $0.1 }
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(simulacro.apto ? "Apto" : "No apto").font(.system(size: 52, weight: .bold, design: .rounded)).foregroundStyle(simulacro.apto ? .bien : .red).minimumScaleFactor(0.5)
                        .accessibilityIdentifier("resultado.veredicto")
                    Text(simulacro.fallos == 0 ? "Sin fallos" : simulacro.fallos == 1 ? "1 fallo" : "\(simulacro.fallos) fallos").font(.title3.weight(.semibold))
                    Text("\(simulacro.exigente == true ? "Simulacro exigente. " : "")Se aprueba con 3 fallos o menos. Has tardado \(max(1, simulacro.segundos / 60)) min, a \(simulacro.segundosPorPregunta) segundos por pregunta. El reloj te deja \(simulacro.segundosDisponibles).").foregroundStyle(.secondary)
                }
                if !falladas.isEmpty {
                    let porTema = Dictionary(grouping: falladas, by: \.0.tema)
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Dónde has fallado").font(.headline)
                        ForEach(estudio.contenido.temas.filter { porTema[$0.id] != nil }) { t in
                            HStack(spacing: 12) {
                                PlacaSenal(codigo: t.senal, lado: 36)
                                Text(t.titulo)
                                Spacer()
                                Text("\(porTema[t.id]!.count)").monospacedDigit().foregroundStyle(.secondary)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                    .tarjeta()
                    ForEach(falladas, id: \.0.id) { FallaVista(pregunta: $0.0, elegida: $0.1) }
                }
            }
            .padding(20).frame(maxWidth: 640).frame(maxWidth: .infinity)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(cerrar == nil ? simulacro.fecha.formatted(.dateTime.day().month(.wide)) : "Resultado").navigationBarTitleDisplayMode(.inline)
        .modifier(PieListo(falladas: falladas.map(\.0), repasar: repasar, cerrar: cerrar))
    }

    private struct PieListo: ViewModifier {
        let falladas: [Pregunta]
        let repasar: (([Pregunta]) -> Void)?
        let cerrar: (() -> Void)?
        func body(content: Content) -> some View {
            if let cerrar {
                content.barraInferior {
                    VStack(spacing: 8) {
                        if let repasar, !falladas.isEmpty { Button("Repasar las falladas") { repasar(falladas) }.buttonStyle(BotonSecundario()).accessibilityIdentifier("resultado.repasar") }
                        Button("Listo", action: cerrar).buttonStyle(BotonPrincipal()).accessibilityIdentifier("resultado.listo")
                    }
                }
            } else { content }
        }
    }
}

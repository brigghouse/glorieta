import Nucleo
import SwiftUI

/// El estado de la app: contenido, progreso y test en marcha.
@MainActor @Observable
final class Estudio {
    let contenido: Contenido
    private(set) var progreso: Progreso
    private(set) var sesion: Sesion?
    var falloAlGuardar = false
    let sinBienvenida: Bool

    @ObservationIgnored private let almacen: Almacen
    @ObservationIgnored private let porId: [String: Pregunta]
    @ObservationIgnored let todas: [Pregunta]
    @ObservationIgnored let senales: [String: Senal]
    @ObservationIgnored var azar: Azar

    init(contenido: Contenido, almacen: Almacen, semilla: UInt64? = nil, sinBienvenida: Bool = false) {
        self.contenido = contenido
        self.almacen = almacen
        self.sinBienvenida = sinBienvenida
        progreso = almacen.leerProgreso()
        todas = contenido.temas.flatMap(\.preguntas)
        porId = Dictionary(uniqueKeysWithValues: todas.map { ($0.id, $0) })
        senales = Dictionary(uniqueKeysWithValues: contenido.senales.map { ($0.codigo, $0) })
        azar = Azar(semilla: semilla ?? .random(in: 1 ... .max))
        // Un test guardado con una versión anterior del contenido puede nombrar preguntas que ya no están.
        if let s = almacen.leerSesion(), s.preguntas.allSatisfy({ porId[$0] != nil }) { sesion = s }
    }

    static func deLaApp() -> Estudio {
        let url = Bundle.main.url(forResource: "contenido", withExtension: "json", subdirectory: "Contenido")!
        // Va dentro de la app y las pruebas lo leen entero: si no se puede leer, la app no sirve.
        let c = try! JSONDecoder().decode(Contenido.self, from: Data(contentsOf: url))
        let carpeta = URL.applicationSupportDirectory.appending(path: "Glorieta")
        #if DEBUG
        let arg = ProcessInfo.processInfo.arguments
        if arg.contains("-reiniciar") {
            try? FileManager.default.removeItem(at: carpeta)
            UserDefaults.standard.removeObject(forKey: "bienvenida")
        }
        let pruebas = arg.contains("-pruebasUI")
        let e = Estudio(contenido: c, almacen: Almacen(carpeta: carpeta), semilla: pruebas ? 7 : nil, sinBienvenida: pruebas)
        if arg.contains("-sembrar") { e.sembrar(tienda: arg.contains("-tienda")) }
        // Deja a medias un test con esa pregunta: así las capturas de la ficha enseñan siempre la misma.
        if let i = arg.firstIndex(of: "-pregunta"), i + 1 < arg.count, let p = e.porId[arg[i + 1]] {
            e.empezar(.practica, titulo: "Test rápido", [p])
        }
        #else
        let e = Estudio(contenido: c, almacen: Almacen(carpeta: carpeta))
        #endif
        return e
    }

    func pregunta(_ id: String) -> Pregunta { porId[id]! }
    func preguntas(_ ids: [String]) -> [Pregunta] { ids.compactMap { porId[$0] } }
    func tema(_ id: String) -> Tema? { contenido.temas.first { $0.id == id } }

    var pendientes: [Pregunta] { progreso.pendientes(todas, ahora: .now) }
    var falladas: [Pregunta] { progreso.falladas(todas) }
    var guardadas: [Pregunta] { todas.filter { progreso.guardada($0.id) } }
    var plan: Plan { Plan(todas, progreso: progreso, ahora: .now) }
    var estimacion: Estimacion? { Estimacion(contenido.temas, progreso: progreso) }

    // MARK: Test

    func empezar(_ modo: Sesion.Modo, titulo: String, _ preguntas: [Pregunta], limite: Int? = nil, hastaFallar: Bool = false) {
        guard !preguntas.isEmpty else { return }
        var s = Sesion(modo: modo, titulo: titulo, preguntas: preguntas, azar: &azar)
        s.limite = limite
        s.hastaFallar = hastaFallar ? true : nil
        sesion = s
        guardarSesion()
    }

    func empezarExigente() {
        empezar(.examen, titulo: "Simulacro exigente", Examen.exigente(contenido.temas, progreso: progreso, azar: &azar), limite: Examen.segundosExigente)
    }

    func empezarSinFallar() {
        empezar(.practica, titulo: "Sin fallar", Examen.sinFallar(todas, azar: &azar), hastaFallar: true)
    }

    /// Un rato del plan: primero lo que toca repasar y luego nuevas, 20 como mucho.
    func empezarHoy() {
        let repaso = Array(pendientes.prefix(20))
        let nuevas = todas.filter { progreso.fichas[$0.id] == nil }
        empezar(.practica, titulo: "Plan de hoy", repaso + Examen.practica(nuevas, cuantas: min(plan.nuevas, 20 - repaso.count), progreso: progreso, azar: &azar))
    }

    func empezarSimulacro() {
        empezar(.examen, titulo: "Simulacro", Examen.componer(contenido.temas, progreso: progreso, azar: &azar))
    }

    func empezarPractica(_ titulo: String, de preguntas: [Pregunta], cuantas: Int) {
        empezar(.practica, titulo: titulo, Examen.practica(preguntas, cuantas: cuantas, progreso: progreso, azar: &azar))
    }

    func elegir(_ opcion: Int) {
        guard var s = sesion else { return }
        let i = s.actual
        if s.modo == .practica {
            guard s.elegidas[i] == nil else { return }
            anotar(s.preguntas[i], acierto: opcion == pregunta(s.preguntas[i]).correcta)
        }
        s.elegidas[i] = s.elegidas[i] == opcion ? nil : opcion
        sesion = s
        guardarSesion()
    }

    func alternarDudosa() {
        sesion?.alternarDudosa()
        guardarSesion()
    }

    func ir(a i: Int) {
        guard let s = sesion, s.preguntas.indices.contains(i) else { return }
        sesion?.actual = i
        guardarSesion()
    }

    func sumar(segundos: Double) {
        #if DEBUG
        // En un Mac lento, contestar 30 preguntas pasa de la media hora y el examen se cierra solo.
        if ProcessInfo.processInfo.arguments.contains("-relojLento") { sesion?.gastado += segundos / 10; return }
        #endif
        sesion?.gastado += segundos
    }

    /// Cierra el test. Del simulacro deja constancia; en la práctica ya se anotó cada respuesta.
    @discardableResult
    func terminar() -> Simulacro? {
        guard let s = sesion else { return nil }
        defer { sesion = nil; guardarSesion() }
        guard s.modo == .examen else {
            if s.hastaFallar == true {
                let seguidas = zip(s.preguntas, s.elegidas).count { $0.1 == pregunta($0.0).correcta }
                if seguidas > progreso.record ?? 0 { progreso.record = seguidas; guardar() }
            }
            return nil
        }
        var fallos = 0
        for (id, e) in zip(s.preguntas, s.elegidas) {
            let bien = e == pregunta(id).correcta
            fallos += bien ? 0 : 1
            anotar(id, acierto: bien, guardando: false)
        }
        let r = Simulacro(fecha: .now, segundos: min(Int(s.gastado), s.limite ?? Examen.segundos), preguntas: s.preguntas, elegidas: s.elegidas.map { $0 ?? -1 },
                          fallos: fallos, exigente: s.limite == nil ? nil : true)
        progreso.simulacros.append(r)
        guardar()
        return r
    }

    func abandonar() { sesion = nil; guardarSesion() }

    // MARK: Progreso

    func anotar(_ id: String, acierto: Bool, guardando: Bool = true) {
        progreso.anotar(id, acierto: acierto, ahora: .now)
        if guardando { guardar() }
    }

    func alternarGuardada(_ id: String) { progreso.alternarGuardada(id); guardar() }

    func leido(_ tema: Tema, _ apartado: Apartado) -> Bool { progreso.leidos.contains(tema.id + "/" + apartado.id) }

    func marcarLeido(_ tema: Tema, _ apartado: Apartado) {
        guard progreso.leidos.insert(tema.id + "/" + apartado.id).inserted else { return }
        progreso.dias.insert(Progreso.dia(.now, .current))
        guardar()
    }

    func ponerFecha(_ d: Date?) { progreso.fechaExamen = d; guardar() }

    func borrarTodo() {
        progreso = Progreso()
        sesion = nil
        guardar()
        guardarSesion()
    }

    /// Primer tema con apuntes sin leer; si no queda ninguno, el que se domina menos.
    var siguiente: Tema? {
        contenido.temas.first { t in t.apartados.contains { !leido(t, $0) } }
            ?? contenido.temas.min { progreso.dominadas($0.preguntas) < progreso.dominadas($1.preguntas) }
    }

    private func guardar() { do { try almacen.guardar(progreso) } catch { falloAlGuardar = true } }
    private func guardarSesion() { do { try almacen.guardar(sesion) } catch { falloAlGuardar = true } }

    #if DEBUG
    /// Progreso inventado para capturas y pruebas.
    /// Con `tienda`, el progreso de alguien que va bien: que lo que dice cada tarjeta cuadre con las demás.
    func sembrar(tienda: Bool = false) {
        guard progreso == Progreso() else { return }
        for (i, t) in contenido.temas.enumerated() {
            let hechas = tienda ? 26 - i : max(0, 30 - i * 3)
            for a in t.apartados.prefix(max(0, t.apartados.count - i / 2)) where i < 9 || tienda { progreso.leidos.insert(t.id + "/" + a.id) }
            for (j, p) in t.preguntas.prefix(hechas).enumerated() {
                for d in 0..<3 {
                    let hace = tienda ? [9.0, 4.0, 0.2][d] : Double(5 - d) * 1.4
                    progreso.anotar(p.id, acierto: tienda ? j % 12 != 5 || d > 0 : j % 7 != 3 || d == 1, ahora: .now.addingTimeInterval(-hace * 86_400))
                }
            }
        }
        for (d, f) in [(9, 8), (7, 6), (5, 4), (3, 3), (2, 2), (1, 1)] {
            let ps = Examen.componer(contenido.temas, progreso: progreso, azar: &azar)
            let e = ps.enumerated().map { $0.offset < f ? ($0.element.correcta + 1) % 3 : $0.element.correcta }
            progreso.simulacros.append(Simulacro(fecha: .now.addingTimeInterval(Double(-d) * 86_400), segundos: 1500 - d * 40, preguntas: ps.map(\.id), elegidas: e, fallos: f))
            progreso.dias.insert(Progreso.dia(.now.addingTimeInterval(Double(-d) * 86_400), .current))
        }
        progreso.fechaExamen = Calendar.current.date(byAdding: .day, value: 18, to: .now)
        guardar()
    }
    #endif
}

struct Azar: RandomNumberGenerator {
    private var s: UInt64
    init(semilla: UInt64) { s = semilla }
    mutating func next() -> UInt64 {
        s &+= 0x9E37_79B9_7F4A_7C15
        var z = s
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

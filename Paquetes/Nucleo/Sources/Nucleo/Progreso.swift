import Foundation

/// Lo que recuerda la app de cada pregunta. Cajas de Leitner: cada acierto la aleja, un fallo la trae de vuelta.
public struct Ficha: Codable, Sendable, Equatable {
    public var aciertos = 0
    public var fallos = 0
    public var caja = 0
    public var ultima = Date.distantPast
    public var toca = Date.distantPast
    /// Cuándo se contestó por primera vez y si se acertó: es lo que más se parece al examen.
    public var estreno: Date?
    public var primera: Bool?
    public init() {}

    static let dias: [Double] = [0, 1, 3, 7, 16, 35]
    public static let cajaDominada = 2

    public mutating func anotar(acierto: Bool, ahora: Date) {
        if aciertos + fallos == 0 { estreno = ahora; primera = acierto }
        ultima = ahora
        if acierto {
            aciertos += 1
            // Acertarla otra vez el mismo día no cuenta como recordarla más tiempo.
            if ahora >= toca { caja = min(caja + 1, Self.dias.count - 1) }
        } else {
            fallos += 1
            caja = 0
        }
        if !acierto || ahora >= toca {
            toca = ahora.addingTimeInterval(Self.dias[caja] * 86_400 - (caja > 0 ? 4 * 3600 : 0))
        }
    }
}

public struct Simulacro: Codable, Sendable, Identifiable, Equatable {
    public var id: UUID
    public var fecha: Date
    public var segundos: Int
    public var preguntas: [String]
    /// Opción elegida de cada pregunta, en el orden original; -1 si quedó en blanco.
    public var elegidas: [Int]
    public var fallos: Int
    /// El de preguntas difíciles y menos tiempo. No cuenta para saber si se está listo.
    public var exigente: Bool?

    public init(id: UUID = UUID(), fecha: Date, segundos: Int, preguntas: [String], elegidas: [Int], fallos: Int, exigente: Bool? = nil) {
        self.id = id; self.fecha = fecha; self.segundos = segundos
        self.preguntas = preguntas; self.elegidas = elegidas; self.fallos = fallos; self.exigente = exigente
    }
    public var apto: Bool { fallos <= Examen.fallosMaximos }

    /// Media por pregunta y la que permite el reloj.
    public var segundosPorPregunta: Int { segundos / max(1, preguntas.count) }
    public var segundosDisponibles: Int { (exigente == true ? Examen.segundosExigente : Examen.segundos) / Examen.preguntas }
}

public struct Progreso: Codable, Sendable, Equatable {
    public var fichas: [String: Ficha] = [:]
    public var simulacros: [Simulacro] = []
    public var leidos: Set<String> = []
    public var fechaExamen: Date?
    /// Días con algo de estudio, como «2026-12-28».
    public var dias: Set<String> = []
    // Lo añadido después de la 1.0 es opcional: así se sigue leyendo el progreso de versiones anteriores.
    /// Preguntas que se guardan para volver a ellas.
    public var guardadas: Set<String>?
    /// Más aciertos seguidos en «Sin fallar».
    public var record: Int?
    public init() {}

    public mutating func anotar(_ id: String, acierto: Bool, ahora: Date, calendario: Calendar = .current) {
        var f = fichas[id] ?? Ficha()
        f.anotar(acierto: acierto, ahora: ahora)
        fichas[id] = f
        dias.insert(Self.dia(ahora, calendario))
    }

    public static func dia(_ d: Date, _ c: Calendar) -> String {
        let p = c.dateComponents([.year, .month, .day], from: d)
        return String(format: "%04d-%02d-%02d", p.year ?? 0, p.month ?? 0, p.day ?? 0)
    }

    /// Días seguidos estudiando, contando hoy o hasta ayer.
    public func racha(hoy: Date, calendario c: Calendar = .current) -> Int {
        var d = hoy, n = 0
        if !dias.contains(Self.dia(d, c)) { d = c.date(byAdding: .day, value: -1, to: d) ?? d }
        while dias.contains(Self.dia(d, c)) {
            n += 1
            guard let antes = c.date(byAdding: .day, value: -1, to: d) else { break }
            d = antes
        }
        return n
    }

    public func dominadas(_ preguntas: [Pregunta]) -> Int {
        preguntas.count { (fichas[$0.id]?.caja ?? 0) >= Ficha.cajaDominada }
    }

    public func vistas(_ preguntas: [Pregunta]) -> Int { preguntas.count { fichas[$0.id] != nil } }

    /// Preguntas ya vistas a las que les toca volver, primero las que más se fallan.
    public func pendientes(_ preguntas: [Pregunta], ahora: Date) -> [Pregunta] {
        preguntas.filter { p in fichas[p.id].map { $0.toca <= ahora } ?? false }
            .sorted { a, b in
                let x = fichas[a.id]!, y = fichas[b.id]!
                return (x.caja, -x.fallos, x.toca, a.id) < (y.caja, -y.fallos, y.toca, b.id)
            }
    }

    /// Falladas alguna vez y aún sin dominar, primero las que peor van. No espera a que les toque el repaso.
    public func falladas(_ preguntas: [Pregunta]) -> [Pregunta] {
        preguntas.filter { p in fichas[p.id].map { $0.fallos > 0 && $0.caja < Ficha.cajaDominada } ?? false }
            .sorted { a, b in
                let x = fichas[a.id]!, y = fichas[b.id]!
                return (x.caja, -x.fallos, x.ultima, a.id) < (y.caja, -y.fallos, y.ultima, b.id)
            }
    }

    /// Los que imitan el examen: 30 preguntas de todo y 30 minutos.
    public var oficiales: [Simulacro] { simulacros.filter { $0.exigente != true } }

    public func guardada(_ id: String) -> Bool { guardadas?.contains(id) ?? false }

    public mutating func alternarGuardada(_ id: String) {
        var g = guardadas ?? []
        if g.remove(id) == nil { g.insert(id) }
        guardadas = g.isEmpty ? nil : g
    }

    /// Simulacros aprobados seguidos, desde el último hacia atrás.
    public var aptosSeguidos: Int { oficiales.sorted { $0.fecha > $1.fecha }.prefix { $0.apto }.count }
}

import Foundation

/// Qué toca hoy para llegar al examen con todo visto y repasado.
public struct Plan: Sendable, Equatable {
    /// Preguntas nuevas que faltan hoy y las que ya se han hecho.
    public var nuevas: Int
    public var nuevasHechas: Int
    public var repaso: Int
    /// Hay base para un simulacro y hoy no se ha hecho ninguno.
    public var simulacro: Bool

    public var hecho: Bool { nuevas == 0 && repaso == 0 && !simulacro }

    /// Sin fecha de examen, 20 nuevas al día. Con fecha, lo que haga falta para acabar tres días antes.
    public init(_ preguntas: [Pregunta], progreso p: Progreso, ahora: Date, calendario c: Calendar = .current) {
        let hoy = c.startOfDay(for: ahora)
        let sinVer = preguntas.count { p.fichas[$0.id] == nil }
        nuevasHechas = preguntas.count { p.fichas[$0.id]?.estreno.map { $0 >= hoy } ?? false }
        var meta = 20
        if let f = p.fechaExamen, let d = c.dateComponents([.day], from: hoy, to: c.startOfDay(for: f)).day, d >= 0 {
            let dias = max(1, d - 3)
            meta = min(60, max(10, (sinVer + nuevasHechas + dias - 1) / dias))
        }
        nuevas = min(sinVer, max(0, meta - nuevasHechas))
        repaso = p.pendientes(preguntas, ahora: ahora).count
        simulacro = preguntas.count - sinVer >= 100 && !p.simulacros.contains { $0.fecha >= hoy }
    }
}

/// Cuántas de 30 preguntas nuevas se acertarían hoy.
///
/// Solo mira la primera respuesta a cada pregunta, porque en el examen ninguna se ha visto antes. De cada tema
/// cuentan las 20 más recientes, y un tema sin tocar vale lo que contestar al azar.
public struct Estimacion: Sendable, Equatable {
    public static let minimo = 60
    public var aciertos: Int
    /// Hasta tres temas en los que más se falla a la primera.
    public var flojos: [String]

    public init?(_ temas: [Tema], progreso: Progreso) {
        var total = 0
        var niveles: [(tema: String, nivel: Double)] = []
        for t in temas where !t.preguntas.isEmpty {
            let vistas = t.preguntas.compactMap { q -> (dia: Date, bien: Bool)? in
                guard let f = progreso.fichas[q.id], let d = f.estreno, let b = f.primera else { return nil }
                return (d, b)
            }
            let r = vistas.sorted { $0.dia > $1.dia }.prefix(20)
            total += r.count
            niveles.append((t.id, (Double(r.count { $0.bien }) + 1) / (Double(r.count) + 3)))
        }
        guard total >= Self.minimo else { return nil }
        let media = niveles.map(\.nivel).reduce(0, +) / Double(niveles.count)
        aciertos = Int((media * Double(Examen.preguntas)).rounded(.down))
        flojos = niveles.sorted { $0.nivel < $1.nivel }.prefix(3).filter { $0.nivel < 0.85 }.map(\.tema)
    }
}

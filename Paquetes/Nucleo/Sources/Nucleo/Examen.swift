import Foundation

public enum Examen {
    public static let preguntas = 30
    public static let segundos = 30 * 60
    public static let fallosMaximos = 3

    /// 30 preguntas repartidas entre todos los temas. Salen antes las que menos se han visto,
    /// así dos simulacros seguidos casi no repiten.
    public static func componer(_ temas: [Tema], progreso: Progreso, azar: inout some RandomNumberGenerator) -> [Pregunta] {
        var usos: [String: Int] = [:]
        for s in progreso.simulacros { for p in s.preguntas { usos[p, default: 0] += 1 } }
        var colas = temas.filter { !$0.preguntas.isEmpty }.map { t in
            t.preguntas.shuffled(using: &azar).sorted { usos[$0.id, default: 0] < usos[$1.id, default: 0] }
        }
        var salen: [Pregunta] = []
        while salen.count < preguntas, colas.contains(where: { !$0.isEmpty }) {
            for i in colas.indices.shuffled(using: &azar) where salen.count < preguntas && !colas[i].isEmpty {
                salen.append(colas[i].removeFirst())
            }
        }
        return salen.shuffled(using: &azar)
    }

    /// El simulacro exigente: solo difíciles y las que se han fallado, con menos tiempo.
    public static let segundosExigente = 20 * 60

    public static func exigente(_ temas: [Tema], progreso: Progreso, azar: inout some RandomNumberGenerator) -> [Pregunta] {
        componer(temas.map { t in
            var t = t
            t.preguntas = t.preguntas.filter { $0.dificil || (progreso.fichas[$0.id]?.caja == 0) }
            return t
        }, progreso: progreso, azar: &azar)
    }

    /// Hasta el primer fallo: empieza suave y enseguida solo quedan difíciles.
    public static func sinFallar(_ preguntas: [Pregunta], azar: inout some RandomNumberGenerator) -> [Pregunta] {
        let m = preguntas.shuffled(using: &azar)
        let faciles = Array(m.filter { $0.dificultad == 1 }.prefix(5)), medias = Array(m.filter { $0.dificultad == 2 }.prefix(10))
        return faciles + medias + m.filter(\.dificil)
    }

    /// Para practicar: primero las no vistas, luego las más flojas.
    public static func practica(_ preguntas: [Pregunta], cuantas: Int, progreso: Progreso, azar: inout some RandomNumberGenerator) -> [Pregunta] {
        let mezcla = preguntas.shuffled(using: &azar)
        let nuevas = mezcla.filter { progreso.fichas[$0.id] == nil }
        let vistas = mezcla.filter { progreso.fichas[$0.id] != nil }.sorted {
            let a = progreso.fichas[$0.id]!, b = progreso.fichas[$1.id]!
            return (a.caja, a.ultima) < (b.caja, b.ultima)
        }
        return Array((nuevas + vistas).prefix(cuantas)).shuffled(using: &azar)
    }
}

/// Un test en marcha. Se guarda en cada respuesta: si la app se cierra, se sigue donde estaba.
public struct Sesion: Codable, Sendable, Equatable {
    public enum Modo: String, Codable, Sendable { case practica, examen }
    public var modo: Modo
    public var titulo: String
    public var preguntas: [String]
    /// Orden en que se enseñan las opciones de cada pregunta.
    public var orden: [[Int]]
    /// Opción elegida, en el orden original del contenido.
    public var elegidas: [Int?]
    public var actual = 0
    /// Segundos gastados con el test abierto.
    public var gastado: Double = 0
    /// Segundos que dura, si no son los del examen oficial.
    public var limite: Int?
    /// Se acaba con el primer fallo.
    public var hastaFallar: Bool?
    /// Preguntas del simulacro marcadas para volver a ellas antes de entregar.
    public var dudosas: Set<Int>?

    public init(modo: Modo, titulo: String, preguntas: [Pregunta], azar: inout some RandomNumberGenerator) {
        self.modo = modo
        self.titulo = titulo
        self.preguntas = preguntas.map(\.id)
        orden = preguntas.map { Array($0.opciones.indices).shuffled(using: &azar) }
        elegidas = Array(repeating: nil, count: preguntas.count)
    }

    public var contestadas: Int { elegidas.count { $0 != nil } }
    public func dudosa(_ i: Int) -> Bool { dudosas?.contains(i) ?? false }

    public mutating func alternarDudosa() {
        var d = dudosas ?? []
        if d.remove(actual) == nil { d.insert(actual) }
        dudosas = d.isEmpty ? nil : d
    }

    public var restante: Double { max(0, Double(limite ?? Examen.segundos) - gastado) }
}

/// Una pregunta de «¿qué señal es?» hecha con el catálogo.
public struct PreguntaSenal: Sendable, Equatable, Identifiable {
    public enum Tipo: Sendable, Equatable { case queSignifica, cualEs }
    public var tipo: Tipo
    public var senal: Senal
    public var opciones: [Senal]
    public var id: String { senal.codigo }

    public static func serie(_ todas: [Senal], familia: Senal.Familia?, cuantas: Int, progreso: Progreso,
                             azar: inout some RandomNumberGenerator) -> [PreguntaSenal] {
        let utiles = todas.filter(\.test)
        let pool = utiles.filter { familia == nil || $0.familia == familia }
        let orden = pool.shuffled(using: &azar).sorted {
            let a = progreso.fichas[clave($0)], b = progreso.fichas[clave($1)]
            return (a?.caja ?? 0, a == nil ? 0 : 1) < (b?.caja ?? 0, b == nil ? 0 : 1)
        }
        return orden.prefix(cuantas).map { s in
            let tipo: Tipo = Bool.random(using: &azar) ? .queSignifica : .cualEs
            var otras = utiles.filter { $0.familia == s.familia && $0.nombre != s.nombre }.shuffled(using: &azar)
            if otras.count < 3 { otras += utiles.filter { $0.familia != s.familia && $0.nombre != s.nombre }.shuffled(using: &azar) }
            let n = tipo == .cualEs ? 3 : 2
            return PreguntaSenal(tipo: tipo, senal: s, opciones: ([s] + otras.prefix(n)).shuffled(using: &azar))
        }
    }

    /// Señales que se confunden: las otras opciones son sus parecidas.
    public static func parecidas(_ todas: [Senal], grupos: [[String]], cuantas: Int, progreso: Progreso,
                                 azar: inout some RandomNumberGenerator) -> [PreguntaSenal] {
        let por = Dictionary(todas.map { ($0.codigo, $0) }, uniquingKeysWith: { a, _ in a })
        func caja(_ s: Senal) -> Int { progreso.fichas[clave(s)]?.caja ?? 0 }
        var series: [PreguntaSenal] = []
        for g in grupos.shuffled(using: &azar) {
            let del = g.compactMap { por[$0] }.shuffled(using: &azar)
            guard del.count > 1, let s = del.min(by: { caja($0) < caja($1) }) else { continue }
            let tipo: Tipo = Bool.random(using: &azar) ? .queSignifica : .cualEs
            let cuantasMas = tipo == .cualEs ? 3 : 2
            var nombres: Set<String> = [s.nombre], otras: [Senal] = []
            let relleno = todas.filter { $0.test && $0.familia == s.familia }.shuffled(using: &azar)
            for o in del + relleno where otras.count < cuantasMas && nombres.insert(o.nombre).inserted { otras.append(o) }
            series.append(PreguntaSenal(tipo: tipo, senal: s, opciones: ([s] + otras).shuffled(using: &azar)))
        }
        return Array(series.sorted { caja($0.senal) < caja($1.senal) }.prefix(cuantas))
    }

    public static func clave(_ s: Senal) -> String { "senal:" + s.codigo }
}

import Foundation

/// Todo lo que se estudia. Se monta con `Herramientas/montar.py` y viaja dentro de la app.
public struct Contenido: Codable, Sendable {
    public var revisado: String
    public var temas: [Tema]
    public var senales: [Senal]
    public var articulos: [String: Articulo]
    /// Grupos de señales que se confunden entre sí.
    public var parecidas: [[String]]?
}

public struct Tema: Codable, Sendable, Identifiable, Hashable {
    public var id: String
    public var titulo: String
    public var resumen: String
    /// Señal oficial que hace de icono.
    public var senal: String
    public var apartados: [Apartado]
    public var preguntas: [Pregunta]

    public static func == (a: Tema, b: Tema) -> Bool { a.id == b.id }
    public func hash(into h: inout Hasher) { h.combine(id) }
}

public struct Apartado: Codable, Sendable, Identifiable, Hashable {
    public var id: String
    public var titulo: String
    public var ley: [String]
    public var bloques: [Bloque]

    public static func == (a: Apartado, b: Apartado) -> Bool { a.id == b.id }
    public func hash(into h: inout Hasher) { h.combine(id) }
}

public struct Bloque: Codable, Sendable, Hashable {
    public enum Tipo: String, Codable, Sendable { case texto, lista, clave, ojo, nuevo, tabla, senales, escena }
    public var tipo: Tipo
    public var texto: String?
    public var lista: [String]?
    public var cabecera: [String]?
    public var filas: [[String]]?
    public var imagen: String?
}

public struct Pregunta: Codable, Sendable, Identifiable, Hashable {
    public struct Fuente: Codable, Sendable, Hashable {
        public var nombre: String
        public var url: String
    }
    public var id: String
    public var tema: String
    public var apartado: String
    public var enunciado: String
    public var opciones: [String]
    public var correcta: Int
    public var explica: String
    public var ley: [String]
    public var fuente: Fuente?
    public var dificultad: Int
    /// Fichero de imagen sin extensión: `senales/R-1`, `escenas/esc-…`, `agentes/silbato`.
    public var imagen: String?
    /// Qué se ve en la imagen, para VoiceOver. No descubre la respuesta.
    public var descripcion: String?

    public var dificil: Bool { dificultad >= 3 }
    /// Se decide por un número: velocidades, distancias, tasas, plazos o puntos.
    public var esDeCifras: Bool { opciones.allSatisfy { $0.contains(where: \.isNumber) } }
}

public struct Senal: Codable, Sendable, Identifiable, Hashable {
    public enum Familia: String, Codable, Sendable, CaseIterable {
        case peligro, prioridad, prohibicion, obligacion, fin, indicacion, carriles, servicio, orientacion, panel, otras
    }
    public var codigo: String
    public var nombre: String
    public var definicion: String
    public var familia: Familia
    /// Entra en los test de señales: se reconoce por su dibujo y su nombre no se repite.
    public var test: Bool
    public var id: String { codigo }
}

public struct Articulo: Codable, Sendable, Hashable {
    public var titulo: String
    public var ley: String
    public var desde: String
    public var texto: [String]
    public var url: String
}

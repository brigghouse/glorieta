import Foundation

/// Guarda el progreso en un fichero de la app. Escribe entero y de una vez: un corte no lo deja a medias.
public struct Almacen: Sendable {
    public let carpeta: URL
    public init(carpeta: URL) { self.carpeta = carpeta }

    private var progreso: URL { carpeta.appendingPathComponent("progreso.json") }
    private var sesion: URL { carpeta.appendingPathComponent("sesion.json") }

    public func leerProgreso() -> Progreso {
        guard let d = try? Data(contentsOf: progreso) else { return Progreso() }
        if let p = try? JSONDecoder().decode(Progreso.self, from: d) { return p }
        // Ilegible: se aparta en vez de pisarlo, por si se puede recuperar.
        let copia = carpeta.appendingPathComponent("progreso-ilegible.json")
        try? FileManager.default.removeItem(at: copia)
        try? FileManager.default.moveItem(at: progreso, to: copia)
        return Progreso()
    }

    public func guardar(_ p: Progreso) throws { try escribir(p, en: progreso) }
    public func leerSesion() -> Sesion? { (try? Data(contentsOf: sesion)).flatMap { try? JSONDecoder().decode(Sesion.self, from: $0) } }

    public func guardar(_ s: Sesion?) throws {
        guard let s else {
            if FileManager.default.fileExists(atPath: sesion.path) { try FileManager.default.removeItem(at: sesion) }
            return
        }
        try escribir(s, en: sesion)
    }

    private func escribir(_ v: some Encodable, en url: URL) throws {
        try FileManager.default.createDirectory(at: carpeta, withIntermediateDirectories: true)
        try JSONEncoder().encode(v).write(to: url, options: .atomic)
    }
}

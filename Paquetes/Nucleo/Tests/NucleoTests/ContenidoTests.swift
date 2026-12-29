import Foundation
import Testing
@testable import Nucleo

/// El contenido que viaja en la app, leído con el modelo real. En Linux, para que cambiar solo
/// el contenido no gaste un Mac: `ContenidoTests` de la app comprueba lo mismo dentro del simulador.
private enum Real {
    static let carpeta = (0..<5).reduce(URL(fileURLWithPath: #filePath)) { u, _ in u.deletingLastPathComponent() }
        .appendingPathComponent("Glorieta/Contenido")
    static let contenido = Result { try JSONDecoder().decode(Contenido.self, from: Data(contentsOf: carpeta.appendingPathComponent("contenido.json"))) }

    /// Un PNG entero: empieza por su firma y acaba en su último bloque.
    static func hayImagen(_ ruta: String) -> Bool {
        guard let d = try? Data(contentsOf: carpeta.appendingPathComponent(ruta + ".png")) else { return false }
        return d.starts(with: [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]) && d.suffix(8).starts(with: Array("IEND".utf8))
    }
}

@Test func elContenidoRealSeLeeConElModelo() throws {
    let c = try Real.contenido.get()
    #expect(c.temas.count == 19)
    for t in c.temas {
        #expect(t.preguntas.count >= 28, "\(t.id)")
        #expect(t.apartados.count >= 5, "\(t.id)")
    }
    let ids = c.temas.flatMap(\.preguntas).map(\.id)
    #expect(Set(ids).count == ids.count)
}

@Test func cadaPreguntaRealSePuedeContestarYExplicar() throws {
    let c = try Real.contenido.get()
    for t in c.temas {
        let aps = Set(t.apartados.map(\.id))
        for p in t.preguntas {
            #expect(p.opciones.count == 3 && Set(p.opciones).count == 3, "\(p.id)")
            #expect(p.opciones.indices.contains(p.correcta), "\(p.id)")
            #expect(aps.contains(p.apartado) && p.tema == t.id, "\(p.id)")
            #expect(!(p.ley.isEmpty && p.fuente == nil), "\(p.id)")
            for l in p.ley { #expect(c.articulos[l] != nil, "\(p.id) \(l)") }
            if let f = p.fuente { #expect(URL(string: f.url) != nil, "\(p.id)") }
            #expect(p.explica.range(of: #"(opción|respuesta) [ABC]\b"#, options: .regularExpression) == nil, "\(p.id) nombra una letra y las opciones se barajan")
        }
    }
}

@Test func lasImagenesRealesEstan() throws {
    let c = try Real.contenido.get()
    var rutas = Set(c.senales.map { "senales/" + $0.codigo })
    for t in c.temas {
        rutas.insert("senales/" + t.senal)
        rutas.formUnion(t.preguntas.compactMap(\.imagen))
        rutas.formUnion(t.apartados.flatMap(\.bloques).compactMap(\.imagen))
    }
    let faltan = rutas.filter { !Real.hayImagen($0) }.sorted()
    #expect(faltan.isEmpty, "faltan o están rotas: \(faltan)")
    let codigos = Set(c.senales.map(\.codigo))
    for b in c.temas.flatMap(\.apartados).flatMap(\.bloques) where b.tipo == .senales {
        for k in b.lista ?? [] { #expect(codigos.contains(k), "\(k)") }
    }
}

@Test func lasSenalesDeTestNoCompartenNombre() throws {
    let n = try Real.contenido.get().senales.filter(\.test).map(\.nombre)
    #expect(n.count > 200)
    #expect(Set(n).count == n.count)
}

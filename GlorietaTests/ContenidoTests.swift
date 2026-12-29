import Nucleo
import UIKit
import XCTest
@testable import Glorieta

/// El contenido que de verdad viaja en la app.
@MainActor
final class ContenidoTests: XCTestCase {
    private static let contenido: Contenido = {
        let u = Bundle.main.url(forResource: "contenido", withExtension: "json", subdirectory: "Contenido")!
        return try! JSONDecoder().decode(Contenido.self, from: Data(contentsOf: u))
    }()
    private var c: Contenido { Self.contenido }

    func testEstanTodosLosTemasConPreguntas() {
        XCTAssertEqual(c.temas.count, 19)
        for t in c.temas {
            XCTAssertGreaterThanOrEqual(t.preguntas.count, 28, t.id)
            XCTAssertGreaterThanOrEqual(t.apartados.count, 5, t.id)
        }
        let ids = c.temas.flatMap(\.preguntas).map(\.id)
        XCTAssertEqual(Set(ids).count, ids.count)
    }

    func testCadaPreguntaSePuedeContestarYExplicar() {
        for t in c.temas {
            let aps = Set(t.apartados.map(\.id))
            for p in t.preguntas {
                XCTAssertEqual(Set(p.opciones).count, 3, p.id)
                XCTAssertTrue(p.opciones.indices.contains(p.correcta), p.id)
                XCTAssertTrue(aps.contains(p.apartado), p.id)
                XCTAssertFalse(p.ley.isEmpty && p.fuente == nil, p.id)
                for l in p.ley { XCTAssertNotNil(c.articulos[l], "\(p.id) \(l)") }
                if let f = p.fuente { XCTAssertNotNil(URL(string: f.url), p.id) }
                XCTAssertNil(p.explica.range(of: #"(opción|respuesta) [ABC]\b"#, options: .regularExpression), "\(p.id) nombra una letra y las opciones se barajan")
            }
        }
    }

    func testTodasLasImagenesEstan() {
        for s in c.senales { XCTAssertNotNil(Imagenes.de("senales/" + s.codigo), s.codigo) }
        for t in c.temas {
            XCTAssertNotNil(Imagenes.de("senales/" + t.senal), t.id)
            for i in t.preguntas.compactMap(\.imagen) + t.apartados.flatMap(\.bloques).compactMap(\.imagen) { XCTAssertNotNil(Imagenes.de(i), i) }
            for b in t.apartados.flatMap(\.bloques) where b.tipo == .senales {
                for k in b.lista ?? [] { XCTAssertTrue(c.senales.contains { $0.codigo == k }, k) }
            }
        }
        for f in Senal.Familia.allCases { XCTAssertTrue(c.senales.contains { $0.codigo == f.muestra && $0.familia == f }, f.rawValue) }
    }

    func testLasSenalesDeTestNoCompartenNombre() {
        let n = c.senales.filter(\.test).map(\.nombre)
        XCTAssertGreaterThan(n.count, 200)
        XCTAssertEqual(Set(n).count, n.count)
    }

    func testUnSimulacroCompleto() {
        let e = Estudio(contenido: c, almacen: Almacen(carpeta: .temporaryDirectory.appending(path: UUID().uuidString)), semilla: 3)
        e.empezarSimulacro()
        XCTAssertEqual(e.sesion?.preguntas.count, 30)
        for i in 0..<30 {
            e.ir(a: i)
            let p = e.pregunta(e.sesion!.preguntas[i])
            e.elegir(i < 4 ? (p.correcta + 1) % 3 : p.correcta)
        }
        XCTAssertTrue(e.progreso.fichas.isEmpty, "en el examen no se corrige hasta entregar")
        let r = e.terminar()
        XCTAssertEqual(r?.fallos, 4)
        XCTAssertEqual(r?.apto, false)
        XCTAssertEqual(e.progreso.fichas.count, 30)
        XCTAssertEqual(e.pendientes.count, 4)
        XCTAssertNil(e.sesion)
    }

    func testLasParecidasExistenYSeDistinguen() {
        let por = Dictionary(uniqueKeysWithValues: c.senales.map { ($0.codigo, $0.nombre) })
        XCTAssertGreaterThanOrEqual(c.parecidas?.count ?? 0, 25)
        for g in c.parecidas ?? [] {
            XCTAssertGreaterThan(g.count, 1)
            XCTAssertEqual(Set(g.compactMap { por[$0] }).count, g.count, g.joined(separator: " "))
        }
    }

    func testSinFallarGuardaElRecordYElExigenteNoCuentaComoOficial() {
        let e = Estudio(contenido: c, almacen: Almacen(carpeta: .temporaryDirectory.appending(path: UUID().uuidString)), semilla: 5)
        e.empezarSinFallar()
        for i in 0..<4 {
            e.ir(a: i)
            let p = e.pregunta(e.sesion!.preguntas[i])
            e.elegir(i < 3 ? p.correcta : (p.correcta + 1) % 3)
        }
        XCTAssertNil(e.terminar())
        XCTAssertEqual(e.progreso.record, 3)
        e.empezarExigente()
        XCTAssertEqual(e.sesion?.preguntas.count, 30)
        XCTAssertEqual(e.sesion?.restante, 1200)
        XCTAssertEqual(e.terminar()?.fallos, 30)
        XCTAssertTrue(e.progreso.oficiales.isEmpty)
        XCTAssertGreaterThan(e.todas.count(where: \.esDeCifras), 60)
    }

    func testElTestAMediasSobreviveAlCierre() {
        let a = Almacen(carpeta: .temporaryDirectory.appending(path: UUID().uuidString))
        let e = Estudio(contenido: c, almacen: a, semilla: 4)
        e.empezarPractica("x", de: e.todas, cuantas: 10)
        e.elegir(1)
        e.ir(a: 1)
        let otra = Estudio(contenido: c, almacen: a)
        XCTAssertEqual(otra.sesion?.actual, 1)
        XCTAssertEqual(otra.sesion?.elegidas[0], 1)
        XCTAssertEqual(otra.progreso.fichas.count, 1)
    }
}

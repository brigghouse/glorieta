import Foundation
import Testing
@testable import Nucleo

struct Azar: RandomNumberGenerator {
    var s: UInt64
    mutating func next() -> UInt64 {
        s &+= 0x9E37_79B9_7F4A_7C15
        var z = s
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

let hoy = Date(timeIntervalSince1970: 1_798_459_200)
let dia = 86_400.0

func preguntas(_ tema: String, _ n: Int) -> [Pregunta] {
    (0..<n).map { Pregunta(id: "\(tema)-\($0)", tema: tema, apartado: "a", enunciado: "?", opciones: ["x", "y", "z"], correcta: $0 % 3, explica: "", ley: [], fuente: nil, dificultad: 1, imagen: nil, descripcion: nil) }
}

func tema(_ i: Int, _ n: Int = 30) -> Tema {
    Tema(id: "t\(i)", titulo: "T", resumen: "", senal: "R-1", apartados: [], preguntas: preguntas("t\(i)", n))
}

@Test func elExamenTieneTreintaDistintasYTocaTodosLosTemas() {
    var a = Azar(s: 1)
    let e = Examen.componer((0..<15).map { tema($0) }, progreso: Progreso(), azar: &a)
    #expect(e.count == 30)
    #expect(Set(e.map(\.id)).count == 30)
    #expect(Dictionary(grouping: e, by: \.tema).values.allSatisfy { $0.count == 2 })
}

@Test func losSimulacrosNoRepitenHastaAgotarElBanco() {
    var a = Azar(s: 2)
    var p = Progreso()
    let temas = (0..<15).map { tema($0) }
    var vistas = Set<String>()
    for _ in 0..<15 {
        let e = Examen.componer(temas, progreso: p, azar: &a).map(\.id)
        #expect(vistas.isDisjoint(with: e))
        vistas.formUnion(e)
        p.simulacros.append(Simulacro(fecha: hoy, segundos: 1, preguntas: e, elegidas: [], fallos: 0))
    }
    #expect(vistas.count == 450)
}

@Test func conPocasPreguntasNoSeCuelga() {
    var a = Azar(s: 3)
    #expect(Examen.componer([tema(0, 4), tema(1, 0)], progreso: Progreso(), azar: &a).count == 4)
    #expect(Examen.componer([], progreso: Progreso(), azar: &a).isEmpty)
}

@Test func aprobarEsTresFallosComoMucho() {
    let s = { Simulacro(fecha: hoy, segundos: 0, preguntas: [], elegidas: [], fallos: $0) }
    #expect(s(3).apto)
    #expect(!s(4).apto)
}

@Test func unFalloVuelveHoyYUnAciertoSeAleja() {
    var f = Ficha()
    f.anotar(acierto: true, ahora: hoy)
    #expect(f.caja == 1)
    #expect(f.toca > hoy.addingTimeInterval(dia / 2) && f.toca <= hoy.addingTimeInterval(dia))
    f.anotar(acierto: true, ahora: hoy.addingTimeInterval(60))
    #expect(f.caja == 1, "acertar dos veces seguidas no cuenta doble")
    f.anotar(acierto: true, ahora: hoy.addingTimeInterval(dia))
    #expect(f.caja == 2)
    f.anotar(acierto: false, ahora: hoy.addingTimeInterval(dia + 60))
    #expect(f.caja == 0 && f.toca <= hoy.addingTimeInterval(dia + 60))
    #expect(f.fallos == 1 && f.aciertos == 3)
}

@Test func elRepasoSoloTraeLoVistoQueToca() {
    let ps = preguntas("t", 3)
    var p = Progreso()
    p.anotar("t-0", acierto: true, ahora: hoy)
    p.anotar("t-1", acierto: false, ahora: hoy)
    #expect(p.pendientes(ps, ahora: hoy).map(\.id) == ["t-1"])
    #expect(p.pendientes(ps, ahora: hoy.addingTimeInterval(dia)).map(\.id) == ["t-1", "t-0"])
}

@Test func laRachaAguantaHastaAyer() {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "Europe/Madrid")!
    var p = Progreso()
    for n in 1...3 { p.dias.insert(Progreso.dia(hoy.addingTimeInterval(-Double(n) * dia), c)) }
    #expect(p.racha(hoy: hoy, calendario: c) == 3)
    p.dias.insert(Progreso.dia(hoy, c))
    #expect(p.racha(hoy: hoy, calendario: c) == 4)
    #expect(p.racha(hoy: hoy.addingTimeInterval(2 * dia), calendario: c) == 0)
}

@Test func laPracticaEmpiezaPorLoNuevoYSigueConLoFlojo() {
    var a = Azar(s: 4)
    let ps = preguntas("t", 10)
    var p = Progreso()
    for i in 0..<8 { p.anotar("t-\(i)", acierto: i != 5, ahora: hoy) }
    let s = Set(Examen.practica(ps, cuantas: 3, progreso: p, azar: &a).map(\.id))
    #expect(s == ["t-8", "t-9", "t-5"])
}

@Test func laSesionBarajaSinPerderOpciones() {
    var a = Azar(s: 5)
    let s = Sesion(modo: .examen, titulo: "", preguntas: preguntas("t", 30), azar: &a)
    #expect(s.orden.allSatisfy { Set($0) == [0, 1, 2] })
    #expect(Set(s.orden).count > 3)
    #expect(s.restante == 1800)
}

@Test func lasSenalesNoOfrecenDosRespuestasIguales() {
    var a = Azar(s: 6)
    let ss = (0..<20).map { Senal(codigo: "R-\($0)", nombre: "N\($0 / 2)", definicion: "", familia: $0 < 3 ? .prioridad : .peligro, test: true) }
    for _ in 0..<50 {
        for q in PreguntaSenal.serie(ss, familia: nil, cuantas: 10, progreso: Progreso(), azar: &a) {
            #expect(q.opciones.contains(q.senal))
            #expect(q.opciones.count == (q.tipo == .cualEs ? 4 : 3))
            #expect(q.opciones.count { $0.nombre == q.senal.nombre } == 1)
        }
    }
}

@Test func elProgresoSobreviveYUnFicheroRotoNoSePierde() throws {
    let c = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let al = Almacen(carpeta: c)
    var p = Progreso()
    p.anotar("x", acierto: true, ahora: hoy)
    try al.guardar(p)
    #expect(al.leerProgreso() == p)
    var a = Azar(s: 7)
    let s = Sesion(modo: .practica, titulo: "a", preguntas: preguntas("t", 2), azar: &a)
    try al.guardar(s)
    #expect(al.leerSesion() == s)
    try al.guardar(nil)
    #expect(al.leerSesion() == nil)
    try Data("{roto".utf8).write(to: c.appendingPathComponent("progreso.json"))
    #expect(al.leerProgreso() == Progreso())
    #expect(FileManager.default.fileExists(atPath: c.appendingPathComponent("progreso-ilegible.json").path))
}

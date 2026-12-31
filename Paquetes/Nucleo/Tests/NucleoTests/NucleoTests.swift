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

func preguntas(_ tema: String, _ n: Int, dif: Int = 1) -> [Pregunta] {
    (0..<n).map { Pregunta(id: "\(tema)-\($0)", tema: tema, apartado: "a", enunciado: "?", opciones: ["x", "y", "z"], correcta: $0 % 3, explica: "", ley: [], fuente: nil, dificultad: dif, imagen: nil, descripcion: nil) }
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

@Test func elProgresoDeLaPrimeraVersionSeSigueLeyendo() throws {
    let c = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: c, withIntermediateDirectories: true)
    let viejo = #"""
    {"fichas":{"a":{"aciertos":2,"fallos":1,"caja":1,"ultima":0,"toca":0}},"leidos":["t/a"],"dias":["2026-12-28"],
     "simulacros":[{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","fecha":0,"segundos":10,"preguntas":["a"],"elegidas":[1],"fallos":0}]}
    """#
    try Data(viejo.utf8).write(to: c.appendingPathComponent("progreso.json"))
    let p = Almacen(carpeta: c).leerProgreso()
    #expect(p.fichas["a"]?.caja == 1)
    #expect(p.simulacros.count == 1 && p.aptosSeguidos == 1)
    #expect(!p.guardada("a"))
    let sesion = #"{"modo":"examen","titulo":"Simulacro","preguntas":["a"],"orden":[[0,1,2]],"elegidas":[null],"actual":0,"gastado":60}"#
    try Data(sesion.utf8).write(to: c.appendingPathComponent("sesion.json"))
    #expect(Almacen(carpeta: c).leerSesion()?.restante == 1740)
}

@Test func elExigenteSoloTraeDificilesYFalladas() {
    var a = Azar(s: 8)
    var p = Progreso()
    let temas = (0..<3).map { i in
        Tema(id: "t\(i)", titulo: "T", resumen: "", senal: "R-1", apartados: [], preguntas: preguntas("f\(i)", 20) + preguntas("d\(i)", 12, dif: 3))
    }
    p.anotar("f0-3", acierto: false, ahora: hoy)
    p.anotar("f0-4", acierto: true, ahora: hoy)
    var salen = Set<String>()
    for _ in 0..<20 { salen.formUnion(Examen.exigente(temas, progreso: p, azar: &a).map(\.id)) }
    #expect(salen.contains("f0-3"))
    #expect(!salen.contains("f0-4"))
    #expect(salen.allSatisfy { $0.hasPrefix("d") || $0 == "f0-3" })
}

@Test func unExigenteSuspensoNoRompeLaRachaDeAptos() {
    var p = Progreso()
    p.simulacros = [Simulacro(fecha: hoy, segundos: 1, preguntas: [], elegidas: [], fallos: 1),
                    Simulacro(fecha: hoy.addingTimeInterval(60), segundos: 1, preguntas: [], elegidas: [], fallos: 9, exigente: true)]
    #expect(p.aptosSeguidos == 1)
}

@Test func sinFallarEmpiezaSuaveYNoRepite() {
    var a = Azar(s: 9)
    let ps = preguntas("a", 30) + preguntas("b", 30, dif: 2) + preguntas("c", 30, dif: 3)
    let s = Examen.sinFallar(ps, azar: &a)
    #expect(s.prefix(5).allSatisfy { $0.dificultad == 1 })
    #expect(s.dropFirst(5).prefix(10).allSatisfy { $0.dificultad == 2 })
    #expect(s.dropFirst(15).allSatisfy { $0.dificil })
    #expect(Set(s.map(\.id)).count == 45)
}

@Test func lasDeCifrasLlevanNumeroEnTodasLasOpciones() {
    var q = preguntas("t", 1)[0]
    #expect(!q.esDeCifras)
    q.opciones = ["50 km/h", "30 km/h", "No hay límite"]
    #expect(!q.esDeCifras)
    q.opciones[2] = "20 km/h"
    #expect(q.esDeCifras)
}

@Test func guardarYQuitarUnaPregunta() {
    var p = Progreso()
    p.alternarGuardada("x")
    #expect(p.guardada("x"))
    p.alternarGuardada("x")
    #expect(!p.guardada("x") && p == Progreso())
}

@Test func tusFallosTraeLoFalladoHastaDominarlo() {
    let q = preguntas("t", 4)
    var p = Progreso()
    p.anotar("t-0", acierto: true, ahora: hoy)
    p.anotar("t-1", acierto: false, ahora: hoy)
    for _ in 0..<2 { p.anotar("t-2", acierto: false, ahora: hoy) }
    #expect(p.falladas(q).map(\.id) == ["t-2", "t-1"])
    p.anotar("t-2", acierto: true, ahora: hoy.addingTimeInterval(60))
    #expect(p.falladas(q).map(\.id) == ["t-1", "t-2"], "acertarla una vez la baja, pero no la quita")
    p.anotar("t-2", acierto: true, ahora: hoy.addingTimeInterval(2 * dia))
    #expect(p.falladas(q).map(\.id) == ["t-1"])
}

@Test func marcarParaRevisarSeGuardaYNoRompeUnTestAntiguo() throws {
    var a = Azar(s: 8)
    var s = Sesion(modo: .examen, titulo: "x", preguntas: preguntas("t", 3), azar: &a)
    let antiguo = try JSONEncoder().encode(s)
    #expect(!String(decoding: antiguo, as: UTF8.self).contains("dudosas"))
    #expect(try JSONDecoder().decode(Sesion.self, from: antiguo).dudosas == nil)
    s.actual = 2
    s.alternarDudosa()
    #expect(s.dudosa(2) && !s.dudosa(0))
    #expect(try JSONDecoder().decode(Sesion.self, from: JSONEncoder().encode(s)) == s)
    s.alternarDudosa()
    #expect(s.dudosas == nil)
}

@Test func elRitmoSeComparaConElDelExamen() {
    let ids = (0..<30).map { "\($0)" }
    let s = Simulacro(fecha: hoy, segundos: 1320, preguntas: ids, elegidas: [], fallos: 0)
    #expect(s.segundosPorPregunta == 44)
    #expect(s.segundosDisponibles == 60)
    #expect(Simulacro(fecha: hoy, segundos: 0, preguntas: [], elegidas: [], fallos: 0, exigente: true).segundosDisponibles == 40)
}

@Test func elPlanReparteLoNuevoHastaElExamen() {
    let ps = preguntas("t", 200)
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "Europe/Madrid")!
    var p = Progreso()
    #expect(Plan(ps, progreso: p, ahora: hoy, calendario: c).nuevas == 20)
    p.fechaExamen = hoy.addingTimeInterval(8 * dia)
    #expect(Plan(ps, progreso: p, ahora: hoy, calendario: c).nuevas == 40)
    for i in 0..<15 { p.anotar("t-\(i)", acierto: i > 0, ahora: hoy) }
    let q = Plan(ps, progreso: p, ahora: hoy, calendario: c)
    #expect(q.nuevas == 25 && q.nuevasHechas == 15 && q.repaso == 1 && !q.simulacro)
    p.fechaExamen = hoy
    #expect(Plan(ps, progreso: p, ahora: hoy, calendario: c).nuevas == 45, "60 al día como mucho")
    p.fechaExamen = hoy.addingTimeInterval(-dia)
    #expect(Plan(ps, progreso: p, ahora: hoy, calendario: c).nuevas == 5, "con la fecha pasada, como si no hubiera")
    for i in 15..<200 { p.anotar("t-\(i)", acierto: true, ahora: hoy) }
    #expect(Plan(ps, progreso: p, ahora: hoy, calendario: c).nuevas == 0)
    #expect(Plan(ps, progreso: p, ahora: hoy, calendario: c).simulacro)
}

@Test func laEstimacionMiraLaPrimeraRespuesta() {
    let temas = (0..<4).map { tema($0) }
    var p = Progreso()
    #expect(Estimacion(temas, progreso: p) == nil)
    for t in temas { for q in t.preguntas.prefix(20) { p.anotar(q.id, acierto: t.id != "t3", ahora: hoy) } }
    let e = Estimacion(temas, progreso: p)
    #expect(e?.flojos == ["t3"])
    // Tres temas a 21/23 y uno a 1/23.
    #expect(e?.aciertos == 20)
    for q in temas[3].preguntas.prefix(20) { p.anotar(q.id, acierto: true, ahora: hoy.addingTimeInterval(dia)) }
    #expect(Estimacion(temas, progreso: p) == e, "repetir una pregunta fallada no sube el nivel")
}

@Test func lasParecidasCompitenEntreSi() {
    var a = Azar(s: 10)
    let ss = (0..<20).map { Senal(codigo: "R-\($0)", nombre: "N\($0)", definicion: "", familia: .prohibicion, test: true) }
    for _ in 0..<50 {
        let s = PreguntaSenal.parecidas(ss, grupos: [["R-1", "R-2", "R-3"], ["R-4", "R-5"], ["R-6", "no-existe"]], cuantas: 10, progreso: Progreso(), azar: &a)
        #expect(s.count == 2)
        for q in s {
            #expect(q.opciones.contains(q.senal))
            #expect(q.opciones.count == (q.tipo == .cualEs ? 4 : 3))
            #expect(Set(q.opciones.map(\.nombre)).count == q.opciones.count)
            let g: Set<String> = ["R-1", "R-2", "R-3"].contains(q.senal.codigo) ? ["R-1", "R-2", "R-3"] : ["R-4", "R-5"]
            #expect(g.isSubset(of: Set(q.opciones.map(\.codigo))))
        }
    }
}

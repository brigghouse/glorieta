import XCTest

final class RecorridoUITests: XCTestCase {
    @MainActor
    private func lanzar(_ mas: [String] = ["-pruebasUI", "-reiniciar"]) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments += mas + ["-AppleLanguages", "(es)", "-AppleLocale", "es_ES"]
        app.launch()
        return app
    }

    @MainActor @discardableResult
    private func ve(_ app: XCUIApplication, _ id: String, _ s: TimeInterval = 20) -> XCUIElement {
        let e = app.descendants(matching: .any).matching(identifier: id).firstMatch
        if !e.waitForExistence(timeout: s) { for _ in 0..<8 where !e.exists { app.swipeUp() } }
        XCTAssertTrue(e.exists, "No aparece \(id)")
        return e
    }

    /// `isHittable` hace fallar la prueba si el elemento está fuera de la pantalla o a medio aparecer: antes se mira el marco.
    @MainActor
    private func tocable(_ app: XCUIApplication, _ e: XCUIElement) -> Bool {
        guard e.exists else { return false }
        let m = e.frame
        guard m.width > 0, m.height > 0, app.frame.contains(CGPoint(x: m.midX, y: m.midY)) else { return false }
        return e.isHittable
    }

    @MainActor
    private func toca(_ app: XCUIApplication, _ id: String) {
        let e = ve(app, id)
        // Una hoja o la bienvenida pueden estar aún cerrándose encima.
        for _ in 0..<8 where !tocable(app, e) { Thread.sleep(forTimeInterval: 0.5) }
        // Lo que asoma por detrás de la barra de abajo cuenta como tocable, pero el toque se lo lleva la barra.
        let barra = app.buttons.matching(NSPredicate(format: "identifier IN {'apartado.siguiente', 'apartado.test', 'test.siguiente', 'senales.siguiente', 'fin.listo'}")).firstMatch
        let fondo = app.frame.maxY - 170
        func libre() -> Bool { tocable(app, e) && (e.frame.maxY < fondo || !barra.exists || barra.identifier == id || e.frame.maxY <= barra.frame.minY) }
        for _ in 0..<10 where !libre() { app.swipeUp(velocity: .slow) }
        e.tap()
    }

    @MainActor
    private func foto(_ nombre: String) {
        Thread.sleep(forTimeInterval: 1.2)
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = nombre
        a.lifetime = .keepAlways
        add(a)
    }

    @MainActor
    func testPrimeraVezLeerYComprobar() {
        let app = lanzar(["-reiniciar"])
        foto("01-bienvenida")
        toca(app, "bienvenida.empezar")
        foto("02-estudiar")
        toca(app, "tema.1")
        foto("03-tema")
        toca(app, "apartado.1")
        foto("04-apartado")
        toca(app, "apartado.siguiente")
        toca(app, "apartado.comprobar")
        ve(app, "test.enunciado")
        foto("05-pregunta")
        toca(app, "test.opcion.0")
        ve(app, "test.veredicto")
        foto("06-explicacion")
    }

    @MainActor
    func testSimulacroEnteroYResultado() {
        let app = lanzar()
        app.tabBars.buttons["Practicar"].tap()
        foto("10-practicar")
        toca(app, "practicar.simulacro")
        for i in 0..<30 {
            ve(app, "test.enunciado")
            if i % 5 != 4 { toca(app, "test.opcion.\(i % 3)") }
            if i == 2 { foto("11-examen") }
            toca(app, "test.siguiente")
        }
        app.alerts.buttons["Entregar"].tap()
        ve(app, "resultado.veredicto")
        foto("12-resultado")
        toca(app, "resultado.listo")
        ve(app, "practicar.hoy")
        app.tabBars.buttons["Progreso"].tap()
        foto("13-progreso")
    }

    @MainActor
    func testLoDificil() {
        let app = lanzar(["-pruebasUI", "-reiniciar", "-sembrar"])
        app.tabBars.buttons["Practicar"].tap()
        toca(app, "practicar.sinfallar")
        // Se contesta siempre la primera: antes o después falla y se acaba.
        for _ in 0..<40 {
            toca(app, "test.opcion.0")
            let mal = ve(app, "test.veredicto").label == "No es esa"
            if mal {
                foto("50-sin-fallar")
                toca(app, "explica.guardar")
                toca(app, "explica.apunte")
                ve(app, "apunte.cerrar")
                foto("51-apunte")
                toca(app, "apunte.cerrar")
            }
            toca(app, "test.siguiente")
            if mal { break }
        }
        ve(app, "fin.marcador")
        foto("52-sin-fallar-fin")
        toca(app, "fin.listo")
        toca(app, "practicar.parecidas")
        foto("53-parecidas")
        toca(app, "senales.salir")
        toca(app, "practicar.guardadas")
        toca(app, "test.salir")
        toca(app, "practicar.exigente")
        ve(app, "test.tiempo")
        foto("54-exigente")
    }

    @MainActor
    func testUnTestAMediasSigueDondeEstaba() {
        var app = lanzar()
        app.tabBars.buttons["Practicar"].tap()
        toca(app, "practicar.rapido")
        toca(app, "test.opcion.1")
        toca(app, "test.siguiente")
        let enunciado = ve(app, "test.enunciado").label
        app.terminate()
        app = lanzar(["-pruebasUI"])
        app.tabBars.buttons["Practicar"].tap()
        toca(app, "practicar.seguir")
        XCTAssertEqual(ve(app, "test.enunciado").label, enunciado)
    }

    @MainActor
    func testSenalesBuscarFichaYTest() {
        let app = lanzar()
        app.tabBars.buttons["Señales"].tap()
        foto("20-senales")
        let campo = app.searchFields.firstMatch
        campo.tap()
        campo.typeText("r301\n")
        toca(app, "senal.R-301")
        ve(app, "senal.cerrar")
        foto("21-ficha")
        toca(app, "senal.cerrar")
        app.tabBars.buttons["Practicar"].tap()
        toca(app, "practicar.senales")
        for i in 0..<10 {
            let a = app.descendants(matching: .any).matching(identifier: "senales.opcion.0").firstMatch
            let b = app.descendants(matching: .any).matching(identifier: "senales.dibujo.0").firstMatch
            if a.waitForExistence(timeout: 3) { a.tap() } else { b.tap() }
            if i == 1 { foto("22-test-senales") }
            toca(app, "senales.siguiente")
        }
        ve(app, "senales.marcador")
    }

    @MainActor
    func testConProgresoYLetraEnorme() {
        let app = lanzar(["-pruebasUI", "-reiniciar", "-sembrar", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        foto("30-letra-estudiar")
        app.tabBars.buttons["Practicar"].tap()
        foto("31-letra-practicar")
        toca(app, "practicar.rapido")
        toca(app, "test.opcion.2")
        foto("32-letra-pregunta")
    }

    @MainActor
    func testOscuroConProgreso() {
        let app = lanzar(["-pruebasUI", "-reiniciar", "-sembrar", "-oscuro"])
        foto("40-oscuro-estudiar")
        toca(app, "tema.8")
        toca(app, "apartado.2")
        foto("41-oscuro-apartado")
        app.navigationBars.buttons.firstMatch.tap()
        app.navigationBars.buttons.firstMatch.tap()
        app.tabBars.buttons["Progreso"].tap()
        foto("42-oscuro-progreso")
        app.tabBars.buttons["Estudiar"].tap()
        toca(app, "ajustes")
        toca(app, "ajustes.fuentes")
        foto("43-oscuro-fuentes")
    }

    /// Solo desde `capturas.yml`: en la integración continua no aporta nada.
    @MainActor
    func testTienda() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["CAPTURAS_TIENDA"] == "1", "Solo para la ficha")
        let app = lanzar(["-pruebasUI", "-reiniciar", "-sembrar"])
        toca(app, "tema.6")
        toca(app, "apartado.4")
        foto("tienda-2-apuntes")
        toca(app, "apartado.comprobar")
        ve(app, "test.enunciado")
        // El orden de las preguntas cambia: se avanza hasta la que se quiere enseñar.
        let buscadas = NSPredicate(format: "identifier BEGINSWITH 'test.opcion.' AND (label CONTAINS 'Esperas a que pase B' OR label CONTAINS 'Dejas pasar a los dos')")
        for _ in 0..<12 {
            let b = app.buttons.matching(buscadas).firstMatch
            if b.waitForExistence(timeout: 2) { b.tap(); break }
            toca(app, "test.opcion.0")
            let sigue = ve(app, "test.siguiente")
            if sigue.label.contains("Ver") || sigue.label.contains("Terminar") { break }
            toca(app, "test.siguiente")
        }
        ve(app, "test.veredicto")
        foto("tienda-1-pregunta")
        app.terminate()

        let otra = lanzar(["-pruebasUI", "-reiniciar", "-sembrar"])
        toca(otra, "estudiar.novedades")
        foto("tienda-6-novedades")
        otra.tabBars.buttons["Señales"].tap()
        toca(otra, "familia.peligro")
        foto("tienda-4-senales")
        otra.tabBars.buttons["Progreso"].tap()
        foto("tienda-5-progreso")
        otra.tabBars.buttons["Practicar"].tap()
        foto("tienda-3-practicar")
    }
}

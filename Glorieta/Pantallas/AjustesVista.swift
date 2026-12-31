import SwiftUI

struct BienvenidaVista: View {
    let seguir: () -> Void
    @ScaledMetric private var icono = 34.0

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                HStack(spacing: 12) { ForEach(["P-4", "R-402", "R-1"], id: \.self) { PlacaSenal(codigo: $0, lado: 76) } }.padding(.top, 40)
                Text("Aprueba el teórico del carnet B").font(.largeTitle.bold()).fixedSize(horizontal: false, vertical: true)
                punto("book", "Apuntes claros", "19 temas con la normativa vigente, incluida la reforma de octubre de 2026.")
                punto("checklist", "Preguntas explicadas", "Cada respuesta te dice por qué y en qué se apoya: la ley o el manual de la DGT.")
                punto("lock", "Gratis y tuya", "Sin anuncios, sin cuenta y sin internet. Tu progreso no sale del iPhone.")
                Text("Glorieta es una app independiente. No pertenece a la DGT y sus preguntas son propias, no las del examen oficial.").font(.footnote).foregroundStyle(.secondary)
            }
            .padding(24)
            .frame(maxWidth: 560, alignment: .leading).frame(maxWidth: .infinity)
        }
        .barraInferior { Button("Empezar", action: seguir).buttonStyle(BotonPrincipal()).accessibilityIdentifier("bienvenida.empezar") }
    }

    private func punto(_ i: String, _ t: String, _ d: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: i).font(.title2).frame(width: icono).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(t).font(.headline)
                Text(d).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

struct AjustesVista: View {
    @Environment(Estudio.self) private var estudio
    @Environment(\.dismiss) private var cerrar
    @State private var borrar = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Toggle("Tengo fecha de examen", isOn: Binding(get: { estudio.progreso.fechaExamen != nil }, set: { estudio.ponerFecha($0 ? Calendar.current.date(byAdding: .day, value: 30, to: .now) : nil) }))
                        .tint(.bien).accessibilityIdentifier("ajustes.fecha")
                    if let f = estudio.progreso.fechaExamen {
                        DatePicker("Día", selection: Binding(get: { f }, set: { estudio.ponerFecha($0) }), in: Calendar.current.startOfDay(for: min(f, .now))..., displayedComponents: .date)
                    }
                }
                Section("Sobre Glorieta") {
                    NavigationLink("De dónde sale el contenido") { FuentesVista() }.accessibilityIdentifier("ajustes.fuentes")
                    NavigationLink("Privacidad") { TextoVista(titulo: "Privacidad", parrafos: Textos.privacidad) }.accessibilityIdentifier("ajustes.privacidad")
                    Link("Escribir al autor", destination: URL(string: "mailto:ian@brighousesec.com?subject=Glorieta")!)
                    Link("Código y soporte", destination: URL(string: "https://brigghouse.github.io/glorieta/soporte.html")!)
                }
                Section {
                    Button("Borrar mi progreso", role: .destructive) { borrar = true }.accessibilityIdentifier("ajustes.borrar")
                } footer: {
                    Text("Glorieta \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""). Contenido revisado el 31 de diciembre de 2026.")
                }
            }
            .navigationTitle("Ajustes").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Cerrar") { cerrar() }.accessibilityIdentifier("ajustes.cerrar") } }
            .alert("¿Borrar todo tu progreso?", isPresented: $borrar) {
                Button("Borrar", role: .destructive) { estudio.borrarTodo() }
                Button("Cancelar", role: .cancel) {}
            } message: { Text("Se borran respuestas, simulacros y fecha de examen. No se puede deshacer.") }
        }
    }
}

enum Textos {
    static let privacidad = [
        "Glorieta no recoge ningún dato. No hay cuenta, anuncios, analítica ni conexión con ningún servidor.",
        "Tus respuestas, tus simulacros y la fecha de tu examen se guardan solo en este iPhone. Entran en tu copia de seguridad de iCloud si la tienes activada, como el resto de tus apps.",
        "La lectura en voz alta usa las voces del propio iPhone.",
        "Los enlaces al BOE y a otras fuentes se abren en Safari, y el correo, en tu app de correo. Nada de eso ocurre si no lo tocas.",
    ]
}

struct TextoVista: View {
    let titulo: String
    let parrafos: [String]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) { ForEach(parrafos, id: \.self) { Text($0) } }.padding(20).frame(maxWidth: .infinity, alignment: .leading)
        }
        .navigationTitle(titulo).navigationBarTitleDisplayMode(.inline)
    }
}

struct FuentesVista: View {
    private let leyes = [("Reglamento General de Circulación", "BOE-A-2003-23514"), ("Ley sobre Tráfico y Seguridad Vial", "BOE-A-2015-11722"),
                         ("Reglamento General de Conductores", "BOE-A-2009-9481"), ("Reglamento General de Vehículos", "BOE-A-1999-1826"),
                         ("Inspección técnica de vehículos, Real Decreto 920/2017", "BOE-A-2017-12841"), ("Ley sobre responsabilidad civil y seguro", "BOE-A-2004-18911"),
                         ("Zonas de bajas emisiones, Real Decreto 1052/2022", "BOE-A-2022-22689"), ("Código Penal", "BOE-A-1995-25444")]

    var body: some View {
        List {
            Section {
                Text("Los apuntes y las preguntas los hemos escrito nosotros a partir de la ley y del manual de la DGT. No son las preguntas de la DGT, y Glorieta no tiene relación con la DGT ni con ningún organismo público.")
                Text("Glorieta ayuda a estudiar. No sustituye a la autoescuela ni garantiza el aprobado, y ante una duda real manda el texto oficial.")
            }
            Section {
                ForEach(leyes, id: \.1) { l in Link(l.0, destination: URL(string: "https://www.boe.es/buscar/act.php?id=\(l.1)")!) }
            } header: { Text("Textos oficiales") } footer: {
                Text("Fuente: Agencia Estatal Boletín Oficial del Estado, textos consolidados consultados el 31 de diciembre de 2026. Las señales, sus nombres y definiciones y las láminas de los agentes proceden del anexo I del Reglamento General de Circulación (Real Decreto 465/2025). Lo que no está en la ley, como la fatiga, la mecánica o los primeros auxilios, lleva su fuente en cada pregunta: DGT, Ministerio de Sanidad, IDAE y otras. Los manuales de la DGT de 2026 se han consultado en la copia que publica DAC Docencia. Los primeros auxilios se han contrastado además con las guías del Consejo Europeo de Resucitación de 2025, en la edición de Resuscitation Council UK. No los ha revisado un sanitario. En un accidente real, sigue las indicaciones del 112.")
            }
        }
        .navigationTitle("Contenido").navigationBarTitleDisplayMode(.inline)
    }
}

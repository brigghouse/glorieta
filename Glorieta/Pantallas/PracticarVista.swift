import Nucleo
import SwiftUI

struct PracticarVista: View {
    @Environment(Estudio.self) private var estudio
    @Environment(\.dynamicTypeSize) private var letra
    @State private var enTest = false
    @State private var descartar = false
    @State private var alDescartar: () -> Void = {}
    @State private var serie: SerieSenales?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    if let s = estudio.sesion { continuar(s) }
                    hoy
                    simulacro
                    let f = estudio.falladas
                    if !f.isEmpty {
                        opcion("Tus fallos", f.count == 1 ? "1 pregunta que has fallado y aún no dominas." : "\(f.count) preguntas que has fallado y aún no dominas. Salen antes las que peor llevas.", "S-22", "practicar.fallos") {
                            estudio.empezar(.practica, titulo: "Tus fallos", Array(f.prefix(20)))
                            enTest = true
                        }
                    }
                    opcion("Test rápido", "10 preguntas de todos los temas, con la explicación al momento.", "R-402", "practicar.rapido") {
                        practica("Test rápido", estudio.todas, 10)
                    }
                    opcion("Cifras", "Velocidades, distancias, tasas y plazos. 15 preguntas que se deciden por un número.", "R-301", "practicar.cifras") {
                        practica("Cifras", estudio.todas.filter(\.esDeCifras), 15)
                    }
                    opcion("Qué señal es", "10 señales del catálogo oficial.", "P-50", "practicar.senales") { serie = SerieSenales(estudio, familia: nil) }
                    let g = estudio.guardadas
                    if !g.isEmpty {
                        opcion("Guardadas", g.count == 1 ? "1 pregunta que has guardado." : "\(g.count) preguntas que has guardado.", "S-17", "practicar.guardadas") {
                            practica("Guardadas", g, 20)
                        }
                    }
                    Text("Más difícil").font(.title2.bold()).frame(maxWidth: .infinity, alignment: .leading).padding(.top, 14).accessibilityAddTraits(.isHeader)
                    opcion("Simulacro exigente", "Solo difíciles y las que has fallado, en 20 minutos.", "P-16b", "practicar.exigente") { pedir { estudio.empezarExigente() } }
                    opcion("Sin fallar", "Sigues hasta el primer fallo." + (estudio.progreso.record.map { " Tu récord es \($0)." } ?? ""), "R-2", "practicar.sinfallar") {
                        estudio.empezarSinFallar()
                        enTest = true
                    }
                    opcion("Señales que se confunden", "Las opciones son sus parecidas.", "R-6", "practicar.parecidas") { serie = SerieSenales(parecidas: estudio) }
                }
                .padding(.horizontal, 16).padding(.bottom, 24)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Practicar")
            .fullScreenCover(isPresented: $enTest) { TestVista() }
            .fullScreenCover(item: $serie) { TestSenalesVista(serie: $0) }
            .confirmationDialog("Tienes un test a medias", isPresented: $descartar, titleVisibility: .visible) {
                Button("Descartarlo y empezar el simulacro", role: .destructive) { alDescartar(); enTest = true }
                Button("Cancelar", role: .cancel) {}
            }
        }
    }

    private func continuar(_ s: Sesion) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(s.titulo).font(.title3.weight(.semibold))
            Text(s.hastaFallar == true ? "Llevas \(s.elegidas.count { $0 != nil }) contestadas." : "Lo dejaste en la pregunta \(s.actual + 1) de \(s.preguntas.count).").foregroundStyle(.secondary)
            Button("Seguir") { enTest = true }.buttonStyle(BotonPrincipal()).accessibilityIdentifier("practicar.seguir")
        }
        .tarjeta()
    }

    private var simulacro: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Simulacro").font(.title2.bold())
            let filas = letra.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(alignment: .top, spacing: 0))
            filas {
                dato("30", "preguntas")
                dato("30", "minutos")
                dato("3", "fallos como mucho")
            }
            Button("Empezar simulacro") {
                pedir { estudio.empezarSimulacro() }
            }
            .buttonStyle(BotonPrincipal())
            .accessibilityIdentifier("practicar.simulacro")
        }
        .tarjeta()
    }

    private func dato(_ n: String, _ t: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(n).font(.system(.largeTitle, design: .rounded).weight(.bold)).monospacedDigit()
            Text(t).font(.footnote).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .accessibilityElement(children: .combine)
    }

    private var hoy: some View {
        let p = estudio.plan, total = min(20, p.repaso + p.nuevas)
        return VStack(alignment: .leading, spacing: 12) {
            Text("Hoy").font(.title2.bold())
            VStack(alignment: .leading, spacing: 8) {
                if p.repaso > 0 { paso(p.repaso == 1 ? "Repasar 1 pregunta" : "Repasar \(p.repaso) preguntas", hecho: false) }
                else if !estudio.progreso.fichas.isEmpty { paso("Repaso al día", hecho: true) }
                if p.nuevas > 0 { paso(p.nuevas == 1 ? "1 pregunta nueva" : "\(p.nuevas) preguntas nuevas", hecho: false) }
                else if p.nuevasHechas > 0 { paso(p.nuevasHechas == 1 ? "1 pregunta nueva hecha" : "\(p.nuevasHechas) preguntas nuevas hechas", hecho: true) }
                if p.simulacro { paso("Un simulacro", hecho: false) }
            }
            if total > 0 {
                Button(total == 1 ? "Hacer 1 pregunta" : "Hacer \(total) preguntas") { estudio.empezarHoy(); enTest = true }
                    .buttonStyle(BotonSecundario()).accessibilityIdentifier("practicar.hoy")
            } else if p.hecho {
                Text("Por hoy ya está. Mañana vuelve lo que toque repasar.").foregroundStyle(.secondary)
            }
            if estudio.progreso.fechaExamen == nil {
                Text("Si pones la fecha del examen en Ajustes, el plan se reparte hasta ese día.").font(.footnote).foregroundStyle(.secondary)
            }
        }
        .tarjeta()
    }

    private func paso(_ t: String, hecho: Bool) -> some View {
        Label { Text(t).foregroundStyle(hecho ? .secondary : .primary) } icon: {
            Image(systemName: hecho ? "checkmark.circle.fill" : "circle").foregroundStyle(hecho ? Color.bien : .secondary)
        }
        .accessibilityValue(hecho ? "Hecho" : "Pendiente")
    }

    private func practica(_ titulo: String, _ de: [Pregunta], _ n: Int) {
        estudio.empezarPractica(titulo, de: de, cuantas: n)
        enTest = true
    }

    /// Un simulacro pisa el test que haya a medias: antes se pregunta.
    private func pedir(_ f: @escaping () -> Void) {
        if estudio.sesion != nil { alDescartar = f; descartar = true } else { f(); enTest = true }
    }

    private func opcion(_ titulo: String, _ texto: String, _ senal: String, _ id: String, _ accion: @escaping () -> Void) -> some View {
        Button(action: accion) {
            HStack(spacing: 14) {
                PlacaSenal(codigo: senal, lado: 56)
                VStack(alignment: .leading, spacing: 2) {
                    Text(titulo).font(.headline)
                    Text(texto).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary).accessibilityHidden(true)
            }
            .tarjeta()
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }
}

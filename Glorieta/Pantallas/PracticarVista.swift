import Nucleo
import SwiftUI

struct PracticarVista: View {
    @Environment(Estudio.self) private var estudio
    @Environment(\.dynamicTypeSize) private var letra
    @State private var enTest = false
    @State private var descartar = false
    @State private var serie: SerieSenales?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    if let s = estudio.sesion { continuar(s) }
                    simulacro
                    repaso
                    opcion("Test rápido", "10 preguntas de todos los temas, con la explicación al momento.", "R-301", "practicar.rapido") {
                        estudio.empezarPractica("Test rápido", de: estudio.todas, cuantas: 10)
                        enTest = true
                    }
                    opcion("Qué señal es", "10 señales del catálogo oficial.", "P-50", "practicar.senales") { serie = SerieSenales(estudio, familia: nil) }
                }
                .padding(.horizontal, 16).padding(.bottom, 24)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Practicar")
            .fullScreenCover(isPresented: $enTest) { TestVista() }
            .fullScreenCover(item: $serie) { TestSenalesVista(serie: $0) }
            .confirmationDialog("Tienes un test a medias", isPresented: $descartar, titleVisibility: .visible) {
                Button("Descartarlo y empezar el simulacro", role: .destructive) { estudio.empezarSimulacro(); enTest = true }
                Button("Cancelar", role: .cancel) {}
            }
        }
    }

    private func continuar(_ s: Sesion) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(s.titulo).font(.title3.weight(.semibold))
            Text("Lo dejaste en la pregunta \(s.actual + 1) de \(s.preguntas.count).").foregroundStyle(.secondary)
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
                if estudio.sesion != nil { descartar = true } else { estudio.empezarSimulacro(); enTest = true }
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

    @ViewBuilder private var repaso: some View {
        let p = estudio.pendientes
        VStack(alignment: .leading, spacing: 12) {
            Text("Repaso").font(.title3.weight(.semibold))
            if p.isEmpty {
                Text(estudio.progreso.fichas.isEmpty ? "Aquí volverán las preguntas que falles, y las que aciertes cuando estés a punto de olvidarlas." : "Nada pendiente por ahora. Las preguntas vuelven cuando toca repasarlas.")
                    .foregroundStyle(.secondary)
            } else {
                Text(p.count == 1 ? "Te toca repasar 1 pregunta." : "Te toca repasar \(p.count) preguntas.").foregroundStyle(.secondary)
                Button("Repasar \(min(20, p.count))") {
                    estudio.empezar(.practica, titulo: "Repaso", Array(p.prefix(20)))
                    enTest = true
                }
                .buttonStyle(BotonSecundario())
                .accessibilityIdentifier("practicar.repaso")
            }
        }
        .tarjeta()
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

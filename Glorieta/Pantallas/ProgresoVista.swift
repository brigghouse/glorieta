import Charts
import Nucleo
import SwiftUI

struct ProgresoVista: View {
    @Environment(Estudio.self) private var estudio

    var body: some View {
        let p = estudio.progreso
        let dominadas = p.dominadas(estudio.todas)
        let ultimos = Array(p.simulacros.sorted { $0.fecha < $1.fecha }.suffix(12))
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(titular(p)).font(.title2.bold()).fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("progreso.titular")
                        Text(consejo(p)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.vertical, 4)
                }
                Section {
                    LabeledContent("Preguntas dominadas", value: "\(dominadas) de \(estudio.todas.count)")
                    LabeledContent("Días seguidos", value: "\(p.racha(hoy: .now))")
                    LabeledContent("Simulacros aprobados", value: "\(p.simulacros.count(where: \.apto)) de \(p.simulacros.count)")
                }
                if !ultimos.isEmpty {
                    Section("Fallos en cada simulacro") {
                        Chart(Array(ultimos.enumerated()), id: \.element.id) { i, s in
                            BarMark(x: .value("Simulacro", "\(i + 1)"), y: .value("Fallos", s.fallos), width: .fixed(16))
                                .foregroundStyle(s.apto ? Color.green : Color.red)
                                .annotation(position: .top) { Text("\(s.fallos)").font(.caption2).foregroundStyle(.secondary) }
                            RuleMark(y: .value("Límite", 3)).lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3])).foregroundStyle(.secondary)
                        }
                        .chartYScale(domain: 0 ... max(10, (ultimos.map(\.fallos).max() ?? 0) + 2))
                        .chartXAxis(.hidden)
                        .frame(height: 170)
                        .padding(.vertical, 8)
                        .accessibilityLabel("Fallos de los últimos simulacros: \(ultimos.map { "\($0.fallos)" }.joined(separator: ", ")). Se aprueba con 3 o menos.")
                        ForEach(ultimos.reversed().prefix(5)) { s in
                            NavigationLink { ResultadoVista(simulacro: s) } label: {
                                LabeledContent(s.fecha.formatted(.dateTime.day().month(.wide).hour().minute()), value: s.apto ? "Apto, \(s.fallos)" : "No apto, \(s.fallos)")
                            }
                        }
                    }
                }
                Section("Por tema") {
                    ForEach(estudio.contenido.temas) { t in
                        let n = p.dominadas(t.preguntas)
                        HStack(spacing: 12) {
                            PlacaSenal(codigo: t.senal, lado: 36)
                            VStack(alignment: .leading, spacing: 6) {
                                Text(t.titulo).font(.subheadline)
                                ProgressView(value: Double(n), total: Double(max(1, t.preguntas.count))).tint(n == t.preguntas.count ? .green : .tinta)
                            }
                            Text("\(n)").font(.subheadline).monospacedDigit().foregroundStyle(.secondary).frame(minWidth: 24, alignment: .trailing)
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(t.titulo): dominas \(n) de \(t.preguntas.count)")
                    }
                }
            }
            .navigationTitle("Progreso")
        }
    }

    private func titular(_ p: Progreso) -> String {
        if p.simulacros.isEmpty { return p.fichas.isEmpty ? "Aún no has empezado" : "Aún no has hecho ningún simulacro" }
        return switch p.aptosSeguidos {
        case 0: "El último simulacro no salió"
        case 1: "Has aprobado el último simulacro"
        case let n: "Llevas \(n) simulacros aprobados seguidos"
        }
    }

    private func consejo(_ p: Progreso) -> String {
        if p.simulacros.isEmpty { return "Haz uno cuando tengas leídos los temas principales: verás dónde flojeas." }
        if p.aptosSeguidos >= 5 { return "Es una buena señal para presentarte. Mantén el repaso al día hasta el examen." }
        return "Cuando apruebes cinco seguidos, con preguntas que no hayas visto, irás con margen."
    }
}

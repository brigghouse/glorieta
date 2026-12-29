import Charts
import Nucleo
import SwiftUI

struct ProgresoVista: View {
    @Environment(Estudio.self) private var estudio

    var body: some View {
        let p = estudio.progreso
        let dominadas = p.dominadas(estudio.todas)
        let ultimos = Array(p.oficiales.sorted { $0.fecha < $1.fecha }.suffix(12))
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(titular(p)).font(.title2.bold()).fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("progreso.titular")
                        Text(consejo(p)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.vertical, 4)
                }
                if let e = estudio.estimacion {
                    Section {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Hoy acertarías unas \(e.aciertos) de 30").font(.headline).foregroundStyle(e.aciertos >= 27 ? Color.bien : .primary).accessibilityIdentifier("progreso.estimacion")
                            Text("Hacen falta 27. Se calcula con lo que aciertas la primera vez que ves cada pregunta, que es como será el examen. Es una orientación, no una garantía.")
                                .font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.vertical, 4)
                        ForEach(e.flojos.compactMap(estudio.tema)) { t in
                            NavigationLink { TemaVista(tema: t) } label: {
                                FilaConPlaca(codigo: t.senal, lado: 36, hueco: 12) { Text("Refuerza: \(t.titulo)") } cola: { EmptyView() }
                            }
                        }
                    }
                }
                Section {
                    LabeledContent("Preguntas dominadas", value: "\(dominadas) de \(estudio.todas.count)")
                    LabeledContent("Días seguidos", value: "\(p.racha(hoy: .now))")
                    LabeledContent("Simulacros aprobados", value: "\(p.oficiales.count(where: \.apto)) de \(p.oficiales.count)")
                    let x = p.simulacros.filter { $0.exigente == true }
                    if !x.isEmpty { LabeledContent("Exigentes aprobados", value: "\(x.count(where: \.apto)) de \(x.count)") }
                    if let r = p.record { LabeledContent("Récord sin fallar", value: "\(r)") }
                }
                if !ultimos.isEmpty {
                    Section("Fallos en cada simulacro") {
                        Chart(Array(ultimos.enumerated()), id: \.element.id) { i, s in
                            BarMark(x: .value("Simulacro", "\(i + 1)"), y: .value("Fallos", s.fallos), width: .fixed(16))
                                .foregroundStyle(s.apto ? Color.bien : Color.red)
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
                        FilaConPlaca(codigo: t.senal, lado: 36, hueco: 12) {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(t.titulo).font(.subheadline)
                                ProgressView(value: Double(n), total: Double(max(1, t.preguntas.count))).tint(n == t.preguntas.count ? .bien : .tinta)
                            }
                        } cola: {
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
        if p.oficiales.isEmpty { return p.fichas.isEmpty ? "Aún no has empezado" : "Aún no has hecho ningún simulacro" }
        return switch p.aptosSeguidos {
        case 0: "El último simulacro no salió"
        case 1: "Has aprobado el último simulacro"
        case let n: "Llevas \(n) simulacros aprobados seguidos"
        }
    }

    private func consejo(_ p: Progreso) -> String {
        if p.oficiales.isEmpty { return "Haz uno cuando tengas leídos los temas principales: verás dónde flojeas." }
        if p.aptosSeguidos >= 5 { return "Es una buena señal para presentarte. Mantén el repaso al día hasta el examen." }
        return "Cuando apruebes cinco seguidos, con preguntas que no hayas visto, irás con margen."
    }
}

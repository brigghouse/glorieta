import SwiftUI

@main
struct GlorietaApp: App {
    @State private var estudio = Estudio.deLaApp()

    var body: some Scene {
        WindowGroup {
            RaizVista()
                .environment(estudio)
                .tint(.tinta)
                #if DEBUG
                .preferredColorScheme(ProcessInfo.processInfo.arguments.contains("-oscuro") ? .dark : nil)
                #endif
        }
    }
}

struct RaizVista: View {
    @Environment(Estudio.self) private var estudio
    @AppStorage("bienvenida") private var bienvenida = false
    @State private var pestana = Pestana.estudiar

    enum Pestana: Hashable { case estudiar, practicar, senales, progreso }

    var body: some View {
        TabView(selection: $pestana) {
            EstudiarVista(irAPracticar: { pestana = .practicar })
                .tabItem { Label("Estudiar", systemImage: "book") }.tag(Pestana.estudiar)
            PracticarVista()
                .tabItem { Label("Practicar", systemImage: "checklist") }.tag(Pestana.practicar)
            SenalesVista()
                .tabItem { Label("Señales", systemImage: "triangle") }.tag(Pestana.senales)
            ProgresoVista()
                .tabItem { Label("Progreso", systemImage: "chart.bar") }.tag(Pestana.progreso)
        }
        .fullScreenCover(isPresented: Binding(get: { !bienvenida && !estudio.sinBienvenida }, set: { bienvenida = !$0 })) {
            BienvenidaVista { bienvenida = true }
        }
        .alert("No se ha podido guardar", isPresented: Binding(get: { estudio.falloAlGuardar }, set: { estudio.falloAlGuardar = $0 })) {
            Button("Vale", role: .cancel) {}
        } message: {
            Text("Puede que el iPhone esté sin espacio. Lo último que has contestado podría perderse.")
        }
    }
}

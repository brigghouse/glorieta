import Nucleo
import SwiftUI

extension Color {
    /// Negro sobre claro y blanco sobre oscuro: el color lo ponen las señales.
    static let tinta = Color("Tinta")
    static let fondoTinta = Color("FondoTinta")
}

enum Imagenes {
    @MainActor private static let cache = NSCache<NSString, UIImage>()

    @MainActor static func de(_ ruta: String) -> UIImage? {
        if let i = cache.object(forKey: ruta as NSString) { return i }
        guard let u = Bundle.main.url(forResource: ruta, withExtension: "png", subdirectory: "Contenido"), let i = UIImage(contentsOfFile: u.path) else { return nil }
        cache.setObject(i, forKey: ruta as NSString)
        return i
    }
}

/// Señal sobre una placa blanca: los dibujos oficiales llevan fondo blanco.
struct PlacaSenal: View {
    let codigo: String
    var lado: CGFloat = 56

    var body: some View {
        Group {
            if let i = Imagenes.de("senales/" + codigo) {
                Image(uiImage: i).resizable().scaledToFit()
            } else {
                Image(systemName: "questionmark").foregroundStyle(.gray)
            }
        }
        .padding(lado * 0.09)
        .frame(width: lado, height: lado)
        .background(.white, in: RoundedRectangle(cornerRadius: lado * 0.2, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: lado * 0.2, style: .continuous).strokeBorder(.black.opacity(0.08)))
        .accessibilityHidden(true)
    }
}

/// Imagen de una pregunta o de los apuntes.
struct Lamina: View {
    let ruta: String
    var descripcion: String?

    var body: some View {
        if let i = Imagenes.de(ruta) {
            let escena = ruta.hasPrefix("escenas/")
            Image(uiImage: i).resizable().scaledToFit()
                .frame(maxWidth: escena ? 420 : 190, maxHeight: escena ? 300 : 150)
                .padding(escena ? 0 : 14)
                .frame(maxWidth: .infinity)
                .background(escena ? Color.clear : .white)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .accessibilityElement()
                .accessibilityLabel(descripcion ?? "Imagen")
                .accessibilityAddTraits(.isImage)
        }
    }
}

/// Placa y texto en una fila. Con letra enorme el texto va debajo, a todo el ancho: al lado de la placa no cabe ni una palabra.
struct FilaConPlaca<Texto: View, Cola: View>: View {
    @Environment(\.dynamicTypeSize) private var letra
    let codigo: String
    let lado: CGFloat
    var hueco: CGFloat = 14
    @ViewBuilder let texto: Texto
    @ViewBuilder let cola: Cola

    var body: some View {
        if letra.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: hueco) {
                    PlacaSenal(codigo: codigo, lado: lado)
                    Spacer(minLength: 0)
                    cola
                }
                texto
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            HStack(spacing: hueco) {
                PlacaSenal(codigo: codigo, lado: lado)
                texto
                Spacer(minLength: 0)
                cola
            }
        }
    }
}

struct Anillo: View {
    let valor: Double
    var lado: CGFloat = 30
    var grosor: CGFloat = 4

    var body: some View {
        ZStack {
            Circle().stroke(Color(.systemFill), lineWidth: grosor)
            Circle().trim(from: 0, to: valor).stroke(valor >= 1 ? Color.bien : .tinta, style: StrokeStyle(lineWidth: grosor, lineCap: .round)).rotationEffect(.degrees(-90))
            if valor >= 1 { Image(systemName: "checkmark").font(.system(size: lado * 0.4, weight: .bold)).foregroundStyle(.bien) }
        }
        .frame(width: lado, height: lado)
        .accessibilityHidden(true)
    }
}

struct BotonPrincipal: ButtonStyle {
    @Environment(\.isEnabled) private var activo
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: 28)
            .padding(.vertical, 12).padding(.horizontal, 16)
            .foregroundStyle(Color.fondoTinta)
            .background(Color.tinta.opacity(activo ? (configuration.isPressed ? 0.7 : 1) : 0.35), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

struct BotonSecundario: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: 28)
            .padding(.vertical, 12).padding(.horizontal, 16)
            .foregroundStyle(Color.tinta)
            .background(Color(.secondarySystemFill).opacity(configuration.isPressed ? 0.5 : 1), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

extension View {
    /// Barra fija de abajo. Con letra enorme no crece más, para no tapar el texto.
    @ViewBuilder func barraInferior(@ViewBuilder _ v: () -> some View) -> some View {
        let b = v().padding(.horizontal, 20).padding(.vertical, 10).frame(maxWidth: .infinity)
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        if #available(iOS 26, *) {
            safeAreaBar(edge: .bottom, spacing: 0) { b }
        } else {
            safeAreaInset(edge: .bottom, spacing: 0) { b.background(.bar) }
        }
    }

    func tarjeta() -> some View {
        padding(16).frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

/// Texto con **negrita** de los apuntes.
func conNegrita(_ t: String) -> AttributedString {
    (try? AttributedString(markdown: t, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(t)
}

/// Enlaces a los artículos en los que se apoya algo.
struct BotonesLey: View {
    @Environment(Estudio.self) private var estudio
    let ley: [String]
    var fuente: Pregunta.Fuente?
    @State private var abierto: Abierto?

    private struct Abierto: Identifiable { let id: String }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(ley, id: \.self) { l in
                if let a = estudio.contenido.articulos[l] {
                    Button { abierto = Abierto(id: l) } label: {
                        Label(a.titulo, systemImage: "text.book.closed").font(.subheadline.weight(.medium)).multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Abre el texto de la ley")
                    .accessibilityIdentifier("ley.\(l)")
                }
            }
            if let f = fuente, let u = URL(string: f.url) {
                Link(destination: u) {
                    Label("Fuente: \(f.nombre)", systemImage: "arrow.up.right.square").font(.subheadline.weight(.medium)).multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                }
            }
        }
        .sheet(item: $abierto) { a in ArticuloVista(articulo: estudio.contenido.articulos[a.id]!) }
    }
}

struct ArticuloVista: View {
    @Environment(\.dismiss) private var cerrar
    let articulo: Articulo

    private var desde: String {
        let f = DateFormatter()
        f.dateFormat = "yyyyMMdd"
        f.locale = Locale(identifier: "en_US_POSIX")
        return f.date(from: articulo.desde)?.formatted(.dateTime.day().month(.wide).year().locale(Locale(identifier: "es_ES"))) ?? articulo.desde
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(articulo.titulo).font(.title3.bold()).accessibilityAddTraits(.isHeader)
                    Text("\(articulo.ley). Redacción vigente desde el \(desde).").font(.footnote).foregroundStyle(.secondary)
                    LazyVStack(alignment: .leading, spacing: 14) {
                        ForEach(Array(articulo.texto.enumerated()), id: \.offset) { Text($0.element) }
                    }
                    if let u = URL(string: articulo.url) { Link("Ver en el BOE", destination: u).font(.body.weight(.semibold)).frame(minHeight: 44) }
                    Text("Texto consolidado del Boletín Oficial del Estado. Es informativo: solo tiene validez legal lo publicado en el diario oficial.").font(.footnote).foregroundStyle(.secondary)
                }
                .textSelection(.enabled)
                .padding(20)
            }
            .navigationTitle("Texto de la ley").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Cerrar") { cerrar() }.accessibilityIdentifier("ley.cerrar") } }
        }
        .presentationDetents([.medium, .large])
    }
}

extension ShapeStyle where Self == Color {
    /// Verde de acierto. El del sistema apenas se lee sobre blanco.
    static var bien: Color {
        Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? .systemGreen : UIColor(red: 0.05, green: 0.48, blue: 0.22, alpha: 1) })
    }
}

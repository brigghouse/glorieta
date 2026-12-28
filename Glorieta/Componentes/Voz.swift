import AVFoundation
import SwiftUI

/// Lee en voz alta con las voces del iPhone. No usa internet.
@MainActor @Observable
final class Voz: NSObject, AVSpeechSynthesizerDelegate {
    private(set) var hablando = false
    @ObservationIgnored private let sinte = AVSpeechSynthesizer()

    override init() {
        super.init()
        sinte.delegate = self
    }

    func alternar(_ texto: String) {
        if hablando { return parar() }
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: .duckOthers)
        let u = AVSpeechUtterance(string: texto.replacingOccurrences(of: "**", with: "").replacingOccurrences(of: "km/h", with: "kilómetros por hora"))
        u.voice = AVSpeechSynthesisVoice(language: "es-ES")
        hablando = true
        sinte.speak(u)
    }

    func parar() {
        sinte.stopSpeaking(at: .immediate)
        acabar()
    }

    private func acabar() {
        hablando = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish u: AVSpeechUtterance) {
        Task { @MainActor in acabar() }
    }
}

struct BotonVoz: View {
    let voz: Voz
    let texto: () -> String

    var body: some View {
        Button { voz.alternar(texto()) } label: {
            Label(voz.hablando ? "Parar" : "Escuchar", systemImage: voz.hablando ? "stop.fill" : "speaker.wave.2")
        }
        .accessibilityIdentifier("voz")
    }
}

import AVFoundation
import Foundation

final class Speaker {
    static let shared = Speaker()

    /// 0.40 slow · 0.50 normal · 0.58 fast
    var rate: Float = 0.50

    private let synth = AVSpeechSynthesizer()
    private var lastText = ""
    private var lastAt = Date.distantPast

    func say(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if trimmed == lastText && Date().timeIntervalSince(lastAt) < 3 { return }
        lastText = trimmed
        lastAt = Date()

        let utterance = AVSpeechUtterance(string: trimmed)
        utterance.voice = AVSpeechSynthesisVoice(language: "en-US")
        utterance.rate = rate
        utterance.volume = 1.0
        synth.speak(utterance)
    }

    func stop() {
        synth.stopSpeaking(at: .immediate)
    }
}

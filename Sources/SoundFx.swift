import AVFoundation
import Foundation

final class SoundFx: NSObject, AVAudioPlayerDelegate {
    private static let sampleRate: Int = 44100
    var isEnabled: Bool = true

    private let queue = DispatchQueue(label: "vn.projecthub.soundfx", qos: .userInteractive)
    private var activePlayers: [AVAudioPlayer] = []

    override init() {
        super.init()
        do {
            try AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
        } catch {
            // Silent fallback if audio session unavailable
        }
    }

    func playSend() {
        playSequence([(520.0, 740.0, 0.075, 0.24, 1)], force: false)
    }

    func playDone(force: Bool = false) {
        playSequence([
            (587.33, 587.33, 0.13, 0.30, 0),
            (880.0, 880.0, 0.22, 0.34, 0)
        ], force: force)
    }

    func playServerUp() {
        playSequence([
            (440.0, 440.0, 0.10, 0.25, 1),
            (659.25, 659.25, 0.19, 0.28, 0)
        ], force: false)
    }

    func playError() {
        playSequence([
            (240.0, 190.0, 0.11, 0.30, 1),
            (190.0, 150.0, 0.16, 0.26, 1)
        ], force: false)
    }

    private func playSequence(_ notes: [(Double, Double, Double, Double, Int)], force: Bool) {
        guard force || isEnabled else { return }
        queue.async { [weak self] in
            guard let self = self else { return }
            let wavData = Self.synthesizeWav(notes: notes)
            DispatchQueue.main.async {
                self.startPlayer(data: wavData)
            }
        }
    }

    private func startPlayer(data: Data) {
        do {
            let player = try AVAudioPlayer(data: data, fileTypeHint: AVFileType.wav.rawValue)
            player.delegate = self
            player.prepareToPlay()
            activePlayers.append(player)
            player.play()
        } catch {
            // Ignore audio playback errors
        }
    }

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        activePlayers.removeAll { $0 === player }
    }

    private static func synthesizeWav(notes: [(Double, Double, Double, Double, Int)]) -> Data {
        var samples: [Int16] = []
        let sr = Double(sampleRate)
        for (f0, f1, dur, amp, wave) in notes {
            let count = max(1, Int(dur * sr))
            let attack = min(count / 5, max(1, Int(0.012 * sr)))
            var phase = 0.0
            for i in 0..<count {
                let t = count > 1 ? Double(i) / Double(count - 1) : 0.0
                let freq = f0 + (f1 - f0) * t
                phase += (2.0 * Double.pi * freq) / sr
                let s = (wave == 1) ? ((2.0 / Double.pi) * asin(sin(phase))) : sin(phase)
                let env = (i < attack) ? (Double(i) / Double(attack)) : pow(1.0 - t, 1.5)
                let clamped = max(-32767.0, min(32767.0, s * env * amp * 32767.0))
                samples.append(Int16(clamped))
            }
        }

        let dataSize = UInt32(samples.count * 2)
        let fileSize = UInt32(36) + dataSize
        let srU32 = UInt32(sampleRate)
        let byteRate = srU32 * 2
        var data = Data()
        data.append(contentsOf: [0x52, 0x49, 0x46, 0x46]) // RIFF
        data.appendLittleEndian(fileSize)
        data.append(contentsOf: [0x57, 0x41, 0x56, 0x45]) // WAVE
        data.append(contentsOf: [0x66, 0x6D, 0x74, 0x20]) // fmt 
        data.appendLittleEndian(UInt32(16))               // Subchunk1Size
        data.appendLittleEndian(UInt16(1))                // PCM
        data.appendLittleEndian(UInt16(1))                // Mono
        data.appendLittleEndian(srU32)                    // SampleRate
        data.appendLittleEndian(byteRate)                 // ByteRate
        data.appendLittleEndian(UInt16(2))                // BlockAlign
        data.appendLittleEndian(UInt16(16))               // BitsPerSample
        data.append(contentsOf: [0x64, 0x61, 0x74, 0x61]) // data
        data.appendLittleEndian(dataSize)
        for sample in samples {
            data.appendLittleEndian(sample)
        }
        return data
    }
}

private extension Data {
    mutating func appendLittleEndian<T: FixedWidthInteger>(_ value: T) {
        var le = value.littleEndian
        Swift.withUnsafeBytes(of: &le) { buf in
            append(buf.bindMemory(to: UInt8.self))
        }
    }
}

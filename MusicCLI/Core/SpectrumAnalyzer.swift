import Foundation
import AVFoundation
import Accelerate

final class SpectrumAnalyzer: @unchecked Sendable {
    private let fftSize = 1024
    private let halfSize = 512
    private let log2n: vDSP_Length = 10
    private let bandCount = 44
    private let queue = DispatchQueue(label: "com.musiccli.spectrum", qos: .userInitiated)

    private let setup: FFTSetup?
    private let window: [Float]
    private var smoothed: [Float]

    init() {
        setup = vDSP_create_fftsetup(10, FFTRadix(kFFTRadix2))

        var hann = [Float](repeating: 0, count: 1024)
        let twoPi = 2.0 * Double.pi
        for index in 0..<1024 {
            hann[index] = Float(0.5 - 0.5 * cos(twoPi * Double(index) / 1023.0))
        }
        window = hann

        smoothed = [Float](repeating: 0, count: 44)
    }

    deinit {
        if let setup {
            vDSP_destroy_fftsetup(setup)
        }
    }

    func process(buffer: AVAudioPCMBuffer, completion: @escaping ([Float]) -> Void) {
        guard let channel = buffer.floatChannelData?[0] else { return }
        let frames = min(Int(buffer.frameLength), fftSize)
        guard frames > 0 else { return }

        var samples = [Float](repeating: 0, count: fftSize)
        for index in 0..<frames {
            samples[index] = channel[index]
        }

        var windowed = [Float](repeating: 0, count: fftSize)
        vDSP_vmul(samples, 1, window, 1, &windowed, 1, vDSP_Length(fftSize))

        let sampleRate = buffer.format.sampleRate
        queue.async { [weak self] in
            guard let self else { return }
            let bands = self.compute(samples: windowed, sampleRate: sampleRate)
            completion(bands)
        }
    }

    private func compute(samples: [Float], sampleRate: Double) -> [Float] {
        guard let setup else { return smoothed }

        var real = [Float](repeating: 0, count: halfSize)
        var imag = [Float](repeating: 0, count: halfSize)
        var magnitudes = [Float](repeating: 0, count: halfSize)

        real.withUnsafeMutableBufferPointer { realPointer in
            imag.withUnsafeMutableBufferPointer { imagPointer in
                guard let realBase = realPointer.baseAddress,
                      let imagBase = imagPointer.baseAddress else { return }

                var split = DSPSplitComplex(realp: realBase, imagp: imagBase)

                samples.withUnsafeBufferPointer { samplesPointer in
                    guard let samplesBase = samplesPointer.baseAddress else { return }
                    samplesBase.withMemoryRebound(to: DSPComplex.self, capacity: halfSize) { complexPointer in
                        vDSP_ctoz(
                            complexPointer,
                            2,
                            &split,
                            1,
                            vDSP_Length(halfSize)
                        )
                    }
                }

                vDSP_fft_zrip(setup, &split, 1, log2n, FFTDirection(FFT_FORWARD))
                vDSP_zvabs(&split, 1, &magnitudes, 1, vDSP_Length(halfSize))
            }
        }

        var scale = Float(1.0) / Float(fftSize)
        var scaled = [Float](repeating: 0, count: halfSize)
        vDSP_vsmul(magnitudes, 1, &scale, &scaled, 1, vDSP_Length(halfSize))

        let minFrequency = 40.0
        let maxFrequency = min(16000.0, sampleRate / 2)
        let logMin = log10(minFrequency)
        let logMax = log10(maxFrequency)

        var fresh = [Float](repeating: 0, count: bandCount)
        for band in 0..<bandCount {
            let startFrequency = pow(10.0, logMin + (logMax - logMin) * Double(band) / Double(bandCount))
            let endFrequency = pow(10.0, logMin + (logMax - logMin) * Double(band + 1) / Double(bandCount))

            var low = Int(startFrequency / sampleRate * Double(fftSize))
            var high = Int(endFrequency / sampleRate * Double(fftSize))
            low = max(1, min(low, halfSize - 1))
            high = max(low + 1, min(high, halfSize))

            var sum: Float = 0
            for index in low..<high {
                sum += scaled[index]
            }
            let average = sum / Float(high - low)
            let decibels = 20 * log10(max(average, 1e-7))
            fresh[band] = max(0, min(1, (decibels + 62) / 62))
        }

        for index in 0..<bandCount {
            smoothed[index] = max(fresh[index], smoothed[index] * 0.78)
        }
        return smoothed
    }
}

import CoreAudio
import Foundation
import Testing
@testable import Wingmate

/// The Mixer's sample work and app matching (spec AV-1, AV-2, MU-15).
struct AudioMixerTests {
    @Test func limiterLeavesQuietSoundAndKeepsPeaksUnderFullScale() {
        #expect(TapMath.limit(0.5) == 0.5)
        #expect(TapMath.limit(-0.7) == -0.7)
        #expect(TapMath.limit(3) <= 1)
        #expect(TapMath.limit(-3) >= -1)
        #expect(TapMath.limit(1.2) > TapMath.limit(0.9))
    }

    @Test func mixCopiesInterleavedStereoIntoSeparateChannels() {
        var source: [Float] = [0.1, 0.2, 0.3, 0.4]
        var left = [Float](repeating: 9, count: 2), right = [Float](repeating: 9, count: 2)
        source.withUnsafeMutableBytes { sourceBytes in
            left.withUnsafeMutableBytes { leftBytes in
                right.withUnsafeMutableBytes { rightBytes in
                    let input = AudioBufferList.allocate(maximumBuffers: 1)
                    input[0] = AudioBuffer(mNumberChannels: 2, mDataByteSize: 16, mData: sourceBytes.baseAddress)
                    let output = AudioBufferList.allocate(maximumBuffers: 2)
                    output[0] = AudioBuffer(mNumberChannels: 1, mDataByteSize: 8, mData: leftBytes.baseAddress)
                    output[1] = AudioBuffer(mNumberChannels: 1, mDataByteSize: 8, mData: rightBytes.baseAddress)
                    TapMath.mix(input.unsafePointer, into: output.unsafeMutablePointer, gain: 0.5)
                    free(input.unsafeMutablePointer)
                    free(output.unsafeMutablePointer)
                }
            }
        }
        #expect(left == [0.05, 0.15])
        #expect(right == [0.1, 0.2])
    }

    @available(macOS 14.2, *)
    @Test func helpersBelongToTheirApp() {
        #expect(AudioProcesses.belongs("com.google.Chrome.helper", to: "com.google.Chrome"))
        #expect(AudioProcesses.belongs("com.spotify.client", to: "com.spotify.client"))
        #expect(!AudioProcesses.belongs("com.google.Chromecast", to: "com.google.Chrome"))
    }

    @Test func simpleBarsStayInRange() {
        for second in 0..<50 {
            let levels = MusicBarsView.simple(at: Date(timeIntervalSinceReferenceDate: Double(second) / 7))
            #expect(levels.count == 4)
            #expect(levels.allSatisfy { $0 >= 0 && $0 <= 1 })
        }
    }
}

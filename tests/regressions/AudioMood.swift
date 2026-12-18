#if AUDIO_MOOD_TESTS
    import Foundation

    /// Compile against the production mixer and allocator without starting an audio session.
    @main
    enum AudioMoodTests {
        private static func transitions() {
            var phrase = MusicPhrase()
            precondition(phrase.mood == .calm)
            for count in 0...8 {
                let expected: AudioMood? = count < 3 ? nil : .ripple
                precondition(AudioMood.chain(count) == expected)
            }
            precondition(phrase.start(.ripple, at: 1))
            let firstDeadline = phrase.release
            precondition(!phrase.start(.ripple, at: 1.5))
            precondition(!phrase.expire(at: firstDeadline))
            precondition(phrase.expire(at: 2.5))
            precondition(phrase.mood == .calm)
            precondition(phrase.start(.ripple, at: 3))
            precondition(phrase.start(.finale, at: 3.1))
            precondition(!phrase.start(.ripple, at: 4))
            precondition(!phrase.expire(at: 4.29))
            precondition(phrase.mood == .finale)
            precondition(phrase.expire(at: 4.31))
            precondition(!phrase.expire(at: 5))
            precondition(phrase.start(.finale, at: 6))
            precondition(phrase.start(.calm, at: 0))
            precondition(!phrase.expire(at: 8))
            precondition(phrase.mood == .calm)
        }

        private static func underlay() -> Float {
            var voices = VoiceAllocator(limit: 2, decibels: -6)
            precondition(voices.attenuation == 0)
            precondition(VoiceAllocator.attackMilliseconds == 46)
            voices.enqueue(.rider("dog"))
            precondition(voices.start() == .rider("dog"))
            precondition(voices.attenuation == -6)
            voices.enqueue(.stamp("chain3"))
            precondition(voices.start() == .stamp("chain3"))
            voices.finish("dog")
            precondition(voices.attenuation == -6)
            let gain = pow(Float(10), Float(voices.attenuation) / 20)
            voices.finish("chain3")
            precondition(voices.attenuation == 0)
            return gain
        }

        static func main() {
            transitions()
            let duck = underlay()
            var checked = 0
            let leads: [Float?] = [nil, 0.18, 0.42, 0.61, 0.28]
            var comfort: [Float?] = [nil]
            for value in 0...8 { comfort.append(Float(value) / 8) }
            let volumes: [Float] = [0, duck, 1]
            for lead in leads {
                for share in comfort {
                    for music in volumes {
                        for mood in AudioMood.allCases {
                            let mix = StemMix(mood: mood, lead: lead, comfort: share, music: music)
                            precondition(abs(mix.power - music * music) < 0.000001)
                            let gains = [mix.base, mix.color, mix.joy, mix.sting]
                            precondition(gains.allSatisfy { $0.isFinite && $0 >= 0 && $0 <= music })
                            if lead == nil { precondition(mix.color == 0) }
                            if share == nil { precondition(mix.joy == 0) }
                            precondition(mix.sting == (mood == .finale ? 0.52 * music : 0))
                            if mood == .calm {
                                precondition(mix.color == (lead ?? 0) * music)
                                precondition(mix.joy == 0.48 * (share ?? 0) * music)
                            }
                            checked += 1
                        }
                    }
                }
            }
            let calm = StemMix(mood: .calm, lead: 0.42, comfort: 1, music: 1)
            let ripple = StemMix(mood: .ripple, lead: 0.42, comfort: 1, music: 1)
            let finale = StemMix(mood: .finale, lead: 0.42, comfort: 1, music: 1)
            precondition(ripple.color > calm.color && ripple.joy > calm.joy)
            precondition(finale.color < calm.color && finale.joy > calm.joy)
            precondition(checked == 450)
            print("INV-187 PASS · \(checked) stem mixes, phrase priority, silence and duck release.")
        }
    }
#endif

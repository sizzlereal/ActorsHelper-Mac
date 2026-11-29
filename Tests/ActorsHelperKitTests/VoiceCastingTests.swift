import Foundation
import Testing
@testable import ActorsHelperKit

@Suite struct VoiceCastingTests {
    private func voice(_ name: String, _ language: String, _ gender: VoiceGender, _ quality: VoiceQuality = .standard) -> VoiceDescriptor {
        VoiceDescriptor(providerID: "system", identifier: name, name: name, languageCode: language, gender: gender, quality: quality)
    }

    private var voices: [VoiceDescriptor] {
        [
            voice("samantha", "en-US", .female),
            voice("ava", "en-US", .female, .premium),
            voice("daniel", "en-GB", .male),
            voice("tom", "en-US", .male),
            voice("amelie", "fr-CA", .female),
            voice("thomas", "fr-FR", .male),
        ]
    }

    let casting = VoiceCasting(preferredRegion: "US")

    @Test func matchesLanguageAndGenderAndPrefersQuality() {
        let cast = [
            CastMember(name: "MARY", gender: .female, languageCode: "en"),
            CastMember(name: "JOHN", gender: .male, languageCode: "en"),
            CastMember(name: "CLAIRE", gender: .female, languageCode: "fr"),
        ]
        let result = casting.assign(cast, voices: voices, fallbackLanguage: "en")

        #expect(result["MARY"]?.voiceID == "system:ava")
        #expect(result["JOHN"]?.voiceID == "system:tom")
        #expect(result["CLAIRE"]?.voiceID == "system:amelie")
    }

    @Test func preferredDefaultVoiceWinsForItsGender() {
        var casting = casting
        casting.defaultVoices = [.male: "system:daniel", .female: "system:samantha"]
        let cast = [
            CastMember(name: "MARY", gender: .female, languageCode: "en"),
            CastMember(name: "JOHN", gender: .male, languageCode: "en"),
            CastMember(name: "CLAIRE", gender: .female, languageCode: "fr"),
        ]
        let result = casting.assign(cast, voices: voices, fallbackLanguage: "en")

        #expect(result["MARY"]?.voiceID == "system:samantha")
        #expect(result["JOHN"]?.voiceID == "system:daniel")
        // A French character keeps a French voice.
        #expect(result["CLAIRE"]?.voiceID == "system:amelie")
    }

    @Test func charactersGetDistinctVoicesUntilThePoolRunsOut() {
        let cast = (1...3).map { CastMember(name: "WOMAN \($0)", gender: .female, languageCode: "en") }
        let result = casting.assign(cast, voices: voices, fallbackLanguage: "en")

        let ids = cast.compactMap { result[$0.name]?.voiceID }
        #expect(Set(ids.prefix(2)).count == 2)
        // A third woman must reuse a female voice (never a male one) at a different pitch.
        let third = result["WOMAN 3"]
        #expect(["system:ava", "system:samantha"].contains(third?.voiceID))
        #expect(third?.pitchMultiplier != 1)
    }

    @Test func overrideWinsAndUserRoleIsSkipped() {
        let cast = [
            CastMember(name: "MARY", gender: .female, languageCode: "en", voiceOverride: "system:daniel"),
            CastMember(name: "ME", gender: .male, languageCode: "en", isUserRole: true),
        ]
        let result = casting.assign(cast, voices: voices, fallbackLanguage: "en")

        #expect(result["MARY"]?.voiceID == "system:daniel")
        #expect(result["ME"] == nil)
    }

    @Test func basicVoicesAreOnlyUsedWhenNothingElseExists() {
        let pool = voices + [voice("grandma", "en-US", .unspecified, .basic)]
        let cast = (1...6).map { CastMember(name: "EXTRA \($0)", languageCode: "en") }
        let result = casting.assign(cast, voices: pool, fallbackLanguage: "en")
        #expect(!result.values.contains { $0.voiceID == "system:grandma" })

        let onlyBasic = [voice("grandma", "en-US", .unspecified, .basic)]
        #expect(casting.bestVoice(gender: .female, language: "en", in: onlyBasic)?.identifier == "grandma")
    }

    @Test func unknownLanguageFallsBackToDocumentLanguage() {
        let pick = casting.bestVoice(gender: .male, language: "ja", fallbackLanguage: "fr", in: voices)
        #expect(pick?.identifier == "thomas")
    }

    @Test func voiceIDsRoundTrip() {
        let id = voice("com.apple.voice.premium.en-US.Ava", "en-US", .female).id
        #expect(VoiceDescriptor.parse(id)?.providerID == "system")
        #expect(VoiceDescriptor.parse(id)?.identifier == "com.apple.voice.premium.en-US.Ava")
        #expect(voice("x", "zh-Hans-CN", .female).matches(language: "zh-Hans"))
    }
}

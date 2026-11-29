import Foundation

/// Lower-case word lists used by `GenderInferrer`. Names that are commonly
/// unisex (Sam, Alex, Jordan, Jean, …) are deliberately left out.
enum GenderLexicon {
    static let femaleTitles: Set<String> = [
        "mrs", "ms", "miss", "mother", "mom", "mum", "mama", "mommy", "grandma", "granny", "grandmother",
        "aunt", "auntie", "sister", "nun", "queen", "princess", "duchess", "countess", "empress", "lady",
        "woman", "girl", "wife", "daughter", "bride", "girlfriend", "widow", "waitress", "actress",
        "hostess", "stewardess", "madam", "madame", "mademoiselle", "señora", "senora", "señorita",
        "frau", "fräulein", "signora", "abuela", "mamá", "tante", "mor", "mormor", "farmor",
    ]

    static let maleTitles: Set<String> = [
        "mr", "sir", "father", "dad", "daddy", "papa", "grandpa", "grandfather", "uncle", "brother",
        "monk", "priest", "king", "prince", "duke", "emperor", "lord", "man", "boy", "husband", "son",
        "groom", "boyfriend", "widower", "waiter", "monsieur", "señor", "senor", "herr", "signor",
        "abuelo", "papá", "onkel", "far", "morfar", "farfar",
    ]

    static func isTitle(_ word: String) -> Bool {
        femaleTitles.contains(word) || maleTitles.contains(word)
            || ["dr", "doctor", "prof", "professor", "officer", "detective", "young", "old"].contains(word)
    }

    static let femaleNames: Set<String> = [
        "abigail", "aisha", "alice", "amelia", "amy", "ana", "anna", "anastasia", "ava", "beth",
        "camille", "carmen", "caroline", "catherine", "charlotte", "chloe", "claire", "dagmar", "diana",
        "elena", "elizabeth", "ella", "emily", "emma", "eva", "fatima", "grace", "hannah", "hedda",
        "helen", "isabella", "jane", "jennifer", "jenny", "jessica", "julia", "karen", "kate",
        "katherine", "laura", "layla", "linda", "lisa", "lucia", "lucy", "madison", "margaret", "maria",
        "marie", "marit", "martha", "mary", "megan", "mei", "melody", "mia", "monica", "nancy", "natalie",
        "nina", "olivia", "priya", "rachel", "rebecca", "rita", "rosalinde", "rose", "ruth", "sarah",
        "sofia", "sophia", "sophie", "susan", "thyra", "victoria", "wendy", "yuki", "zoe",
    ]

    static let maleNames: Set<String> = [
        "adam", "ahmed", "andrew", "anthony", "arthur", "ben", "benjamin", "bob", "brian", "carl",
        "carlos", "charles", "christian", "craig", "daniel", "david", "dmitri", "edward", "ethan",
        "frank", "frederik", "george", "giovanni", "hans", "harry", "henry", "hiroshi", "hugo", "ivan",
        "jack", "jacob", "james", "jim", "john", "jose", "joseph", "joshua", "juan", "kevin", "leo",
        "liam", "louis", "lucas", "luis", "luke", "marco", "mark", "matthew", "matthias", "michael",
        "miguel", "mike", "mohammed", "morten", "nathan", "noah", "oliver", "oscar", "paul", "peter",
        "pierre", "raj", "richard", "robert", "ronny", "ryan", "samuel", "simon", "steven", "thomas",
        "tom", "tomas", "victor", "vincent", "walter", "william",
    ]
}

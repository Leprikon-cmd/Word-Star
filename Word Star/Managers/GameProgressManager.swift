import Foundation
import Combine
import CryptoKit

/// Keeps the earned total, the field's full-set maximum, and victory progress
/// visibly separate without changing any stored score or scoring rule.
struct GameScorePresentation: Equatable {
    let earnedScore: Int
    let maximumEarnableScore: Int
    let victoryProgressScore: Int
    let victoryThreshold: Int

    var earnedLabel: String { "Заработано: \(earnedScore)" }
    var maximumLabel: String { "Максимум поля: \(maximumEarnableScore)" }
    static func make(earnedScore: Int, foundWords: [String], validWords: [String],
                     seedWord: String?, seedWordFound: Bool, pathMode: GamePathMode?,
                     victoryThreshold: Int, fullSetBonusIsAvailable: Bool,
                     letterCount: Int = 0,
                     tutorialMission: AtlasTutorialMission? = nil, isVictory: Bool = false,
                     victoryRegistered: Bool = false) -> GameScorePresentation {
        let admissibleWords = Set(validWords)
        let maximumBaseScore = OrdinaryVictoryRules.baseScore(foundWords: admissibleWords,
                                                               validWords: admissibleWords)
        let seedBonus = seedWord.map { admissibleWords.contains($0) ? 10 : 0 } ?? 0
        let fullSetBonus = pathMode == .tutorial || !fullSetBonusIsAvailable
            ? 0 : admissibleWords.count * 5
        let baseProgress = OrdinaryVictoryRules.baseScore(foundWords: foundWords,
                                                           validWords: admissibleWords)
        let progressSeedBonus = seedWordFound && seedWord.map(admissibleWords.contains) == true ? 10 : 0
        let foundValidWords = Set(foundWords).intersection(admissibleWords)
        let missionRiddleAnswer: String?
        if let tutorialMission, tutorialMission == .mission33,
           !admissibleWords.contains("морозилка"), admissibleWords.contains("заморозка") {
            missionRiddleAnswer = "заморозка"
        } else {
            missionRiddleAnswer = tutorialMission?.riddleAnswer
        }
        return GameScorePresentation(
            earnedScore: earnedScore,
            maximumEarnableScore: maximumBaseScore + seedBonus + fullSetBonus,
            victoryProgressScore: baseProgress + progressSeedBonus,
            victoryThreshold: victoryThreshold,
            pathMode: pathMode, letterCount: letterCount,
            tutorialMission: tutorialMission, foundValidWords: foundValidWords,
            validWordCount: admissibleWords.count, missionRiddleAnswer: missionRiddleAnswer,
            isVictory: isVictory, victoryRegistered: victoryRegistered
        )
    }

    private let pathMode: GamePathMode?
    private let letterCount: Int
    private let tutorialMission: AtlasTutorialMission?
    private let foundValidWords: Set<String>
    private let validWordCount: Int
    private let missionRiddleAnswer: String?
    private let isVictory: Bool
    private let victoryRegistered: Bool

    var victoryProgressLabel: String {
        GameObjectivePresentation.progressLabel(pathMode: pathMode, letterCount: letterCount,
                                                tutorialMission: tutorialMission,
                                                foundValidWords: foundValidWords,
                                                validWordCount: validWordCount,
                                                missionRiddleAnswer: missionRiddleAnswer,
                                                earnedScore: earnedScore,
                                                victoryProgressScore: victoryProgressScore,
                                                victoryThreshold: victoryThreshold,
                                                isVictory: isVictory,
                                                victoryRegistered: victoryRegistered)
    }
}

enum GameObjectivePresentation {
    static func progressLabel(pathMode: GamePathMode?, letterCount: Int,
                              tutorialMission: AtlasTutorialMission?, foundValidWords: Set<String>,
                              validWordCount: Int, missionRiddleAnswer: String?,
                              earnedScore: Int, victoryProgressScore: Int, victoryThreshold: Int,
                              isVictory: Bool, victoryRegistered: Bool) -> String {
        let campaignPassed = isVictory || victoryRegistered

        if pathMode == .tutorial, let mission = tutorialMission {
            if campaignPassed { return "Миссия пройдена" }
            if mission == .firstStars {
                let coreWords = mission.coreWords
                let foundCore = foundValidWords.intersection(coreWords).count
                return "До цели: \(min(earnedScore, 10))/10 ★ · основные слова: \(foundCore)/\(max(2, coreWords.count))"
            }
            let wordGoal = AtlasJourney.campaignWordGoal(mission.chapterLetterCount)
            let starGoal = AtlasJourney.campaignStarGoal(mission.chapterLetterCount)
            let riddle = missionRiddleAnswer.map(foundValidWords.contains) == true ? "решена" : "не решена"
            return "До цели: \(min(foundValidWords.count, wordGoal))/\(wordGoal) слов · \(min(victoryProgressScore, starGoal))/\(starGoal) ★ · загадка \(riddle)"
        }

        if pathMode == .guidedFive {
            if campaignPassed { return "Вводная партия пройдена" }
            let longWordFound = foundValidWords.contains { $0.count >= AtlasFiveLetterIntroduction.requiredLongWordLength }
            let longWordText = longWordFound ? "слово от 3 букв найдено" : "нужно одно слово от 3 букв"
            return "До цели: \(min(earnedScore, AtlasFiveLetterIntroduction.requiredStars))/15 ★ · \(longWordText)"
        }

        let requiredWords = OrdinaryVictoryRules.minimumDistinctWords(for: letterCount)
        if campaignPassed {
            if requiredWords >= 7, victoryThreshold > 0 {
                let words = min(foundValidWords.count, requiredWords)
                let stars = min(victoryProgressScore, victoryThreshold)
                return "Победа · \(words)/\(requiredWords) слов · \(stars)/\(victoryThreshold) ★"
            }
            return "Победа"
        }
        if victoryThreshold == 0 {
            return "Цель недостижима · найдено \(foundValidWords.count) из \(validWordCount) слов"
        }
        if requiredWords >= 7 {
            let words = min(foundValidWords.count, requiredWords)
            let stars = min(victoryProgressScore, victoryThreshold)
            return "До победы: \(words)/\(requiredWords) слов · \(stars)/\(victoryThreshold) ★"
        }
        return "К победе: \(victoryProgressScore) из \(victoryThreshold)"
    }
}

enum GamePathMode: String, Codable, Sendable {
    case free
    case journey
    case tutorial
    case freeThree
    case guidedFive
}

enum TutorialFlowPhase: String, Codable {
    case lessons
    case fiveLetterIntro
    case complete
}

enum AtlasTutorialMission: Int, Codable, CaseIterable, Sendable {
    case firstStars = 1
    case arch
    case anagrams
    case ditch
    case freeFlight
    case mission06
    case mission07
    case mission08
    case mission09
    case mission10
    case mission11
    case mission12
    case mission13
    case mission14
    case mission15
    case mission16
    case mission17
    case mission18
    case mission19
    case mission20
    case mission21
    case mission22
    case mission23
    case mission24
    case mission25
    case mission26
    case mission27
    case mission28
    case mission29
    case mission30
    case mission31
    case mission32
    case mission33
    case mission34
    case mission35

    var record: AtlasConstellationMissionRecord { AtlasConstellationMissionBank.record(rawValue) }
    var chapterLetterCount: Int { record.letters.count }
    var coreWords: Set<String> { record.coreWords }
    var displayTitle: String { record.title }
    var chapterIndex: Int { record.chapterIndex }

    func coreWords(for letters: [Character], validWords: [String]) -> Set<String>? {
        let board = letters.sorted()
        if board == self.letters.sorted() { return record.coreWords }
        if self == .mission33, board == Array("заморозка").sorted(), validWords.contains("заморозка") {
            return ["заморозка"]
        }
        return nil
    }

    var letters: [Character] {
        switch self {
        default: record.letters
        }
    }

    var riddleAnswer: String? { record.riddleAnswer }

    func riddleAnswer(validWords: [String]) -> String? {
        // Keep an in-progress pre-release mission 33 playable after its board
        // is restored. New boards use the signed replacement answer.
        if self == .mission33, !validWords.contains("морозилка"), validWords.contains("заморозка") {
            return "заморозка"
        }
        return riddleAnswer
    }

    var goalDescription: String {
        if self == .firstStars { return "Найдите основные слова и наберите 10 звёзд." }
        return "Загадка: \(record.clue) \(AtlasJourney.campaignGoalDescription(chapterLetterCount))"
    }

    func goalDescription(validWords: [String]) -> String {
        guard self == .mission33, riddleAnswer(validWords: validWords) == "заморозка" else {
            return goalDescription
        }
        return "Загадка: Способ надолго сохранить продукты с помощью очень низкой температуры. "
            + AtlasJourney.campaignGoalDescription(chapterLetterCount)
    }

    func meetsGoal(foundWords: [String], validWords: [String], score: Int, independentWordFound: Bool) -> Bool {
        let found = Set(foundWords).intersection(validWords)
        if self == .firstStars {
            return score >= 10 && independentWordFound && coreWords.isSubset(of: found)
        }
        guard let answer = riddleAnswer(validWords: validWords), found.contains(answer) else { return false }
        return found.count >= AtlasJourney.campaignWordGoal(chapterLetterCount)
            && OrdinaryVictoryRules.baseScore(foundWords: foundWords, validWords: validWords)
                >= AtlasJourney.campaignStarGoal(chapterLetterCount)
    }

    func reachabilityIssues(from words: Set<String>) -> [String] {
        reachabilityIssues(matchingWords: Self.matchingWords(for: self, from: words))
    }

    func reachabilityIssues(matchingWords matching: Set<String>) -> [String] {
        var issues: [String] = []
        let requiredCore = self == .mission33
            && matching.contains("заморозка") && !matching.contains("морозилка")
            ? Set(["заморозка"]) : coreWords
        let missingCore = requiredCore.subtracting(matching)
        if !missingCore.isEmpty {
            issues.append("Не хватает основных слов миссии.")
        }

        let maximumStars = OrdinaryVictoryRules.baseScore(foundWords: matching, validWords: matching)
        if self == .firstStars {
            if !matching.contains(where: { $0 != "сон" }) {
                issues.append("После обязательного первого слова не остаётся независимого ответа.")
            }
            if maximumStars < 10 {
                issues.append("За все доступные слова можно набрать максимум \(maximumStars) из 10 ★.")
            }
            return issues
        }

        if let answer = riddleAnswer(validWords: Array(matching)), !matching.contains(answer) {
            issues.append("В выбранных источниках нет подходящего ответа на загадку.")
        }
        let wordGoal = AtlasJourney.campaignWordGoal(chapterLetterCount)
        if matching.count < wordGoal {
            issues.append("Доступно только \(matching.count) из \(wordGoal) нужных слов.")
        }
        let starGoal = AtlasJourney.campaignStarGoal(chapterLetterCount)
        if maximumStars < starGoal {
            issues.append("За все доступные слова можно набрать максимум \(maximumStars) из \(starGoal) ★.")
        }
        return issues
    }

    /// Checks the authored win condition for a restored snapshot. Older
    /// campaign missions only require the riddle, word count, and star goal;
    /// their additional core words remain helpful milestones, not prerequisites.
    func restoredSnapshotRecoveryIssues(matchingWords matching: Set<String>) -> [String] {
        guard self != .firstStars else { return reachabilityIssues(matchingWords: matching) }

        var issues: [String] = []
        if let answer = riddleAnswer(validWords: Array(matching)), !matching.contains(answer) {
            issues.append("В сохранённом наборе нет ответа на загадку.")
        }
        let wordGoal = AtlasJourney.campaignWordGoal(chapterLetterCount)
        if matching.count < wordGoal {
            issues.append("В сохранённом наборе только \(matching.count) из \(wordGoal) нужных слов.")
        }
        let maximumStars = OrdinaryVictoryRules.baseScore(foundWords: matching, validWords: matching)
        let starGoal = AtlasJourney.campaignStarGoal(chapterLetterCount)
        if maximumStars < starGoal {
            issues.append("За все слова снимка можно набрать максимум \(maximumStars) из \(starGoal) ★.")
        }
        return issues
    }

    static func makeSet(for mission: AtlasTutorialMission, from words: Set<String>) -> LetterSet? {
        // The board constrains the alphabet, not tile multiplicity: a player may
        // leave a tile and return to it, matching the free-play generator's rule.
        let matching = matchingWords(for: mission, from: words)
        return makeSet(for: mission, matchingWords: matching)
    }

    static func makeSet(for mission: AtlasTutorialMission, matchingWords matching: Set<String>) -> LetterSet? {
        guard mission.reachabilityIssues(matchingWords: matching).isEmpty else { return nil }
        var random = SystemRandomNumberGenerator()
        return LetterSet(letters: mission.shuffledBoard(using: &random), words: matching, seedWord: nil)
    }

    static func matchingWords(for mission: AtlasTutorialMission, from words: Set<String>) -> Set<String> {
        let symbols = Set(mission.letters)
        return Set(words.filter { word in
            word.count >= 2 && GameWordEligibility.isPlayable(word) && Set(word).isSubset(of: symbols)
        })
    }

    func shuffledBoard<R: RandomNumberGenerator>(using random: inout R) -> [Character] {
        let authoredAnswer = riddleAnswer ?? String(letters)
        let preventReverse = letters.count >= 5

        func allowed(_ tiles: [Character], excludeReverse: Bool) -> Bool {
            !AtlasBoardGeometry.readsAnswerAroundBoard(authoredAnswer, letters: tiles,
                                                       checksReverse: excludeReverse)
        }

        let shuffled = letters.shuffled(using: &random)
        if allowed(shuffled, excludeReverse: preventReverse) { return shuffled }
        for _ in 0..<32 {
            let candidate = letters.shuffled(using: &random)
            if allowed(candidate, excludeReverse: preventReverse) { return candidate }
        }

        // Ensure an unlucky series of draws cannot expose the answer. Campaign
        // boards are short and all authored layouts have a valid permutation.
        func firstAllowed(_ prefix: [Character], remaining: [Character], excludeReverse: Bool) -> [Character]? {
            if remaining.isEmpty { return allowed(prefix, excludeReverse: excludeReverse) ? prefix : nil }
            var used = Set<Character>()
            for index in remaining.indices where used.insert(remaining[index]).inserted {
                var tail = remaining
                let tile = tail.remove(at: index)
                if let result = firstAllowed(prefix + [tile], remaining: tail, excludeReverse: excludeReverse) {
                    return result
                }
            }
            return nil
        }

        return firstAllowed([], remaining: shuffled, excludeReverse: preventReverse)
            ?? firstAllowed([], remaining: shuffled, excludeReverse: false)
            ?? shuffled
    }

    static func readsAroundCircle(_ answer: String, from circle: [Character]) -> Bool {
        AtlasBoardGeometry.readsAroundCircle(answer, from: circle)
    }
}

struct AtlasConstellationMissionRecord: Sendable {
    let id: Int
    let letters: [Character]
    let coreWords: Set<String>
    let riddleAnswer: String?
    let clue: String
    let title: String
    let chapterIndex: Int
}

enum AtlasConstellationMissionBank {
    // IDs 1–5 preserve the original starter sequence. 6–35 are fixed positions;
    // unused CSV candidates remain a reserve pool and never extend the campaign.
    static let records: [AtlasConstellationMissionRecord] = [
        row(1, "сон", ["сон", "нос"], "", "Первые слова", 1),
        row(2, "арк", ["арка"], "Изогнутое перекрытие над проёмом.", "Загадка над проёмом", 1),
        row(3, "кот", ["кот", "ток"], "Усатый домашний охотник, который мурлычет.", "Загадка об усатом охотнике", 1, answer: "кот"),
        row(4, "ров", ["ров"], "Глубокая длинная канава, которую выкапывали вокруг крепости.", "Загадка у крепости", 1),
        row(5, "дом", ["дом", "до"], "Здание, в котором живут люди.", "Загадка о жилище", 1, answer: "дом"),
        row(6, "перец", ["перец"], "Острая приправа, которой приправляют пищу.", "Загадка 6", 2),
        row(7, "озеро", ["озеро"], "Природный водоём, со всех сторон окружённый сушей.", "Загадка 7", 2),
        row(8, "ветер", ["ветер"], "Движение воздуха, которое ощущается на улице.", "Загадка 8", 2),
        row(9, "лампа", ["лампа"], "Прибор, который освещает комнату электричеством.", "Загадка 9", 2),
        row(10, "чайка", ["чайка"], "Птица, которую часто можно увидеть у берега моря.", "Загадка 10", 2),
        row(11, "сахар", ["сахар"], "Сладкий продукт, который часто добавляют в чай.", "Загадка 11", 2),
        row(12, "чашка", ["чашка"], "Небольшой сосуд с ручкой для горячего напитка.", "Загадка 12", 2),
        row(13, "кукла", ["кукла"], "Игрушка в виде человека, с которой играют дети.", "Загадка 13", 2),
        row(14, "кошка", ["кошка"], "Домашнее животное, которое мурлычет и ловит мышей.", "Загадка 14", 2),
        row(15, "шторм", ["шторм"], "Очень сильное волнение моря с резким ветром.", "Загадка 15", 2),
        row(16, "деревня", ["деревня"], "Небольшое поселение за пределами большого города.", "Загадка 16", 3),
        row(17, "воробей", ["воробей"], "Небольшая птица, которую часто можно встретить у домов.", "Загадка 17", 3),
        row(18, "дельфин", ["дельфин"], "Морское млекопитающее, известное умом и прыжками над водой.", "Загадка 18", 3),
        row(19, "бегемот", ["бегемот"], "Крупное африканское животное, которое много времени проводит в воде.", "Загадка 19", 3),
        row(20, "бабочка", ["бабочка"], "Насекомое с яркими крыльями, которое появляется из гусеницы.", "Загадка 20", 3),
        row(21, "молоток", ["молоток"], "Инструмент с рукояткой, которым забивают гвозди.", "Загадка 21", 3),
        row(22, "тетрадь", ["тетрадь"], "Сшитые листы бумаги для записей и школьных заданий.", "Загадка 22", 3),
        row(23, "соловей", ["соловей"], "Певчая птица, славящаяся красивой трелью.", "Загадка 23", 3),
        row(24, "планета", ["планета"], "Небесное тело, которое движется вокруг звезды.", "Загадка 24", 3),
        row(25, "паровоз", ["паровоз"], "Железнодорожная машина, которая тянула вагоны силой пара.", "Загадка 25", 3),
        row(26, "мороженое", ["мороженое"], "Холодный сладкий десерт, который едят ложкой или облизывают.", "Загадка 26", 4),
        row(27, "оранжерея", ["оранжерея"], "Стеклянное помещение, где выращивают теплолюбивые растения.", "Загадка 27", 4),
        row(28, "удивление", ["удивление"], "Чувство, которое возникает при неожиданном событии.", "Загадка 28", 4),
        row(29, "подсолнух", ["подсолнух"], "Высокое растение с жёлтыми лепестками и семенами.", "Загадка 29", 4),
        row(30, "черепашка", ["черепашка"], "Небольшое пресмыкающееся, защищённое панцирем.", "Загадка 30", 4),
        row(31, "небоскрёб", ["небоскрёб"], "Очень высокое здание с множеством этажей.", "Загадка 31", 4),
        row(32, "фармацевт", ["фармацевт"], "Специалист, который готовит и отпускает лекарства в аптеке.", "Загадка 32", 4),
        row(33, "морозилка", ["морозилка"], "Отделение холодильника, где лёд не тает.", "Загадка 33", 4),
        row(34, "перепёлка", ["перепёлка"], "Небольшая птица, которую разводят ради яиц.", "Загадка 34", 4),
        row(35, "окружение", ["окружение"], "Люди и обстоятельства, которые находятся рядом с человеком.", "Загадка 35", 4)
    ]

    static func record(_ id: Int) -> AtlasConstellationMissionRecord {
        records.first(where: { $0.id == id }) ?? records[0]
    }

    private static func row(_ id: Int, _ letters: String, _ core: Set<String>, _ clue: String,
                            _ title: String, _ chapter: Int, answer: String? = nil) -> AtlasConstellationMissionRecord {
        AtlasConstellationMissionRecord(id: id, letters: Array(letters), coreWords: core,
                                        riddleAnswer: id == 1 ? nil : (answer ?? core.first),
                                        clue: clue, title: title, chapterIndex: chapter)
    }
}

enum AtlasJourneySelectionRule: String, Codable, Sendable {
    case dictionaryWordsFromTiles
}

struct AtlasJourneyChapter: Sendable {
    let letterCount: Int
    let selectionRule: AtlasJourneySelectionRule
    let riddleTheme: String
}

enum AtlasFiveLetterIntroduction {
    static let letters = Array("хобот")
    static let authoredWords: Set<String> = ["об", "от", "то", "бо", "бот", "тот", "хобот"]
    static let requiredStars = 15
    static let requiredLongWordLength = 3

    static func makeSet(from words: Set<String>) -> LetterSet {
        let symbols = Set(letters)
        let matchingWords = Set(words.filter { word in
            word.count >= 2 && GameWordEligibility.isPlayable(word) && Set(word).isSubset(of: symbols)
        })
        let eligibleAuthoredWords = authoredWords.filter(GameWordEligibility.isPlayable)
        return LetterSet(letters: letters,
                         words: matchingWords.union(eligibleAuthoredWords),
                         seedWord: "хобот")
    }
}

enum AtlasJourney {
    static let campaignStarGoals: [Int: Int] = [3: 20, 5: 45, 7: 90, 9: 125]
    static let chapterCounts = [3, 5, 7, 9]
    static let chapters: [AtlasJourneyChapter] = [
        AtlasJourneyChapter(letterCount: 3, selectionRule: .dictionaryWordsFromTiles,
                            riddleTheme: "Вводное созвездие"),
        AtlasJourneyChapter(letterCount: 5, selectionRule: .dictionaryWordsFromTiles,
                            riddleTheme: "Слова из проверенного словаря"),
        AtlasJourneyChapter(letterCount: 7, selectionRule: .dictionaryWordsFromTiles,
                            riddleTheme: "Слова из проверенного словаря"),
        AtlasJourneyChapter(letterCount: 9, selectionRule: .dictionaryWordsFromTiles,
                            riddleTheme: "Слова из проверенного словаря")
    ]

    static func letterCountLabel(_ count: Int) -> String {
        count == 3 ? "3 буквы" : "\(count) букв"
    }

    static func chapterTitle(_ count: Int) -> String {
        switch count {
        case 3: return "Первые звёзды"
        case 5: return "Малый атлас"
        case 7: return "Большое небо"
        case 9: return "Дальний свет"
        default: return "Глава на \(letterCountLabel(count))"
        }
    }

    static func wordGoalDescription(_ count: Int) -> String {
        let words = count == 3 ? "3 разных слова" : "\(count) разных слов"
        return "Нужно \(words)."
    }

    static func campaignWordGoal(_ count: Int) -> Int {
        switch count {
        case 3: 3
        case 5, 7, 9: count
        default: 0
        }
    }

    static func campaignStarGoal(_ count: Int) -> Int {
        campaignStarGoals[count] ?? 0
    }

    static func campaignGoalDescription(_ count: Int) -> String {
        "Нужно \(campaignWordGoal(count)) разных слов, загадка и \(campaignStarGoal(count)) ★."
    }

    static func campaignMissions(inChapter chapterIndex: Int) -> [AtlasTutorialMission] {
        AtlasTutorialMission.allCases.filter { $0.chapterIndex == chapterIndex }
    }

    static func meetsWordGoal(count: Int, found: Set<String>) -> Bool {
        found.lazy.filter { $0.count >= 2 }.count >= count
    }

    static func chapterLabel(_ count: Int) -> String {
        "\(chapterTitle(count)) · \(letterCountLabel(count))"
    }
}

struct GameSnapshot: Codable {
    private let letterStrings: [String]
    var letters: [Character] { letterStrings.compactMap(\.first) }

    func matchesTutorialBoard(_ mission: AtlasTutorialMission) -> Bool {
        guard tutorialMission == mission else { return false }
        return mission.coreWords(for: letters, validWords: validWords) != nil
    }

    let foundWords: [String]
    let validWords: [String]
    let score: Int
    let level: Int
    let postWinMode: PostWinMode
    let isSurrendered: Bool
    let isLevelPassed: Bool
    let showWinDialog: Bool
    let victoryRegistered: Bool
    let isLegacy: Bool
    let gestureTraces: [AtlasGestureTrace]?
    let pathMode: GamePathMode?
    let chapterLetterCount: Int?
    let seedWord: String?
    let seedWordFound: Bool?
    let tutorialMission: AtlasTutorialMission?
    let challengeBonusGranted: Bool?
    let tutorialGoalReached: Bool?
    let tutorialIndependentWordFound: Bool?
    let allWordsFoundByPlayer: Bool?
    let activeGameID: UUID?

    init(letters: [Character], foundWords: [String], validWords: [String], score: Int, level: Int,
         postWinMode: PostWinMode = .normal, isSurrendered: Bool = false,
         isLevelPassed: Bool = false, showWinDialog: Bool = false,
         victoryRegistered: Bool = false, isLegacy: Bool = false,
         gestureTraces: [AtlasGestureTrace]? = nil, pathMode: GamePathMode? = nil,
         chapterLetterCount: Int? = nil, seedWord: String? = nil,
         seedWordFound: Bool? = nil, tutorialMission: AtlasTutorialMission? = nil,
         challengeBonusGranted: Bool? = nil, tutorialGoalReached: Bool? = nil,
         tutorialIndependentWordFound: Bool? = nil, allWordsFoundByPlayer: Bool? = nil,
         activeGameID: UUID? = nil) {
        self.letterStrings = letters.map(String.init)
        self.foundWords = foundWords
        self.validWords = validWords
        self.score = score
        self.level = level
        self.postWinMode = postWinMode
        self.isSurrendered = isSurrendered
        self.isLevelPassed = isLevelPassed
        self.showWinDialog = showWinDialog
        self.victoryRegistered = victoryRegistered
        self.isLegacy = isLegacy
        self.gestureTraces = gestureTraces
        self.pathMode = pathMode
        self.chapterLetterCount = chapterLetterCount
        self.seedWord = seedWord
        self.seedWordFound = seedWordFound
        self.tutorialMission = tutorialMission
        self.challengeBonusGranted = challengeBonusGranted
        self.tutorialGoalReached = tutorialGoalReached
        self.tutorialIndependentWordFound = tutorialIndependentWordFound
        self.allWordsFoundByPlayer = allWordsFoundByPlayer ?? Self.wordsAreComplete(found: foundWords, valid: validWords)
        self.activeGameID = activeGameID
    }

    static func normalizeWord(_ word: String) -> String {
        word.trimmingCharacters(in: .whitespacesAndNewlines)
            .precomposedStringWithCanonicalMapping.lowercased()
    }

    static func wordsAreComplete(found: [String], valid: [String]) -> Bool {
        let admissible = Set(valid.map(normalizeWord))
        guard !admissible.isEmpty else { return false }
        return admissible.isSubset(of: Set(found.map(normalizeWord)))
    }

    var hasFoundAllWordsAchievement: Bool {
        allWordsFoundByPlayer == true || Self.wordsAreComplete(found: foundWords, valid: validWords)
    }

    var hasTutorialIndependentWordAfterSON: Bool {
        if let tutorialIndependentWordFound { return tutorialIndependentWordFound }
        guard let demonstrationIndex = foundWords.firstIndex(of: "сон") else { return false }
        return foundWords.dropFirst(demonstrationIndex + 1).contains { $0 != "сон" }
    }

    func correctingLetters(_ letters: [Character]) -> GameSnapshot {
        GameSnapshot(letters: letters, foundWords: foundWords, validWords: validWords,
                     score: score, level: level, postWinMode: postWinMode,
                     isSurrendered: isSurrendered, isLevelPassed: isLevelPassed,
                     showWinDialog: showWinDialog, victoryRegistered: victoryRegistered,
                     gestureTraces: gestureTraces, pathMode: pathMode,
                     chapterLetterCount: chapterLetterCount, seedWord: seedWord,
                     seedWordFound: seedWordFound, tutorialMission: tutorialMission,
                     challengeBonusGranted: challengeBonusGranted,
                     tutorialGoalReached: tutorialGoalReached,
                     tutorialIndependentWordFound: tutorialIndependentWordFound,
                     allWordsFoundByPlayer: allWordsFoundByPlayer,
                     activeGameID: activeGameID)
    }

    private var hasPlayableWords: Bool {
        !letters.isEmpty && !isSurrendered && !Set(validWords).subtracting(foundWords).isEmpty
    }

    var isUnfinished: Bool { hasPlayableWords && !isLevelPassed && !victoryRegistered }

    func canResumeTutorial(_ mission: AtlasTutorialMission) -> Bool {
        // Old campaign flags can describe a goal that the current mission no longer uses.
        guard matchesTutorialBoard(mission) else { return false }
        if hasPlayableWords { return true }
        // An exhausted, uncredited save still needs to open so the player can
        // see why it cannot be completed and choose a replacement.
        return !isSurrendered && !isLevelPassed && !victoryRegistered && !letters.isEmpty
    }

    func recordingVictory(id: UUID, showWinDialog: Bool) -> GameSnapshot {
        GameSnapshot(letters: letters, foundWords: foundWords, validWords: validWords,
                     score: score, level: level, postWinMode: postWinMode,
                     isSurrendered: isSurrendered, isLevelPassed: isLevelPassed,
                     showWinDialog: showWinDialog, victoryRegistered: true, isLegacy: isLegacy,
                     gestureTraces: gestureTraces, pathMode: pathMode,
                     chapterLetterCount: chapterLetterCount, seedWord: seedWord,
                     seedWordFound: seedWordFound, tutorialMission: tutorialMission,
                     challengeBonusGranted: challengeBonusGranted,
                     tutorialGoalReached: tutorialGoalReached,
                     tutorialIndependentWordFound: tutorialIndependentWordFound,
                     allWordsFoundByPlayer: allWordsFoundByPlayer,
                     activeGameID: id)
    }

    func hidingVictoryPrompt() -> GameSnapshot {
        guard let activeGameID, victoryRegistered else { return self }
        return recordingVictory(id: activeGameID, showWinDialog: false)
    }

    var solvedSourceWord: String? {
        if let seedWord, seedWordFound == true || foundWords.contains(seedWord) { return seedWord }
        // Campaign boards record the riddle in the mission, not as a seed.
        guard let mission = tutorialMission, matchesTutorialBoard(mission) else { return nil }
        let answer = mission == .firstStars ? "сон" : mission.riddleAnswer(validWords: validWords)
        return answer.flatMap { foundWords.contains($0) ? $0 : nil }
    }

    var revealedSourceWord: String? {
        Self.revealedSourceWord(isSurrendered: isSurrendered, seedWord: seedWord,
                                validWords: validWords, tutorialMission: tutorialMission,
                                letters: letters)
    }

    var archiveDisplaySourceWord: String? {
        solvedSourceWord ?? revealedSourceWord
    }

    static func revealedSourceWord(isSurrendered: Bool, seedWord: String?, validWords: [String],
                                   tutorialMission: AtlasTutorialMission?, letters: [Character]) -> String? {
        guard isSurrendered else { return nil }
        let admissible = Set(validWords.map(normalizeWord))
        if let seedWord, admissible.contains(normalizeWord(seedWord)) { return seedWord }
        guard let tutorialMission else { return nil }
        let matchesBoard = tutorialMission.letters.sorted() == letters.sorted()
            || (tutorialMission == .mission33
                && letters.sorted() == Array("заморозка").sorted()
                && validWords.contains("заморозка"))
        guard matchesBoard else { return nil }
        let answer = tutorialMission == .firstStars ? "сон" : tutorialMission.riddleAnswer(validWords: validWords)
        guard let answer, admissible.contains(normalizeWord(answer)) else { return nil }
        return answer
    }

    var boardMaximumStars: Int {
        scorePresentation.maximumEarnableScore
    }

    var scorePresentation: GameScorePresentation {
        GameScorePresentation.make(earnedScore: score, foundWords: foundWords,
                                   validWords: validWords, seedWord: seedWord,
                                   seedWordFound: seedWordFound == true || seedWord.map(foundWords.contains) == true,
                                   pathMode: pathMode, victoryThreshold: victoryThreshold,
                                   fullSetBonusIsAvailable: challengeBonusGranted == true
                                    || !Self.wordsAreComplete(found: foundWords, valid: validWords),
                                   letterCount: letters.count,
                                   tutorialMission: tutorialMission,
                                   isVictory: isLevelPassed, victoryRegistered: victoryRegistered)
    }

    var victoryThreshold: Int {
        OrdinaryVictoryRules.threshold(words: validWords, letterCount: letters.count, seedWord: seedWord)
    }
}

enum WonGamesArchiveState: Equatable {
    case missing
    case empty
    case readable
    case partiallyUnreadable(readableRecords: Int, unreadableRecords: Int)
    case unreadable
}

final class GameProgressManager: ObservableObject {
    static let shared = GameProgressManager()
    private let defaults: UserDefaults
    private let snapshotKey = "progress_snapshot_v1"
    private let tutorialSnapshotKey = "tutorial_progress_snapshot_v1"
    private let freeThreeSnapshotKey = "free_three_progress_snapshot_v1"
    private let guidedFiveSnapshotKey = "guided_five_progress_snapshot_v1"
    private let legacyTutorialArchiveKey = "tutorial_legacy_party_archive_v1"
    private let additionalTutorialArchivesKey = "tutorial_additional_party_archives_v1"
    private let wonGamesKey = "won_games_archive_v1"
    private let wonGamesBackupKey = "won_games_archive_v1_protected_original"
    private let legacyKeys = ["progress_letters", "progress_foundWords", "progress_validWords", "progress_score", "progress_level"]

    @Published private(set) var wonGames: [GameSnapshot] = []
    private(set) var wonGamesArchiveState: WonGamesArchiveState = .missing

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        loadWonGamesArchive()
    }

    private func loadWonGamesArchive() {
        guard let data = defaults.data(forKey: wonGamesKey) else {
            wonGamesArchiveState = .missing
            return
        }
        guard let records = Self.topLevelArrayElements(in: data) else {
            wonGamesArchiveState = .unreadable
            return
        }
        if records.isEmpty {
            wonGamesArchiveState = .empty
            return
        }

        var ids = Set<UUID>()
        var unreadableCount = 0
        var decodedCount = 0
        wonGames = records.compactMap { bytes in
            guard let snapshot = try? JSONDecoder().decode(GameSnapshot.self, from: bytes) else {
                unreadableCount += 1
                return nil
            }
            decodedCount += 1
            guard snapshot.victoryRegistered, Self.isArchivable(snapshot),
                  let identified = Self.identifyVictory(snapshot),
                  let id = identified.activeGameID, ids.insert(id).inserted else { return nil }
            return identified
        }
        if unreadableCount > 0 {
            wonGamesArchiveState = decodedCount == 0
                ? .unreadable
                : .partiallyUnreadable(readableRecords: wonGames.count, unreadableRecords: unreadableCount)
        } else {
            wonGamesArchiveState = wonGames.isEmpty ? .empty : .readable
        }
    }

    private static func topLevelArrayElements(in data: Data) -> [Data]? {
        let bytes = [UInt8](data)
        var index = 0
        func skipWhitespace() {
            while index < bytes.count && [UInt8(0x20), 0x09, 0x0a, 0x0d].contains(bytes[index]) { index += 1 }
        }
        skipWhitespace()
        guard index < bytes.count, bytes[index] == 0x5b else { return nil }
        index += 1
        skipWhitespace()
        if index < bytes.count, bytes[index] == 0x5d {
            index += 1
            skipWhitespace()
            return index == bytes.count ? [] : nil
        }

        var elements: [Data] = []
        while index < bytes.count {
            skipWhitespace()
            let start = index
            var depth = 0
            var inString = false
            var escaped = false
            while index < bytes.count {
                let byte = bytes[index]
                if inString {
                    if escaped { escaped = false }
                    else if byte == 0x5c { escaped = true }
                    else if byte == 0x22 { inString = false }
                } else if byte == 0x22 {
                    inString = true
                } else if byte == 0x7b || byte == 0x5b {
                    depth += 1
                } else if byte == 0x7d {
                    depth -= 1
                    if depth < 0 { return nil }
                } else if byte == 0x5d {
                    if depth == 0 { break }
                    depth -= 1
                } else if byte == 0x2c && depth == 0 {
                    break
                }
                index += 1
            }
            guard index < bytes.count, !inString, depth == 0 else { return nil }
            let end = index
            guard start < end else { return nil }
            elements.append(Data(bytes[start..<end]))
            if bytes[index] == 0x2c {
                index += 1
                continue
            }
            index += 1
            skipWhitespace()
            return index == bytes.count ? elements : nil
        }
        return nil
    }

    func saveProgress(letters: [Character], foundWords: [String], validWords: [String], score: Int, level: Int,
                      postWinMode: PostWinMode = .normal, isSurrendered: Bool = false,
                      isLevelPassed: Bool = false, showWinDialog: Bool = false, victoryRegistered: Bool = false,
                      gestureTraces: [AtlasGestureTrace] = [], pathMode: GamePathMode? = nil,
                      chapterLetterCount: Int? = nil, seedWord: String? = nil,
                      seedWordFound: Bool? = nil, tutorialMission: AtlasTutorialMission? = nil,
                      challengeBonusGranted: Bool? = nil, tutorialGoalReached: Bool? = nil,
                      tutorialIndependentWordFound: Bool? = nil, activeGameID: UUID? = nil) {
        let snapshot = GameSnapshot(letters: letters, foundWords: foundWords, validWords: validWords,
                                    score: score, level: level, postWinMode: postWinMode,
                                    isSurrendered: isSurrendered, isLevelPassed: isLevelPassed,
                                    showWinDialog: showWinDialog, victoryRegistered: victoryRegistered,
                                    gestureTraces: gestureTraces, pathMode: pathMode,
                                    chapterLetterCount: chapterLetterCount,
                                    seedWord: seedWord, seedWordFound: seedWordFound,
                                    tutorialMission: tutorialMission,
                                    challengeBonusGranted: challengeBonusGranted,
                                    tutorialGoalReached: tutorialGoalReached,
                                    tutorialIndependentWordFound: tutorialIndependentWordFound,
                                    activeGameID: activeGameID)
        saveProgress(snapshot)
    }

    func saveProgress(_ snapshot: GameSnapshot, archivedGameID: UUID? = nil,
                      campaignVictoryConfirmed: Bool = false) {
        if let archivedGameID {
            updateWonGame(snapshot, id: archivedGameID)
            return
        }
        let shouldArchive = snapshot.victoryRegistered && (snapshot.pathMode != .tutorial || campaignVictoryConfirmed)
        if shouldArchive, Self.isArchivable(snapshot), let won = Self.identifyVictory(snapshot) {
            saveWonGame(won)
            store(won)
        } else {
            store(snapshot)
        }
    }

    func migrateSavedWins(campaign: TutorialProgressManager, journey: JourneyProgressManager) {
        for mode: GamePathMode? in [nil, .freeThree] {
            guard let snapshot = loadProgress(pathMode: mode), Self.isArchivable(snapshot) else { continue }
            // The pre-snapshot version kept the actual board but had no victory flag.
            let words = Set(snapshot.foundWords).intersection(snapshot.validWords)
            let provesLegacyVictory = snapshot.isLegacy && words.filter { $0.count >= 2 }.count >= 5
                && words.contains { $0.count >= 5 }
            guard snapshot.victoryRegistered || provesLegacyVictory,
                  let won = recoveredVictory(snapshot, originalData: defaults.data(forKey: snapshotKey(for: mode))),
                  let id = won.activeGameID else { continue }
            if snapshot.activeGameID == nil || !snapshot.victoryRegistered { store(won) }
            if wonGame(id: id) == nil { saveWonGame(won) }
        }
        if let data = defaults.data(forKey: tutorialSnapshotKey) {
            migrateCampaignWin(data, isActive: true, campaign: campaign, journey: journey)
        }
        let inactive = [defaults.data(forKey: legacyTutorialArchiveKey)].compactMap { $0 }
            + (defaults.array(forKey: additionalTutorialArchivesKey) as? [Data] ?? [])
        for data in inactive.reversed() {
            migrateCampaignWin(data, isActive: false, campaign: campaign, journey: journey)
        }
    }

    private func migrateCampaignWin(_ data: Data, isActive: Bool,
                                    campaign: TutorialProgressManager, journey: JourneyProgressManager) {
        guard let snapshot = try? JSONDecoder().decode(GameSnapshot.self, from: data),
              snapshot.pathMode == .tutorial, Self.isArchivable(snapshot),
              let mission = snapshot.tutorialMission else { return }
        let credited = campaign.completedMissions.contains(mission.rawValue)
        let meetsGoal = snapshot.matchesTutorialBoard(mission)
            && mission.meetsGoal(foundWords: snapshot.foundWords, validWords: snapshot.validWords,
                                 score: snapshot.score, independentWordFound: snapshot.hasTutorialIndependentWordAfterSON)
        let provenGoal = meetsGoal && (!snapshot.isSurrendered || snapshot.victoryRegistered)
        guard (credited && snapshot.victoryRegistered) || provenGoal,
              let won = recoveredVictory(snapshot, originalData: data), let id = won.activeGameID else { return }

        if wonGame(id: id) == nil { saveWonGame(won) }
        if isActive && (snapshot.activeGameID == nil || !snapshot.victoryRegistered) { store(won) }
        if isActive && !credited && campaign.openMission == mission {
            campaign.finishLesson(mission)
            if [5, 15, 25].contains(mission.rawValue) { journey.unlockNext(after: mission.chapterLetterCount) }
        }
    }

    func saveCorrectedLayout(from snapshot: GameSnapshot, letters: [Character], archivedGameID: UUID? = nil) {
        saveProgress(snapshot.correctingLetters(letters), archivedGameID: archivedGameID)
    }

    private func store(_ snapshot: GameSnapshot) {
        let key = snapshotKey(for: snapshot.pathMode)
        do { defaults.set(try JSONEncoder().encode(snapshot), forKey: key) }
        catch { print("Ошибка сохранения прогресса: \(error)") }
    }

    func wonGame(id: UUID) -> GameSnapshot? {
        wonGames.first(where: { $0.activeGameID == id })
    }

    func updateWonGame(_ snapshot: GameSnapshot, id: UUID) {
        guard snapshot.activeGameID == id,
              wonGames.contains(where: { $0.activeGameID == id }) else { return }
        saveWonGame(snapshot)
        // The archive may still point to the current board. Keep that copy current
        // without touching an active party with a different ID.
        if loadProgress(pathMode: snapshot.pathMode)?.activeGameID == id { store(snapshot) }
    }

    private func recoveredVictory(_ snapshot: GameSnapshot, originalData: Data?) -> GameSnapshot? {
        guard snapshot.activeGameID == nil else { return Self.identifyVictory(snapshot) }
        // WS-009 derived IDs directly from the original JSON bytes.
        if let originalData, let previous = wonGame(id: Self.snapshotID(originalData)),
           let id = previous.activeGameID {
            return snapshot.recordingVictory(id: id, showWinDialog: snapshot.showWinDialog)
        }
        let placeholder = UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0))
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let normalized = snapshot.recordingVictory(id: placeholder, showWinDialog: false)
        if let reference = try? encoder.encode(normalized),
           let existing = wonGames.first(where: { entry in
               guard entry.letters == snapshot.letters, entry.score == snapshot.score,
                     entry.pathMode == snapshot.pathMode, entry.tutorialMission == snapshot.tutorialMission else { return false }
               let comparable = entry.recordingVictory(id: placeholder, showWinDialog: false)
               return (try? encoder.encode(comparable)) == reference
           }), let id = existing.activeGameID {
            return snapshot.recordingVictory(id: id, showWinDialog: snapshot.showWinDialog)
        }
        return Self.identifyVictory(snapshot)
    }

    private static func snapshotID(_ bytes: Data) -> UUID {
        UUID(uuid: Array(SHA256.hash(data: bytes)).withUnsafeBytes { $0.loadUnaligned(as: uuid_t.self) })
    }

    private static func identifyVictory(_ snapshot: GameSnapshot) -> GameSnapshot? {
        let id: UUID
        if let existing = snapshot.activeGameID {
            id = existing
        } else {
            let encoder = JSONEncoder()
            encoder.outputFormatting = .sortedKeys
            guard let bytes = try? encoder.encode(snapshot) else { return nil }
            id = snapshotID(bytes)
        }
        return snapshot.recordingVictory(id: id, showWinDialog: snapshot.showWinDialog)
    }

    private func saveWonGame(_ snapshot: GameSnapshot) {
        guard let id = snapshot.activeGameID, Self.isArchivable(snapshot), snapshot.victoryRegistered else { return }
        var updated = wonGames
        if let index = updated.firstIndex(where: { $0.activeGameID == id }) {
            updated[index] = snapshot
        } else {
            updated.append(snapshot)
        }
        guard let data = try? JSONEncoder().encode(updated) else { return }
        if case .partiallyUnreadable = wonGamesArchiveState {
            guard protectOriginalArchiveBeforeReplacement() else { return }
        } else if wonGamesArchiveState == .unreadable {
            guard protectOriginalArchiveBeforeReplacement() else { return }
        }
        defaults.set(data, forKey: wonGamesKey)
        guard defaults.data(forKey: wonGamesKey) == data else { return }
        wonGames = updated
        wonGamesArchiveState = updated.isEmpty ? .empty : .readable
    }

    private func protectOriginalArchiveBeforeReplacement() -> Bool {
        guard let original = defaults.data(forKey: wonGamesKey) else { return false }
        if let protected = defaults.data(forKey: wonGamesBackupKey) {
            return protected == original
        }
        defaults.set(original, forKey: wonGamesBackupKey)
        return defaults.data(forKey: wonGamesBackupKey) == original
    }

    private static func isArchivable(_ snapshot: GameSnapshot) -> Bool {
        guard AtlasJourney.chapterCounts.contains(snapshot.letters.count), !snapshot.validWords.isEmpty else { return false }
        switch snapshot.pathMode {
        case .tutorial: return snapshot.tutorialMission != nil && !snapshot.foundWords.isEmpty
        case .guidedFive: return false
        default: return true
        }
    }

    func loadProgress(pathMode: GamePathMode? = nil) -> GameSnapshot? {
        let key = snapshotKey(for: pathMode)
        if let data = defaults.data(forKey: key) {
            do { return try JSONDecoder().decode(GameSnapshot.self, from: data) }
            catch { print("Ошибка чтения прогресса: \(error)"); return nil }
        }
        guard pathMode == nil else { return nil }
        guard let letters = defaults.stringArray(forKey: "progress_letters"),
              let found = defaults.stringArray(forKey: "progress_foundWords"),
              let valid = defaults.stringArray(forKey: "progress_validWords") else { return nil }
        return GameSnapshot(letters: letters.compactMap(\.first), foundWords: found, validWords: valid,
                            score: defaults.integer(forKey: "progress_score"),
                            level: defaults.integer(forKey: "progress_level"), isLegacy: true)
    }

    func archiveTutorialPartyBeforeReplacing() {
        guard let data = defaults.data(forKey: tutorialSnapshotKey) else { return }
        guard let firstArchive = defaults.data(forKey: legacyTutorialArchiveKey) else {
            defaults.set(data, forKey: legacyTutorialArchiveKey)
            return
        }
        guard firstArchive != data else { return }
        var additional = defaults.array(forKey: additionalTutorialArchivesKey) as? [Data] ?? []
        guard !additional.contains(data) else { return }
        additional.append(data)
        defaults.set(additional, forKey: additionalTutorialArchivesKey)
    }

    func clearProgress() {
        for key in legacyKeys + [snapshotKey, tutorialSnapshotKey, freeThreeSnapshotKey, guidedFiveSnapshotKey] { defaults.removeObject(forKey: key) }
    }

    #if DEBUG
    func clearActiveCampaignSavesForDebug() {
        defaults.removeObject(forKey: tutorialSnapshotKey)
        defaults.removeObject(forKey: guidedFiveSnapshotKey)
    }
    #endif

    private func snapshotKey(for pathMode: GamePathMode?) -> String {
        switch pathMode {
        case .some(.tutorial): tutorialSnapshotKey
        case .some(.freeThree): freeThreeSnapshotKey
        case .some(.guidedFive): guidedFiveSnapshotKey
        default: snapshotKey
        }
    }

    func restoreGame(dictionary: DictionaryManager, generator: LetterSetGenerator) -> (GameLogic, GameViewModel)? {
        guard loadProgress() != nil else { return nil }
        let logic = GameLogic()
        let vm = GameViewModel(dictionaryManager: dictionary, generator: generator, gameLogic: logic, progressManager: self)
        return (logic, vm)
    }
}

final class JourneyProgressManager: ObservableObject {
    static let shared = JourneyProgressManager()
    private let defaults: UserDefaults
    private let key = "journey_open_chapters_v1"

    @Published private(set) var openChapters: Set<Int>

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let stored = defaults.array(forKey: key) as? [Int], stored.contains(3) {
            var contiguous: Set<Int> = [3]
            for index in 1..<AtlasJourney.chapterCounts.count {
                let count = AtlasJourney.chapterCounts[index]
                let previous = AtlasJourney.chapterCounts[index - 1]
                guard contiguous.contains(previous), stored.contains(count) else { break }
                contiguous.insert(count)
            }
            self.openChapters = contiguous
        } else {
            self.openChapters = [3]
        }
    }

    func unlockNext(after chapterCount: Int) {
        guard let index = AtlasJourney.chapterCounts.firstIndex(of: chapterCount),
              index + 1 < AtlasJourney.chapterCounts.count,
              openChapters.contains(chapterCount) else { return }
        let next = AtlasJourney.chapterCounts[index + 1]
        guard openChapters.insert(next).inserted else { return }
        defaults.set(openChapters.sorted(), forKey: key)
    }

    func nextOpenChapter(after chapterCount: Int) -> Int? {
        guard let index = AtlasJourney.chapterCounts.firstIndex(of: chapterCount),
              index + 1 < AtlasJourney.chapterCounts.count else { return nil }
        let next = AtlasJourney.chapterCounts[index + 1]
        return openChapters.contains(next) ? next : nil
    }

}

final class TutorialProgressManager: ObservableObject {
    static let shared = TutorialProgressManager()
    private let defaults: UserDefaults
    private let key = "tutorial_constellation_missions_v3_v1"
    private let previousKey = "tutorial_constellation_missions_v2_v1"
    private let legacyKey = "tutorial_completed_missions_v1"
    private let phaseKey = "tutorial_flow_phase_v1"
    private let startedKey = "tutorial_flow_started_v1"
    private let firstLaunchCheckedKey = "tutorial_first_launch_checked_v1"
    private let autoStartPendingKey = "tutorial_auto_start_pending_v1"

    @Published private(set) var completedMissions: Set<Int>
    @Published private(set) var phase: TutorialFlowPhase
    @Published private(set) var hasStarted = false

    init(defaults: UserDefaults = .standard, enablesFirstLaunchAutoStart: Bool = true) {
        self.defaults = defaults
        var storedMissions = Set(defaults.array(forKey: key) as? [Int] ?? [])
        if defaults.object(forKey: key) == nil {
            // Preserve credit for starter stages whose authored objectives still match.
            let prototype = Set(defaults.array(forKey: previousKey) as? [Int] ?? [])
            let legacy = Set(defaults.array(forKey: legacyKey) as? [Int] ?? [])
            // v2 briefly assigned different answers to slots 2 and 3. The
            // original v1 five-stage sequence is restored unchanged.
            storedMissions.formUnion(prototype.intersection([1, 4, 5]))
            storedMissions.formUnion(legacy.intersection([1, 2, 3, 4, 5]))
            if !storedMissions.isEmpty { defaults.set(storedMissions.sorted(), forKey: key) }
        }
        completedMissions = storedMissions
        let allCompleted = AtlasTutorialMission.allCases.allSatisfy { storedMissions.contains($0.rawValue) }
        let storedPhase = defaults.string(forKey: phaseKey).flatMap(TutorialFlowPhase.init(rawValue:))
        phase = allCompleted ? .complete : (storedPhase == .fiveLetterIntro ? .fiveLetterIntro : .lessons)
        let hasSavedTutorialParty = defaults.data(forKey: "tutorial_progress_snapshot_v1") != nil
        hasStarted = defaults.object(forKey: startedKey) as? Bool
            ?? (!storedMissions.isEmpty || hasSavedTutorialParty)

        if defaults.object(forKey: firstLaunchCheckedKey) == nil {
            let hasExistingPlayerData = ["progress_snapshot_v1", "tutorial_progress_snapshot_v1",
                                         "free_three_progress_snapshot_v1", "foundWords", "gameStats",
                                         "journey_open_chapters_v1", "progress_letters", "progress_foundWords",
                                         key, phaseKey, startedKey]
                .contains { defaults.object(forKey: $0) != nil }
            defaults.set(true, forKey: firstLaunchCheckedKey)
            defaults.set(enablesFirstLaunchAutoStart && !hasExistingPlayerData,
                         forKey: autoStartPendingKey)
        }
    }

    var openMission: AtlasTutorialMission? {
        AtlasTutorialMission.allCases.first { !completedMissions.contains($0.rawValue) }
    }

    var campaignCompletionCount: Int {
        AtlasTutorialMission.allCases.filter { completedMissions.contains($0.rawValue) }.count
    }

    func isFreeFlightUnlocked(letterCount: Int) -> Bool {
        guard let index = AtlasJourney.chapterCounts.firstIndex(of: letterCount) else { return false }
        let missions = AtlasJourney.campaignMissions(inChapter: index + 1)
        return missions.allSatisfy { completedMissions.contains($0.rawValue) }
    }

    var freeFlightLetterCounts: [Int] {
        AtlasJourney.chapterCounts.filter { isFreeFlightUnlocked(letterCount: $0) }
    }

    var shouldContinueTraining: Bool { hasStarted && phase != .complete }

    var hasPendingAutomaticStart: Bool { defaults.bool(forKey: autoStartPendingKey) }

    @discardableResult
    func consumeAutomaticStart() -> Bool {
        guard hasPendingAutomaticStart else { return false }
        defaults.set(false, forKey: autoStartPendingKey)
        beginTraining()
        return true
    }

    func beginTraining() {
        hasStarted = true
        defaults.set(true, forKey: startedKey)
    }

    func skipTraining() {
        hasStarted = false
        defaults.set(false, forKey: startedKey)
    }

    func finishLesson(_ mission: AtlasTutorialMission) {
        guard phase != .complete else { return }
        complete(mission)
        if phase == .complete {
            hasStarted = false
            defaults.set(false, forKey: startedKey)
        }
    }

    func finishFiveLetterIntroduction() {
        guard phase == .fiveLetterIntro else { return }
        phase = .lessons
        defaults.set(phase.rawValue, forKey: phaseKey)
        hasStarted = true
        defaults.set(true, forKey: startedKey)
    }

    func complete(_ mission: AtlasTutorialMission) {
        guard openMission == mission, completedMissions.insert(mission.rawValue).inserted else { return }
        defaults.set(completedMissions.sorted(), forKey: key)
        if AtlasTutorialMission.allCases.allSatisfy({ completedMissions.contains($0.rawValue) }) {
            phase = .complete
            defaults.set(phase.rawValue, forKey: phaseKey)
        }
    }

    #if DEBUG
    func resetCampaignForDebug() {
        completedMissions = []
        phase = .lessons
        hasStarted = false
        for key in [key, previousKey, legacyKey, phaseKey, startedKey, autoStartPendingKey] {
            defaults.removeObject(forKey: key)
        }
        defaults.set(false, forKey: startedKey)
        defaults.set(false, forKey: autoStartPendingKey)
    }
    #endif
}

#if DEBUG
enum AtlasDebugCampaignReset {
    static let launchArgument = "--atlas-reset-campaign-once"

    @discardableResult
    static func applyIfRequested(arguments: [String], defaults: UserDefaults = .standard) -> Bool {
        guard arguments.contains(launchArgument) else { return false }
        GameProgressManager(defaults: defaults).clearActiveCampaignSavesForDebug()
        TutorialProgressManager(defaults: defaults, enablesFirstLaunchAutoStart: false).resetCampaignForDebug()
        return true
    }
}
#endif

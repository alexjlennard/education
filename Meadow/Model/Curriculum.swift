import Foundation

struct Grapheme: Codable, Hashable {
    let text: String
    let sound: String
    let ipa: String
    let example: String
    let picture: String
}

struct Word: Codable, Hashable {
    let text: String
    let graphemes: [String]
    /// The name of a drawing, or empty when the word has none.
    let picture: String
}

/// A drawing placed on a 300 x 200 stage. `x` is its middle, `y` its foot.
struct Prop: Codable, Hashable {
    let art: String
    let x: Double
    let y: Double
    let size: Double
    let flip: Bool
    let turn: Double
}

struct StoryScene: Codable, Hashable {
    let background: String
    let sprites: [Prop]
}

struct Page: Codable, Hashable {
    let text: String
    let scene: StoryScene
}

struct Lesson: Codable, Hashable {
    let graphemes: [String]
    let heartWords: [String]
    let words: [Word]
    /// The animal that moves in when this lesson's plant is fully grown.
    let visitor: String
    let title: String
    let pages: [Page]

    /// The first two lessons don't have enough letters for a story yet.
    var stages: [Stage] { pages.isEmpty ? [.sounds, .words] : [.sounds, .words, .story] }
}

/// Each lesson is spread over several short visits.
enum Stage: Int, Codable, Hashable {
    case sounds = 0, words, story
}

func loadResource<T: Decodable>(_ name: String, as type: T.Type = T.self) -> T {
    guard let url = Bundle.main.url(forResource: name, withExtension: "json"),
          let data = try? Data(contentsOf: url),
          let value = try? JSONDecoder().decode(T.self, from: data)
    else { fatalError("\(name).json is missing or unreadable") }
    return value
}

/// The lesson content. Edit it in `tools/make_curriculum.py`, not here.
struct Curriculum: Codable {
    let graphemes: [Grapheme]
    let lessons: [Lesson]

    static let shared: Curriculum = loadResource("curriculum")

    func grapheme(_ text: String) -> Grapheme? {
        graphemes.first { $0.text == text }
    }

    func sound(of text: String) -> String {
        grapheme(text)?.sound ?? text
    }

    func graphemes(before lesson: Int) -> [String] {
        lessons.prefix(lesson).flatMap(\.graphemes)
    }

    func graphemes(through lesson: Int) -> [String] {
        graphemes(before: lesson + 1)
    }

    func pictureWords(through lesson: Int) -> [Word] {
        lessons.prefix(lesson + 1).flatMap(\.words).filter { !$0.picture.isEmpty }
    }

    func heartWords(through lesson: Int) -> Set<String> {
        Set(lessons.prefix(lesson + 1).flatMap(\.heartWords).map { $0.lowercased() })
    }

    /// Splits a taught word into its letter patterns: "duck" is d, u, ck.
    func split(_ word: String) -> [String] {
        let letters = Array(word.lowercased())
        let known = Set(graphemes.map(\.text))
        var result: [String] = []
        var i = 0
        while i < letters.count {
            if i + 1 < letters.count, known.contains(String(letters[i...i + 1])) {
                result.append(String(letters[i...i + 1]))
                i += 2
            } else {
                result.append(String(letters[i]))
                i += 1
            }
        }
        return result
    }
}

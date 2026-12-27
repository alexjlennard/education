import Foundation

struct Grapheme: Codable, Hashable {
    let text: String
    let sound: String
    let ipa: String
    let example: String
}

struct Word: Codable, Hashable {
    let text: String
    let graphemes: [String]
    let picture: String
}

struct Page: Codable, Hashable {
    let text: String
    let picture: String
}

struct Lesson: Codable, Hashable {
    let graphemes: [String]
    let heartWords: [String]
    let words: [Word]
    let title: String
    let pages: [Page]

    /// The first two lessons don't have enough letters for a story yet.
    var stages: [Stage] { pages.isEmpty ? [.sounds, .words] : [.sounds, .words, .story] }
}

/// Each lesson is spread over several short visits.
enum Stage: Int, Codable, Hashable {
    case sounds = 0, words, story
}

/// The lesson content. Edit it in `tools/make_curriculum.py`, not here.
struct Curriculum: Codable {
    let graphemes: [Grapheme]
    let lessons: [Lesson]

    static let shared: Curriculum = {
        guard let url = Bundle.main.url(forResource: "curriculum", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let curriculum = try? JSONDecoder().decode(Curriculum.self, from: data)
        else { fatalError("curriculum.json is missing or unreadable") }
        return curriculum
    }()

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

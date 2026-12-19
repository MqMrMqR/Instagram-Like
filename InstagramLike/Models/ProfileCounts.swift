import Foundation

enum ProfileMetric: String, CaseIterable, Identifiable {
    case posts, followers, following
    var id: Self { self }
    var title: String { rawValue.capitalized }

    static func parse(_ raw: String) -> Int? {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard text.count <= 22,
              text.range(of: #"^(?:[0-9]+|[0-9]{1,3}(?:,[0-9]{3})+)(?:\.[0-9]{1,3}[KMB]|[KMB])?$"#,
                         options: .regularExpression) != nil else { return nil }
        let scale = ["K": 1000, "M": 1000000, "B": 1000000000][String(text.suffix(1))] ?? 1
        let digits = text.dropLast(scale == 1 ? 0 : 1).replacingOccurrences(of: ",", with: "")
        guard let amount = Double(digits), amount * Double(scale) <= 1e12 else { return nil }
        return Int((amount * Double(scale)).rounded())
    }
}

// An imported total is a starting point. Only the difference from local records
// is stored, so editing, deleting and moving a post never increments it twice.
struct ProfileTotals: Codable, Equatable {
    var posts = 0
    var followers = 0
    var following = 0

    subscript(_ key: ProfileMetric) -> Int {
        get {
            switch key {
            case .posts: posts
            case .followers: followers
            case .following: following
            }
        }
        set {
            switch key {
            case .posts: posts = newValue
            case .followers: followers = newValue
            case .following: following = newValue
            }
        }
    }

    func automatic(adding offsets: Self) -> Self {
        var result = self
        for key in ProfileMetric.allCases {
            result[key] = max(0, min(1_000_000_000_000, self[key] + min(1_000_000_000_000, offsets[key])))
        }
        return result
    }
}

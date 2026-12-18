import Foundation

struct DashboardBreakdown: Codable, Equatable, Identifiable {
    var id: String
    var views = 0
    var viewers = 0
    var follows = 0
    var likes = 0
    var comments = 0
    var reposts = 0
    var shares = 0
    var saves = 0
    var interactions: Int { likes + comments + reposts + shares + saves }
    func value(_ metric: String) -> Int {
        switch metric {
        case "Likes": return likes
        case "Comments": return comments
        case "Reposts": return reposts
        case "Shares": return shares
        case "Saves": return saves
        case "Follows": return follows
        case "Viewers": return viewers
        case "Views": return views
        default: return interactions
        }
    }
}
struct DashboardDay: Codable, Equatable, Identifiable {
    var date: Date
    var views = 0
    var interactions = 0
    var follows = 0
    var unfollows = 0
    var id = UUID()
}
struct DashboardSegment: Codable, Equatable, Identifiable {
    var id = UUID()
    var name: String
    var percent: Double
    var womenShare: Double = 48.3
}
struct DashboardActivityDay: Codable, Equatable, Identifiable {
    var id: Int
    var hours: [Double] = [55, 48, 52, 61, 74, 79, 86, 79]
}
struct DashboardSettings: Codable, Equatable {
    var periodDays = 30
    var endDate = Date()
    var views = 0
    var viewers = 0
    var newFollowers = 1
    var unfollows = 15
    var interactions = 0
    var contentShared = 0
    var followerViewsPercent: Double = 65
    var followerInteractionsPercent: Double = 70
    var profileVisits = 34
    var bioLinkTaps = 0
    var businessAddressTaps = 0
    var followerCount = 0
    var followerChangePercent: Double = -0.1
    var womenPercent: Double = 48.3
    var breakdown = ["Posts", "Reels", "Stories", "Live videos"].map { DashboardBreakdown(id: $0) }
    var days: [DashboardDay] = []
    var ages = zip(["13–17", "18–24", "25–34", "35–44", "45–54", "55–64", "65+"], [0.2, 8.8, 30.2, 23.5, 20.5, 9.3, 7.5]).map { DashboardSegment(name: $0.0, percent: $0.1) }
    var countries = zip(["United States", "India", "Russia", "Brazil", "Turkey"], [18.1, 18.1, 16.9, 9.2, 3.8]).map { DashboardSegment(name: $0.0, percent: $0.1) }
    var cities = zip(["New York", "Mumbai", "São Paulo", "London", "Istanbul"], [8.2, 7.5, 6.4, 5.1, 3.8]).map { DashboardSegment(name: $0.0, percent: $0.1) }
    var activeDays = (0..<7).map { DashboardActivityDay(id: $0) }
    static let presets = ["Inactive", "Controversial", "Popular", "Loved and Growing"]
    static let periods = [7, 14, 30, 90]
    static let maximumCount = 1_000_000_000_000

    static func parseFollowers(_ raw: String?) -> Int {
        let text = (raw ?? "").uppercased().replacingOccurrences(of: ",", with: "").trimmingCharacters(in: .whitespacesAndNewlines)
        let scale: Double = text.hasSuffix("B") ? 1e9 : text.hasSuffix("M") ? 1e6 : text.hasSuffix("K") ? 1e3 : 1
        let digits = scale == 1 ? text : String(text.dropLast())
        guard let value = Double(digits), value.isFinite, value > 0 else { return 0 }
        return Int(min(Double(maximumCount), value * scale))
    }
    static func initial(followers: String?, posts: [StudioPost], now: Date = .now) -> Self {
        var value = Self()
        value.endDate = now
        value.followerCount = parseFollowers(followers)
        value.contentShared = posts.count
        return value
    }
    // Presets change only the local report. They never edit profile counts, posts, or relationships.
    static func preset(_ name: String, followers: String?, posts: [StudioPost], now: Date = .now) -> Self {
        var value = initial(followers: followers, posts: posts, now: now)
        let basis = Double(max(1, value.followerCount))
        let index = presets.firstIndex(of: name) ?? 0
        let viewRate = [0.04, 7.0, 28.0, 18.0][index]
        let growthRate = [0.0001, 0.015, 0.08, 0.16][index]
        func count(_ n: Double) -> Int { Int(min(Double(maximumCount), max(0, n.rounded()))) }
        value.views = count(basis * viewRate)
        value.viewers = count(Double(value.views) * 0.61)
        value.newFollowers = count(basis * growthRate)
        value.unfollows = count(basis * [0.004, 0.045, 0.009, 0.003][index])
        value.interactions = count(Double(value.views) * [0.008, 0.09, 0.06, 0.14][index])
        value.followerChangePercent = basis > 0 ? Double(value.newFollowers - value.unfollows) / basis * 100 : 0
        value.profileVisits = count(Double(value.viewers) * 0.12)
        value.bioLinkTaps = count(Double(value.profileVisits) * 0.08)
        value.followerViewsPercent = [88, 23, 16, 35][index]
        value.followerInteractionsPercent = [92, 30, 25, 46][index]
        value.contentShared = posts.isEmpty ? [1, 12, 24, 18][index] : posts.count
        for i in value.breakdown.indices {
            let weight = [0.24, 0.60, 0.16, 0.0][i]
            value.breakdown[i].views = count(Double(value.views) * weight)
            value.breakdown[i].viewers = count(Double(value.viewers) * weight)
            value.breakdown[i].follows = count(Double(value.newFollowers) * weight)
            let total = Double(value.interactions) * weight
            value.breakdown[i].likes = count(total * (index == 1 ? 0.32 : 0.70))
            value.breakdown[i].comments = count(total * (index == 1 ? 0.40 : 0.08))
            value.breakdown[i].reposts = count(total * 0.06)
            value.breakdown[i].shares = count(total * 0.10)
            value.breakdown[i].saves = count(total * (index == 1 ? 0.12 : 0.06))
        }
        // Integer allocation makes the graph sum to the metric card, without random changes on redraw.
        let weights = (0..<30).map { i -> Double in
            let wave = 0.7 + Double((i * 7 + 3) % 11) / 10
            return wave * (index == 3 ? 0.3 + Double(i) / 18 : 1)
        }
        func distribute(_ total: Int) -> [Int] {
            let sum = weights.reduce(0, +)
            var result = weights.map { Int(Double(total) * $0 / sum) }
            result[29] += total - result.reduce(0, +)
            return result
        }
        let v = distribute(value.views), x = distribute(value.interactions), f = distribute(value.newFollowers), u = distribute(value.unfollows)
        let calendar = Calendar.current
        value.days = (0..<30).map { i in
            DashboardDay(date: calendar.date(byAdding: .day, value: i - 29, to: now)!, views: v[i], interactions: x[i], follows: f[i], unfollows: u[i])
        }
        return value
    }
    func contentPosts(_ posts: [StudioPost], username: String, type: String = "All content", sort: String = "Latest", period: Int? = nil) -> [StudioPost] {
        let selectedPeriod = period ?? periodDays
        let cutoff = selectedPeriod == 0 ? Date.distantPast : Calendar.current.date(byAdding: .day, value: -selectedPeriod, to: endDate) ?? .distantPast
        return posts.filter { post in
            guard post.username == username, !post.placements.isDisjoint(with: ["profile", "home", "reels", "story"]) else { return false }
            if let date = post.publishedAt, selectedPeriod != 0 && (date < cutoff || date > endDate) { return false }
            if type == "Stories" { return post.placements.contains("story") }
            if type == "Reels" { return post.type == "reel" && !post.placements.contains("story") }
            if type == "Posts" { return post.type == "post" && !post.placements.contains("story") }
            return true
        }.sorted {
            func number(_ post: StudioPost) -> Int {
                switch sort {
                case "Views": return post.views ?? 0
                case "Viewers": return post.insightViewers ?? 0
                case "Follows": return post.insightFollows ?? 0
                case "Likes": return post.likes
                case "Comments": return post.comments
                case "Reposts": return post.reposts
                case "Shares": return post.shares
                case "Saves": return post.saves
                default: return 0
                }
            }
            if sort != "Latest", number($0) != number($1) { return number($0) > number($1) }
            if ($0.publishedAt ?? .distantPast) != ($1.publishedAt ?? .distantPast) { return ($0.publishedAt ?? .distantPast) > ($1.publishedAt ?? .distantPast) }
            return $0.id > $1.id
        }
    }
    var isValid: Bool {
        let counts = [views, viewers, newFollowers, unfollows, interactions, contentShared, profileVisits, bioLinkTaps, businessAddressTaps, followerCount]
            + breakdown.flatMap { [$0.views, $0.viewers, $0.follows, $0.likes, $0.comments, $0.reposts, $0.shares, $0.saves] }
            + days.flatMap { [$0.views, $0.interactions, $0.follows, $0.unfollows] }
        let segments = ages + countries + cities
        return Self.periods.contains(periodDays) && endDate.timeIntervalSince1970.isFinite
            && counts.allSatisfy { (0...Self.maximumCount).contains($0) }
            && [followerViewsPercent, followerInteractionsPercent, womenPercent].allSatisfy { $0.isFinite && (0...100).contains($0) }
            && followerChangePercent.isFinite && abs(followerChangePercent) <= 1_000_000
            && breakdown.map(\.id) == ["Posts", "Reels", "Stories", "Live videos"]
            && segments.count <= 200 && Set(segments.map(\.id)).count == segments.count
            && segments.allSatisfy { !$0.name.isEmpty && $0.percent.isFinite && (0...100).contains($0.percent) && $0.womenShare.isFinite && (0...100).contains($0.womenShare) }
            && days.count <= 366 && Set(days.map(\.id)).count == days.count && Set(days.map { Calendar.current.startOfDay(for: $0.date) }).count == days.count && days.allSatisfy { $0.date.timeIntervalSince1970.isFinite }
            && activeDays.map(\.id) == Array(0..<7) && activeDays.allSatisfy { $0.hours.count == 8 && $0.hours.allSatisfy { $0.isFinite && (0...100).contains($0) } }
    }
}

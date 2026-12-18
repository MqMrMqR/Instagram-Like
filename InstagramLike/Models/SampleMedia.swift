import SwiftUI

// Only user-supplied files are bundled here. Stable mixing avoids changing content on redraw.
enum SampleMedia {
    static let photoNames = (1...7).map { String(format: "DemoPhoto%02d", $0) }
    static let clipNames = ["PreviewClip01", "PreviewClip02"]
    static func photo(_ index: Int) -> MediaContent { .imageAsset(photoNames[wrapped(index, count: photoNames.count)]) }
    static func reel(_ index: Int) -> MediaContent {
        let name = clipNames[wrapped(index, count: clipNames.count)]
        guard let url = Bundle.main.url(forResource: name, withExtension: "mp4", subdirectory: "Media") else { return .placeholder("Video unavailable") }
        return .localVideo(url)
    }
    static func mixed(_ index: Int, seed: Int = 0) -> MediaContent {
        let slot = wrapped(index * 5 + seed, count: 9)
        return slot < 7 ? photo(slot) : reel(slot - 7)
    }
    static func story(username: String, page: Int) -> MediaContent {
        mixed(page, seed: username.unicodeScalars.reduce(0) { ($0 + Int($1.value)) % 997 })
    }
    static func poster(for url: URL) -> String { url.deletingPathExtension().lastPathComponent + "Poster" }
    static func duration(of content: MediaContent) -> Double {
        if case .localVideo(let url) = content { return url.lastPathComponent == "PreviewClip01.mp4" ? 11.6 : 12 }
        return 8
    }
    private static func wrapped(_ index: Int, count: Int) -> Int { ((index % count) + count) % count }
}

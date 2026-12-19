import Foundation
import Vision
import ImageIO
import UniformTypeIdentifiers

struct ProfileSnapshot {
    var username: String?
    var name: String?
    var bio: String?
    var website: String?
    var posts: Int?
    var followers: Int?
    var following: Int?
    var picture: Data?

    #if os(iOS)
    @MainActor func fill(_ profile: inout PublicProfile, local: ProfileTotals) {
        if let username { profile.username = username }
        if let name { profile.name = name }
        else if profile.name.isEmpty { profile.name = profile.username }
        if let bio { profile.bio = bio }
        if let website { profile.website = website }
        var offsets = profile.countOffsets ?? ProfileTotals()
        for (key, value) in [(ProfileMetric.posts, posts), (.followers, followers), (.following, following)] {
            guard let value, (0...1_000_000_000_000).contains(value) else { continue }
            offsets[key] = value - local[key]
        }
        profile.countOffsets = offsets
    }
    #endif

    enum ImportError: LocalizedError {
        case image, file, missing, tooLarge
        var errorDescription: String? {
            switch self {
            case .image: return "Choose an uncropped, upright profile screenshot showing the English posts, followers and following labels."
            case .file: return "Select personal_information.json or the unzipped folder of a JSON export."
            case .missing: return "No profile fields found. Try a profile screenshot instead."
            case .tooLarge: return "This file is too large. Try a smaller export or a screenshot."
            }
        }
    }

    static func fromJSON(_ data: Data) throws -> Self {
        guard data.count <= 8_000_000 else { throw ImportError.tooLarge }
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String:Any] else { throw ImportError.file }
        let entry = (root["profile_user"] as? [[String:Any]])?.first ?? root
        let map = entry["string_map_data"] as? [String:Any] ?? entry
        func read(_ fields: String...) -> String? {
            for field in fields {
                guard let item = map[field] else { continue }
                let value = (item as? [String:Any])?["value"] ?? item
                if let text = value as? String, !text.isEmpty { return String(text.prefix(2200)) }
                if let n = value as? Int { return String(n) }
            }
            return nil
        }
        let user = read("Username","username")?.lowercased()
        guard user != nil || read("Name","name","Full name","Full Name","full_name","Bio","biography") != nil else { throw ImportError.missing }
        return Self(username: user, name: read("Name","Full name","Full Name","full_name","name"),
                    bio: read("Bio","Biography","biography","bio"), website: read("Website","website","External URL"),
                    posts: read("media_count","Posts","posts").flatMap(ProfileMetric.parse),
                    followers: read("followers_count","Followers","followers").flatMap(ProfileMetric.parse),
                    following: read("follows_count","Following","following").flatMap(ProfileMetric.parse))
    }

    static func fromFiles(_ folder: URL) throws -> Self {
        let access = folder.startAccessingSecurityScopedResource()
        defer { if access { folder.stopAccessingSecurityScopedResource() } }
        func read(_ url: URL, max: Int) throws -> Data {
            let attributes = try url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey, .isSymbolicLinkKey])
            guard attributes.isRegularFile == true, attributes.isSymbolicLink != true else { throw ImportError.file }
            guard (attributes.fileSize ?? Int.max) <= max else { throw ImportError.tooLarge }
            return try Data(contentsOf: url, options: .mappedIfSafe)
        }
        if folder.pathExtension.lowercased() == "json" {
            return try fromJSON(read(folder, max: 8_000_000))
        }
        let keys: [URLResourceKey] = [.isSymbolicLinkKey, .isDirectoryKey]
        guard let files = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles, .skipsPackageDescendants]) else { throw ImportError.file }
        var json: URL?, avatars: [URL] = [], lists: [URL] = []
        for case let url as URL in files {
            try Task.checkCancellation()
            let info = try url.resourceValues(forKeys: Set(keys))
            guard info.isSymbolicLink != true, files.level <= 8 else { files.skipDescendants(); continue }
            let key = url.lastPathComponent.lowercased()
            if info.isDirectory == true {
                if ["messages","chats","stories","ads_information","comments","likes"].contains(key) { files.skipDescendants() }
                continue
            }
            if key == "personal_information.json" {
                guard json == nil else { throw ImportError.file }
                json = url
            } else if key.range(of: #"^(followers|following|posts)(_[0-9]+)?\.json$"#, options: .regularExpression) != nil {
                lists.append(url)
            } else if ["profile","profile_photos","profile_pictures"].contains(url.deletingLastPathComponent().lastPathComponent.lowercased()),
                      ["jpeg","jpg","png","heic"].contains(url.pathExtension.lowercased()) {
                avatars.append(url)
            }
        }
        guard let json else { throw ImportError.file }
        var value = try fromJSON(read(json, max: 8_000_000))
        var counts: [String:Int] = [:]
        var failed = Set<String>()
        for url in lists {
            let key = String(url.deletingPathExtension().lastPathComponent.lowercased().prefix { $0 != "_" })
            guard let data = try? read(url, max: 32_000_000),
                  let record = try? JSONSerialization.jsonObject(with: data),
                  let items = (record as? [Any]) ?? ((record as? [String:Any])?["relationships_" + key] as? [Any]) else {
                failed.insert(key); continue
            }
            counts[key, default: 0] += items.count
        }
        for key in failed { counts[key] = nil }
        value.posts = value.posts ?? counts["posts"]
        value.followers = value.followers ?? counts["followers"]
        value.following = value.following ?? counts["following"]
        if let photo = avatars.max(by: { $0.lastPathComponent < $1.lastPathComponent }),
           let image = try? read(photo, max: 16_000_000) { value.picture = jpeg(image) }
        return value
    }

    private static func thumbnail(_ data: Data, maxSize: Int) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxSize
        ] as CFDictionary)
    }

    static func jpeg(_ data: Data) -> Data? {
        thumbnail(data, maxSize: 1024).flatMap(encode)
    }

    private static func encode(_ image: CGImage) -> Data? {
        let data = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(dest, image, nil)
        return CGImageDestinationFinalize(dest) ? data as Data : nil
    }

    private struct Line {
        var text: String
        var rect: CGRect
        var y: CGFloat { 1 - rect.midY }
        var x: CGFloat { rect.minX }
    }

    private static func hasNotificationDot(_ image: CGImage, in box: CGRect) -> Bool {
        let w = CGFloat(image.width), h = CGFloat(image.height)
        let area = CGRect(x: box.maxX * w - w * 0.03, y: (1 - box.maxY) * h, width: w * 0.035, height: box.height * h)
        guard let sample = image.cropping(to: area.integral) else { return false }
        var pixels = [UInt8](repeating: 0, count: 8 * 8 * 4)
        return pixels.withUnsafeMutableBytes { bytes in
            guard let output = CGContext(data: bytes.baseAddress, width: 8, height: 8, bitsPerComponent: 8,
                                         bytesPerRow: 32, space: CGColorSpaceCreateDeviceRGB(),
                                         bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            output.draw(sample, in: CGRect(x: 0, y: 0, width: 8, height: 8))
            return stride(from: 0, to: bytes.count, by: 4).filter { i in
                bytes[i] > 180 && bytes[i+1] < 95 && bytes[i+2] < 110
            }.count >= 3
        }
    }

    static func screenshot(_ data: Data) throws -> Self {
        guard data.count < 32_000_000, let image = thumbnail(data, maxSize: 2800), image.height > image.width else { throw ImportError.image }
        let request = VNRecognizeTextRequest()
        request.usesLanguageCorrection = false
        request.recognitionLevel = .accurate
        request.recognitionLanguages = ["en-US"]
        try VNImageRequestHandler(cgImage: image).perform([request])
        let lines = (request.results ?? []).compactMap { result -> Line? in
            guard result.boundingBox.midY > 0.42, let text = result.topCandidates(1).first?.string else { return nil }
            return Line(text: text, rect: result.boundingBox)
        }.sorted { $0.y < $1.y }
        guard let anchor = lines.first(where: { $0.text.lowercased() == "followers" && $0.y < 0.38 }),
              lines.contains(where: { abs($0.y - anchor.y) < 0.018 && $0.text.lowercased() == "following" }) else { throw ImportError.image }
        let row = anchor.y
        func number(_ start: CGFloat, _ end: CGFloat) -> Int? {
            let choices = lines.filter { $0.x >= start && $0.x < end && row - $0.y > 0.008 && row - $0.y < 0.049 }
            return choices.reversed().compactMap { ProfileMetric.parse($0.text) }.first
        }
        let details = lines.filter { $0.x > 0.23 && $0.x < 0.52 && row - $0.y > 0.035 && row - $0.y < 0.117 }
        let header = lines.first { $0.x > 0.22 && $0.rect.midX < 0.7 && $0.y > 0.05 && $0.y < row - 0.09 && $0.text.count > 1 }
        let user = (details.count >= 2 ? details.last : header)?.text.split(separator: " ").first.map { $0.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "@")) }
        var name = details.first?.text
        if let text = name, text.hasSuffix(" v") { name = String(text.dropLast(2)) }
        // Vision sometimes joins the chevron and red notification dot to the display name.
        if let text = name, text.hasSuffix("vo"), header == nil, let box = details.first?.rect,
           hasNotificationDot(image, in: box) { name = String(text.dropLast(2)) }
        var bio = [String]()
        var lastY = row
        for line in lines where line.y > row + 0.012 {
            guard line.y - lastY < (bio.isEmpty ? 0.058 : 0.029), line.x < 0.09,
                  !line.text.contains(" and 1 more"), !line.text.hasSuffix(" more"),
                  !["Follow","Message","Edit profile","Following","Your dashboard","Share profile"].contains(line.text),
                  line.rect.height > 0.011, bio.count < 6 else { break }
            bio.append(line.text); lastY = line.y
        }
        let width = CGFloat(image.width), height = CGFloat(image.height)
        let avatar = CGRect(x: width * 0.037, y: height * (row - 0.038) - width * 0.10, width: width * 0.20, height: width * 0.20)
        let result = Self(username: user, name: name, bio: bio.isEmpty ? nil : bio.joined(separator: "\n"),
                          posts: number(0.20,0.45), followers: number(0.45,0.70), following: number(0.70,1),
                          picture: image.cropping(to: avatar.integral).flatMap(encode))
        guard result.followers != nil || result.following != nil || result.posts != nil else { throw ImportError.image }
        return result
    }
}

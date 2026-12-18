import Foundation

// Parse only the JSON selected in Files. No account credentials are needed.
@MainActor enum ConnectionsFileImport {
    static func handles(_ data: Data, limit: Int = 50) throws -> [String] {
        guard data.count <= 32_000_000 else { throw ConnectionsImportError.invalid("Choose a connections JSON file smaller than 32 MB.") }
        let object = try JSONSerialization.jsonObject(with: data)
        var entries: [Any]
        if let list = object as? [Any] { entries = list }
        else if let dictionary = object as? [String: Any], let list = dictionary["relationships_following"] as? [Any] { entries = list }
        else { throw ConnectionsImportError.invalid("Choose followers_1.json or following.json from your Instagram data download.") }
        var names: [String] = [], seen = Set<String>()
        for case let entry as [String: Any] in entries {
            let strings = entry["string_list_data"] as? [[String: Any]] ?? []
            let raw = strings.compactMap { $0["value"] as? String }.first ?? (entry["title"] as? String ?? "")
            let username = AccountStore.normalized(raw)
            if AccountStore.isPublicHandle(username), seen.insert(username).inserted { names.append(username); if names.count >= max(1, limit) { break } }
        }
        guard !names.isEmpty else { throw ConnectionsImportError.invalid("No follower or following usernames were found in this JSON file.") }
        return names
    }
}
enum ConnectionsImportError: LocalizedError {
    case invalid(String)

    var errorDescription: String? {
        switch self {
        case .invalid(let message): return message
        }
    }
}

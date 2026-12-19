import Foundation
import AuthenticationServices
import CryptoKit
import UIKit
import Combine

// The optional bridge exchanges Meta's code and returns only the approved
// profile fields. No Meta tokens or account identifiers enter local backups.
struct InstagramBridgeConfig: Codable {
    let app_id: String
    let redirect_uri: String
    let scope: String
}
struct InstagramConnectedProfile: Codable {
    let username: String
    var name: String?
    var profile_picture_url: URL?
    var biography: String?
    var website: String?
    var followers_count: Int?
    var follows_count: Int?
    var media_count: Int?
}

enum InstagramBridgeError: LocalizedError {
    case invalid(String)
    var errorDescription: String? {
        switch self {
        case .invalid(let message): return message
        }
    }
}
enum InstagramBridgeProtocol {
    static let callbackScheme = "instagramlike"
    static func baseURL(_ raw: String) -> URL? {
        guard let url = URL(string: raw.trimmingCharacters(in: .whitespacesAndNewlines)), url.scheme == "https",
              let host = url.host, host.contains("."), url.user == nil, url.password == nil,
              url.query == nil, url.fragment == nil, url.path.isEmpty || url.path == "/" else { return nil }
        var components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        components?.path = ""
        return components?.url
    }
    static func challenge(_ verifier: String) -> String {
        Data(SHA256.hash(data: Data(verifier.utf8))).base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
    }
    static func validateAuthorization(_ url: URL, config: InstagramBridgeConfig) -> Bool {
        guard url.scheme == "https", url.host == "www.instagram.com", url.path == "/oauth/authorize", url.user == nil, url.password == nil,
              (url.port == nil || url.port == 443), url.fragment == nil,
              let values = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems else { return false }
        guard Set(values.map(\.name)).count == values.count,
              Set(values.map(\.name)).isSubset(of: ["client_id", "redirect_uri", "response_type", "scope", "state", "force_reauth"]) else { return false }
        func value(_ key: String) -> String? { let matches = values.filter { $0.name == key }; return matches.count == 1 ? matches[0].value : nil }
        return value("client_id") == config.app_id && value("redirect_uri") == config.redirect_uri
            && value("response_type") == "code" && value("scope") == "instagram_business_basic" && !(value("state") ?? "").isEmpty
    }
    static func ticket(_ url: URL, state: String) throws -> String {
        // A browser can retain Meta's harmless fragment across the HTTPS → app
        // redirect, and may normalize an empty callback path to a single slash.
        // Credentials still come exclusively from query items; state and the
        // server's single-use S256-bound ticket remain mandatory.
        let validPath = url.path.isEmpty || url.path == "/"
        let validFragment = url.fragment == nil || ["", "_", "_=_"].contains(url.fragment!)
        guard url.scheme == callbackScheme, url.host == "instagram-auth", validPath, validFragment, url.user == nil, url.password == nil, url.port == nil,
              let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems else { throw InstagramBridgeError.invalid("Unexpected sign-in callback.") }
        guard Set(items.map(\.name)).count == items.count else { throw InstagramBridgeError.invalid("Repeated sign-in callback parameters.") }
        func value(_ key: String) -> String? { let matches = items.filter { $0.name == key }; return matches.count == 1 ? matches[0].value : nil }
        guard value("state") == state else { throw InstagramBridgeError.invalid("Sign-in state did not match. Please reconnect.") }
        if let error = value("error") {
            let message = error == "exchange_failed" ? "The service could not exchange Instagram authorization. Check its Meta app credentials, exact redirect URL, and tester access." : "Instagram sign-in was cancelled or declined. You can try again."
            throw InstagramBridgeError.invalid(message)
        }
        guard let ticket = value("ticket"), ticket.count >= 32, ticket.count <= 200 else { throw InstagramBridgeError.invalid("Sign-in did not return a valid exchange ticket.") }
        return ticket
    }
}

private final class NoRedirect: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

@MainActor final class InstagramLogin: NSObject, ObservableObject, ASWebAuthenticationPresentationContextProviding {
    private var authentication: ASWebAuthenticationSession?
    private struct Authorization: Decodable { let authorization_url: URL }
    func cancel() { authentication?.cancel() }

    func readProfile(origin: String) async throws -> ProfileSnapshot {
        guard let base = InstagramBridgeProtocol.baseURL(origin) else {
            throw InstagramBridgeError.invalid("Enter the HTTPS origin of your own profile bridge.")
        }
        let config: InstagramBridgeConfig = try await call(base, "config")
        guard config.redirect_uri == base.appendingPathComponent("oauth/callback").absoluteString,
              config.scope == "instagram_business_basic", !config.app_id.isEmpty else {
            throw InstagramBridgeError.invalid("Check the bridge callback and basic profile permission.")
        }
        defer { authentication = nil }
        let verifier = UUID().uuidString + UUID().uuidString
        let state = UUID().uuidString
        let result: Authorization = try await call(base, "authorize", ["challenge": InstagramBridgeProtocol.challenge(verifier), "state": state])
        let signInURL = result.authorization_url
        guard InstagramBridgeProtocol.validateAuthorization(signInURL, config: config) else {
            throw InstagramBridgeError.invalid("Expected an official Instagram permission screen.")
        }
        try Task.checkCancellation()
        let callback: URL = try await withCheckedThrowingContinuation { continuation in
            let session = ASWebAuthenticationSession(url: signInURL, callbackURLScheme: InstagramBridgeProtocol.callbackScheme) { url, error in
                if let url { continuation.resume(returning: url) }
                else { continuation.resume(throwing: error ?? InstagramBridgeError.invalid("Sign-in was cancelled.")) }
            }
            session.prefersEphemeralWebBrowserSession = true
            session.presentationContextProvider = self
            authentication = session
            if !session.start() { authentication = nil; continuation.resume(throwing: InstagramBridgeError.invalid("The Instagram sign-in window could not open.")) }
        }
        let ticket = try InstagramBridgeProtocol.ticket(callback, state: state)
        let resultProfile: InstagramConnectedProfile = try await call(base, "token", ["ticket": ticket, "verifier": verifier])
        guard AccountStore.isPublicHandle(resultProfile.username) else { throw InstagramBridgeError.invalid("Missing Instagram username.") }
        var snapshot = ProfileSnapshot(username: resultProfile.username, name: resultProfile.name, bio: resultProfile.biography, website: resultProfile.website,
                                       posts: resultProfile.media_count, followers: resultProfile.followers_count, following: resultProfile.follows_count)
        if let url = resultProfile.profile_picture_url, url.scheme == "https",
           let host = url.host?.lowercased(), host.hasSuffix(".cdninstagram.com") || host.hasSuffix(".fbcdn.net"),
           url.user == nil, url.password == nil, url.port == nil || url.port == 443,
           let data = try? await request(URLRequest(url: url), limit: 5_000_000) {
            snapshot.picture = ProfileSnapshot.jpeg(data)
        }
        return snapshot
    }

    private func call<T: Decodable>(_ base: URL, _ endpoint: String, _ body: [String:String]? = nil) async throws -> T {
        var request = URLRequest(url: base.appendingPathComponent("v1/instagram/" + endpoint), timeoutInterval: 45)
        if let body {
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONEncoder().encode(body)
        }
        let data = try await self.request(request, limit: 256_000)
        return try JSONDecoder().decode(T.self, from: data)
    }

    private nonisolated func request(_ request: URLRequest, limit: Int) async throws -> Data {
        let config = URLSessionConfiguration.ephemeral
        config.httpShouldSetCookies = false
        config.urlCredentialStorage = nil
        let session = URLSession(configuration: config, delegate: NoRedirect(), delegateQueue: nil)
        defer { session.invalidateAndCancel() }
        let (bytes, response) = try await session.bytes(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200, response.expectedContentLength <= limit else {
            throw InstagramBridgeError.invalid("Could not read the profile. Check your bridge address and Meta configuration.")
        }
        var data = Data()
        for try await byte in bytes {
            guard data.count < limit else { throw InstagramBridgeError.invalid("Profile response too large.") }
            data.append(byte)
        }
        return data
    }

    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows).first { $0.isKeyWindow } ?? ASPresentationAnchor()
    }
}

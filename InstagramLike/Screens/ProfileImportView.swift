import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

struct ProfileImportView: View {
    let apply: (ProfileSnapshot) -> Void
    @Environment(\.dismiss) private var dismiss
    @StateObject private var login = InstagramLogin()
    @State private var origin = ""
    @State private var image: PhotosPickerItem?
    @State private var picking = false
    @State private var folder = false
    @State private var busy = false
    @State private var problem: String?
    @State private var snapshot: ProfileSnapshot?
    @State private var job: Task<Void, Never>?

    var body: some View {
        NavigationStack {
            Form {
                if let snapshot {
                    Section {
                        if let photo = snapshot.picture, let picture = UIImage(data: photo) {
                            Image(uiImage: picture).resizable().scaledToFill().frame(width: 86, height: 86).clipShape(Circle())
                                .frame(maxWidth: .infinity)
                        }
                        LabeledContent("Username", value: snapshot.username ?? "—")
                        LabeledContent("Name", value: snapshot.name ?? "—")
                        LabeledContent("Bio", value: snapshot.bio ?? "—")
                        LabeledContent("Posts", value: snapshot.posts.map(String.init) ?? "—")
                        LabeledContent("Followers", value: snapshot.followers.map(String.init) ?? "—")
                        LabeledContent("Following", value: snapshot.following.map(String.init) ?? "—")
                        Button("Use these details") { apply(snapshot); dismiss() }
                        Button("Try another source") { self.snapshot = nil; image = nil }
                    } header: { Text("Review profile") } footer: {
                        Text("You can correct any fields before saving. Imported counts set a starting value. Existing overrides stay fixed. Export totals depend on the date range and files included.")
                    }
                } else if busy {
                    Section { ProgressView("Reading profile…") }
                } else {
                    Section {
                        PhotosPicker(selection: $image, matching: .images) {
                            Label("Read a profile screenshot", systemImage: "text.viewfinder")
                        }
                    } header: { Text("No login needed") } footer: {
                        Text("Select a full screen, English Instagram profile with the three counts visible. Recognition happens on this device. Check the text and avatar crop before saving.")
                    }
                    Section {
                        Button("Choose export folder", systemImage: "folder") { folder = true; picking = true }
                        Button("Choose profile JSON", systemImage: "doc.text") { folder = false; picking = true }
                    } header: { Text("Personal account") } footer: {
                        Text("In Instagram, open Accounts Center → Your information and permissions → Export your information. Choose JSON, all time, and include profile information, followers, following and posts. Unzip the export in Files and select its folder here. You can also select personal_information.json for profile fields only.")
                    }
                    Section {
                        DisclosureGroup("Connect a professional account") {
                            Text("For a Creator or Business account, configure the included profile bridge with your own Meta app, Instagram Login and HTTPS callback at /oauth/callback. See the project README for setup.")
                                .font(.footnote)
                            TextField("Your HTTPS bridge origin", text: $origin)
                                .keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                            Text("Use only a server you control. The server receives authorization to read your profile. Sign in on Instagram’s permission page. This app receives a one-time profile snapshot and stores no login token.")
                                .font(.footnote).foregroundStyle(.secondary)
                            Button("Continue with Instagram") {
                                run { try await login.readProfile(origin: origin) }
                            }.disabled(InstagramBridgeProtocol.baseURL(origin) == nil)
                        }
                    } header: { Text("Optional login") } footer: {
                        Text("The official API does not offer a personal profile lookup by username alone. Personal accounts can use either local option above.")
                    }
                }
            }.navigationTitle("Import profile").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
                .fileImporter(isPresented: $picking, allowedContentTypes: folder ? [.folder] : [.json]) { result in
                    run {
                        let url = try result.get()
                        return try await Task.detached(priority: .userInitiated) { try ProfileSnapshot.fromFiles(url) }.value
                    }
                }
                .onChange(of: image) { _, item in
                    guard let item else { return }
                    run {
                        guard let data = try await item.loadTransferable(type: Data.self) else { throw ProfileSnapshot.ImportError.image }
                        return try await Task.detached(priority: .userInitiated) { try ProfileSnapshot.screenshot(data) }.value
                    }
                }
                .alert("Could not import", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {
                    Button("OK", role: .cancel) { problem = nil }
                } message: { Text(problem ?? "") }
                .onDisappear { job?.cancel(); login.cancel() }
        }.preferredColorScheme(.dark)
    }

    private func run(_ action: @escaping @MainActor () async throws -> ProfileSnapshot) {
        guard !busy else { return }
        busy = true
        job = Task { @MainActor in
            defer { busy = false }
            do {
                let result = try await action()
                try Task.checkCancellation()
                snapshot = result
            } catch {
                image = nil
                if !Task.isCancelled { problem = error.localizedDescription }
            }
        }
    }
}

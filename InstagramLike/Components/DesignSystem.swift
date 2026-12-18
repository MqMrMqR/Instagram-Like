import SwiftUI

enum Palette {
    static let notification = Color(red: 1, green: 0.015, blue: 0.16)
    static let linkBlue = Color(red: 0.55, green: 0.66, blue: 1)
    static let actionBlue = Color(red: 0.29, green: 0.36, blue: 1)
    static let closeFriends = Color(red: 0, green: 0.82, blue: 0.08)
    static let verifiedBlue = Color(red: 0, green: 0.62, blue: 1)
    static let chatBackground = Color(red: 0.102, green: 0.113, blue: 0.132)
    static let commentsBackground = Color(red: 0.095, green: 0.105, blue: 0.115)
    static let outgoing = Color(red: 0.49, green: 0.19, blue: 0.97)
    static let background = Color(red: 0.051, green: 0.063, blue: 0.078)
    static let surface = Color(red: 0.173, green: 0.184, blue: 0.212)
    static let field = Color(red: 0.145, green: 0.157, blue: 0.176)
    static let muted = Color(red: 0.618, green: 0.647, blue: 0.687)
    static let story = LinearGradient(stops: [
        .init(color: Color(red: 1, green: 0.86, blue: 0), location: 0.12),
        .init(color: Color(red: 1, green: 0.53, blue: 0), location: 0.32),
        .init(color: Color(red: 1, green: 0, blue: 0.21), location: 0.57),
        .init(color: Color(red: 1, green: 0, blue: 0.69), location: 0.79),
        .init(color: Color(red: 0.59, green: 0.05, blue: 0.98), location: 1)
    ], startPoint: .bottomLeading, endPoint: .topTrailing)
}
struct IconButton: View {
    let symbol: String
    let label: String
    var action: () -> Void = {}
    var body: some View {
        Button(action: action) { InstagramIcon(symbol: symbol, size: 24).frame(minWidth: 40, minHeight: 44) }
            .buttonStyle(.plain).accessibilityLabel(label)
    }
}
struct AvatarView: View {
    var size: CGFloat = 34
    var body: some View {
        Image("DefaultAvatar").resizable().scaledToFill()
            .frame(width: size, height: size).clipShape(Circle())
    }
}
struct DemoSheet: View {
    let title: String
    let message: String
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            VStack(spacing: 18) {
                Image(systemName: "sparkles").font(.largeTitle)
                Text(message).multilineTextAlignment(.center).foregroundStyle(.secondary)
            }.padding(30).frame(maxWidth: .infinity, maxHeight: .infinity).background(Palette.background)
                .navigationTitle(title).navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }.preferredColorScheme(.dark).presentationDetents([.medium, .large])
    }
}


struct AccountAvatar: View {
    var profile: PublicProfile?
    var size: CGFloat = 34
    var body: some View {
        Group {
            if let asset = profile?.localAvatar, asset.hasPrefix("studio:") {
                MediaThumbnail(content: PreviewStudio.shared.content(String(asset.dropFirst(7))))
            } else { fallback }
        }.frame(width: size, height: size).clipShape(Circle())
    }
    @ViewBuilder private var fallback: some View {
        if let asset = profile?.localAvatar { Image(asset).resizable().scaledToFill() }
        else { AvatarView(size: size) }
    }
}
// Defer switching until the sheet finishes its own dismissal. This keeps the
// outgoing profile stable during the sheet animation and the inbox change atomic.
extension View {
    func accountSwitcher(isPresented: Binding<Bool>) -> some View {
        modifier(AccountSwitchPresentation(show: isPresented))
    }
}
private struct AccountSwitchPresentation: ViewModifier {
    @Binding var show: Bool
    @EnvironmentObject private var accounts: AccountStore
    @State private var next: PublicProfile?
    func body(content: Content) -> some View {
        content.sheet(isPresented: $show, onDismiss: {
            guard let account = next else { return }
            next = nil
            if accounts.current.username != account.username, let latest = accounts.profile(for: account.username) {
                accounts.select(latest)
            }
        }) {
            AccountPicker { next = $0; show = false }
        }
    }
}
struct AccountPicker: View {
    @EnvironmentObject private var accounts: AccountStore
    @EnvironmentObject private var social: PreviewSocialStore
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var studio = PreviewStudio.shared
    @State private var manage = false
    @State private var newAccount = false
    @State private var other: String?
    let select: (PublicProfile) -> Void
    private let border = Color.white.opacity(0.18)
    private var linked: StudioProfileBubble? {
        studio.profileBubbles(accounts.current.username, includeDefaults: true)
            .first { $0.kind == "username" && !$0.target.isEmpty }
    }
    private var height: CGFloat {
        77 + CGFloat(min(10, accounts.profiles.count) + 1) * 64 + (linked == nil ? 0 : 115)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("Instagram")
                    Spacer()
                    Button { manage = true } label: {
                        Image(systemName: "gearshape").font(.system(size: 16, weight: .medium))
                            .frame(width: 44, height: 40).contentShape(Rectangle())
                    }.padding(.trailing, -14).accessibilityLabel("Manage saved accounts")
                }.font(.system(size: 13, weight: .semibold)).foregroundStyle(.secondary)
                LazyVStack(spacing: 0) {
                    ForEach(accounts.profiles) { entry in
                        let account = accounts.profile(for: entry.username) ?? entry
                        Button { select(account) } label: { accountRow(account) }
                            .buttonStyle(InboxRowPressStyle())
                            .accessibilityAddTraits(account.id == accounts.current.id ? [.isSelected] : [])
                        Rectangle().fill(border).frame(height: 0.5)
                    }
                    Button { newAccount = true } label: {
                        HStack(spacing: 12) {
                            InstagramIcon(symbol: "plus", size: 21)
                                .frame(width: 40, height: 40).background(Palette.background, in: Circle())
                            Text("Add Instagram")
                            Spacer()
                        }.font(.system(size: 15, weight: .medium)).frame(height: 63.5)
                            .padding(.horizontal, 16).contentShape(Rectangle())
                    }.buttonStyle(InboxRowPressStyle()).accessibilityHint("Create another local preview account")
                        .disabled(!studio.state.enabled)
                }
                .clipShape(RoundedRectangle(cornerRadius: 17))
                .overlay(RoundedRectangle(cornerRadius: 17).strokeBorder(border))
                if let linked {
                    let handle = AccountStore.normalized(linked.target)
                    Text("Other profile").font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.secondary).padding(.top, 17).padding(.bottom, 13)
                    Button { other = handle } label: {
                        HStack(spacing: 12) {
                            AccountAvatar(profile: accounts.profile(for: handle), size: 40)
                                .overlay(alignment: .bottomTrailing) {
                                    InstagramIcon(symbol: "profile.threads", size: 15)
                                        .frame(width: 19, height: 19).background(Palette.background, in: Circle())
                                }
                            Text(handle).font(.system(size: 15, weight: .medium))
                            Spacer()
                        }.padding(.horizontal, 16).frame(height: 64).contentShape(Rectangle())
                    }.buttonStyle(InboxRowPressStyle())
                        .overlay(RoundedRectangle(cornerRadius: 17).strokeBorder(border))
                }
            }.padding(.horizontal, 16).padding(.top, 10).padding(.bottom, 14)
        }
        .foregroundStyle(.white).preferredColorScheme(.dark).scrollIndicators(.hidden)
        .presentationBackground(Color(white: 0.125)).presentationCornerRadius(27)
        .presentationDetents([.height(height), .large]).presentationDragIndicator(.visible)
        .sheet(isPresented: $manage) { AccountManagement() }
        .sheet(isPresented: $newAccount) {
            NavigationStack {
                StudioAccountEditor(profile: nil, isOwn: true, activateOnSave: true)
                    .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { newAccount = false } } }
            }
        }
        .onChange(of: accounts.selectedUsername) { _, _ in dismiss() }
        .fullScreenCover(isPresented: Binding(get: { other != nil }, set: { if !$0 { other = nil } })) {
            if let other { LocalProfileHost(username: other) }
        }
    }

    private func accountRow(_ profile: PublicProfile) -> some View {
        let selected = profile.username == accounts.current.username
        let count = social.unreadChatCount(for: profile.username)
        let notifications = selected ? 0 : studio.unreadActivityCount(for: profile.username)
        return HStack(spacing: 12) {
            AccountAvatar(profile: profile, size: 40)
            VStack(alignment: .leading, spacing: 3) {
                Text(profile.username).font(.system(size: 15, weight: .medium)).lineLimit(1)
                if !selected && count + notifications > 0 {
                    HStack(spacing: 6) {
                        Circle().fill(Color(red: 1, green: 0.38, blue: 0.44)).frame(width: 5, height: 5)
                        Text(summary(chats: count, alerts: notifications)).foregroundStyle(.secondary)
                    }.font(.system(size: 13))
                }
            }
            Spacer(minLength: 4)
            if selected {
                Image(systemName: "checkmark.circle.fill").font(.system(size: 21)).foregroundStyle(.blue)
            }
        }.padding(.horizontal, 16).frame(height: 63.5).contentShape(Rectangle())
    }

    private func summary(chats: Int, alerts: Int) -> String {
        if chats == 0 { return alerts == 1 ? "1 notification" : "\(alerts) notifications" }
        let label = chats == 1 ? "1 chat" : "\(chats) chats"
        return alerts == 0 ? label : label + " and \(alerts) more"
    }
}

private struct AccountManagement: View {
    @EnvironmentObject private var accounts: AccountStore
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            Form {
                Section("Saved accounts") {
                    ForEach(accounts.profiles.map { accounts.profile(for: $0.username) ?? $0 }) { profile in
                        Button { accounts.select(profile); dismiss() } label: {
                            HStack(spacing: 12) {
                                AccountAvatar(profile: profile, size: 40)
                                VStack(alignment: .leading) { Text(profile.username).foregroundStyle(.white); Text(profile.name).font(.caption).foregroundStyle(.secondary) }
                                Spacer()
                                if accounts.current.id == profile.id { Image(systemName: "checkmark.circle.fill").foregroundStyle(.blue) }
                            }
                        }
                    }
                    NavigationLink {
                        StudioAccountEditor(profile: nil, isOwn: true, activateOnSave: true)
                    } label: {
                        Label("Create New Account", systemImage: "person.crop.circle.badge.plus")
                    }.disabled(!PreviewStudio.shared.state.enabled)
                }
                Section("Data source") {
                    Text(accounts.current.source).font(.caption)
                    if let date = accounts.current.updatedAt { Text(date, style: .date).font(.caption) }
                    Text("Profiles and counts are stored on this device.").font(.caption).foregroundStyle(.secondary)
                }
            }.navigationTitle("Accounts").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }.preferredColorScheme(.dark)
    }
}

enum LinkStyling {
    static func attributed(_ value: String) -> AttributedString {
        var text = AttributedString(value)
        var linkRanges: [NSRange] = []
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else { return text }
        for match in detector.matches(in: value, range: NSRange(value.startIndex..., in: value)) {
            guard let url = match.url, ["http", "https"].contains(url.scheme?.lowercased() ?? ""),
                  let sourceRange = Range(match.range, in: value), let range = Range(sourceRange, in: text) else { continue }
            text[range].link = url
            text[range].foregroundColor = Palette.linkBlue
            linkRanges.append(match.range)
        }
        for mention in PreviewMentions.matches(in: value) {
            guard !linkRanges.contains(where: { NSIntersectionRange($0, mention.range).length > 0 }),
                  let sourceRange = Range(mention.range, in: value), let range = Range(sourceRange, in: text) else { continue }
            text[range].link = URL(string: "instagramlike://profile/" + mention.username)
            text[range].foregroundColor = Palette.linkBlue
        }
        let pattern = #"(?<![\p{L}\p{M}\p{N}_/@])#[\p{L}\p{M}\p{N}_]+"#
        if let regex = try? NSRegularExpression(pattern: pattern) {
            for match in regex.matches(in: value, range: NSRange(value.startIndex..., in: value)) {
                guard !linkRanges.contains(where: { NSIntersectionRange($0, match.range).length > 0 }),
                      let sourceRange = Range(match.range, in: value), let range = Range(sourceRange, in: text) else { continue }
                text[range].foregroundColor = Palette.linkBlue
            }
        }
        return text
    }
}

// Text owns link hit testing, so tapping a mention does not toggle a parent caption button.
struct LinkedText: View {
    let value: String
    var author: String? = nil
    var beforeOpen: (() -> Void)? = nil
    var richText: AttributedString? = nil
    @EnvironmentObject private var accounts: AccountStore
    @EnvironmentObject private var router: PreviewRouter
    private var styled: AttributedString {
        if let richText { return richText }
        var result = LinkStyling.attributed(value)
        if let author {
            var name = AttributedString(author + " ")
            name.font = .system(size: 13, weight: .semibold)
            name.link = URL(string: "instagramlike://profile/" + author)
            name.foregroundColor = .white
            result = name + result
        }
        return result
    }
    var body: some View {
        Text(styled).tint(Palette.linkBlue).environment(\.openURL, OpenURLAction { url in
            guard url.scheme == "instagramlike", url.host == "profile" else { return .systemAction }
            let username = AccountStore.normalized(url.lastPathComponent)
            guard accounts.profile(for: username) != nil else { return .handled }
            KeyboardDismissal.dismiss(); beforeOpen?(); router.open(.profile(username)); return .handled
        })
    }
}

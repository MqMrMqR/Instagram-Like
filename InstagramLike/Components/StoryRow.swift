import SwiftUI

struct StoryRow: View {
    @EnvironmentObject private var accounts: AccountStore
    @ObservedObject private var studio = PreviewStudio.shared
    @Namespace private var zoom
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selected: PreviewStoryGroup?
    @State private var create = false
    private var groups: [PreviewStoryGroup] {
        let candidates = studio.homeStoryUsernames(owner: accounts.current.username, known: accounts.savedProfiles.map(\.username))
        var seen = Set<String>()
        return candidates.filter { seen.insert($0).inserted }.compactMap { username in
            let prefs = studio.preferences(username)
            let media = studio.mediaIDs(for: username, location: "story")
            guard username == accounts.current.username || studio.storyEnabled(username) else { return nil }
            return PreviewStoryGroup(username: username, profile: accounts.profile(for: username), count: max(1, media.isEmpty ? 5 : media.count),
                insetMedia: false, subtitle: "Original audio", mediaIDs: media, closeFriends: media.isEmpty ? prefs.closeStory : studio.posts(at: "story", username: username).first?.closeFriendsOnly == true,
                audiences: studio.posts(at: "story", username: username).flatMap { post in post.mediaIDs.map { _ in post.closeFriendsOnly ?? false } })
        }
    }
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: 12) {
                ForEach(groups) { group in story(group) }
            }.padding(.horizontal, 6).padding(.top, 1).padding(.bottom, 12)
        }.scrollClipDisabled()
            .fullScreenCover(item: $selected) { item in
                StoryViewerScreen(groups: groups, initialIndex: groups.firstIndex(where: { $0.id == item.id }) ?? 0)
                    .previewZoom(from: item.id, in: zoom, disabled: reduceMotion)
            }
            .sheet(isPresented: $create) {
                NavigationStack { StudioPostEditor(post: StudioPost.draft(.story, author: accounts.current.username), username: accounts.current.username) }
            }
    }
    private func story(_ group: PreviewStoryGroup) -> some View {
        let own = group.username == accounts.current.username
        let empty = own && !studio.storyEnabled(group.username)
        return ZStack(alignment: .topTrailing) {
            Button { if empty { create = true } else { selected = group } } label: {
                VStack(spacing: 6) {
                    AccountAvatar(profile: group.profile, size: 79).padding(6.5)
                        .overlay(Circle().strokeBorder(empty ? AnyShapeStyle(.clear) : group.closeFriends ? AnyShapeStyle(Palette.closeFriends) : AnyShapeStyle(Palette.story), lineWidth: 3.2))
                        .previewZoomSource(group.id, in: zoom, disabled: reduceMotion)
                    Text(own ? "Your story" : group.username).font(.system(size: 12)).lineLimit(1).frame(width: 92)
                }
            }.buttonStyle(SubtlePressStyle())
            if own {
                Button { create = true } label: {
                    Image(systemName: "plus").font(.system(size: 16, weight: .bold)).foregroundStyle(Palette.background)
                        .frame(width: 24, height: 24).background(.white, in: Circle())
                        .overlay(Circle().stroke(Palette.background, lineWidth: 3))
                        .frame(width: 40, height: 40).contentShape(Rectangle())
                }.buttonStyle(.plain).offset(x: 2, y: 54).accessibilityLabel("Add story")
            }
        }
    }
}

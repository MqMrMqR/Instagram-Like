import SwiftUI

private struct CaptionFullHeight: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}
private struct CaptionShortHeight: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

struct ExpandableCaption: View {
    let value: String
    let author: String
    @State private var expanded = false
    @State private var fullHeight: CGFloat = 0
    @State private var shortHeight: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var truncated: Bool { fullHeight > shortHeight + 1 }
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            LinkedText(value: value, author: author).lineLimit(expanded ? nil : 2)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(alignment: .topLeading) {
                    // Both measurements use the exact font, author, links, and available width.
                    LinkedText(value: value, author: author).lineLimit(nil).fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading).hidden()
                        .background { GeometryReader { proxy in Color.clear.preference(key: CaptionFullHeight.self, value: proxy.size.height) } }
                        .allowsHitTesting(false).accessibilityHidden(true)
                }
                .overlay(alignment: .topLeading) {
                    LinkedText(value: value, author: author).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading).hidden()
                        .background { GeometryReader { proxy in Color.clear.preference(key: CaptionShortHeight.self, value: proxy.size.height) } }
                        .allowsHitTesting(false).accessibilityHidden(true)
                }
            if truncated {
                Button(expanded ? "less" : "more") {
                    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) { expanded.toggle() }
                }.buttonStyle(.plain).foregroundStyle(Palette.muted)
            }
        }.onPreferenceChange(CaptionFullHeight.self) { fullHeight = $0 }
            .onPreferenceChange(CaptionShortHeight.self) { shortHeight = $0 }
            .onChange(of: value) { _, _ in expanded = false }
    }
}

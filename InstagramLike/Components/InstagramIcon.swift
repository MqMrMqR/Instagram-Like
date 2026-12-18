import SwiftUI
import UIKit

// Local @3x iOS reference artwork. No package or remote image request is needed.
struct InstagramIcon: View {
    let symbol: String
    var size: CGFloat = 24
    private var asset: String? {
        ["algorithm": "algorithm",
         "paperplane": "direct", "paperplane.fill": "directFill", "heart": "heart", "heart.fill": "heartFill",
         "bubble": "comment", "bookmark": "save", "bookmark.fill": "saveFill", "magnifyingglass": "search",
         "arrow.2.squarepath": "repost", "repost.checked": "repostCheck", "line.3.horizontal.decrease": "more", "ellipsis": "ellipsis",
         "plus": "plus", "line.3.horizontal": "menu", "square.and.pencil": "compose",
         "phone": "phone", "person.crop.square": "tagged", "xmark": "close", "slider.horizontal.3": "sliders", "music.note": "music",
         "chevron.left": "back", "chevron.down": "down", "camera": "camera", "mic": "mic",
         "photo": "photo", "face.smiling": "sticker", "plus.circle": "addCircle", "info.circle": "info",
         "gif": "gif", "person.badge.plus": "userAdd", "tag": "tag", "square.grid.3x3.fill": "grid",
         "checkmark.seal.fill": "verified", "arrow.up.arrow.down": "sort", "video": "video"][symbol]
    }
    var body: some View {
        Group {
            if let glyph = NewGlyph(rawValue: symbol) { NavigationGlyph(glyph: glyph) }
            else if symbol == "person.crop.square" { ProfileTaggedOutline().stroke(style: StrokeStyle(lineWidth: 1.7, lineCap: .round, lineJoin: .round)) }
            else if let asset { Image("IG_" + asset).renderingMode(.template).resizable().scaledToFit() }
            else { Image(systemName: symbol).resizable().scaledToFit().padding(1) }
        }.frame(width: size, height: size).accessibilityHidden(true)
    }
}
struct InstagramWordmark: View {
    var body: some View {
        Image("InstagramWordmark").renderingMode(.template).resizable().scaledToFit()
            .frame(width: 119, height: 31).accessibilityLabel("Instagram")
    }
}
struct GlassCircleButton: View {
    let symbol: String
    let label: String
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            InstagramIcon(symbol: symbol, size: 24).frame(width: 44, height: 44)
                .modifier(CircleGlassMaterial())
        }.buttonStyle(.plain).accessibilityLabel(label)
    }
}
private struct CircleGlassMaterial: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) { content.glassEffect(.regular.tint(Palette.surface.opacity(0.45)).interactive(), in: .circle) }
        else { content.background(.ultraThinMaterial, in: Circle()).overlay(Circle().stroke(.white.opacity(0.15))) }
    }
}
struct PreviewBackHeader<Trailing: View>: View {
    let title: String
    @ViewBuilder var trailing: () -> Trailing
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        HStack {
            GlassCircleButton(symbol: "chevron.left", label: "Back") { dismiss() }
            Spacer()
            Text(title).font(.system(size: 17, weight: .semibold)).lineLimit(1)
            Spacer()
            // Empty trailing content must reserve a button-sized box, not the screen's height.
            trailing().frame(width: 44, height: 44)
        }.frame(height: 44).padding(.horizontal, 16).padding(.vertical, 8)
    }
}

// One silhouette and color for account verification, including inline Activity text.
struct VerificationBadge: View {
    var size: CGFloat = 14
    var color: Color = Palette.verifiedBlue
    var body: some View {
        InstagramIcon(symbol: "checkmark.seal.fill", size: size)
            .foregroundStyle(color).accessibilityLabel("Verified")
    }
    static func inline(size: CGFloat = 12) -> Text {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: size, height: size))
        let badge = renderer.image { _ in
            UIImage(named: "IG_verified")?.withTintColor(UIColor(Palette.verifiedBlue), renderingMode: .alwaysOriginal)
                .draw(in: CGRect(x: 0, y: 0, width: size, height: size))
        }
        return Text(Image(uiImage: badge).renderingMode(.original)).baselineOffset(-1)
    }
}

private struct ProfileTaggedOutline: Shape {
    func path(in rect: CGRect) -> Path {
        let sx = rect.width / 24, sy = rect.height / 24
        var p = Path()
        p.move(to: CGPoint(x: 4, y: 5)); p.addLine(to: CGPoint(x: 8, y: 5))
        p.addLine(to: CGPoint(x: 10, y: 2.5)); p.addQuadCurve(to: CGPoint(x: 14, y: 2.5), control: CGPoint(x: 12, y: 1))
        p.addLine(to: CGPoint(x: 16, y: 5)); p.addLine(to: CGPoint(x: 20, y: 5))
        p.addQuadCurve(to: CGPoint(x: 22, y: 7), control: CGPoint(x: 22, y: 5))
        p.addLine(to: CGPoint(x: 22, y: 20)); p.addQuadCurve(to: CGPoint(x: 20, y: 22), control: CGPoint(x: 22, y: 22))
        p.addLine(to: CGPoint(x: 4, y: 22)); p.addQuadCurve(to: CGPoint(x: 2, y: 20), control: CGPoint(x: 2, y: 22))
        p.addLine(to: CGPoint(x: 2, y: 7)); p.addQuadCurve(to: CGPoint(x: 4, y: 5), control: CGPoint(x: 2, y: 5)); p.closeSubpath()
        p.addEllipse(in: CGRect(x: 9, y: 7.5, width: 6, height: 6))
        p.move(to: CGPoint(x: 5, y: 21)); p.addCurve(to: CGPoint(x: 19, y: 21), control1: CGPoint(x: 6, y: 14.5), control2: CGPoint(x: 18, y: 14.5))
        return p.applying(CGAffineTransform(scaleX: sx, y: sy))
    }
}

// Paths share the same 24-point design grid, so fills keep the same footprint as outlines.
private enum NewGlyph: String {
    case house, houseFill = "house.fill"
    case threads = "profile.threads", channel = "profile.channel", track = "profile.track"
    case profileLink = "profile.link", profileAdd = "profile.add", profileStatus = "profile.status"
    case send = "paperplane", sent = "paperplane.fill"
    case bookmark, bookmarked = "bookmark.fill"
    case reel = "play.rectangle", reelFill = "play.rectangle.fill"
    case search = "magnifyingglass", searchFill = "magnifyingglass.fill"
    case views, grid = "square.grid.3x3", gridFill = "square.grid.3x3.fill"
    case wave = "profile.wave", preferences = "preferences"
    case noteChat = "note.chat", directBlend = "direct.blend"
}

private struct NavigationGlyph: View {
    let glyph: NewGlyph
    var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / 24, y: size.height / 24)
            func stroke(_ path: Path, _ weight: CGFloat = 2) {
                context.stroke(path, with: .foreground, style: StrokeStyle(lineWidth: weight, lineCap: .round, lineJoin: .round))
            }
            func fill(_ path: Path) {
                context.fill(path, with: .foreground, style: FillStyle(eoFill: true))
            }
            func cut(_ path: Path, _ weight: CGFloat = 0) {
                var layer = context
                layer.blendMode = .destinationOut
                if weight > 0 {
                    layer.stroke(path, with: .color(.black), style: StrokeStyle(lineWidth: weight, lineCap: .round, lineJoin: .round))
                } else { layer.fill(path, with: .color(.black)) }
            }
            func line(_ points: [CGPoint]) -> Path {
                var path = Path()
                path.addLines(points)
                return path
            }
            func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
            func dot(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat) -> Path {
                Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2))
            }
            var p = Path()
            switch glyph {
            case .house, .houseFill:
                // Both states use the same roof, corner radii and arched doorway.
                p.move(to: point(2, 12.06))
                p.addCurve(to: point(3.1, 9.45), control1: point(2, 10.85), control2: point(2.23, 10.32))
                p.addLine(to: point(10.34, 2.6))
                p.addCurve(to: point(13.66, 2.6), control1: point(11.3, 1.7), control2: point(12.7, 1.7))
                p.addLine(to: point(20.9, 9.45))
                p.addCurve(to: point(22, 12.06), control1: point(21.77, 10.32), control2: point(22, 10.85))
                p.addLine(to: point(22, 20.48))
                p.addQuadCurve(to: point(20.46, 22), control: point(22, 22))
                p.addLine(to: point(14.94, 22))
                p.addLine(to: point(14.94, 15.07))
                p.addCurve(to: point(9.06, 15.07), control1: point(14.94, 10.99), control2: point(9.06, 10.99))
                p.addLine(to: point(9.06, 22))
                p.addLine(to: point(3.54, 22))
                p.addQuadCurve(to: point(2, 20.48), control: point(2, 22))
                p.closeSubpath()
                if glyph == .houseFill { fill(p) }
                stroke(p)
            case .threads:
                // Open outer loop, with a single crossing at the baseline of the inner arc.
                p.move(to: point(20.3, 6.45))
                p.addCurve(to: point(12.1, 2.18), control1: point(18.8, 3.4), control2: point(16.15, 2.18))
                p.addCurve(to: point(3.52, 12.06), control1: point(6.35, 2.18), control2: point(3.52, 5.8))
                p.addCurve(to: point(12.16, 21.85), control1: point(3.52, 18.46), control2: point(6.6, 21.85))
                p.addCurve(to: point(20.2, 16.02), control1: point(17.36, 21.85), control2: point(20.2, 19.13))
                p.addCurve(to: point(13.08, 11.04), control1: point(20.2, 12.72), control2: point(17.05, 11.04))
                p.addCurve(to: point(8.68, 14.17), control1: point(10.22, 11.04), control2: point(8.68, 12.23))
                p.addCurve(to: point(11.67, 16.83), control1: point(8.68, 15.82), control2: point(9.86, 16.83))
                p.addCurve(to: point(15.74, 11.48), control1: point(14.37, 16.83), control2: point(15.74, 15.22))
                p.addCurve(to: point(12.22, 6.78), control1: point(15.74, 8.51), control2: point(14.64, 6.78))
                p.addQuadCurve(to: point(9.23, 8.24), control: point(10.26, 6.78))
                stroke(p, 2.12)
            case .channel:
                p.move(to: point(11.23, 4.14))
                p.addCurve(to: point(2.04, 10.09), control1: point(6.97, 1.56), control2: point(2.04, 4.47))
                p.addQuadCurve(to: point(3.05, 13.59), control: point(2.04, 11.86))
                p.addLine(to: point(2.37, 16.39))
                p.addLine(to: point(5.18, 15.62))
                stroke(p, 2.03)
                p = Path()
                p.move(to: point(21, 16.75))
                p.addCurve(to: point(14.69, 6.54), control1: point(24.12, 11.9), control2: point(20.76, 6.54))
                p.addCurve(to: point(7.83, 13.32), control1: point(10.93, 6.54), control2: point(7.83, 9.47))
                p.addCurve(to: point(17.88, 19.55), control1: point(7.83, 18.88), control2: point(12.49, 21.89))
                p.addLine(to: point(21.57, 20.7))
                p.closeSubpath()
                stroke(p, 2.12)
            case .track:
                p.move(to: point(4, 5.32))
                p.addCurve(to: point(8.17, 2.99), control1: point(4, 2.41), control2: point(5.95, 1.64))
                p.addLine(to: point(19.11, 9.64))
                p.addCurve(to: point(19.11, 14.36), control1: point(21.48, 11.03), control2: point(21.48, 12.97))
                p.addLine(to: point(8.17, 21.01))
                p.addCurve(to: point(4, 18.68), control1: point(5.95, 22.36), control2: point(4, 21.59))
                p.closeSubpath()
                stroke(p, 2)
            case .profileLink:
                p.move(to: point(10.23, 5.71))
                p.addLine(to: point(11.94, 4))
                p.addCurve(to: point(20.02, 12.07), control1: point(17.58, -1.63), control2: point(25.65, 6.43))
                p.addLine(to: point(18.27, 13.82))
                p.move(to: point(13.77, 18.29))
                p.addLine(to: point(12.06, 20))
                p.addCurve(to: point(3.98, 11.93), control1: point(6.42, 25.63), control2: point(-1.65, 17.57))
                p.addLine(to: point(5.73, 10.18))
                stroke(p, 2.15)
                stroke(line([point(8.35, 15.65), point(15.65, 8.35)]), 2.15)
            case .profileAdd:
                stroke(line([point(3.2, 12), point(20.8, 12)]), 3.7)
                stroke(line([point(12, 3.2), point(12, 20.8)]), 3.7)
            case .profileStatus:
                for index in 0..<12 {
                    let a = CGFloat(index) * .pi / 6
                    let x = 12 + 10 * cos(a)
                    let y = 12 + 10 * sin(a)
                    let dx = 0.4 * sin(a), dy = 0.4 * cos(a)
                    stroke(line([point(x + dx, y - dy), point(x - dx, y + dy)]), 2.12)
                }
                stroke(line([point(7.95, 12.18), point(10.95, 14.97), point(16.18, 9.51)]), 2.26)
            case .send, .sent:
                p.move(to: point(4.6, 2.4))
                p.addLine(to: point(19.1, 2.4))
                p.addCurve(to: point(21.55, 6.72), control1: point(21.8, 2.4), control2: point(22.96, 4.33))
                p.addLine(to: point(13.1, 20.35))
                p.addCurve(to: point(7.88, 19.64), control1: point(11.74, 22.63), control2: point(8.69, 22.3))
                p.addLine(to: point(5.98, 11.9))
                p.addLine(to: point(1.94, 7.09))
                p.addCurve(to: point(4.6, 2.4), control1: point(0.12, 4.8), control2: point(1.72, 2.4))
                p.closeSubpath()
                let fold = line([point(5.95, 11.91), point(14.9, 7.72)])
                if glyph == .sent {
                    fill(p)
                    stroke(p, 1.6)
                    cut(line([point(4.7, 12.44), point(14.9, 7.72)]), 2)
                } else { stroke(p); stroke(fold) }
            case .bookmark, .bookmarked:
                p.move(to: point(3.9, 6.2))
                p.addQuadCurve(to: point(7.7, 2), control: point(3.9, 2))
                p.addLine(to: point(16.3, 2))
                p.addQuadCurve(to: point(20.1, 6.2), control: point(20.1, 2))
                p.addLine(to: point(20.1, 20.1))
                p.addCurve(to: point(17.0, 21.35), control1: point(20.1, 22.1), control2: point(18.44, 22.65))
                p.addLine(to: point(12.9, 16.9))
                p.addQuadCurve(to: point(11.1, 16.9), control: point(12, 15.9))
                p.addLine(to: point(7, 21.35))
                p.addCurve(to: point(3.9, 20.1), control1: point(5.56, 22.65), control2: point(3.9, 22.1))
                p.closeSubpath()
                if glyph == .bookmarked { fill(p) }
                stroke(p)
            case .reel, .reelFill:
                let outer = Path(roundedRect: CGRect(x: 3.5, y: 1.6, width: 17, height: 20.8), cornerRadius: 6.1, style: .continuous)
                p.move(to: point(9.1, 8.9))
                p.addCurve(to: point(11.28, 7.7), control1: point(9.1, 7.61), control2: point(10.26, 7.06))
                p.addLine(to: point(16, 10.67))
                p.addCurve(to: point(16, 13.33), control1: point(17.18, 11.39), control2: point(17.18, 12.61))
                p.addLine(to: point(11.28, 16.3))
                p.addCurve(to: point(9.1, 15.1), control1: point(10.26, 16.94), control2: point(9.1, 16.39))
                p.closeSubpath()
                if glyph == .reelFill { fill(outer); stroke(outer, 1.9); cut(p) }
                else { stroke(outer, 2); stroke(p, 1.65) }
            case .search, .searchFill:
                let weight: CGFloat = glyph == .searchFill ? 3.1 : 2
                stroke(dot(10.3, 10.3, 9.05 - weight / 2), weight)
                stroke(line([point(16.25, 16.25), point(22.1, 22.1)]), weight)
            case .views:
                p.move(to: point(1.45, 12.2))
                p.addCurve(to: point(22.55, 12.2), control1: point(5, 1.45), control2: point(19, 1.45))
                stroke(p, 1.85)
                fill(dot(12, 13.1, 5.3))
                cut(dot(16.2, 10.3, 2.7))
            case .gridFill:
                for x: CGFloat in [3, 9.5, 16] {
                    for y: CGFloat in [1, 9, 17] {
                        fill(Path(roundedRect: CGRect(x: x, y: y, width: 5, height: 6), cornerRadius: 0.85))
                    }
                }
            case .grid:
                stroke(Path(roundedRect: CGRect(x: 4, y: 2, width: 16, height: 20), cornerRadius: 0.7), 1.9)
                for x in [9.3, 14.7] { stroke(line([point(x, 2), point(x, 22)]), 1.8) }
                for y in [8.7, 15.3] { stroke(line([point(4, y), point(20, y)]), 1.8) }
            case .wave:
                p.move(to: point(1.5, 12))
                p.addCurve(to: point(4.4, 18.6), control1: point(10.9, -4.1), control2: point(4, 11.4))
                p.addCurve(to: point(11.4, 18.45), control1: point(10.72, 4.35), control2: point(15.5, -0.75))
                p.addCurve(to: point(22.55, 13), control1: point(23.8, -4.95), control2: point(12, 29.7))
                stroke(p, 2.3)
            case .preferences:
                for (row, center) in [(7.0, 9.0), (17.0, 15.0)] {
                    stroke(line([point(2, row), point(center - 3, row)]), 1.9)
                    stroke(line([point(center + 3, row), point(22, row)]), 1.9)
                    stroke(dot(center, row, 3.12), 1.8)
                }
            case .noteChat:
                p.addRoundedRect(in: CGRect(x: 2, y: 2.45, width: 20, height: 17.55), cornerSize: CGSize(width: 5, height: 5))
                stroke(p)
                stroke(line([point(8.7, 19.9), point(12, 22.6), point(15.3, 19.9)]))
                for x in [7, 12, 17] { fill(dot(CGFloat(x), 11.5, 1.5)) }
            case .directBlend:
                stroke(dot(9, 15, 7.55), 1.75)
                var arc = Path()
                arc.addArc(center: point(15, 9), radius: 7.55, startAngle: .degrees(77), endAngle: .degrees(194), clockwise: true)
                stroke(arc, 1.75)
                stroke(line([point(15, 4.8), point(15, 9.6)]), 1.8)
                stroke(line([point(12.6, 7.2), point(17.4, 7.2)]), 1.8)
                fill(dot(6.55, 14.6, 0.9)); fill(dot(11.45, 14.6, 0.9))
                var smile = Path()
                smile.move(to: point(6.8, 17.5))
                smile.addQuadCurve(to: point(11.2, 17.5), control: point(9, 20))
                stroke(smile, 1.25)
            }
        }
    }
}

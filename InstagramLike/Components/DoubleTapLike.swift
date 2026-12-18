import SwiftUI

enum LikeBurstTarget { case feed, reel }

extension View {
    func doubleTapLike(target: LikeBurstTarget = .feed, destination: CGPoint? = nil,
                       onSingleTap: @escaping () -> Void = {}, onLike: @escaping () -> Void) -> some View {
        modifier(DoubleTapLikeModifier(target: target, destination: destination, onSingleTap: onSingleTap, onLike: onLike))
    }
}

private struct DoubleTapLikeModifier: ViewModifier {
    let target: LikeBurstTarget
    let destination: CGPoint?
    let onSingleTap: () -> Void
    let onLike: () -> Void
    @State private var event = 0
    @State private var origin = CGPoint.zero
    @State private var began: Date?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func body(content: Content) -> some View {
        content.contentShape(Rectangle())
            .simultaneousGesture(SpatialTapGesture(count: 2).exclusively(before: SpatialTapGesture(count: 1)).onEnded { result in
                switch result {
                case .first(let value):
                    var reset = Transaction()
                    reset.disablesAnimations = true
                    withTransaction(reset) {
                        origin = value.location
                        event &+= 1
                        began = .now
                    }
                    onLike()
                case .second: onSingleTap()
                }
            })
            .overlay {
                if let began {
                    LikeBurst(start: began, point: origin, alternate: event.isMultiple(of: 2), target: target, destination: destination)
                        .allowsHitTesting(false).accessibilityHidden(true).transition(.identity)
                }
            }
            .task(id: event) {
                guard began != nil else { return }
                do { try await Task.sleep(for: .milliseconds(reduceMotion ? 330 : 635)) } catch { return }
                began = nil
            }
    }
}

// The positions are normalized to the tap and to the live heart button.
// Interpolate in time so a 120 Hz display follows the same curve as a 60 Hz one.
enum LikeTrajectory {
    struct Pose {
        let center: CGPoint
        let scale: CGFloat
        let opacity: Double
    }
    private static let sizes: [CGFloat] = [0.12, 0.69, 0.87, 0.98, 1.04, 1, 0.91, 0.76, 0.6, 0.49, 0.41, 0.35, 0.31, 0.29, 0.275, 0.27, 0.27, 0.27, 0.21, 0.1]
    private static let travel: [CGFloat] = [0, 0.03, 0.21, 0.46, 0.66, 0.805, 0.902, 0.962, 0.985, 0.997, 1]
    private static func sample(_ sequence: [CGFloat], at frame: CGFloat) -> CGFloat {
        let time = min(max(0, frame), CGFloat(sequence.count - 1))
        let lower = Int(time), upper = min(lower + 1, sequence.count - 1)
        return sequence[lower] + (sequence[upper] - sequence[lower]) * (time - CGFloat(lower))
    }
    static func pose(elapsed: Double, from: CGPoint, to: CGPoint, reduceMotion: Bool) -> Pose {
        if reduceMotion {
            return Pose(center: from, scale: 0.78, opacity: min(1, max(0, (0.32 - elapsed) / 0.12)))
        }
        let frame = CGFloat(max(0, elapsed) * 30)
        let rise = min(frame / 7, 1)
        let lifted = from.y - 56 * (1 - pow(1 - rise, 3))
        let flight = sample(travel, at: frame - 7)
        let center = CGPoint(x: from.x + (to.x - from.x) * flight, y: lifted + (to.y - lifted) * flight)
        return Pose(center: center, scale: sample(sizes, at: frame),
                    opacity: min(1, max(0, Double(19 - frame) / 1.6)))
    }
}

private struct LikeBurst: View {
    let start: Date
    let point: CGPoint
    let alternate: Bool
    let target: LikeBurstTarget
    let destination: CGPoint?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var gradient: LinearGradient {
        LinearGradient(colors: alternate
            ? [Color(red: 1, green: 0.04, blue: 0.04), Color(red: 1, green: 0.44, blue: 0)]
            : [Color(red: 0.46, green: 0.02, blue: 0.93), Color(red: 1, green: 0.01, blue: 0.4)],
            startPoint: alternate ? .leading : .top, endPoint: alternate ? .trailing : .bottom)
    }
    var body: some View {
        GeometryReader { geometry in
            let fallback = target == .feed ? CGPoint(x: 24, y: geometry.size.height + 20) :
                CGPoint(x: geometry.size.width - 31, y: geometry.size.height - 495)
            TimelineView(.animation) { time in
                let pose = LikeTrajectory.pose(elapsed: time.date.timeIntervalSince(start), from: point,
                                               to: destination ?? fallback, reduceMotion: reduceMotion)
                gradient.frame(width: 108, height: 108)
                    .mask(InstagramIcon(symbol: "heart.fill", size: 108))
                    .scaleEffect(pose.scale).rotationEffect(.degrees(alternate ? -24 : -15))
                    .opacity(pose.opacity).position(pose.center)
            }
        }
    }
}

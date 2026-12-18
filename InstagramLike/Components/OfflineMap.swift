import SwiftUI

/// A bundled vector map for choosing note locations without location access or a map service.
struct OfflineMap<Markers: View>: View {
    @Binding var position: AtlasCamera
    var pick: ((NotePlace) -> Void)?
    @ViewBuilder var markers: (CGAffineTransform) -> Markers

    @State private var atlas: OfflineAtlas?
    @GestureState private var movement: AtlasCamera?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale
    private var arabic: Bool { locale.language.languageCode?.identifier == "ar" }

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let camera = movement ?? position
            let transform = camera.transform(in: size)
            ZStack(alignment: .topLeading) {
                Canvas { context, size in
                    if let atlas { draw(atlas, in: &context, size: size, transform: transform) }
                }
                .background(LinearGradient(colors: [Color(red: 0.085, green: 0.156, blue: 0.233),
                                                    Color(red: 0.048, green: 0.103, blue: 0.178)],
                                           startPoint: .topLeading, endPoint: .bottomTrailing))
                .contentShape(Rectangle())
                .gesture(SpatialTapGesture(count: 2).onEnded { value in
                    adjust(2, anchor: value.location, size: size)
                }.exclusively(before: SpatialTapGesture().onEnded { value in
                    if let place = NotePlace(worldPoint: value.location.applying(transform.inverted())) { pick?(place) }
                }))
                .accessibilityLabel("Offline map")
                .accessibilityHint("Search for a city or coordinates to select a place.")
                if atlas == nil { ProgressView().frame(width: size.width, height: size.height) }
                markers(transform)
            }
            .frame(width: size.width, height: size.height, alignment: .topLeading)
            .clipped()
            .simultaneousGesture(panAndZoom(size: size))
            .overlay(alignment: .bottomTrailing) {
                VStack(spacing: 0) {
                    zoomButton(2, size: size)
                    Divider().frame(width: 24)
                    zoomButton(0.5, size: size)
                }.background(.regularMaterial, in: Capsule()).padding(12)
            }
        }.task {
            let loaded = await Task.detached(priority: .userInitiated) { OfflineAtlas.shared }.value
            if !Task.isCancelled { atlas = loaded }
        }
    }

    private func zoomButton(_ factor: CGFloat, size: CGSize) -> some View {
        Button {
            adjust(factor, anchor: CGPoint(x: size.width / 2, y: size.height / 2), size: size)
        } label: {
            Image(systemName: factor > 1 ? "plus" : "minus").font(.system(size: 17, weight: .medium))
                .frame(width: 42, height: 44).contentShape(Rectangle())
        }.buttonStyle(.plain)
            .accessibilityLabel(factor > 1 ? "Zoom in" : "Zoom out")
            .disabled(factor > 1 ? position.zoom >= AtlasCamera.maxZoom : position.zoom <= 1)
    }

    private func adjust(_ factor: CGFloat, anchor: CGPoint, size: CGSize) {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.24)) {
            position = position.moved(by: .zero, magnification: factor, anchor: anchor, in: size)
        }
    }

    private func panAndZoom(size: CGSize) -> some Gesture {
        let gestures = DragGesture(minimumDistance: 4).simultaneously(with: MagnifyGesture())
        func camera(_ sample: SimultaneousGesture<DragGesture, MagnifyGesture>.Value) -> AtlasCamera {
            let anchor = sample.second?.startAnchor ?? .center
            return position.moved(by: sample.first?.translation ?? .zero,
                magnification: sample.second?.magnification ?? 1,
                anchor: CGPoint(x: anchor.x * size.width, y: anchor.y * size.height), in: size)
        }
        return gestures.updating($movement) { sample, state, _ in state = camera(sample) }
            .onEnded { position = camera($0) }
    }

    private func draw(_ atlas: OfflineAtlas, in context: inout GraphicsContext,
                      size: CGSize, transform: CGAffineTransform) {
        var world = context
        world.concatenate(transform)
        let width = 1 / transform.a
        let land = Path(atlas.coast)
        world.fill(land, with: .color(Color(red: 0.203, green: 0.295, blue: 0.31)), style: FillStyle(eoFill: true))
        world.stroke(land, with: .color(.white.opacity(0.12)), lineWidth: 0.6 * width)
        world.stroke(Path(atlas.borders), with: .color(.white.opacity(0.21)), lineWidth: 0.65 * width)
        world.fill(Path(atlas.lakes), with: .color(Color(red: 0.07, green: 0.135, blue: 0.205)),
                   style: FillStyle(eoFill: true))
        let bounds = CGRect(origin: .zero, size: size)
        // Cities are ordered by map rank. Limit label layout at world scale and
        // keep text clear of the scope and zoom controls.
        let zoom = transform.a / max(1, min(size.width, size.height))
        let count = min(atlas.cities.count, Int(52 * zoom * zoom))
        var occupied = [CGRect(x: size.width - 63, y: size.height - 106, width: 63, height: 106),
                        CGRect(x: size.width - 63, y: 0, width: 63, height: 63)]
        for city in atlas.cities.prefix(count) {
            let p = city.point.applying(transform)
            guard bounds.contains(p), !occupied.contains(where: { $0.contains(p) }) else { continue }
            let label = arabic && !city.arabic.isEmpty ? city.arabic : city.place.name
            let font = Font.system(size: zoom < 2 ? 10.5 : 11.5, weight: .medium)
            let text = context.resolve(Text(verbatim: label).font(font).foregroundColor(.white.opacity(zoom < 2 ? 0.75 : 0.86)))
            let measured = text.measure(in: CGSize(width: 200, height: 18))
            let box = CGRect(x: p.x - measured.width / 2 - 5, y: p.y - 4,
                             width: measured.width + 10, height: measured.height + 13)
            guard bounds.contains(box), !occupied.contains(where: { $0.intersects(box) }) else { continue }
            occupied.append(box)
            context.fill(Path(ellipseIn: CGRect(x: p.x - 2, y: p.y - 2, width: 4, height: 4)),
                         with: .color(.white.opacity(0.65)))
            context.draw(text, at: CGPoint(x: p.x, y: p.y + 4), anchor: .top)
            if occupied.count >= 25 { break }
        }
    }
}

import SwiftUI
import UIKit
import ImageIO

struct StudioCropRequest: Identifiable {
    let id = UUID()
    let content: MediaContent
    var title = "Photo"
    var mediaIndex: Int?
}
enum StudioCropMode { case avatar, post }

struct StudioImageCropper: View {
    let request: StudioCropRequest
    var mode: StudioCropMode = .post
    let saved: (StudioMedia, Double) -> Void
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var studio = PreviewStudio.shared
    @State private var image: UIImage?
    @State private var zoom: CGFloat = 1
    @State private var offset = CGSize.zero
    @State private var dragStart: CGSize?
    @State private var pinchStart: CGFloat?
    @State private var ratio: CGFloat = 1
    @State private var selectedRatio = "Original"
    @State private var viewport = CGSize(width: 1, height: 1)
    @State private var busy = false
    @State private var error: String?

    var body: some View {
        NavigationStack {
            VStack(spacing: 14) {
                Text("Drag to position. Pinch to zoom.").font(.subheadline).foregroundStyle(.secondary)
                GeometryReader { geometry in
                    let frame = ImageCropGeometry.viewport(in: CGSize(width: geometry.size.width - 32, height: geometry.size.height - 16), ratio: ratio)
                    ZStack {
                        Color.black
                        if let image {
                            cropCanvas(image, size: frame)
                                .onAppear { viewport = frame }
                                .onChange(of: frame) { _, value in viewport = value; offset = cropGeometry(image, size: value).clampedOffset }
                        } else if error == nil { ProgressView("Loading photo…") }
                    }.frame(width: geometry.size.width, height: geometry.size.height)
                }
                if mode == .post {
                    Picker("Crop Ratio", selection: $selectedRatio) {
                        ForEach(["Original", "1:1", "4:5", "16:9"], id: \.self) { Text($0).tag($0) }
                    }.pickerStyle(.segmented).padding(.horizontal, 16)
                        .onChange(of: selectedRatio) { _, value in
                            switch value {
                            case "1:1": ratio = 1
                            case "4:5": ratio = 0.8
                            case "16:9": ratio = 16 / 9
                            default: ratio = originalRatio
                            }
                            reset()
                        }
                }
                HStack {
                    Button("Reset", systemImage: "arrow.counterclockwise") { reset() }
                    Spacer()
                    Text("\(Int(zoom * 100))%").monospacedDigit().foregroundStyle(.secondary)
                }.font(.subheadline).padding(.horizontal, 20)
                if let error { Text(error).foregroundStyle(.red).font(.footnote).padding(.horizontal) }
                Text("A new copy is saved. Your original photo is kept.").font(.caption).foregroundStyle(.secondary).padding(.bottom, 12)
            }.padding(.top, 12).background(.black)
                .navigationTitle(mode == .avatar ? "Crop Profile Picture" : "Crop Photo").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.disabled(busy) }
                    ToolbarItem(placement: .confirmationAction) {
                        Button(busy ? "Saving…" : "Use Photo") { save() }.disabled(image == nil || busy)
                    }
                }.interactiveDismissDisabled(busy).disabled(busy)
        }.preferredColorScheme(.dark)
            .task {
                do {
                    image = try await Task.detached(priority: .userInitiated) { try CropImageProcessor.load(request.content) }.value
                    ratio = mode == .avatar ? 1 : originalRatio
                } catch { self.error = error.localizedDescription }
            }
    }
    private var originalRatio: CGFloat { guard let image else { return 1 }; return min(2, max(0.3, image.size.width / image.size.height)) }
    private func reset() { zoom = 1; offset = .zero; dragStart = nil; pinchStart = nil }
    private func cropGeometry(_ image: UIImage, size: CGSize) -> ImageCropGeometry {
        ImageCropGeometry(image: image.size, viewport: size, zoom: zoom, offset: offset)
    }
    private func cropCanvas(_ image: UIImage, size: CGSize) -> some View {
        let layout = cropGeometry(image, size: size)
        return ZStack {
            Image(uiImage: image).resizable()
                .frame(width: layout.displayedSize.width, height: layout.displayedSize.height)
                .offset(layout.clampedOffset)
            if mode == .avatar {
                Rectangle().fill(.black.opacity(0.6)).mask {
                    Rectangle().overlay { Circle().blendMode(.destinationOut) }.compositingGroup()
                }.allowsHitTesting(false)
                Circle().stroke(.white.opacity(0.9), lineWidth: 1).allowsHitTesting(false)
            } else {
                Path { path in
                    for i in 1...2 {
                        let x = size.width * CGFloat(i) / 3, y = size.height * CGFloat(i) / 3
                        path.move(to: CGPoint(x: x, y: 0)); path.addLine(to: CGPoint(x: x, y: size.height))
                        path.move(to: CGPoint(x: 0, y: y)); path.addLine(to: CGPoint(x: size.width, y: y))
                    }
                }.stroke(.white.opacity(0.45), lineWidth: 0.5).allowsHitTesting(false)
                Rectangle().stroke(.white, lineWidth: 1).allowsHitTesting(false)
            }
        }.frame(width: size.width, height: size.height).clipped().contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { value in
                if dragStart == nil { dragStart = offset }
                offset = CGSize(width: (dragStart?.width ?? 0) + value.translation.width, height: (dragStart?.height ?? 0) + value.translation.height)
                offset = cropGeometry(image, size: size).clampedOffset
            }.onEnded { _ in dragStart = nil }
                .simultaneously(with: MagnifyGesture().onChanged { value in
                    if pinchStart == nil { pinchStart = zoom }
                    zoom = min(6, max(1, (pinchStart ?? 1) * value.magnification))
                    offset = cropGeometry(image, size: size).clampedOffset
                }.onEnded { _ in pinchStart = nil }))
    }
    private func save() {
        guard let image, let cg = image.cgImage else { return }
        let rect = cropGeometry(image, size: viewport).pixelRect
        busy = true; error = nil
        Task {
            do {
                let data = try await Task.detached(priority: .userInitiated) { try CropImageProcessor.crop(cg, rect: rect) }.value
                let item = try await studio.importMedia(data: data, type: .png, title: request.title + " (cropped)")
                saved(item, Double(ratio)); dismiss()
            } catch { self.error = error.localizedDescription }
            busy = false
        }
    }
}

private enum CropImageProcessor {
    static func load(_ content: MediaContent) throws -> UIImage {
        let source: CGImageSource?
        switch content {
        case .localImage(let url): source = CGImageSourceCreateWithURL(url as CFURL, nil)
        case .imageAsset(let name):
            guard let image = UIImage(named: name), let data = image.pngData() else { throw StudioError.invalid("This photo is unavailable.") }
            source = CGImageSourceCreateWithData(data as CFData, nil)
        default: throw StudioError.invalid("Choose a photo to crop.")
        }
        guard let source else { throw StudioError.invalid("Unable to open this photo.") }
        return UIImage(cgImage: try uprightImage(source))
    }
    static func uprightImage(_ source: CGImageSource) throws -> CGImage {
        guard let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 3072,
            kCGImageSourceShouldCacheImmediately: true
        ] as CFDictionary) else { throw StudioError.invalid("Unable to open this photo.") }
        return cg
    }
    static func crop(_ image: CGImage, rect: CGRect) throws -> Data {
        guard let cropped = image.cropping(to: rect.integral.intersection(CGRect(x: 0, y: 0, width: image.width, height: image.height))) else { throw StudioError.invalid("Unable to crop this photo.") }
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, "public.png" as CFString, 1, nil) else { throw StudioError.invalid("Unable to save the cropped photo.") }
        CGImageDestinationAddImage(destination, cropped, nil)
        guard CGImageDestinationFinalize(destination) else { throw StudioError.invalid("Unable to save the cropped photo.") }
        return data as Data
    }
}

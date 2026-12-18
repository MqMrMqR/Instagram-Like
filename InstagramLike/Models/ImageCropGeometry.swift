import Foundation

/// Coordinates are in display points; the result is in the upright image's pixels.
struct ImageCropGeometry {
    let image: CGSize
    let viewport: CGSize
    let zoom: CGFloat
    let offset: CGSize
    var scale: CGFloat { max(viewport.width / image.width, viewport.height / image.height) * max(1, zoom) }
    var displayedSize: CGSize { CGSize(width: image.width * scale, height: image.height * scale) }
    var clampedOffset: CGSize {
        let size = displayedSize
        let x = max(0, (size.width - viewport.width) / 2)
        let y = max(0, (size.height - viewport.height) / 2)
        return CGSize(width: min(x, max(-x, offset.width)), height: min(y, max(-y, offset.height)))
    }
    var pixelRect: CGRect {
        let size = displayedSize, offset = clampedOffset
        return CGRect(x: (size.width / 2 - viewport.width / 2 - offset.width) / scale,
                      y: (size.height / 2 - viewport.height / 2 - offset.height) / scale,
                      width: viewport.width / scale, height: viewport.height / scale)
            .intersection(CGRect(origin: .zero, size: image))
    }
    static func viewport(in available: CGSize, ratio: CGFloat) -> CGSize {
        let width = max(1, min(max(1, available.width), max(1, available.height) * ratio))
        return CGSize(width: width, height: width / ratio)
    }
}

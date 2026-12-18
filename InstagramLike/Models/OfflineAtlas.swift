import Foundation
import CoreGraphics

// Web Mercator coordinates in a unit square. Keep the same NotePlace representation
// for old backups, map gestures, coordinate searches and local city results.
extension NotePlace {
    var worldPoint: CGPoint {
        let lat = min(85, max(-85, latitude)) * .pi / 180
        return CGPoint(x: (longitude + 180) / 360, y: (1 - asinh(tan(lat)) / .pi) / 2)
    }

    init?(worldPoint point: CGPoint) {
        self.init(latitude: atan(sinh(.pi * (1 - 2 * point.y))) * 180 / .pi,
                  longitude: point.x * 360 - 180)
        guard isValid else { return nil }
    }

    var camera: AtlasCamera { AtlasCamera(center: worldPoint, zoom: 27) }
}

struct AtlasCamera: Equatable {
    var center = CGPoint(x: 0.5, y: 0.44)
    var zoom: CGFloat = 1
    static let maxZoom: CGFloat = 128

    static func fit(_ places: [NotePlace]) -> Self {
        let points = places.filter(\.isValid).map(\.worldPoint)
        guard let first = points.first else { return Self() }
        var bounds = CGRect(origin: first, size: .zero)
        for point in points.dropFirst() { bounds = bounds.union(CGRect(origin: point, size: .zero)) }
        let span = max(bounds.width, bounds.height)
        return Self(center: CGPoint(x: bounds.midX, y: bounds.midY),
                    zoom: max(1, min(27, 0.54 / max(span, 0.001))))
    }

    func moved(by translation: CGSize, magnification: CGFloat, anchor: CGPoint, in size: CGSize) -> Self {
        let oldSide = max(1, min(size.width, size.height)) * zoom
        let scale = max(1, min(zoom * magnification, Self.maxZoom))
        let newSide = oldSide * scale / zoom
        // Keep the point under the pinch in place.
        let delta = 1 / oldSide - 1 / newSide
        let x = center.x + (anchor.x - size.width / 2) * delta - translation.width / newSide
        let y = center.y + (anchor.y - size.height / 2) * delta - translation.height / newSide
        return Self(center: CGPoint(x: min(1, max(0, x)), y: min(1, max(0, y))), zoom: scale)
    }

    func transform(in size: CGSize) -> CGAffineTransform {
        let side = max(1, min(size.width, size.height)) * zoom
        return CGAffineTransform(a: side, b: 0, c: 0, d: side,
            tx: size.width / 2 - center.x * side, ty: size.height / 2 - center.y * side)
    }
}

struct AtlasCity: Identifiable {
    let id: Int
    let place: NotePlace
    let arabic: String
    let region: String
    let aliases: String
    let point: CGPoint
    let nameKey: String
    let arabicKey: String

    init(id: Int, place: NotePlace, arabic: String = "", region: String, aliases: String = "") {
        self.id = id
        self.place = place
        self.arabic = arabic
        self.region = region
        self.point = place.worldPoint
        self.nameKey = Self.normalized(place.name)
        self.arabicKey = Self.normalized(arabic)
        self.aliases = Self.normalized(aliases + " " + region)
    }

    static func normalized(_ value: String) -> String {
        value.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .replacingOccurrences(of: "ة", with: "ه").replacingOccurrences(of: "ـ", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

struct OfflineAtlas {
    static let shared = OfflineAtlas(directory: Bundle.main.bundleURL.appendingPathComponent("Media"))
    let cities: [AtlasCity]
    let coast, lakes, borders: CGPath

    // Both files are bundled text resources. See ASSET_SOURCES.md for the format.
    init(directory: URL) {
        func read(_ name: String) -> String {
            guard directory.isFileURL else { return "" }
            return (try? String(contentsOf: directory.appendingPathComponent(name), encoding: .utf8)) ?? ""
        }
        cities = read("cities.tsv").split(separator: "\n").enumerated().compactMap { id, row in
            let cells = row.split(separator: "\t", omittingEmptySubsequences: false)
            guard (6...7).contains(cells.count), let lat = Double(cells[4]), let lon = Double(cells[5]) else { return nil }
            let place = NotePlace(latitude: lat, longitude: lon, name: String(cells[0].prefix(80)))
            guard place.isValid else { return nil }
            let parts = [cells[3], cells[2]].filter { !$0.isEmpty && $0 != cells[0] }
            return AtlasCity(id: id, place: place, arabic: String(cells[1]),
                             region: parts.joined(separator: ", "), aliases: cells.count == 7 ? String(cells[6]) : "")
        }
        let land = CGMutablePath(), water = CGMutablePath(), lines = CGMutablePath()
        for row in read("world.map").split(separator: "\n") {
            let fields = row.split(separator: " ")
            guard fields.count >= 5, fields.count % 2 == 1 else { continue }
            let path = fields[0] == "line" ? lines : fields[0] == "lake" ? water : land
            for i in stride(from: 1, to: fields.count, by: 2) {
                guard let x = Double(fields[i]), let y = Double(fields[i+1]) else { break }
                let point = CGPoint(x: x / 100_000, y: y / 100_000)
                if i == 1 { path.move(to: point) } else { path.addLine(to: point) }
            }
            if fields[0] != "line" { path.closeSubpath() }
        }
        coast = land
        lakes = water
        borders = lines
    }

    func search(_ text: String) -> [AtlasCity] {
        let term = AtlasCity.normalized(text)
        guard !term.isEmpty else { return [] }
        let components = term.replacingOccurrences(of: "٫", with: ".")
            .split(whereSeparator: { $0.isWhitespace || $0 == "," || $0 == "،" })
        if components.count == 2 {
            let values = components.compactMap { component -> Double? in
                Double(component.map { $0.wholeNumberValue.map(String.init) ?? String($0) }.joined())
            }
            if values.count == 2 {
                let point = NotePlace(latitude: values[0], longitude: values[1], name: String(text.prefix(80)))
                return point.isValid ? [AtlasCity(id: -1, place: point, region: "Coordinates")] : []
            }
        }
        var exact = [AtlasCity](), prefixes = [AtlasCity](), partial = [AtlasCity]()
        for city in cities {
            if city.nameKey == term || city.arabicKey == term { exact.append(city) }
            else if prefixes.count < 8 && (city.nameKey.hasPrefix(term) || city.arabicKey.hasPrefix(term)) {
                prefixes.append(city)
            } else if partial.count < 8 && (city.nameKey.contains(term) || city.arabicKey.contains(term) || city.aliases.contains(term)) {
                partial.append(city)
            }
        }
        return Array((exact + prefixes + partial).prefix(8))
    }
}

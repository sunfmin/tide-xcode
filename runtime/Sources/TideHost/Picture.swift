import Foundation

/// The window as drawn, not yet a PNG: two are told apart by their pixels,
/// and one alone is worth its encoding, the slower part of a frame.
struct Picture: Equatable {
    let width: Int
    let height: Int
    let pixels: Data
    let encode: () -> Data?

    static func == (one: Picture, other: Picture) -> Bool {
        one.width == other.width && one.height == other.height && one.pixels == other.pixels
    }

    func png() throws -> Data {
        guard let png = encode() else { throw HostError.refused("the frame does not encode as PNG") }
        return png
    }
}

extension Canvas {
    func png(_ rect: Rect? = nil, scale: Int = 2, opaque: Bool = false) throws -> (png: Data, width: Int, height: Int) {
        let drawn = try drawn(rect, scale: scale, opaque: opaque)
        return (try drawn.png(), drawn.width, drawn.height)
    }
}

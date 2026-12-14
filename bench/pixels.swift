// The benchmark's pixel difference (cmd/benchmark): reads lines of two PNG paths
// separated by a tab on stdin, and answers for each, on its own line, the
// share of pixels that differ between them, 0 to 1. Images of different
// sizes differ wholly: 1. One that does not read is -1.
import CoreGraphics
import Foundation
import ImageIO

func rgba(_ path: String) -> (Int, Int, [UInt8])? {
    guard let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil),
          let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
    let (w, h) = (image.width, image.height)
    var bytes = [UInt8](repeating: 0, count: w * h * 4)
    let drawn = bytes.withUnsafeMutableBytes { buffer -> Bool in
        guard let context = CGContext(
            data: buffer.baseAddress, width: w, height: h, bitsPerComponent: 8,
            bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
        context.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        return true
    }
    return drawn ? (w, h, bytes) : nil
}

func difference(_ a: String, _ b: String) -> Double {
    guard let (wa, ha, pa) = rgba(a), let (wb, hb, pb) = rgba(b) else { return -1 }
    guard wa == wb, ha == hb else { return 1 }
    var differing = 0
    for i in stride(from: 0, to: pa.count, by: 4)
    where pa[i] != pb[i] || pa[i + 1] != pb[i + 1] || pa[i + 2] != pb[i + 2] || pa[i + 3] != pb[i + 3] {
        differing += 1
    }
    return Double(differing) / Double(wa * ha)
}

while let line = readLine() {
    let paths = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
    print(paths.count == 2 ? difference(paths[0], paths[1]) : -1)
}

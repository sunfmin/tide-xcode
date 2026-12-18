#if os(macOS)
import AppKit

/// The fonts SwiftUI draws a text layer's words in on the Mac, read from
/// the PDF the layer draws itself into: each run's font as its `Tf` names
/// it, at the size its `Tf` and `Tm` set (macOS 27.2). Accessibility says a
/// label set by `.accessibilityLabel` in the system's 13 pt regular,
/// whatever the control draws, and nothing else of a SwiftUI text layer
/// names its font.
enum DrawnFonts {
    /// The fonts of the runs `layer` draws, each as accessibility would
    /// name it (`.SFNS-Semibold`), and its points.
    @MainActor
    static func of(_ layer: CALayer) -> [(name: String, points: Double)] {
        let data = NSMutableData()
        var box = layer.bounds
        guard let consumer = CGDataConsumer(data: data as CFMutableData),
              let context = CGContext(consumer: consumer, mediaBox: &box, nil) else { return [] }
        context.beginPDFPage(nil)
        layer.draw(in: context)
        context.endPDFPage()
        context.closePDF()
        guard let provider = CGDataProvider(data: data as CFData), let page = CGPDFDocument(provider)?.page(at: 1),
              let table = CGPDFOperatorTableCreate() else { return [] }
        let scan = Scan(fonts: baseFonts(of: page))
        CGPDFOperatorTableSetCallback(table, "BT") { _, info in Scan.of(info).scale = 1 }
        CGPDFOperatorTableSetCallback(table, "Tf") { scanner, info in
            var size: CGPDFReal = 0
            var name: UnsafePointer<CChar>?
            guard CGPDFScannerPopNumber(scanner, &size), CGPDFScannerPopName(scanner, &name), let name else { return }
            Scan.of(info).font = (String(cString: name), Double(size))
        }
        CGPDFOperatorTableSetCallback(table, "Tm") { scanner, info in
            var matrix = [CGPDFReal](repeating: 0, count: 6)
            for index in (0..<6).reversed() where !CGPDFScannerPopNumber(scanner, &matrix[index]) { return }
            Scan.of(info).scale = Double(hypot(matrix[2], matrix[3]))
        }
        for shows in ["Tj", "TJ", "'", "\""] {
            CGPDFOperatorTableSetCallback(table, shows) { _, info in Scan.of(info).shown() }
        }
        let scanner = CGPDFScannerCreate(CGPDFContentStreamCreateWithPage(page), table, Unmanaged.passUnretained(scan).toOpaque())
        CGPDFScannerScan(scanner)
        return scan.found
    }

    /// The name accessibility gives the font a PDF names `base`: its subset
    /// tag dropped, and a variable font's weight axis (`_wght24E0000`, 590)
    /// said as the nearest weight's name (`.SFNS-Semibold`).
    static func name(_ base: String) -> String {
        let tagged = base.firstIndex(of: "+").map { base[base.index(after: $0)...] } ?? base[...]
        let parts = tagged.split(separator: "_")
        guard let font = parts.first else { return String(tagged) }
        guard let axis = parts.first(where: { $0.hasPrefix("wght") }), let fixed = Int(axis.dropFirst(4), radix: 16) else { return String(font) }
        let weights = ["Ultralight", "Thin", "Light", "Regular", "Medium", "Semibold", "Bold", "Heavy", "Black"]
        let weight = weights[min(max(Int((Double(fixed) / 65536 / 100).rounded()) - 1, 0), weights.count - 1)]
        return (font.split(separator: "-").first.map(String.init) ?? String(font)) + "-" + weight
    }

    /// The `BaseFont` of each font of `page`'s resources, by its resource name.
    private static func baseFonts(of page: CGPDFPage) -> [String: String] {
        var resources: CGPDFDictionaryRef?
        var fonts: CGPDFDictionaryRef?
        guard let page = page.dictionary, CGPDFDictionaryGetDictionary(page, "Resources", &resources), let resources,
              CGPDFDictionaryGetDictionary(resources, "Font", &fonts), let fonts else { return [:] }
        final class Names { var named: [String: String] = [:] }
        let names = Names()
        CGPDFDictionaryApplyBlock(fonts, { key, object, info in
            var font: CGPDFDictionaryRef?
            var base: UnsafePointer<CChar>?
            if CGPDFObjectGetValue(object, .dictionary, &font), let font, CGPDFDictionaryGetName(font, "BaseFont", &base), let base, let info {
                Unmanaged<Names>.fromOpaque(info).takeUnretainedValue().named[String(cString: key)] = String(cString: base)
            }
            return true
        }, Unmanaged.passUnretained(names).toOpaque())
        return names.named
    }

    /// What the content stream has set so far, and the fonts of the runs
    /// it has shown.
    private final class Scan {
        let fonts: [String: String]
        var font: (name: String, size: Double)?
        var scale = 1.0
        var found: [(name: String, points: Double)] = []

        init(fonts: [String: String]) { self.fonts = fonts }

        static func of(_ info: UnsafeMutableRawPointer?) -> Scan { Unmanaged<Scan>.fromOpaque(info!).takeUnretainedValue() }

        func shown() {
            guard let font, let base = fonts[font.name] else { return }
            found.append((DrawnFonts.name(base), (font.size * scale * 100).rounded() / 100))
        }
    }
}
#endif

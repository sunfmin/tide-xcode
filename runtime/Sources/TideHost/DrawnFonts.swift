import PDFKit
import QuartzCore

/// The fonts SwiftUI draws a text layer's words in, read from the PDF the
/// layer draws itself into: each run's font as its `Tf` names it, at the
/// size its `Tf` and `Tm` set (macOS 27.2, iOS 27.2). Accessibility says a
/// label set by `.accessibilityLabel` in the body's font, the Mac's 13 pt
/// regular, iOS's 17 pt, whatever the control draws, and nothing else of a
/// SwiftUI text layer names its font.
enum DrawnFonts {
    /// The font each run of a control's label, said in the fonts `said`
    /// (nil where a run's is not named), is drawn in, where one said is
    /// none of `shown`, the fonts of the texts drawn in its frame, as a
    /// label set by `.accessibilityLabel` is said (a boat's name drawn in
    /// footnote bold and said in 17 pt regular, a 2026-12-20 QA trial,
    /// iPhone at large): a run said in a font drawn keeps it, and any other
    /// is drawn in the least (`TextFont.least`) of `shown`. A row that
    /// joins a name in title 3 bold and a line whose subheadline is set on
    /// a `Group` around it, said in 17 pt and drawn in 15, draws its name
    /// in its own 20 pt bold (Tij's "Wüstho / f chef's / knife", a QA trial
    /// of 0.1.156, iPad at large). Nil where each said font is drawn, or
    /// none is.
    static func drawing(said: [(name: String, points: Double)?], shown: [(name: String, points: Double)]) -> [(name: String, points: Double)]? {
        let drawn = shown.map { TextFont(name: $0.name, points: $0.points) }
        func asDrawn(_ font: (name: String, points: Double)) -> (name: String, points: Double)? {
            drawn.contains(TextFont(name: font.name, points: font.points)) ? font : nil
        }
        guard let least = TextFont.least(drawn), let font = shown.first(where: { TextFont(name: $0.name, points: $0.points) == least }),
              said.contains(where: { $0.map { asDrawn($0) == nil } ?? false }) else { return nil }
        return said.map { $0.flatMap(asDrawn) ?? font }
    }

    /// The fonts of the runs `layer` draws, each as accessibility would
    /// name it (`.SFNS-Semibold`), and its points: those of its words, or,
    /// with `blanks`, of the runs of blanks alone too. A symbol inline in a
    /// text, `Text(Image(systemName:))`, is drawn as a path beside a blank
    /// in the symbol's own font, which is no word's (macOS 27.3, iOS 27.2).
    @MainActor
    static func of(_ layer: CALayer, blanks: Bool = false) -> [(name: String, points: Double)] {
        guard let document = drawing(of: layer), let page = document.documentRef?.page(at: 1),
              let table = CGPDFOperatorTableCreate() else { return [] }
        let scan = Scan(fonts: baseFonts(of: page), blanks: blanks)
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
        for shows in ["Tj", "'", "\""] {
            CGPDFOperatorTableSetCallback(table, shows) { scanner, info in
                var text: CGPDFStringRef?
                Scan.of(info).shown(CGPDFScannerPopString(scanner, &text) ? [text] : [])
            }
        }
        CGPDFOperatorTableSetCallback(table, "TJ") { scanner, info in
            var array: CGPDFArrayRef?
            guard CGPDFScannerPopArray(scanner, &array), let array else { return }
            Scan.of(info).shown((0..<CGPDFArrayGetCount(array)).map { index in
                var text: CGPDFStringRef?
                return CGPDFArrayGetString(array, index, &text) ? text : nil
            })
        }
        let scanner = CGPDFScannerCreate(CGPDFContentStreamCreateWithPage(page), table, Unmanaged.passUnretained(scan).toOpaque())
        CGPDFScannerScan(scanner)
        return scan.found
    }

    /// Whether `layer` sets words and draws nothing else: its page fills and
    /// strokes no path, and holds no image and no shading.
    @MainActor
    static func setsWordsAlone(_ layer: CALayer) -> Bool {
        guard !of(layer).isEmpty, let page = drawing(of: layer)?.documentRef?.page(at: 1), let table = CGPDFOperatorTableCreate() else { return false }
        var paints = false
        for painting in ["f", "F", "f*", "S", "s", "B", "B*", "b", "b*", "sh", "Do", "BI"] {
            CGPDFOperatorTableSetCallback(table, painting) { _, info in info!.assumingMemoryBound(to: Bool.self).pointee = true }
        }
        CGPDFScannerScan(CGPDFScannerCreate(CGPDFContentStreamCreateWithPage(page), table, &paints))
        return !paints
    }

    /// The lines `layer` draws its words in, top to bottom, each as its PDF
    /// reads: a word the system hyphenates ends its line in hyphens it is
    /// not said with ("Us--", "tad"). Arabic and Indic letters, drawn
    /// joined, do not all read back as they are said (iOS 27.2).
    @MainActor
    static func lines(of layer: CALayer) -> [String] {
        (drawing(of: layer)?.page(at: 0)?.string ?? "").split(whereSeparator: \.isNewline).map(String.init)
    }

    /// What `layer` draws, as one page, its top the page's top, so its lines
    /// are read in their order.
    @MainActor
    private static func drawing(of layer: CALayer) -> PDFDocument? {
        let data = NSMutableData()
        var box = layer.bounds
        guard let consumer = CGDataConsumer(data: data as CFMutableData),
              let context = CGContext(consumer: consumer, mediaBox: &box, nil) else { return nil }
        context.beginPDFPage(nil)
        if layer.contentsAreFlipped() {
            context.translateBy(x: 0, y: box.minY + box.maxY)
            context.scaleBy(x: 1, y: -1)
        }
        Drawings.draw(layer, in: context)
        context.endPDFPage()
        context.closePDF()
        return PDFDocument(data: data as Data)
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
        var named: [String: String] = [:]
        CGPDFDictionaryApplyBlock(fonts, { key, object, _ in
            var font: CGPDFDictionaryRef?
            var base: UnsafePointer<CChar>?
            if CGPDFObjectGetValue(object, .dictionary, &font), let font, CGPDFDictionaryGetName(font, "BaseFont", &base), let base {
                named[String(cString: key)] = String(cString: base)
            }
            return true
        }, nil)
        return named
    }

    /// What the content stream has set so far, and the fonts of the runs
    /// it has shown.
    private final class Scan {
        let fonts: [String: String]
        let blanks: Bool
        var font: (name: String, size: Double)?
        var scale = 1.0
        var found: [(name: String, points: Double)] = []

        init(fonts: [String: String], blanks: Bool) { (self.fonts, self.blanks) = (fonts, blanks) }

        static func of(_ info: UnsafeMutableRawPointer?) -> Scan { Unmanaged<Scan>.fromOpaque(info!).takeUnretainedValue() }

        /// A run is shown in `strings`: a blank is a space's code in them.
        func shown(_ strings: [CGPDFStringRef?]) {
            let blank = strings.allSatisfy { text in
                guard let text, let bytes = CGPDFStringGetBytePtr(text) else { return true }
                return UnsafeBufferPointer(start: bytes, count: CGPDFStringGetLength(text)).allSatisfy { $0 == 0x20 }
            }
            guard blanks || !blank, let font, let base = fonts[font.name] else { return }
            found.append((DrawnFonts.name(base), (font.size * scale * 100).rounded() / 100))
        }
    }
}

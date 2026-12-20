#if os(macOS)
import Foundation

/// Builds a prototype's dynamic library with SwiftPM, for the host to load.
public struct Builder {
    /// The package that holds the prototype.
    public var package: URL
    /// Its dynamic library product, e.g. `TasksScenes`.
    public var product: String
    /// What every `swift build` of it takes besides, such as a scratch path
    /// and an edition's compilation condition.
    public var arguments: [String]
    /// Whether it builds for the simulator the iOS host's captures draw in.
    public var forSimulator: Bool

    public init(package: URL, product: String, arguments: [String] = [], forSimulator: Bool = false) {
        self.package = package.standardizedFileURL
        self.product = product
        self.arguments = arguments
        self.forSimulator = forSimulator
    }

    /// `arguments` without their scratch path, and that path, the last when
    /// given more than once.
    static func splitScratch(_ arguments: [String]) -> (kept: [String], scratch: String?) {
        var kept: [String] = [], scratch: String?
        var rest = arguments[...]
        while let argument = rest.popFirst() {
            if argument == "--scratch-path", let path = rest.popFirst() { scratch = path } else { kept.append(argument) }
        }
        return (kept, scratch)
    }

    /// The directory it builds in.
    var scratch: String { Builder.splitScratch(arguments).scratch ?? package.appendingPathComponent(".build").path }

    /// The directories a change to the prototype is saved in.
    public var sources: URL { package.appendingPathComponent("Sources") }

    /// Builds the product; answers its library and the build's seconds.
    public func build() throws -> (library: URL, seconds: Double) {
        let (library, seconds) = try build("lib\(product).dylib")
        guard FileManager.default.fileExists(atPath: library.path) else {
            throw HostError.build("\(product) built no \(library.path): is it a `.dynamic` library product?")
        }
        return (library, seconds)
    }

    /// Builds the product; answers where `file`, named as the product
    /// builds it, is put, and the build's seconds.
    func build(_ file: String) throws -> (URL, Double) {
        Mark(.build, of: product).say()
        let built = try Command.run(["swift", "build", "--package-path", package.path, "--product", product] + arguments, forSimulator: forSimulator)
        guard built.status == 0 else {
            let errors = built.output.split(separator: "\n").filter { $0.contains("error:") }
            throw HostError.build("`swift build --product \(product)` failed: \((errors.isEmpty ? built.output.split(separator: "\n").suffix(10) : errors.prefix(10)).joined(separator: "\n"))")
        }
        return (try binPath().appendingPathComponent(file), built.seconds)
    }
}

extension Builder {
    nonisolated(unsafe) private static var binPaths: [[String]: URL] = [:]

    /// Where SwiftPM puts the package's products: asked once per package
    /// and arguments, as it differs between SwiftPM's build systems. Read
    /// from its stdout alone: while another process builds in the same
    /// scratch path, SwiftPM waits for it, saying so on stderr.
    func binPath() throws -> URL {
        let key = [package.path] + arguments
        if let known = Builder.binPaths[key] { return known }
        let asked = try Command.run(["swift", "build", "--package-path", package.path, "--show-bin-path"] + arguments, apart: true, forSimulator: forSimulator)
        guard asked.status == 0, let line = asked.output.split(separator: "\n").last else {
            throw HostError.build("`swift build --show-bin-path` failed: \(asked.errors)\(asked.output)")
        }
        let path = URL(fileURLWithPath: String(line))
        Builder.binPaths[key] = path
        return path
    }
}
#endif

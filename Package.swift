// swift-tools-version:5.9
import PackageDescription

var products: [Product] = [.library(name: "RebordCore", targets: ["RebordCore"])]
var targets: [Target] = [
    .target(name: "RebordCore"),
    .testTarget(name: "RebordCoreTests", dependencies: ["RebordCore"]),
]

// L'app elle-même n'existe que sur macOS ; la logique se teste aussi sous Linux.
#if os(macOS)
products.append(.executable(name: "Rebord", targets: ["Rebord"]))
targets.append(.executableTarget(name: "Rebord", dependencies: ["RebordCore"]))
#endif

let package = Package(
    name: "Rebord",
    platforms: [.macOS(.v13)],
    products: products,
    targets: targets
)

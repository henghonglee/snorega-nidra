// swift-tools-version: 6.1
import PackageDescription

let package = Package(
    name: "SnoregaNidraKit",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "SnoregaNidraKit", targets: ["SnoregaNidraKit"]),
        .executable(name: "nidra-sim", targets: ["nidra-sim"]),
    ],
    targets: [
        .target(name: "SnoregaNidraKit"),
        .executableTarget(name: "nidra-sim", dependencies: ["SnoregaNidraKit"]),
        .testTarget(name: "SnoregaNidraKitTests", dependencies: ["SnoregaNidraKit"]),
    ]
)

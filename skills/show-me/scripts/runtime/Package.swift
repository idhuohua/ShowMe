// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ShowMe",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "showme", targets: ["ShowMe"])
    ],
    targets: [
        .executableTarget(name: "ShowMe")
    ]
)

// swift-tools-version:6.0
import PackageDescription

// Models, API client and rules with no UI, so they compile and test on Linux as well as in Xcode.
let package = Package(
    name: "ZoremCore",
    platforms: [.iOS(.v18), .macOS(.v14)],
    products: [.library(name: "ZoremCore", targets: ["ZoremCore"])],
    targets: [.target(name: "ZoremCore"), .testTarget(name: "ZoremCoreTests", dependencies: ["ZoremCore"])]
)

// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "SampleIOSAppPackage",
    platforms: [
        .iOS(.v16)
    ],
    products: [
        .library(
            name: "SampleIOSAppPackage",
            targets: ["SampleIOSAppPackage"]
        )
    ],
    dependencies: [],
    targets: [
        .target(
            name: "SampleIOSAppPackage",
            dependencies: [],
            path: "Sources/SampleIOSAppPackage"
        )
    ]
)

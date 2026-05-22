// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "OCRTranslate",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "OCRTranslate", targets: ["OCRTranslate"])
    ],
    targets: [
        .executableTarget(
            name: "OCRTranslate",
            path: "Sources/OCRTranslate"
        )
    ]
)

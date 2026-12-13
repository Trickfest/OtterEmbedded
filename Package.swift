// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "OtterEmbedded",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [
        .library(name: "OtterEmbedded", targets: ["OtterEmbedded"]),
        .executable(name: "otter-smoke", targets: ["OtterSmoke"])
    ],
    dependencies: [
        .package(url: "https://github.com/Trickfest/SwiftChessTools.git", from: "1.5.0")
    ],
    targets: [
        .binaryTarget(
            name: "onnxruntime",
            url: "https://github.com/Trickfest/ONNXRuntimeAppleArtifacts/releases/download/v1.24.2/onnxruntime-1.24.2-nuget-apple.zip",
            checksum: "99d4d32b79e4c951a45e322e3c4c5eb08171d9b0199b68dd5c0d4c11a9e32c1d"
        ),
        .target(
            name: "COtterRuntime",
            dependencies: ["onnxruntime"],
            linkerSettings: [
                .linkedLibrary("c++"),
                .linkedFramework("CoreML"),
                .linkedFramework("Accelerate")
            ]
        ),
        .target(
            name: "OtterEmbedded",
            dependencies: [
                "COtterRuntime",
                .product(name: "ChessCore", package: "SwiftChessTools")
            ],
            resources: [
                .copy("Resources/Policy.txt"),
                .copy("../../Resources/Models/model_fp16.onnx"),
                .copy("../../Notices/Otter-LICENSE.txt")
            ]
        ),
        .executableTarget(
            name: "OtterSmoke",
            dependencies: [
                "OtterEmbedded",
                .product(name: "ChessCore", package: "SwiftChessTools")
            ]
        ),
        .testTarget(
            name: "OtterEmbeddedTests",
            dependencies: [
                "OtterEmbedded",
                .product(name: "ChessCore", package: "SwiftChessTools")
            ],
            resources: [.copy("Fixtures")]
        )
    ]
)

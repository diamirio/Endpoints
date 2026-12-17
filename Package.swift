// swift-tools-version:6.2

import PackageDescription

let package = Package(
    name: "Endpoints",
    platforms: [
        .macOS(.v11),
        .iOS(.v14),
        .watchOS(.v7),
        .tvOS(.v14),
        .visionOS(.v1)
    ],
    products: [
        .library(
            name: "Endpoints",
            targets: ["Endpoints"]
        ),
        .library(
            name: "EndpointsTesting",
            targets: ["EndpointsTesting"]
        )
    ],
    dependencies: [],
    targets: [
        .target(
            name: "Endpoints",
            dependencies: [],
            path: "Sources",
            exclude: ["EndpointsTesting"]
        ),
        .target(
            name: "EndpointsTesting",
            dependencies: ["Endpoints"],
            path: "Sources/EndpointsTesting"
        ),
        .testTarget(
            name: "EndpointsTests",
            dependencies: [
                "Endpoints",
                "EndpointsTesting"
            ],
            path: "Tests",
            resources: [
                .process("TestResources")
            ]
        )
    ]
)

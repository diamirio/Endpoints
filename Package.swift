// swift-tools-version:6.2

import Foundation
import PackageDescription

// The documentation plugin is only fetched when ENDPOINTS_DOCS is set, so apps that depend on
// Endpoints do not resolve it.

var dependencies: [Package.Dependency] = []
if ProcessInfo.processInfo.environment["ENDPOINTS_DOCS"] != nil {
    dependencies.append(.package(url: "https://github.com/swiftlang/swift-docc-plugin", from: "1.5.0"))
}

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
    dependencies: dependencies,
    targets: [
        .target(
            name: "Endpoints",
            dependencies: []
        ),
        .target(
            name: "EndpointsTesting",
            dependencies: ["Endpoints"]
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

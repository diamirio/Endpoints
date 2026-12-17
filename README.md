<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://github.com/diamirio/AsyncReactor/assets/19715246/56eef378-e63e-4732-8710-040d3440afbb">
  <img alt="DIAMIR Logo" src="https://github.com/diamirio/AsyncReactor/assets/19715246/8424fef3-5aeb-4e15-af36-55f1f3fc37b0">
</picture>

# Endpoints

[![Swift Package Manager compatible](https://img.shields.io/badge/Swift%20Package%20Manager-compatible-brightgreen.svg)](https://github.com/apple/swift-package-manager)

Endpoints makes it easy to write a type-safe network layer for any Web API. A `Call` holds the request and the response parser for one operation, and a `Client` sends it. Calls, parsers and responses are value types and `Sendable`, and the client is an actor.

- Strongly typed requests and responses, with `Codable` support.
- Middleware to add headers, refresh tokens, log requests and answer from stubs.
- One `EndpointsError` with a reason for every failure except cancellation.
- Swift 6 language mode and async/await.

## Documentation

Read the [documentation](https://diamirio.github.io/Endpoints/documentation/endpoints/) for guides on calls, parsers, error handling, middleware, authentication, logging and testing. Every example in it is compiled by CI.

An example project is in [Endpoints-Example](https://github.com/diamirio/Endpoints-Example).

## Requirements

* Swift 6.2+
* iOS 14+
* tvOS 14+
* macOS 11+
* watchOS 7+
* visionOS 1+

## Installation

**Swift Package Manager:**

```swift
.package(url: "https://github.com/diamirio/Endpoints.git", .upToNextMajor(from: "5.0.0"))
```

## Migration guides

- [Migrating to 5.0](https://diamirio.github.io/Endpoints/documentation/endpoints/migratingto5)
- [Migrating from 3.x to 4.x](Migration/V4_0_0.md)
- [Migrating from 2.x to 3.x](Migration/V3_0_0.md)
- [Migrating from 1.x to 2.x](Migration/V2_0_0.md)

## AI Agent Skill

The repo ships an agent skill that explains how to use Endpoints: [`.agents/skills/endpoints`](.agents/skills/endpoints/SKILL.md). Link or copy it into your project's skills directory to let coding agents write Endpoints code consistently.

## Contributing

Code style is checked with SwiftFormat, pinned in `mise.toml` and `mise.lock`. Run `mise install`, then `swiftformat . --lint` from the repository root to run the same check as CI.

To build the documentation, set `ENDPOINTS_DOCS=1` and run `swift package generate-documentation --target Endpoints`. The documentation examples are in `Snippets/` and are compiled by `swift build`.

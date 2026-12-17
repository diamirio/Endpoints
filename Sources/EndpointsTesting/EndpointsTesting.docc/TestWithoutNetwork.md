# Test and preview without a network

Run tests and SwiftUI previews against stubbed responses.

## The end result

A client that answers from stubs, and a preview client that shows a loading state first.

## Before you start

Read <doc:HTTPLevelStubs>, which explains how the mock answers.

## Steps

### Stub the calls

@Snippet(path: "Endpoints/Snippets/Testing", slice: "mock")

### Check what was sent

@Snippet(path: "Endpoints/Snippets/Testing", slice: "assert")

### Delay the answer in a preview

``/Endpoints/InlineMiddleware`` waits before it passes the request on.

@Snippet(path: "Endpoints/Snippets/Testing", slice: "slow")

## The complete result

The client in the first step is the complete result for a test. The preview client in the last step is the complete result for a preview.

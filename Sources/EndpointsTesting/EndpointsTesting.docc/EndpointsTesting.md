# ``EndpointsTesting``

Test code that sends calls, and build previews, without a network.

## Overview

`EndpointsTesting` is a separate library product, so production targets do not link it. Add it to test targets and to preview code only. ``MockMiddleware`` answers requests from stubs at the HTTP level, so the real validators and parser of the client still run.

## Topics

### Learn

- <doc:HTTPLevelStubs>

### Guides

- <doc:TestWithoutNetwork>

### Reference

- ``MockMiddleware``
- ``MockStub``
- ``MockResponse``
- ``MockError``

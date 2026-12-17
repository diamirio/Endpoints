# Use one decoder for a whole API

Decode every response of an API with the same `JSONDecoder`.

## The end result

A protocol that refines ``Call`` and gives every call the same decoder.

## Before you start

Read <doc:Parsers>, which explains that a call returns its parser from ``Call/parser``.

## Steps

### Refine the call once

@Snippet(path: "Endpoints/Snippets/Parsers", slice: "sharedDecoder")

## The complete result

The snippet above is the complete result. `ListUsers` shows a call that adopts the protocol.

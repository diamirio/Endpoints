# Parse XML responses

Parse a response body that is XML.

## The end result

A call that returns the text of every `title` element of an XML feed.

## Before you start

Read <doc:Parsers>, which explains parsers and the type that a call uses.

## Steps

### Write the parser

The parser conforms to ``ResponseParser``, because it needs only the body. It reads the XML with Foundation's `XMLParser`. The parser has required state, the element name, so it does not conform to ``DefaultParser``.

@Snippet(path: "Endpoints/Snippets/Parsers", slice: "xmlParser")

## The complete result

The snippet above is the complete result. The call returns a configured parser from ``Call/parser``.

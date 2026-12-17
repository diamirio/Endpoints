# Parsers

Turn the body of a response into a value.

## The problem

A response body is bytes. Each call site decodes it with its own decoder, so the date format, the key style and the handling of an empty body differ from file to file. Some values are not in the body at all: a file name is in a header.

## The concept

A call names a parser, and the client runs it after validation. A parser is a value, so it can hold configuration such as a decoder or an element name.

- ``ResponseParser`` is a parser that needs only the body. It implements ``DataParser/parse(data:encoding:)``.
- ``HTTPResponseParser`` is a parser that needs the status code or the headers. It implements ``HTTPResponseParser/parse(response:data:)``. A ``Call`` uses this type.
- ``DefaultParser`` is an ``HTTPResponseParser`` that can be created without arguments. If the parser of a call conforms to it, ``Call/parser`` creates the parser with `init()`. All built-in parsers conform.

``JSONParser`` is the usual choice. It decodes with `.iso8601` dates and `.convertFromSnakeCase` keys, so a JSON key `image_url` fills a property named `imageUrl`. Do not add a `CodingKeys` case for it, because the decoder converts the key before it looks it up.

@Snippet(path: "Endpoints/Snippets/Basics", slice: "model")

To change a setting, return a parser with your own decoder from ``Call/parser``.

@Snippet(path: "Endpoints/Snippets/Parsers", slice: "ownDecoder")

A parser that reads headers conforms to ``HTTPResponseParser``.

@Snippet(path: "Endpoints/Snippets/Parsers", slice: "headerParser")

Use ``NoContentParser`` for a response without a body, such as a delete.

@Snippet(path: "Endpoints/Snippets/Parsers", slice: "noContent")

The other built-in parsers are ``StringParser``, ``StringConvertibleParser`` with ``IntParser``, ``DoubleParser``, ``FloatParser`` and ``BoolParser``, and ``DataResponseParser``. For a parser of your own, see <doc:ParseXML>. To share one decoder across an API, see <doc:ShareADecoder>.

## What it unlocks

A response reaches the parser only if validation accepted it. See <doc:Validation>.

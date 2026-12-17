# Base URLs and paths

Know how a relative path resolves against the base URL of a client.

## The problem

A path in a call is relative, and a base URL without a trailing slash silently drops its last component. `https://base.test/api/v1` and the path `users` give `https://base.test/api/users`, so the request goes to the wrong place and the server answers 404.

@Snippet(path: "Endpoints/Snippets/BaseURLs", slice: "droppedComponent")

## The concept

A ``Client`` resolves the relative URL of every ``Request`` against its base URL with the standard URL rules. Absolute URLs are left as they are. Two rules cause most surprises:

- A base URL without a trailing slash loses its last path component.
- A path with a leading slash replaces the whole path of the base URL.

End the base URL with a slash. The same path then resolves to `https://base.test/api/v1/users`.

@Snippet(path: "Endpoints/Snippets/BaseURLs", slice: "trailingSlash")

The path `/users` resolves to `https://base.test/users`, whatever the base path is.

@Snippet(path: "Endpoints/Snippets/BaseURLs", slice: "leadingSlash")

A relative URL that cannot be resolved fails with ``EndpointsError`` and the reason `encoding`. See <doc:Errors>.
